/**
 * @fileoverview `Orders.WriteOffReceivable` — write off an uncollectible receivable (bc-aidp-next-golive#496).
 *
 * WHAT THIS DOES:
 *   1. Enforces Finance role authorization via `OrdersSettings.WriteOffRoles` (default:
 *      `Orders Finance`, `Finance`, `Administrator`).
 *   2. Validates the order is `Confirmed`, has a positive open balance, and (when specified) the
 *      installment belongs to the order and is open (`Scheduled` or `Invoiced` with `Balance > 0`).
 *      Supports both full and partial write-offs.
 *   3. Resolves `Accounts Receivable` and the configurable Bad Debt Expense GL account
 *      (`input.BadDebtExpenseGLAccountID` override or `OrdersSettings.BadDebtExpenseGLRole`,
 *      defaulting to `'Bad Debt Expense'`).
 *   4. In `Preview` mode, returns the resolved amounts and GL accounts without writing anything.
 *   5. Posts a balanced Journal Entry via `Accounting.CreateJournalEntries`:
 *        Dr Bad Debt Expense       writeOffAmount
 *        Cr Accounts Receivable    writeOffAmount
 *   6. Updates affected `OrderHeaderPaymentSchedule` row(s) to `Status = 'WrittenOff'` (for full
 *      order or full installment write-offs), records an audit trail line in `OrderHeader.Notes`,
 *      and reduces `OrderHeader.Balance` by the written-off amount so the order leaves the overdue
 *      worklist.
 *
 * CONNECTS TO:
 *   CONTRACT: @mj-biz-apps/orders-entities (write-off-operation.ts)
 *   GL:       ./GLAccountResolver.ts · ./AccountingBridge.ts
 *   UI:       packages/Angular/src/lib/pages/receivables/overdue.page.ts · order-header-form
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseRemotableOperation, LogError, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    OrdersWriteOffReceivableOperation as OrdersWriteOffReceivableOperationBase,
    Today,
    ToISODate,
    type mjBizAppsOrdersOrderHeaderEntity,
    type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
    type OrdersWriteOffReceivableInput,
    type OrdersWriteOffReceivableOutput,
    type OrdersWriteOffReceivableResultCode,
} from '@mj-biz-apps/orders-entities';
import { BuildGLAccountResolver, EntityIDFor, ResolveAccountingOperation } from './AccountingBridge.js';
import { CalendarDayOrToday } from './calendar-day.js';
import { ActiveRoleHolderIDs } from './ConcessionApprovalTask.js';
import { ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from './entity-names.js';
import { GL_ROLE, type GLRole } from './GLAccountResolver.js';
import { OrdersSettings } from './OrdersSettings.js';
import { RequireOptionalDay, RequireOptionalUUID, RequireUUID } from './sql-guards.js';

const OPEN_SCHEDULE_STATUSES = new Set(['Scheduled', 'Invoiced']);

function round2(v: number): number {
    return Math.round((v + Number.EPSILON) * 100) / 100;
}

interface CreateJournalEntriesResult {
    Success: boolean;
    Results?: Array<{ JournalEntryID?: string }>;
    Errors?: Array<{ Code?: string; Message?: string }>;
}

/**
 * Pure helper to determine whether a caller holds at least one of the allowed Finance write-off roles.
 * Checks `user.UserRoles` directly first; falls back to querying `ActiveRoleHolderIDs` when the
 * in-memory user object has no roles populated.
 */
async function userHasWriteOffRole(
    allowedRoles: readonly string[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<boolean> {
    if (!allowedRoles.length) return true;
    const wanted = new Set(allowedRoles.map((r) => r.trim().toLowerCase()).filter(Boolean));
    if (!wanted.size) return true;

    const inlineRoles = Array.isArray(user.UserRoles) ? user.UserRoles : [];
    if (inlineRoles.length > 0) {
        return inlineRoles.some((ur) => {
            const roleName = String((ur as unknown as { Role?: string; RoleName?: string }).Role ?? (ur as unknown as { RoleName?: string }).RoleName ?? '').trim().toLowerCase();
            return wanted.has(roleName);
        });
    }

    for (const roleName of allowedRoles) {
        try {
            const holders = await ActiveRoleHolderIDs(roleName, { Provider: provider, User: user });
            if (holders.some((id) => id.toLowerCase() === String(user.ID).toLowerCase())) {
                return true;
            }
        } catch {
            // Continue checking remaining roles
        }
    }
    return false;
}

@RegisterClass(BaseRemotableOperation, 'Orders.WriteOffReceivable')
export class WriteOffReceivableOperation extends OrdersWriteOffReceivableOperationBase {
    protected async InternalExecute(
        input: OrdersWriteOffReceivableInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersWriteOffReceivableOutput> {
        const fail = (ResultCode: OrdersWriteOffReceivableResultCode, Message: string): OrdersWriteOffReceivableOutput => ({
            Success: false,
            ResultCode,
            Message,
        });

        let orderHeaderID: string;
        let scheduleID: string | null;
        let explicitBadDebtGLID: string | null;
        let requestedDate: string | null;
        try {
            if (!input?.OrderHeaderID) return fail('ERROR', 'OrderHeaderID is required.');
            orderHeaderID = RequireUUID(input.OrderHeaderID, 'OrderHeaderID');
            scheduleID = RequireOptionalUUID(input.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID');
            explicitBadDebtGLID = RequireOptionalUUID(input.BadDebtExpenseGLAccountID, 'BadDebtExpenseGLAccountID');
            requestedDate = ToISODate(RequireOptionalDay(input.WriteOffDate, 'WriteOffDate'));
        } catch (err) {
            return fail('ERROR', err instanceof Error ? err.message : String(err));
        }

        const reason = String(input.Reason ?? '').trim();
        if (!reason) {
            return fail('ERROR', 'A write-off reason is required.');
        }

        const allowedRoles = OrdersSettings.WriteOffRoles;
        const authorized = await userHasWriteOffRole(allowedRoles, provider, user);
        if (!authorized) {
            return fail(
                'FORBIDDEN',
                `Writing off an uncollectible receivable requires one of the following roles: ${allowedRoles.join(', ')}.`,
            );
        }

        const order = await provider.GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, user);
        const loaded = await order.Load(orderHeaderID);
        if (!loaded) {
            return fail('NOT_FOUND', `Order ${orderHeaderID} was not found.`);
        }

        if (order.Status !== 'Confirmed') {
            return fail(
                'INVALID_STATUS',
                `Order ${order.OrderNumber ?? order.ID} has status '${order.Status}'. Only Confirmed orders can be written off.`,
            );
        }

        const orderBalance = round2(Number(order.Balance ?? 0));
        if (!(orderBalance > 0)) {
            return fail(
                'NO_OPEN_BALANCE',
                `Order ${order.OrderNumber ?? order.ID} has no open balance to write off.`,
            );
        }

        const rv = new RunView(provider as unknown as IRunViewProvider);
        let targetSchedules: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity[] = [];
        let maxAmount = orderBalance;

        if (scheduleID) {
            const schedule = await provider.GetEntityObject<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity>(
                ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                user,
            );
            const sLoaded = await schedule.Load(scheduleID);
            if (!sLoaded || String(schedule.OrderHeaderID).toLowerCase() !== orderHeaderID.toLowerCase()) {
                return fail('NOT_FOUND', `Payment schedule installment ${scheduleID} was not found on order ${order.OrderNumber ?? order.ID}.`);
            }
            if (!OPEN_SCHEDULE_STATUSES.has(schedule.Status)) {
                return fail(
                    'INVALID_STATUS',
                    `Installment #${schedule.InstallmentNumber} has status '${schedule.Status}' and cannot be written off.`,
                );
            }
            const instBalance = round2(Number(schedule.Balance ?? 0));
            if (!(instBalance > 0)) {
                return fail('NO_OPEN_BALANCE', `Installment #${schedule.InstallmentNumber} has no open balance to write off.`);
            }
            maxAmount = Math.min(orderBalance, instBalance);
            targetSchedules = [schedule];
        } else {
            const schedRes = await rv.RunView<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity>(
                {
                    EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                    ExtraFilter: `OrderHeaderID='${orderHeaderID}' AND Status IN ('Scheduled','Invoiced') AND Balance > 0`,
                    OrderBy: 'InstallmentNumber ASC',
                    ResultType: 'entity_object',
                },
                user,
            );
            if (!schedRes.Success) {
                return fail('ERROR', schedRes.ErrorMessage || `Could not load payment schedule for order ${order.OrderNumber ?? order.ID}.`);
            }
            targetSchedules = schedRes.Results ?? [];
        }

        const writeOffAmount = input.Amount != null ? round2(Number(input.Amount)) : maxAmount;
        if (!Number.isFinite(writeOffAmount) || writeOffAmount <= 0) {
            return fail('INVALID_AMOUNT', 'Write-off amount must be greater than zero.');
        }
        if (writeOffAmount > round2(maxAmount + 0.005)) {
            return fail(
                'INVALID_AMOUNT',
                `Write-off amount (${writeOffAmount.toFixed(2)}) exceeds the open receivable balance (${maxAmount.toFixed(2)}).`,
            );
        }

        const effectiveDateObj = requestedDate
            ? new Date(`${requestedDate}T00:00:00.000Z`)
            : await CalendarDayOrToday(null, provider, user);
        const writeOffDay = ToISODate(effectiveDateObj) ?? Today();

        // Resolve Accounts Receivable and Bad Debt Expense GL accounts.
        let arGLAccountID: string;
        let badDebtGLAccountID: string;
        try {
            const resolver = await BuildGLAccountResolver(provider, user);
            arGLAccountID = await resolver.Resolve(
                GL_ROLE.AccountsReceivable,
                null,
                null,
                order.CompanyID,
                effectiveDateObj,
            );
            if (explicitBadDebtGLID) {
                badDebtGLAccountID = explicitBadDebtGLID;
            } else {
                const badDebtRole = OrdersSettings.BadDebtExpenseGLRole as GLRole;
                badDebtGLAccountID = await resolver.Resolve(
                    badDebtRole,
                    null,
                    null,
                    order.CompanyID,
                    effectiveDateObj,
                );
            }
        } catch (err) {
            return fail(
                'GL_ACCOUNT_MISSING',
                `Could not resolve GL accounts for bad debt write-off on order ${order.OrderNumber ?? order.ID}: ${err instanceof Error ? err.message : String(err)}`,
            );
        }

        const remainingBalance = round2(Math.max(0, orderBalance - writeOffAmount));
        const isFullOrderWriteOff = remainingBalance === 0;
        const scheduleIDsToMark: string[] = [];
        if (scheduleID) {
            if (writeOffAmount >= round2(Number(targetSchedules[0].Balance ?? 0) - 0.005)) {
                scheduleIDsToMark.push(targetSchedules[0].ID);
            }
        } else if (isFullOrderWriteOff) {
            for (const s of targetSchedules) {
                scheduleIDsToMark.push(s.ID);
            }
        }

        if (input.Preview) {
            return {
                Success: true,
                ResultCode: 'PREVIEWED',
                Message: `Preview: write off ${writeOffAmount.toFixed(2)} on ${order.OrderNumber ?? order.ID} (remaining balance ${remainingBalance.toFixed(2)}).`,
                OrderHeaderID: order.ID,
                OrderNumber: order.OrderNumber ?? null,
                WrittenOffAmount: writeOffAmount,
                RemainingBalance: remainingBalance,
                WriteOffDate: writeOffDay,
                BadDebtExpenseGLAccountID: badDebtGLAccountID,
                AccountsReceivableGLAccountID: arGLAccountID,
                WrittenOffScheduleIDs: scheduleIDsToMark,
            };
        }

        // Post balanced Journal Entry: Dr Bad Debt Expense / Cr Accounts Receivable.
        let journalEntryID: string | null = null;
        try {
            const orderEntityID = EntityIDFor(ORDER_HEADER_ENTITY);
            const jeOp = ResolveAccountingOperation<{ Drafts: unknown[] }, CreateJournalEntriesResult>(
                'Accounting.CreateJournalEntries',
                'book a bad-debt receivable write-off',
            );
            const description = `Bad debt write-off — ${order.OrderNumber ?? order.ID}: ${reason}`;
            const draft = {
                EffectiveDate: writeOffDay,
                EntryType: 'Adjustment',
                Description: description,
                LinkedEntityID: orderEntityID,
                LinkedRecordID: order.ID,
                Lines: [
                    {
                        GLAccountID: badDebtGLAccountID,
                        DebitAmount: writeOffAmount,
                        Description: description,
                    },
                    {
                        GLAccountID: arGLAccountID,
                        CreditAmount: writeOffAmount,
                        Description: description,
                    },
                ],
            };
            const jeExec = await jeOp.Execute({ Drafts: [draft] }, { provider, user });
            if (!jeExec.Success || !jeExec.Output?.Success) {
                const detail =
                    jeExec.ErrorMessage ??
                    (jeExec.Output?.Errors ?? []).map((e) => `${e.Code ?? 'ERROR'}: ${e.Message ?? ''}`).join('; ') ??
                    'Unknown accounting error';
                return fail('JE_FAILED', `Journal entry booking failed for write-off on ${order.OrderNumber ?? order.ID}: ${detail}`);
            }
            journalEntryID = jeExec.Output.Results?.[0]?.JournalEntryID ?? null;
        } catch (err) {
            LogError(`[BizAppsOrders] WriteOffReceivable JE error on ${order.ID}: ${err instanceof Error ? err.message : String(err)}`);
            return fail('JE_FAILED', `Journal entry booking failed: ${err instanceof Error ? err.message : String(err)}`);
        }

        // Mark affected payment schedule rows as WrittenOff.
        const writtenOffScheduleIDs: string[] = [];
        for (const s of targetSchedules) {
            if (!scheduleIDsToMark.includes(s.ID)) continue;
            s.Status = 'WrittenOff';
            const saved = await s.Save();
            if (!saved) {
                LogError(`[BizAppsOrders] WriteOffReceivable: could not mark schedule ${s.ID} WrittenOff: ${s.LatestResult?.CompleteMessage ?? 'save failed'}`);
            } else {
                writtenOffScheduleIDs.push(s.ID);
            }
        }

        // Record audit note on the order header.
        const auditLine = `[Write-Off ${writeOffDay}] ${writeOffAmount.toFixed(2)} — ${reason}${journalEntryID ? ` (JE: ${journalEntryID})` : ''}`;
        order.Notes = order.Notes ? `${order.Notes}\n${auditLine}` : auditLine;
        await order.Save();

        // Reduce OrderHeader.Balance (and increment AmountPaid) so non-scheduled orders drop off the overdue worklist.
        const execSql = (provider as unknown as { ExecuteSQL?: (sql: string, params?: unknown[], options?: unknown, user?: UserInfo) => Promise<unknown> }).ExecuteSQL;
        if (typeof execSql === 'function') {
            const newAmountPaid = round2(Number(order.AmountPaid ?? 0) + writeOffAmount);
            await execSql.call(
                provider,
                `UPDATE [__mj_BizAppsOrders].[OrderHeader] SET AmountPaid = ${newAmountPaid}, Balance = ${remainingBalance} WHERE ID = '${orderHeaderID}'`,
                undefined,
                undefined,
                user,
            );
        }

        return {
            Success: true,
            ResultCode: 'WRITTEN_OFF',
            Message: `Wrote off ${writeOffAmount.toFixed(2)} on ${order.OrderNumber ?? order.ID}. Remaining balance: ${remainingBalance.toFixed(2)}.`,
            OrderHeaderID: order.ID,
            OrderNumber: order.OrderNumber ?? null,
            WrittenOffAmount: writeOffAmount,
            RemainingBalance: remainingBalance,
            WriteOffDate: writeOffDay,
            JournalEntryID: journalEntryID,
            BadDebtExpenseGLAccountID: badDebtGLAccountID,
            AccountsReceivableGLAccountID: arGLAccountID,
            WrittenOffScheduleIDs: writtenOffScheduleIDs,
        };
    }
}

/** Tree-shaking anchor — call from server bootstrap. */
export function LoadWriteOffReceivableOperation(): void {
    void WriteOffReceivableOperation;
}
