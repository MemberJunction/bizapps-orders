/**
 * PaymentLine server subclass — the cash-application guard (plan D18/D41) AND the cash leg (D13).
 *
 * `PaymentLine` is the junction that says "this much of that payment settles this order". The only
 * protection it had was `CHECK (Amount <> 0)`, so nothing stopped applying $500 against a $100
 * order. The rollup triggers would dutifully compute `Balance = -400` and `PaymentStatus = 'Paid'`,
 * and the customer would appear to be owed money the ledger has no record of.
 *
 * ONE RULE HERE (D68 revised the other away)
 *   A negative application (un-apply, or spending a credit) may not push the order's applied total
 *   BELOW zero. Un-applying more than was ever applied is always a mistake.
 *
 * THERE IS DELIBERATELY NO CEILING. An earlier version refused any application that pushed the
 * order's applied total above its gross, on the reasoning that an over-payment should be recorded
 * "deliberately" as a credit memo. That was wrong, and it made the honest case unrecordable: a
 * customer who sends 1000 for a 900 order has done nothing unusual, and the money is in the bank
 * whether or not the schema likes it. Over-applying now simply drives the order's balance negative,
 * and a negative balance IS the credit — spendable on another order via the Account Credit tender.
 *
 * WHAT GUARDS THE PAYMENT INSTEAD: `PaymentHeaderEntityServer` requires a captured payment's Amount
 * to equal the sum of its lines (D68). That is a payment-side sum, so it belongs on the payment —
 * and being an equality rather than a ceiling, it makes over-allocating a payment impossible by
 * construction rather than by a second check.
 *
 * ── THE CASH LEG MOVED HERE (2026-07-26, D13 payment half) ──────────────────────────────────
 * It used to live on `PaymentHeader` capture, which booked `Dr Cash / Cr AR` against the RECEIVING
 * company and nothing else. That was wrong the moment an order carried another company's product:
 * the collector's receivable was credited for money it was never owed, and the owner's receivable
 * stayed open forever — balanced, posted, and invisible.
 *
 * ALLOCATION is the earliest point the companies are even KNOWN. A capture says how much cash
 * arrived; only the allocation says whose revenue it settles. So the entries belong here, one per
 * company owning a line on the order (plans/archive/intercompany-balancing.md §2).
 *
 * `BookedAt` is the idempotency key rather than a `JournalEntryID`, because one allocation produces
 * N entries. They are found the other way round, through accounting's D25 provenance pair.
 *
 * CONNECTS TO:
 *   FACTORY:  PaymentAllocationFactory (./PaymentAllocationFactory.ts)
 *   LOOKUP:   AccountingEngineBase.ResolveIntercompanyAccounts (BA-D26)
 *   TRIGGERS: trg_PaymentLine_RollupTotals → spRecalcOrderHeaderTotals (D41)
 *   TABLE:    __mj_BizAppsOrders.PaymentLine
 */
import { WeightOrderLinesForCash } from './InstalmentCashWeights.js';
import {
    BaseEntity,
    BaseEntityResult,
    DatabaseProviderBase,
    EntitySaveOptions,
    IMetadataProvider,
    IRunViewProvider,
    LogError,
    RunView,
    UserInfo,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsOrdersPaymentLineEntity } from '@mj-biz-apps/orders-entities';
import { BuildGLAccountResolver, BuildIntercompanyLookup, BuildLegalEntityLookup, EntityIDFor, ResolveAccountingOperation } from './AccountingBridge.js';
import { BookingErrorLogText, DescribeBookingErrors } from './booking-errors.js';
import { CalendarDayOrToday } from './calendar-day.js';
import { LoadGiftCardSale, LoadInstalmentCashFacts, LoadIsAccountCredit, LoadOrderLineShares } from './PaymentAllocationInputs.js';
import { PlanLineDeposits, ReversalDepositWorking, type InstalmentCashFacts } from './PaymentScheduleBehavior.js';
import { AllocateByCompany, PaymentAllocationFactory } from './PaymentAllocationFactory.js';
import { RequireUUID } from './sql-guards.js';
import { OrderCustomerName, type OrderCustomerFields } from './JournalEntryCustomer.js';

const PAYMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Payment Lines';
const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY = 'MJ_BizApps_Orders: Order Header Payment Schedules';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';

/** Payment statuses whose allocations belong in the ledger. */
const BOOKED_STATUSES = new Set(['Captured', 'Refunded']);

interface CreateJournalEntriesResult {
    Success: boolean;
    Errors?: Array<{ Code?: string; Message?: string }>;
    Results?: Array<{ JournalEntryID?: string }>;
}

interface PaymentContext {
    PaymentNumber: string;
    ReceivingCompanyID: string;
    Status: string;
    PaymentDate: Date;
    PaymentDetailID: string | null;
}

/** Cents of slack, so decimal rounding never trips the guard on an exact-payment case. */
const TOLERANCE = 0.005;

@RegisterClass(BaseEntity, PAYMENT_LINE_ENTITY)
export class PaymentLineEntityServer extends mjBizAppsOrdersPaymentLineEntity {
    /**
     * The applied-total check runs in `Save`, not `Validate`, because it needs to read sibling rows
     * — `Validate()` is synchronous by contract, and a guard that cannot see the other applications
     * is not a guard.
     */
    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const problem = (await this.checkNamedInstalment()) ?? (await this.checkApplicationTotal());
        if (problem) {
            // Registered rather than thrown: a rejected application is a business outcome the
            // caller inspects on LatestResult, the same contract every other save failure uses.
            this.RegisterResultHistoryEntry(this.buildRejection(problem));
            return false;
        }

        // `BookedAt` is the idempotency key: a re-saved allocation (a note edited, a user
        // backfilled) must not credit AR a second time.
        if (this.BookedAt) return super.Save(options);

        // When saved as part of a parent PaymentHeader save, the parent PaymentHeader
        // coordinates the booking of all allocations in one atomic batch inside the parent transaction.
        if (options?.IsParentEntitySave) {
            return super.Save(options);
        }

        // If the entity is not dirty and dirty state is not ignored, nothing to book or save
        if (!this.Dirty && !options?.IgnoreDirtyState) {
            return super.Save(options);
        }

        const payment = await this.loadPayment();
        // Nothing to book yet for an allocation against a Pending payment — no cash has landed.
        // It books when the payment reaches Captured, not here.
        if (!payment || !BOOKED_STATUSES.has(payment.Status)) return super.Save(options);

        const dbProvider = this.ProviderToUse as unknown as DatabaseProviderBase;
        await dbProvider.BeginTransaction();
        try {
            // BEFORE the row lands, not after: saving it fires the rollup that moves AmountPaid on
            // these very instalments, and a split read afterwards would treat this payment's own
            // money as already-settled billing (D91).
            const scheduleFacts = await LoadInstalmentCashFacts(
                this.ProviderToUse as unknown as IRunViewProvider,
                this.ContextCurrentUser as UserInfo,
                this.OrderHeaderID,
            );
            if (!(await super.Save(options))) {
                throw new Error(
                    `Failed to save the payment allocation: ${this.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
            await this.bookAllocation(payment, scheduleFacts, options);
            await dbProvider.CommitTransaction();
            return true;
        } catch (err) {
            LogError(`PaymentLineEntityServer.Save failed for allocation ${this.ID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after allocation save error: ${rollbackErr}`);
            }
            // Same reasoning as OrderEntityServer (D50): a bare `false` leaves LatestResult holding
            // the row's SUCCESSFUL save, so the caller sees no reason for the refusal.
            this.RegisterResultHistoryEntry(this.buildRejection(err instanceof Error ? err.message : String(err)));
            return false;
        }
    }

    /**
     * Book one journal entry per company owning a line on the order this allocation settles.
     *
     * Single-company orders produce exactly one entry — the shape the ledger had before — so this
     * is a generalisation of the old behaviour rather than a parallel path.
     */
    private async bookAllocation(
        payment: PaymentContext,
        scheduleFacts: InstalmentCashFacts[],
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        const orderLines = await LoadOrderLineShares(
            provider as unknown as IRunViewProvider,
            user,
            this.OrderHeaderID,
        );
        if (orderLines.length === 0) {
            throw new Error(
                `Cannot allocate ${this.Amount} to order ${this.OrderHeaderID}: the order has no lines, so ` +
                    `there is no basis for deciding whose revenue the cash settles.`,
            );
        }
        const order = await this.loadOrderLabel();

        // The deposit part of each company's share (D91, #234 review). Taking cash back is sized from
        // what the rollup just took out of the rows' deposits — this row is saved by now — so the
        // entry says what the schedule says.
        const isReversal = payment.Status === 'Refunded' || (this.Amount ?? 0) < 0;
        const afterFacts = isReversal && scheduleFacts.length
            ? await LoadInstalmentCashFacts(provider as unknown as IRunViewProvider, user, this.OrderHeaderID)
            : null;
        const working = afterFacts
            ? ReversalDepositWorking(scheduleFacts, afterFacts, [this.OrderHeaderPaymentScheduleID])
            : { Facts: scheduleFacts, Released: new Map<string, number>() };
        // Cash on an instalment settles the lines that instalment bills, not every line by gross (golive #505).
        const weightedLines = await WeightOrderLinesForCash({
            OrderHeaderID: this.OrderHeaderID,
            OrderLines: orderLines,
            Amount: this.Amount ?? 0,
            NamedRowID: this.OrderHeaderPaymentScheduleID ?? null,
            TargetOrderLineID: this.OrderLineID ?? null,
            IsReversal: isReversal,
            Before: scheduleFacts,
            After: afterFacts,
            Provider: provider,
            User: user,
        });
        const plan = PlanLineDeposits(
            AllocateByCompany(Math.abs(this.Amount ?? 0), weightedLines, this.OrderLineID ?? null),
            isReversal,
            this.OrderHeaderPaymentScheduleID ?? null,
            working,
        );

        // The intercompany lookup is accounting's (BA-D26), read from its cache — both builders
        // below configure the engine on the way in, so the pair stays current when one is added
        // mid-session without a separate Config call here.
        const factory = new PaymentAllocationFactory(
            await BuildGLAccountResolver(provider, user),
            await BuildIntercompanyLookup(provider, user),
            EntityIDFor(PAYMENT_LINE_ENTITY),
            await BuildLegalEntityLookup(provider, user),
        );

        const { Drafts } = await factory.BuildAllocationDrafts({
            PaymentLineID: this.ID,
            PaymentNumber: payment.PaymentNumber,
            OrderNumber: order.OrderNumber,
            CustomerName: order.CustomerName,
            Amount: this.Amount ?? 0,
            ReceivingCompanyID: payment.ReceivingCompanyID,
            OrderLines: weightedLines,
            TargetOrderLineID: this.OrderLineID ?? null,
            Deposits: plan.Deposits,
            PaymentDate: payment.PaymentDate,
            // A negative allocation un-applies cash, and a refunded payment reverses: both mirror.
            IsReversal: isReversal,
            GiftCardSale: await LoadGiftCardSale(
                provider as unknown as IRunViewProvider,
                user,
                payment.PaymentDetailID,
            ),
            AccountCredit: await LoadIsAccountCredit(provider as unknown as IRunViewProvider, user, payment.PaymentDetailID),
        });

        // An account credit applied inside one set of books moves nothing between accounts, so the
        // allocation has no entry to book. The allocation itself is still stamped as booked below.
        const result = Drafts.length > 0 ? await this.createJournalEntries(Drafts, provider, user) : { Success: true, Results: [] };
        if ((result.Results?.length ?? 0) !== Drafts.length) {
            throw new Error(
                `Accounting returned ${result.Results?.length ?? 0} journal entries for an allocation that ` +
                    `produced ${Drafts.length} drafts. The cash leg is incomplete; refusing to commit.`,
            );
        }

        this.BookedAt = new Date();
        if (!(await super.Save(options))) {
            throw new Error(
                `Failed to stamp BookedAt on the allocation: ${this.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
    }

    /** The payment this allocation belongs to, or null when it cannot be read. */
    private async loadPayment(): Promise<PaymentContext | null> {
        if (!this.PaymentHeaderID) return null;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{
            PaymentNumber: string;
            ReceivingCompanyID: string;
            Status: string;
            PaymentDate: string;
            PaymentDetailID: string | null;
        }>(
            {
                EntityName: PAYMENT_HEADER_ENTITY,
                ExtraFilter: `ID='${RequireUUID(this.PaymentHeaderID, 'PaymentHeaderID')}'`,
                Fields: ['PaymentNumber', 'ReceivingCompanyID', 'Status', 'PaymentDate', 'PaymentDetailID'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const row = res?.Results?.[0];
        if (!row) return null;
        return {
            PaymentNumber: row.PaymentNumber,
            ReceivingCompanyID: row.ReceivingCompanyID,
            Status: row.Status,
            PaymentDetailID: row.PaymentDetailID,
            // A day, not an instant (#209) — it becomes the allocation entry's `EffectiveDate`.
            PaymentDate: await CalendarDayOrToday(
                row.PaymentDate,
                this.ProviderToUse as unknown as IMetadataProvider,
                this.ContextCurrentUser as UserInfo,
            ),
        };
    }


    /** The order's number and customer, for the entry descriptions; the id stands in for a missing number. */
    private async loadOrderLabel(): Promise<{ OrderNumber: string; CustomerName: string | null }> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ OrderNumber: string } & OrderCustomerFields>(
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID='${RequireUUID(this.OrderHeaderID, 'OrderHeaderID')}'`,
                Fields: ['OrderNumber', 'BillToOrganization', 'BillToPerson'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const row = res?.Results?.[0];
        return { OrderNumber: row?.OrderNumber ?? String(this.OrderHeaderID), CustomerName: row ? OrderCustomerName(row) : null };
    }

    private async createJournalEntries(
        drafts: unknown[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<CreateJournalEntriesResult> {
        const op = ResolveAccountingOperation<{ Drafts: unknown[] }, CreateJournalEntriesResult>(
            'Accounting.CreateJournalEntries',
            'book the cash leg of a payment',
        );

        const result = await op.Execute({ Drafts: drafts }, { provider, user });
        if (!result.Success) {
            throw new Error(
                `Accounting.CreateJournalEntries did not execute: ${result.ErrorMessage ?? result.ResultCode ?? 'unknown error'}`,
            );
        }
        const payload = result.Output;
        if (!payload) throw new Error('Accounting.CreateJournalEntries returned no payload.');
        if (!payload.Success) {
            LogError(
                `Journal entry booking failed for the payment allocation: ${BookingErrorLogText(payload.Errors)}`,
            );
            throw new Error(`Journal entry booking failed for the payment allocation. ${DescribeBookingErrors(payload.Errors)}`);
        }
        return payload;
    }

    public override Validate(): ValidationResult {
        const result = super.Validate();
        if (!this.OrderHeaderID) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderHeaderID',
                    'A payment line must name the order it settles.',
                    this.OrderHeaderID,
                    ValidationErrorType.Failure,
                ),
            );
        }
        return result;
    }

    /**
     * A payment aimed at one instalment must name an instalment OF THE ORDER IT SETTLES. The FK
     * cannot say that — it only knows the row exists — and a cheque pointed at another order's
     * instalment would roll up into both orders' schedules at once.
     */
    private async checkNamedInstalment(): Promise<string | null> {
        if (!this.OrderHeaderPaymentScheduleID) return null;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ OrderHeaderID: string; InstallmentNumber: number }>(
            {
                EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                ExtraFilter: `ID='${RequireUUID(this.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID')}'`,
                Fields: ['OrderHeaderID', 'InstallmentNumber'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const row = res?.Results?.[0];
        // An instalment we cannot read is the FK's problem to report.
        if (!row) return null;
        if (String(row.OrderHeaderID).toLowerCase() !== String(this.OrderHeaderID ?? '').toLowerCase()) {
            return `Installment ${row.InstallmentNumber} belongs to a different order than this payment line settles.`;
        }
        return null;
    }

    /** Returns a message when this application would take the order out of range, else null. */
    private async checkApplicationTotal(): Promise<string | null> {
        if (!this.OrderHeaderID || !this.Amount) return null;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);

        const orders = await rv.RunView<{ TotalGross: number; OrderNumber: string; Balance: number | null; AmountPaid: number | null }>(
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID='${RequireUUID(this.OrderHeaderID, 'OrderHeaderID')}'`,
                Fields: ['ID', 'TotalGross', 'OrderNumber', 'Balance', 'AmountPaid'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const order = orders?.Results?.[0];
        // An order we cannot read is not this guard's problem to report — the FK will reject it.
        if (!order) return null;

        const siblings = await rv.RunView<{ ID: string; Amount: number }>(
            {
                EntityName: PAYMENT_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID='${RequireUUID(this.OrderHeaderID, 'OrderHeaderID')}'`,
                Fields: ['ID', 'Amount'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );

        // Exclude this row when it is an UPDATE, so an edit is measured against its new value only.
        const existing = (siblings?.Results ?? [])
            .filter((l) => !this.ID || l.ID.toLowerCase() !== String(this.ID).toLowerCase())
            .reduce((sum, l) => sum + Number(l.Amount ?? 0), 0);

        const proposed = Math.round((existing + Number(this.Amount)) * 100) / 100;

        // NO CEILING. Over-applying is deliberately permitted (D68): a customer paying more than an
        // order is worth is an everyday event, and the resulting NEGATIVE balance is exactly how this
        // system represents a customer credit — spendable on another order through the Account Credit
        // tender. The ceiling that used to live here refused that, which is why a payment could not be
        // recorded for what actually arrived. Consistency between a payment and its own allocations is
        // enforced instead, on the payment side (PaymentHeaderEntityServer, D68).

        // THE FLOOR: an order's applied total may go below zero only by the credit the order ITSELF carries. An order
        // worth less than nothing (a return or credit memo, worth -599) holds that credit without any cash, and spending
        // it (Orders.ApplyAccountCredit: -599 here, +599 on the order it settles) takes its applied total to -599 and
        // its balance to 0. Its value is Balance + AmountPaid (lines, less credit memos and reductions: everything but
        // cash, as spRecalcOrderHeaderTotals computes them). An order worth zero or more carries no credit: its floor
        // stays 0, so cash is never un-applied past what was applied (D20, 30 Oct).
        // A part that is not a finite number counts as 0, so a malformed read can only RAISE the floor (fail closed):
        // `proposed < NaN` is false, which would otherwise allow any application.
        const finite = (v: unknown): number => (Number.isFinite(Number(v)) ? Number(v) : 0);
        const value = Math.round((finite(order.Balance ?? 0) + finite(order.AmountPaid ?? 0)) * 100) / 100;
        const floor = Math.min(0, value);
        if (proposed < floor - TOLERANCE) {
            return (
                `Applying ${this.Amount} would take the total applied against order ${order.OrderNumber} ` +
                `to ${proposed}. Only ${existing} has ever been applied` +
                (floor < 0 ? ` and the order carries ${-floor} of credit` : '') +
                `, so there is nothing more to un-apply.`
            );
        }

        return null;
    }

    private buildRejection(message: string): BaseEntityResult {
        const result = new BaseEntityResult();
        result.Success = false;
        result.Type = this.IsSaved ? 'update' : 'create';
        result.Message = message;
        result.OriginalValues = this.Fields.map((f) => ({ FieldName: f.Name, Value: f.OldValue }));
        result.NewValues = this.Fields.map((f) => ({ FieldName: f.Name, Value: f.Value }));
        result.StartedAt = new Date();
        result.EndedAt = new Date();
        return result;
    }
}

/** Tree-shaking anchor — the guard lives in Save, reachable only via the registration. */
export function LoadPaymentLineEntityServer(): void {
    // intentionally empty
}
