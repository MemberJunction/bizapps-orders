/**
 * `Orders.ReplacePaymentSchedule` — set an order's payment schedule to a supplied list of rows
 * (golive #290).
 *
 * Sales calls it when a deal closes Won, to put the deal's schedule on the deal's order, and again
 * whenever a won deal's schedule is edited. Orders owns the schedule table, so the rows are written
 * here, through the schedule's own entity server, rather than by Sales.
 *
 * WHAT IT GUARANTEES, all checked before anything is written:
 *   - each row has a real due date and an amount above zero;
 *   - instalments already invoiced are kept exactly as they are, and a list that changes or drops one
 *     is refused (the rule is in `PaymentScheduleReplacement.ts`);
 *   - the resulting schedule ties to the order's lines, by the same check confirm and invoicing run;
 *   - a confirmed order is never given a schedule after being billed in full, nor stripped of one;
 *   - a payment that names an instalment is never moved to another date or amount, nor orphaned
 *     (`PAID_ROW_CHANGED`).
 *
 * ALL OR NONE. The writes run in one transaction, nested as a savepoint when the caller already holds
 * one, so a refusal or a failed save leaves the order's schedule as it was. Sending the same list
 * twice writes nothing the second time.
 *
 * A CONFIRM THAT LANDS MID-REPLACE. The order is read and planned before the transaction opens, so a
 * confirm could book the order in between: an order confirmed with no schedule is billed in full, and
 * rows inserted after that would bill it again. So the first thing inside the transaction is a
 * re-read of the order's status under an update lock (`UPDLOCK, HOLDLOCK` on SQL Server,
 * `FOR UPDATE` on PostgreSQL), held until commit. Confirm writes the order row before it reads the
 * schedule, so it either finished first and the re-read sees it, or it waits for this transaction and
 * then sees the new rows. When the status moved, the plan's refusals are re-run against the new
 * status (`BILLED_WITHOUT_SCHEDULE`, `SCHEDULE_REQUIRED`, `ORDER_VOIDED`) before anything is written.
 *
 * WHAT IT DOES NOT DO: issue anything. A new row due on or before today stays `Scheduled` and appears
 * on the billing worklist like any other; only confirm and `Orders.IssueInstalmentInvoice` issue.
 */
import {
    BaseRemotableOperation,
    DatabaseProviderBase,
    LogError,
    RunView,
    type IMetadataProvider,
    type BaseEntity,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    OrdersReplacePaymentScheduleOperation as OrdersReplacePaymentScheduleOperationBase,
    type OrdersReplacePaymentScheduleInput,
    type OrdersReplacePaymentScheduleOutput,
    type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
} from '@mj-biz-apps/orders-entities';

import { INSTALMENT_LINE_ALLOCATION_ENTITY, ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ORDER_LINE_ENTITY, PAYMENT_LINE_ENTITY } from './entity-names.js';
import { CompanySlices, ExplainShortfalls, ScheduleShortfalls } from './PaymentScheduleBehavior.js';
import { AllocationLinesOf, AllocationProblems, FixedCompanyPieces, ReadInstalmentBillingFacts, type AllocationRow, type LineAllocation } from './InstalmentAllocation.js';
import type { RecordedBilledPart } from './InstalmentBilledSoFar.js';
import {
    NormaliseReplacementRows,
    PlanScheduleReplacement,
    type ExistingScheduleRow,
    type PlannedScheduleRow,
    type ScheduleReplacementAllocation,
    type ScheduleReplacementPlan,
    type ScheduleReplacementRefusalCode,
} from './PaymentScheduleReplacement.js';
import { AppliedScheduleReductions } from './ReversalScheduleReduction.js';
import { RequireUUID } from './sql-guards.js';

interface OrderFacts {
    ID: string;
    OrderNumber: string;
    Status: string;
    CompanyID: string;
}

const empty = (out: Partial<OrdersReplacePaymentScheduleOutput>): OrdersReplacePaymentScheduleOutput => ({
    Success: false,
    Rows: [],
    Kept: 0,
    Written: 0,
    Removed: 0,
    Changed: false,
    WasPreview: false,
    ...out,
});

@RegisterClass(BaseRemotableOperation, 'Orders.ReplacePaymentSchedule')
export class ReplacePaymentScheduleOperation extends OrdersReplacePaymentScheduleOperationBase {
    protected async InternalExecute(
        input: OrdersReplacePaymentScheduleInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersReplacePaymentScheduleOutput> {
        let orderID: string;
        try {
            orderID = RequireUUID(input?.OrderHeaderID, 'OrderHeaderID');
        } catch (e) {
            return empty({ Code: 'INVALID_ORDER_ID', Message: (e as Error).message });
        }
        const supplied = NormaliseReplacementRows(input?.Rows);
        if ('Refused' in supplied) return empty({ OrderHeaderID: orderID, Code: supplied.Code, Message: supplied.Message });

        const read = await this.readOrder(orderID, provider, user);
        if ('Message' in read) return empty({ OrderHeaderID: orderID, ...read });
        const { order, rows, lines, orderLines, reductions, allocations, recorded } = read;

        const echo = { OrderHeaderID: order.ID, OrderNumber: order.OrderNumber, WasPreview: !!input.Preview };
        const existingAllocations = new Map<string, ScheduleReplacementAllocation[]>();
        for (const a of allocations) {
            const key = a.OrderHeaderPaymentScheduleID.toLowerCase();
            existingAllocations.set(key, [
                ...(existingAllocations.get(key) ?? []),
                { OrderLineID: a.OrderLineID, Amount: a.Amount, Percent: a.Percent ?? null, ...(a.InvoiceText ? { InvoiceText: a.InvoiceText } : {}) },
            ]);
        }
        const plan = PlanScheduleReplacement(order, rows, supplied, existingAllocations);
        if ('Refused' in plan) return empty({ ...echo, Code: plan.Code, Message: plan.Message });

        // The rows must add up to the lines before anything bills from them: at confirm, and from then on.
        // On a draft or quoted order the lines are still moving, so a schedule that does not add up yet is
        // saved with a warning; confirm runs the same check and refuses (golive #507).
        const shortfalls = ScheduleShortfalls(plan.Final, lines, order.CompanyID);
        const draft = order.Status === 'Draft' || order.Status === 'Quoted';
        if (shortfalls.length && !draft) {
            return empty({ ...echo, Code: 'TIE_FAILED', Message: ExplainShortfalls(order.OrderNumber, shortfalls) });
        }

        // Line allocations (golive #505): each allocated instalment adds up, and no line is over-allocated.
        const finalRows: AllocationRow[] = plan.Final.map((r, i) => ({
            ID: r.ID ?? `new-${i}`,
            CompanyID: r.CompanyID,
            InstallmentNumber: r.InstallmentNumber,
            Amount: Number(r.Amount),
            Status: r.Status,
            DocumentNumber: r.DocumentNumber,
        }));
        const finalAllocations: LineAllocation[] = plan.Final.flatMap((r, i) =>
            r.Allocations.map((a) => ({ OrderHeaderPaymentScheduleID: r.ID ?? `new-${i}`, OrderLineID: a.OrderLineID, Amount: a.Amount, Percent: a.Percent ?? null })),
        );
        const allocationLines = AllocationLinesOf(orderLines, reductions);
        const problems = AllocationProblems({ Rows: finalRows, Lines: allocationLines, Allocations: finalAllocations, Recorded: recorded, OrderCompanyID: order.CompanyID });
        if (problems.length) return empty({ ...echo, Code: 'ALLOCATION_INVALID', Message: problems.join(' ') });

        const moved = this.movedMoney(order, rows, allocations, finalRows, finalAllocations, lines, orderLines, recorded);
        if (moved) return empty({ ...echo, Code: 'PAID_ROW_CHANGED', Message: moved });

        const out: OrdersReplacePaymentScheduleOutput = {
            ...echo,
            Success: true,
            Rows: plan.Final.map((r) => ({
                OrderHeaderPaymentScheduleID: r.ID,
                InstallmentNumber: r.InstallmentNumber,
                DueDate: r.DueDate,
                Amount: Number(r.Amount),
                Status: r.Status,
                DocumentNumber: r.DocumentNumber,
                InvoiceText: r.InvoiceText,
                Kept: r.Kept,
                Allocations: r.Allocations.map((a) => ({
                    OrderLineID: a.OrderLineID,
                    Amount: a.Amount,
                    Percent: a.Percent ?? null,
                    ...(a.InvoiceText ? { InvoiceText: a.InvoiceText } : {}),
                })),
            })),
            Warning:
                [
                    shortfalls.length ? ExplainShortfalls(order.OrderNumber, shortfalls) : '',
                    plan.AllocationsDropped.length
                        ? `Installment ${plan.AllocationsDropped.join(', ')} had line allocations, and they were removed because its due date or amount changed. ` +
                          `It now bills what is left of every line. Enter the allocations again if it should bill specific lines.`
                        : '',
                    plan.InvoiceTextDropped.length
                        ? `Installment ${plan.InvoiceTextDropped.join(', ')} had invoice text, and it was removed because its due date or amount changed. ` +
                          `Its invoice will print the standard wording. Enter the invoice text again if it should print.`
                        : '',
                ]
                    .filter(Boolean)
                    .join(' ') || null,
            Kept: plan.Final.filter((r) => r.Kept).length,
            Written: plan.Update.length + plan.Insert.length,
            Removed: plan.Delete.length,
            Changed: !plan.Unchanged,
            Message: plan.Unchanged
                ? `Order ${order.OrderNumber}'s payment schedule already matches; nothing was changed.`
                : `Order ${order.OrderNumber}'s payment schedule now has ${plan.Final.length} installment(s).`,
        };
        if (input.Preview || plan.Unchanged) return out;

        const failure = await this.apply(order, plan, provider, user, out, (status) => {
            const recheck = PlanScheduleReplacement({ ...order, Status: status }, rows, supplied, existingAllocations);
            if ('Refused' in recheck) return recheck;
            // A draft that was confirmed since the first read no longer has the draft's latitude.
            return shortfalls.length && status !== 'Draft' && status !== 'Quoted'
                ? { Code: 'TIE_FAILED' as const, Message: ExplainShortfalls(order.OrderNumber, shortfalls) }
                : null;
        });
        return failure ? empty({ ...echo, ...failure }) : out;
    }

    /**
     * Why the new allocations cannot stand beside money already on an instalment, or null.
     *
     * Cash on an instalment is booked per product company: a receivable settled, or a deposit held, in
     * each company for its piece of the row. Changing which lines a row bills after that would leave the
     * deposit in one company and the invoice that clears it in another. So a row holding money keeps the
     * split between companies it had.
     */
    private movedMoney(
        order: OrderFacts,
        existing: ExistingScheduleRow[],
        existingAllocations: LineAllocation[],
        finalRows: AllocationRow[],
        finalAllocations: LineAllocation[],
        lines: Array<{ CompanyID: string; LineTotalGross: number }>,
        orderLines: Array<{ ID: string; CompanyID: string }>,
        recorded: RecordedBilledPart[],
    ): string | null {
        const lineCompany = new Map(orderLines.map((l) => [String(l.ID).toLowerCase(), String(l.CompanyID)]));
        if (new Set([...lineCompany.values()].map((c) => c.toLowerCase())).size < 2) return null;
        // Without allocations a row's split between companies follows the lines, as it always has, and a
        // schedule edit that shifts it is not this rule's business.
        if (!existingAllocations.length && !finalAllocations.length) return null;
        const paid = existing.filter((r) => r.Status === 'Scheduled' && Math.round(Number(r.AmountPaid ?? 0) * 100) > 0);
        if (!paid.length) return null;
        const pieces = (rows: AllocationRow[], allocations: LineAllocation[]): Map<string, string> => {
            const live = rows.filter((r) => r.Status !== 'Canceled');
            const slices = CompanySlices(live, lines, order.CompanyID, FixedCompanyPieces(live, lineCompany, recorded, allocations));
            const out = new Map<string, string>();
            for (const row of live) {
                const mine = slices.filter((s) => s.ID === row.ID).map((s) => `${String(s.CompanyID).toLowerCase()}=${Math.round(Number(s.Amount) * 100)}`);
                out.set(row.ID.toLowerCase(), mine.sort().join(';'));
            }
            return out;
        };
        const before = pieces(existing.map((r) => ({ ID: r.ID, CompanyID: r.CompanyID, InstallmentNumber: Number(r.InstallmentNumber), Amount: Number(r.Amount), Status: r.Status, DocumentNumber: r.DocumentNumber })), existingAllocations);
        const after = pieces(finalRows, finalAllocations);
        for (const row of paid.sort((a, b) => Number(a.InstallmentNumber) - Number(b.InstallmentNumber))) {
            const now = after.get(row.ID.toLowerCase());
            if (now !== undefined && now !== before.get(row.ID.toLowerCase())) {
                return (
                    `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} has ${Number(row.AmountPaid ?? 0).toFixed(2)} paid on it, held in each company ` +
                    `for the lines it bills today. The new schedule would change which companies' lines it bills. Refund or move that payment first, ` +
                    `or leave the lines this installment bills as they are.`
                );
            }
        }
        return null;
    }

    /** The order, its schedule rows (cancelled included) and the line totals the tie is checked against. */
    private async readOrder(
        orderID: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<
        | {
              order: OrderFacts;
              rows: ExistingScheduleRow[];
              /** Line totals with returns and amount changes taken off: what the tie is checked against. */
              lines: Array<{ CompanyID: string; LineTotalGross: number }>;
              orderLines: Array<{ ID: string; CompanyID: string; LineNumber: number | null; LineTotalGross: number | null }>;
              reductions: Array<{ OrderLineID: string; Gross: number }>;
              allocations: LineAllocation[];
              recorded: RecordedBilledPart[];
          }
        | { Code: 'NOT_FOUND' | 'READ_FAILED'; Message: string }
    > {
        const rv = RunView.FromMetadataProvider(provider);
        const [orders, rows, lines, named] = await rv.RunViews(
            [
                { EntityName: ORDER_HEADER_ENTITY, ExtraFilter: `ID = '${orderID}'`, Fields: ['ID', 'OrderNumber', 'Status', 'CompanyID'], ResultType: 'simple', BypassCache: true },
                {
                    EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                    ExtraFilter: `OrderHeaderID = '${orderID}'`,
                    Fields: ['ID', 'CompanyID', 'InstallmentNumber', 'DueDate', 'Amount', 'AmountPaid', 'Status', 'DocumentNumber', 'Description', 'InvoiceText'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                { EntityName: ORDER_LINE_ENTITY, ExtraFilter: `OrderHeaderID = '${orderID}'`, Fields: ['ID', 'CompanyID', 'LineNumber', 'LineTotalGross'], ResultType: 'simple', BypassCache: true },
                // Any payment line naming a row, whatever its payment's status: the foreign key holds
                // for all of them, so each one stops that row being deleted.
                {
                    EntityName: PAYMENT_LINE_ENTITY,
                    ExtraFilter: `OrderHeaderID = '${orderID}' AND OrderHeaderPaymentScheduleID IS NOT NULL`,
                    Fields: ['OrderHeaderPaymentScheduleID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
            ],
            user,
        );
        const failed = [orders, rows, lines, named].find((r) => !r.Success);
        if (failed) return { Code: 'READ_FAILED', Message: `Could not read order ${orderID}: ${failed.ErrorMessage ?? 'unknown error'}` };
        const order = (orders.Results ?? [])[0] as OrderFacts | undefined;
        if (!order) return { Code: 'NOT_FOUND', Message: `No order with ID ${orderID}.` };

        // An approved amount change or a return lowered the instalments rather than the lines, so the
        // lines are read less what each took off them, exactly as invoicing reads them.
        const reductions = await AppliedScheduleReductions(order.ID, { Provider: provider, User: user });
        const namedIDs = new Set(
            ((named.Results ?? []) as Array<{ OrderHeaderPaymentScheduleID: string }>).map((p) => p.OrderHeaderPaymentScheduleID.toLowerCase()),
        );
        const orderLines = (lines.Results ?? []) as Array<{ ID: string; CompanyID: string; LineNumber: number | null; LineTotalGross: number | null }>;
        let allocations: LineAllocation[];
        let recorded: RecordedBilledPart[];
        try {
            ({ Allocations: allocations, Recorded: recorded } = await ReadInstalmentBillingFacts(order.ID, provider, user));
        } catch (err) {
            return { Code: 'READ_FAILED', Message: err instanceof Error ? err.message : String(err) };
        }
        return {
            order,
            rows: ((rows.Results ?? []) as ExistingScheduleRow[]).map((r) => ({ ...r, NamedByPayment: namedIDs.has(r.ID.toLowerCase()) })),
            lines: [
                ...orderLines.map((l) => ({ CompanyID: l.CompanyID, LineTotalGross: Number(l.LineTotalGross ?? 0) })),
                ...reductions.map((c) => ({ CompanyID: c.CompanyID, LineTotalGross: -c.Gross })),
            ],
            orderLines,
            reductions,
            allocations,
            recorded,
        };
    }

    /**
     * Write the plan in one transaction: lock and re-read the order's status, then deletes, then
     * updates in the plan's order, then inserts. Returns the refusal or failure, or null. Fills in the
     * IDs of rows it created on `out`.
     *
     * `recheck` re-runs the plan's refusals against a status that moved since the first read.
     */
    private async apply(
        order: OrderFacts,
        plan: ScheduleReplacementPlan,
        provider: IMetadataProvider,
        user: UserInfo,
        out: OrdersReplacePaymentScheduleOutput,
        recheck: (status: string) => { Code: ScheduleReplacementRefusalCode | 'TIE_FAILED'; Message: string } | null,
    ): Promise<{ Code: ScheduleReplacementRefusalCode | 'TIE_FAILED' | 'WRITE_FAILED'; Message: string } | null> {
        const db = provider as unknown as DatabaseProviderBase;
        await db.BeginTransaction();
        try {
            const status = await this.lockOrderStatus(order.ID, provider, user);
            if (status === null) throw new Error(`the order could not be locked`);
            if (status !== order.Status) {
                const refused = recheck(status);
                if (refused) {
                    await this.rollback(db);
                    return { Code: refused.Code, Message: refused.Message };
                }
            }
            for (const id of plan.Delete) {
                const row = await this.load(id, provider, user);
                if (!(await row.Delete())) throw new Error(`installment ${row.InstallmentNumber} could not be removed: ${row.LatestResult?.CompleteMessage ?? 'unknown error'}`);
            }
            for (const change of plan.Update) {
                const row = await this.load(change.ID, provider, user);
                this.assign(row, change);
                if (!(await row.Save())) throw new Error(`installment ${change.InstallmentNumber} could not be saved: ${row.LatestResult?.CompleteMessage ?? 'unknown error'}`);
            }
            for (const add of plan.Insert) {
                const row = await provider.GetEntityObject<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity>(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, user);
                row.NewRecord();
                row.OrderHeaderID = order.ID;
                // Stamped again by the entity server from the order; set so the object is complete.
                row.CompanyID = order.CompanyID;
                row.Status = 'Scheduled';
                this.assign(row, add);
                if (!(await row.Save())) throw new Error(`installment ${add.InstallmentNumber} could not be added: ${row.LatestResult?.CompleteMessage ?? 'unknown error'}`);
                const echoed = out.Rows.find((r) => r.OrderHeaderPaymentScheduleID === null && r.InstallmentNumber === add.InstallmentNumber);
                if (echoed) echoed.OrderHeaderPaymentScheduleID = row.ID;
            }
            if (plan.AllocationsChanged || plan.Update.length || plan.Insert.length) await this.writeAllocations(order, plan, out, provider, user);
            await db.CommitTransaction();
            return null;
        } catch (err) {
            const message = `Order ${order.OrderNumber}'s payment schedule was not changed: ${err instanceof Error ? err.message : String(err)}`;
            LogError(`Orders.ReplacePaymentSchedule: ${message}`);
            await this.rollback(db);
            return { Code: 'WRITE_FAILED', Message: message };
        }
    }

    /**
     * Rewrite the line allocations of every instalment not yet invoiced, inside the caller's transaction.
     *
     * Scheduled rows are reused by position, so an allocation left on a row would follow whatever date and
     * amount that position took. Deleting them all and writing the plan's is the only way they stay with
     * the instalment they were entered for. An invoiced row's allocations are history and are not touched;
     * a deleted row's went with it.
     */
    private async writeAllocations(
        order: OrderFacts,
        plan: ScheduleReplacementPlan,
        out: OrdersReplacePaymentScheduleOutput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<void> {
        const open = plan.Final.filter((r) => !r.Kept);
        const idOf = (row: PlannedScheduleRow): string => {
            const id = row.ID ?? out.Rows.find((r) => r.InstallmentNumber === row.InstallmentNumber && !r.Kept)?.OrderHeaderPaymentScheduleID;
            if (!id) throw new Error(`installment ${row.InstallmentNumber} has no ID to hang its line allocations on`);
            return id;
        };
        const ids = open.map(idOf);
        if (!ids.length) return;
        const current = await RunView.FromMetadataProvider(provider).RunView<BaseEntity>(
            {
                EntityName: INSTALMENT_LINE_ALLOCATION_ENTITY,
                ExtraFilter: `OrderHeaderPaymentScheduleID IN (${ids.map((id) => `'${RequireUUID(id, 'OrderHeaderPaymentScheduleID')}'`).join(',')})`,
                ResultType: 'entity_object',
                BypassCache: true,
            },
            user,
        );
        if (!current.Success) throw new Error(`the line allocations could not be read: ${current.ErrorMessage ?? 'unknown error'}`);
        for (const row of current.Results ?? []) {
            if (!(await row.Delete())) throw new Error(`a line allocation could not be removed: ${row.LatestResult?.CompleteMessage ?? 'unknown error'}`);
        }
        for (const row of open) {
            for (const a of row.Allocations) {
                const allocation = await provider.GetEntityObject<BaseEntity>(INSTALMENT_LINE_ALLOCATION_ENTITY, user);
                allocation.NewRecord();
                allocation.Set('OrderHeaderPaymentScheduleID', idOf(row));
                allocation.Set('OrderLineID', RequireUUID(a.OrderLineID, 'OrderLineID'));
                allocation.Set('Amount', a.Amount);
                allocation.Set('Percent', a.Percent ?? null);
                allocation.Set('InvoiceText', a.InvoiceText ?? null);
                if (!(await allocation.Save())) {
                    throw new Error(`installment ${row.InstallmentNumber}'s line allocation could not be saved: ${allocation.LatestResult?.CompleteMessage ?? 'unknown error'}`);
                }
            }
        }
        void order;
    }

    private async rollback(db: DatabaseProviderBase): Promise<void> {
        try {
            await db.RollbackTransaction();
        } catch (rollbackErr) {
            LogError(`Orders.ReplacePaymentSchedule: rollback failed: ${rollbackErr}`);
        }
    }

    /**
     * The order's status, read under an update lock held to the end of the transaction, or null when
     * the row is gone. A concurrent confirm writes the order row, so it cannot pass this lock.
     */
    private async lockOrderStatus(orderID: string, provider: IMetadataProvider, user: UserInfo): Promise<string | null> {
        const db = provider as unknown as {
            PlatformKey?: string;
            ExecuteSQL(sql: string, params?: unknown[], options?: unknown, user?: UserInfo): Promise<unknown>;
        };
        const id = RequireUUID(orderID, 'OrderHeaderID');
        const sql =
            db.PlatformKey === 'postgresql'
                ? `SELECT "Status" FROM __mj_BizAppsOrders."OrderHeader" WHERE "ID" = '${id}' FOR UPDATE;`
                : `SELECT Status FROM __mj_BizAppsOrders.OrderHeader WITH (UPDLOCK, HOLDLOCK) WHERE ID = '${id}';`;
        const rows = (await db.ExecuteSQL(sql, undefined, undefined, user)) as Array<{ Status: string }> | null;
        return rows?.[0]?.Status ?? null;
    }

    private async load(id: string, provider: IMetadataProvider, user: UserInfo): Promise<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity> {
        const row = await provider.GetEntityObject<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity>(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, user);
        if (!(await row.Load(id))) throw new Error(`installment ${id} could not be loaded`);
        return row;
    }

    private assign(
        row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
        values: { InstallmentNumber: number; DueDate: string; Amount: number; Description: string | null; InvoiceText: string | null },
    ): void {
        row.InstallmentNumber = values.InstallmentNumber;
        row.DueDate = new Date(`${values.DueDate}T00:00:00Z`);
        row.Amount = values.Amount;
        row.Description = values.Description;
        row.InvoiceText = values.InvoiceText;
    }
}

/** Registers {@link ReplacePaymentScheduleOperation}. Called from the server bootstrap. */
export function LoadReplacePaymentScheduleOperation(): void {
    void ReplacePaymentScheduleOperation;
}
