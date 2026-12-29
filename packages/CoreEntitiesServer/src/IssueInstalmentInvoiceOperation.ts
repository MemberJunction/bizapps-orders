/**
 * `Orders.IssueInstalmentInvoice` — the act that turns a scheduled instalment into a receivable
 * document (plan §6.1, D87; W5).
 *
 * ISSUING IS AN EVENT, NOT A RENDER. The document itself stays a derivation — `InvoiceBuilder` with
 * a `PaymentScheduleID` renders it any number of times — but the NUMBER on it must never move, so
 * it is computed once here and frozen on the row, with `InvoicedAt` and who did it. The row then
 * reads `Invoiced`, which the immutability trigger turns into a lock on its money and its identity.
 *
 * REFUSALS, in order: the row must exist and be `Scheduled` (an `Invoiced` or `Paid` row returns its
 * existing number and changes nothing — issuing twice is not an error and does not issue twice);
 * the order must be Confirmed or beyond, because an unbooked order has no receivable to invoice;
 * and the order's schedule must tie to its lines, because an instalment on a schedule that is a
 * cent short is a document for the wrong amount.
 *
 * THE LEDGER HALF IS WHERE THE RECEIVABLE ARRIVES (D92). A company billed by instalment raises no
 * billing entry at confirm, so `EmitInstalmentInvoiceEntry` (`InstalmentInvoiceEntry.ts`) raises
 * this instalment's slice — Dr AR for net, tax and charges; Cr Unbilled Receivable then Deferred
 * Revenue per rule 1; Cr each tax and charge account. The DISCOUNT is not here: it is booked once,
 * with the revenue it reduces. All of it inside this transaction, so the number, the stamp and the entry
 * commit or roll back together. It reads nothing itself: the order's lines and the company's
 * sibling rows are read here and passed in.
 *
 * ONE DOCUMENT, ONE ENTRY PER PRODUCT COMPANY (golive #311). The row is the order company's and is
 * invoiced once, but A/R and revenue stay in each product's company (D13). `CompanySlices` divides
 * the row among the companies whose lines it bills, and each company with a piece gets its own
 * billing entry, sliced against its own pieces of the schedule, exactly as a per-company row was.
 * On a single-company order that is one entry, unchanged.
 */
import {
    BaseRemotableOperation,
    DatabaseProviderBase,
    LogError,
    RunView,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    OrdersIssueInstalmentInvoiceOperation as OrdersIssueInstalmentInvoiceOperationBase,
    type OrdersIssueInstalmentInvoiceInput,
    type OrdersIssueInstalmentInvoiceOutput,
    ToISODate,
    type mjBizAppsOrdersOrderLineEntity,
    type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
} from '@mj-biz-apps/orders-entities';

import { ReduceLineAmounts } from './AmountChangePlan.js';
import { ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ORDER_LINE_ENTITY } from './entity-names.js';
import { BuildGLAccountResolver, EntityIDFor } from './AccountingBridge.js';
import { EmitInstalmentInvoiceEntry, type InstalmentBilledPart, type InstalmentLineFacts, type InstalmentSibling } from './InstalmentInvoiceEntry.js';
import { BilledSoFar, RecordInstalmentLineBillings, type RecordedBilledPart } from './InstalmentBilledSoFar.js';
import {
    AllocationLinesOf,
    AllocationProblems,
    CommittedParts,
    FixedPiecesWhenAllocated,
    OpenAllocations,
    PiecesOfRow,
    ReadInstalmentBillingFacts,
    type LineAllocation,
} from './InstalmentAllocation.js';
import { BeginInstalmentIssue, EndInstalmentIssue } from './instalmentIssueGuard.js';
import { LoadInstalmentCashFacts } from './PaymentAllocationInputs.js';
import { CompanySlices, DepositReleasedByCompany } from './PaymentScheduleBehavior.js';
import { OrderJournalEntryFactory } from './OrderJournalEntryFactory.js';
import { MarkAsOrdersOwnWrite } from './OrderLineEntityServer.js';
import { InstalmentDocumentNumber } from './InvoiceBehavior.js';
import type { OrderHeaderPaymentScheduleEntityServer } from './OrderHeaderPaymentScheduleEntityServer.js';
import { ExplainShortfalls, ScheduleShortfalls } from './PaymentScheduleBehavior.js';
import { AppliedScheduleReductions } from './ReversalScheduleReduction.js';
import { RunViewsBatch } from './run-views-batch.js';
import { RequireUUID } from './sql-guards.js';
import { CalendarDayOrToday } from './calendar-day.js';

/** Order statuses that carry a booked receivable. */
const BOOKED_STATUSES = new Set(['Confirmed', 'Posted', 'Fulfilled']);

/** Entity names the billing-entry factory needs; not in entity-names.ts, matching OrderEntityServer. */
const CHARGE_TYPE_ENTITY = 'MJ_BizApps_Orders: Charge Types';
const SUBSCRIPTION_TERM_ENTITY = 'MJ_BizApps_Orders: Subscription Terms';

interface ScheduleRow extends Record<string, unknown> {
    ID: string;
    OrderHeaderID: string;
    CompanyID: string;
    Company?: string;
    InstallmentNumber: number;
    DueDate: string;
    Amount: number;
    /** The entity's own domain, not a bare string — so a mistyped status cannot compile. */
    Status: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity['Status'];
    AmountPaid: number;
    DocumentNumber: string | null;
    InvoicedAt: string | null;
    JournalEntryID: string | null;
}

/** The order company's piece first, then the others by id: the order the entries are posted in. */
const companyOrder = (companyID: string, orderCompany: string): number => (String(companyID).toLowerCase() === orderCompany ? 0 : 1);

/** A refusal in the operation's own shape, usable outside the class. */
const refuse = (
    message: string,
    echo: Partial<OrdersIssueInstalmentInvoiceOutput> = {},
): OrdersIssueInstalmentInvoiceOutput => ({ Success: false, AlreadyInvoiced: false, Message: message, ...echo });

/**
 * Issue one instalment: freeze its document number, stamp it `Invoiced`, book the billing entry
 * and advance `BilledToDate` — ASSUMING AN OPEN TRANSACTION, which the caller owns.
 *
 * TWO CALLERS, ONE ACT (D92). `Orders.IssueInstalmentInvoice` opens a transaction and calls this,
 * which is a person billing an instalment when it comes due. Order confirm calls it, inside the
 * confirm transaction, for every live row already due on the order date — because under D92 a
 * scheduled company books nothing at confirm EXCEPT what is billable at that moment, and "billable"
 * means issued. Both routes must produce the same document number, the same stamps and the same
 * entry, so there is one function and not two that look alike.
 *
 * Returns a refusal rather than throwing for business reasons the caller can act on (already
 * invoiced, wrong status, schedule out of tie, number already taken); THROWS when the ledger or a
 * save fails, so the caller's transaction rolls back and nothing is half-done.
 *
 * `invoiceDayIn` is the business day to invoice on, `YYYY-MM-DD`; absent, today. A renewal run
 * with a past as-of day passes it, so the entry is dated on the day the row's due date was counted
 * from rather than the day the run happens (#831).
 */
export async function IssueInstalment(
    scheduleID: string,
    provider: IMetadataProvider,
    user: UserInfo,
    invoiceDayIn?: string | null,
): Promise<OrdersIssueInstalmentInvoiceOutput> {
    {
        const rv = RunView.FromMetadataProvider(provider);

        const rowResult = await rv.RunView<ScheduleRow>(
            { EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ExtraFilter: `ID = '${scheduleID}'`, ResultType: 'simple' },
            user,
        );
        const row = rowResult.Results?.[0];
        if (!row) return refuse(`No installment with ID ${scheduleID}.`);

        const orderResult = await rv.RunView<{ ID: string; OrderNumber: string; Status: string; CompanyID: string }>(
            { EntityName: ORDER_HEADER_ENTITY, ExtraFilter: `ID = '${RequireUUID(row.OrderHeaderID, 'OrderHeaderID')}'`, Fields: ['ID', 'OrderNumber', 'Status', 'CompanyID'], ResultType: 'simple' },
            user,
        );
        const order = orderResult.Results?.[0];
        if (!order) return refuse(`Installment ${scheduleID} belongs to an order that could not be read.`);

        const echo = {
            OrderHeaderPaymentScheduleID: row.ID,
            OrderHeaderID: order.ID,
            OrderNumber: order.OrderNumber,
            InstallmentNumber: Number(row.InstallmentNumber),
            Amount: Number(row.Amount),
            DueDate: ToISODate(row.DueDate),
        };

        // Idempotent: the customer already holds this number.
        if (row.Status === 'Invoiced' || row.Status === 'Paid') {
            return {
                Success: true,
                AlreadyInvoiced: true,
                Message: `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} was already invoiced as ${row.DocumentNumber}.`,
                DocumentNumber: row.DocumentNumber,
                InvoicedAt: row.InvoicedAt ? new Date(row.InvoicedAt).toISOString() : null,
                JournalEntryID: row.JournalEntryID ?? null,
                ...echo,
            };
        }
        if (row.Status !== 'Scheduled') {
            return refuse(`Installment ${row.InstallmentNumber} of order ${order.OrderNumber} is ${row.Status} and cannot be invoiced.`, echo);
        }
        if (!BOOKED_STATUSES.has(order.Status)) {
            return refuse(`Order ${order.OrderNumber} is ${order.Status}; only a Confirmed order has a receivable to invoice.`, echo);
        }

        // The schedule must tie to the lines — the same check the confirm ran, because a Scheduled
        // row may have been edited since.
        const [lines, siblings] = await RunViewsBatch(
            provider as unknown as IRunViewProvider,
            [
                { EntityName: ORDER_LINE_ENTITY, ExtraFilter: `OrderHeaderID = '${order.ID}'`, Fields: ['ID', 'LineNumber', 'CompanyID', 'LineTotalGross'], ResultType: 'simple' },
                { EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ExtraFilter: `OrderHeaderID = '${order.ID}'`, ResultType: 'simple' },
            ],
            user,
        );
        if (!lines?.Success || !siblings?.Success) {
            return refuse(`Could not read order ${order.OrderNumber} to check its schedule: ${lines?.ErrorMessage ?? siblings?.ErrorMessage ?? 'unknown error'}`, echo);
        }
        // An approved amount change (#506) or a return (#661) lowered the instalments, not the lines: the lines are
        // read less what each took off them, so the lowered schedule still ties and each instalment bills the
        // lowered line.
        const reductions = await AppliedScheduleReductions(order.ID, { Provider: provider, User: user });
        const lineRows = (lines.Results as Array<{ ID: string; LineNumber: number | null; CompanyID: string; LineTotalGross: number }> | undefined) ?? [];
        const siblingRows = (siblings.Results as ScheduleRow[] | undefined) ?? [];
        const billedLines = [
            ...lineRows,
            ...reductions.map((c) => ({ CompanyID: c.CompanyID, LineTotalGross: -c.Gross })),
        ];
        const shortfalls = ScheduleShortfalls(siblingRows, billedLines, order.CompanyID);
        if (shortfalls.length) {
            const names = new Map(siblingRows.map((s) => [String(s.CompanyID).toLowerCase(), s.Company ?? s.CompanyID]));
            return refuse(ExplainShortfalls(order.OrderNumber, shortfalls, (id) => String(names.get(id) ?? id)), echo);
        }

        // What the invoiced rows billed (#681), and which lines the rows not yet invoiced are allocated
        // to (golive #505). Both decide how every row divides between companies and lines.
        let recorded: RecordedBilledPart[];
        let allocations: LineAllocation[];
        try {
            ({ Recorded: recorded, Allocations: allocations } = await ReadInstalmentBillingFacts(order.ID, provider, user));
        } catch (err) {
            return refuse(err instanceof Error ? err.message : String(err), echo);
        }
        const allocationProblems = AllocationProblems({
            Rows: siblingRows,
            Lines: AllocationLinesOf(lineRows, reductions),
            Allocations: allocations,
            Recorded: recorded,
            OrderCompanyID: order.CompanyID,
        });
        if (allocationProblems.length) {
            return refuse(`Order ${order.OrderNumber}'s installments cannot be invoiced until their line allocations are corrected. ${allocationProblems.join(' ')}`, echo);
        }

        // The number: the order number, plus the instalment number when the order has more than one
        // (golive #311). Only a row left over from a per-company schedule (one whose company is not
        // the order's, kept because that order had already issued under it) keeps the old company
        // letter, so it cannot collide with what that schedule already issued.
        const orderCompany = String(order.CompanyID).toLowerCase();
        const rowCompany = String(row.CompanyID).toLowerCase();
        const lineCompanyIDs = [...new Set((lines.Results ?? []).map((l) => String(l.CompanyID).toLowerCase()))].sort();
        const legacyCompanyRow = rowCompany !== orderCompany;
        const companyIndex = legacyCompanyRow ? Math.max(0, lineCompanyIDs.indexOf(rowCompany)) : 0;
        const companyCount = legacyCompanyRow ? Math.max(1, lineCompanyIDs.length) : 1;
        const mine = (s: ScheduleRow): boolean => String(s.CompanyID).toLowerCase() === rowCompany;

        // THE COUNT INCLUDES CANCELLED ROWS, DELIBERATELY (golive #242, Robert). The suffix exists
        // to disambiguate, and a cancelled instalment does not give its number back: archiving an
        // invoice in Bill.com keeps the number, and re-presenting it 422s as a duplicate. Counting
        // only live rows meant that cancelling a single instalment and adding a replacement produced
        // the bare ORD-1234 a second time — the same number on two documents, one of which the
        // customer may already hold.
        const companyRows = (siblings.Results ?? []).filter(mine);
        const documentNumber = InstalmentDocumentNumber(
            order.OrderNumber,
            companyIndex,
            companyCount,
            Number(row.InstallmentNumber),
            companyRows.length,
        );

        // AND REFUSE IF THAT NUMBER IS ALREADY ON THE ORDER. The count rule above prevents the
        // collision this ticket found; this catches every other route to one — a hand-stamped row,
        // an imported schedule, a renumbering — before the number is frozen and sent, rather than
        // after Bill.com rejects it.
        const clash = (siblings.Results ?? []).find(
            (s) => s.DocumentNumber === documentNumber && String(s.ID).toLowerCase() !== String(row.ID).toLowerCase(),
        );
        if (clash) {
            return refuse(
                `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} would be numbered ` +
                    `${documentNumber}, which installment ${clash.InstallmentNumber} of the same order already ` +
                    `holds. Two documents cannot share a number — the customer's AP system and Bill.com both ` +
                    `match on it. Renumber the installments so each is distinct, then issue again.`,
                echo,
            );
        }
        const invoicedAt = new Date();
        // The entry is dated by the BUSINESS day (#209), not the UTC day of `invoicedAt`: the
        // renewal job runs at 3 AM UTC, which is still the evening before in the Americas, and a
        // UTC-dated entry lands a month-end invoice in the next period. `InvoicedAt` keeps the instant.
        const invoiceDay = await CalendarDayOrToday(invoiceDayIn ?? null, provider, user);

        // THE BILLING ENTRY'S FACTS, READ HERE (D92). The emitter queries nothing; every number it
        // posts is decided by the factory's own arithmetic, so it is built here and handed over.
        // Read before the transaction opens: these are pure reads and a failure should refuse the
        // invoice rather than roll one back.
        const lineEntities = await rv.RunView<mjBizAppsOrdersOrderLineEntity>(
            { EntityName: ORDER_LINE_ENTITY, ExtraFilter: `OrderHeaderID = '${RequireUUID(order.ID, 'OrderHeaderID')}'`, OrderBy: 'LineNumber', ResultType: 'entity_object' },
            user,
        );
        if (!lineEntities.Success) {
            return refuse(`Could not read order ${order.OrderNumber}'s lines to bill this installment: ${lineEntities.ErrorMessage ?? 'unknown error'}`, echo);
        }
        const factory = new OrderJournalEntryFactory(
            await BuildGLAccountResolver(provider, user),
            EntityIDFor(ORDER_LINE_ENTITY),
            EntityIDFor(SUBSCRIPTION_TERM_ENTITY),
            EntityIDFor(CHARGE_TYPE_ENTITY),
            provider,
            user,
        );
        // The row divided among the product companies whose lines it bills (golive #311). Each
        // company's billing slice is taken against ITS pieces of the live rows, in InstallmentNumber
        // order, so every instalment's pieces of a line sum to that line's full amount. A cancelled
        // instalment bills nothing and takes no share of any line.
        const liveRows = (siblings.Results ?? []).filter((s) => s.Status !== 'Canceled');
        const slices = CompanySlices(
            liveRows,
            billedLines,
            order.CompanyID,
            FixedPiecesWhenAllocated(liveRows, lineRows, { Recorded: recorded, Allocations: allocations }),
        );
        const orderedRows = [...liveRows].sort((a, b) => Number(a.InstallmentNumber) - Number(b.InstallmentNumber));
        const rowIsAllocated = OpenAllocations(liveRows, allocations).some((a) => String(a.OrderHeaderPaymentScheduleID).toLowerCase() === String(row.ID).toLowerCase());
        const pieces = slices
            .filter((s) => String(s.ID).toLowerCase() === String(row.ID).toLowerCase() && Number(s.Amount) !== 0)
            .sort((a, b) => companyOrder(a.CompanyID, orderCompany) - companyOrder(b.CompanyID, orderCompany) || a.CompanyID.localeCompare(b.CompanyID));
        const billings: Array<{
            CompanyID: string;
            Amount: number;
            Siblings: InstalmentSibling[];
            Lines: InstalmentLineFacts[];
            BilledSoFar: number[];
            Pieces?: number[];
        }> = [];
        try {
            for (const piece of pieces) {
                const company = String(piece.CompanyID);
                const booked = await factory.BuildInstalmentLineFacts(lineEntities.Results ?? [], company, invoiceDay);
                const companyLines = booked.map((l) => ReduceLineAmounts(l, reductions));
                if (!companyLines.length) continue;
                // What the invoiced rows already billed (#681), then what the allocated rows not yet invoiced
                // are committed to (golive #505): this instalment bills its own allocation, or slices what
                // each line has left once the other allocated rows are set aside.
                const companyRows = slices
                    .filter((s) => String(s.CompanyID).toLowerCase() === company.toLowerCase())
                    .sort((a, b) => Number(a.InstallmentNumber) - Number(b.InstallmentNumber));
                const committed = CommittedParts(companyLines, orderedRows, BilledSoFar(companyLines, booked, companyRows, recorded), allocations);
                const others = committed.filter((p) => String(p.OrderHeaderPaymentScheduleID).toLowerCase() !== String(row.ID).toLowerCase());
                const committedRows = new Set(others.map((p) => String(p.OrderHeaderPaymentScheduleID).toLowerCase()));
                const siblings = companyRows.map((r) => ({
                    ID: r.ID,
                    InstallmentNumber: Number(r.InstallmentNumber),
                    Amount: Number(r.Amount),
                    Status: r.Status,
                    DocumentNumber: r.DocumentNumber,
                    Committed: !r.DocumentNumber && committedRows.has(String(r.ID).toLowerCase()),
                }));
                billings.push({
                    CompanyID: company,
                    Amount: Number(piece.Amount),
                    Siblings: siblings,
                    Lines: companyLines,
                    BilledSoFar: BilledSoFar(companyLines, booked, siblings, [...recorded, ...others]),
                    ...(rowIsAllocated ? { Pieces: PiecesOfRow(companyLines, row.ID, committed) } : {}),
                });
            }
        } catch (err) {
            return refuse(err instanceof Error ? err.message : String(err), echo);
        }
        if (!billings.length) {
            return refuse(`Order ${order.OrderNumber} has no lines for this installment to bill, so there is nothing to invoice.`, echo);
        }

        // The entity refuses an issue it did not send (D91). Held across EVERY save below, since the
        // later ones stamp a row that is by then already Invoiced, and released in the `finally`
        // whichever way this ends. The caller owns the transaction; this owns only the signal.
        BeginInstalmentIssue(row.ID);
        try {
            const entity = await provider.GetEntityObject<OrderHeaderPaymentScheduleEntityServer>(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, user);
            if (!(await entity.Load(row.ID))) throw new Error(`Installment ${row.ID} could not be loaded for update.`);
            entity.DocumentNumber = documentNumber;
            entity.InvoicedAt = invoicedAt;
            entity.InvoicedByUserID = user.ID;
            entity.Status = 'Invoiced';

            // WHAT THE CUSTOMER HAD ALREADY PAID AHEAD OF THIS BILL (#234 review, item 7), sized from
            // what the cascade does when this row becomes billed: it moves unnamed cash onto billed
            // rows first, so a deposit sitting on a LATER instalment can land on this one. Reading
            // this row's own AmountPaid would miss that and leave AR and the schedule disagreeing.
            // The schedule rows are read on both sides of the save that stamps the row, inside the
            // caller's transaction; the difference in held deposits is what this issue applies.
            const runView = provider as unknown as IRunViewProvider;
            const depositsBefore = await LoadInstalmentCashFacts(runView, user, order.ID);
            if (!(await entity.Save())) {
                throw new Error(entity.LatestResult?.CompleteMessage ?? 'The installment could not be updated.');
            }
            const released = DepositReleasedByCompany(depositsBefore, await LoadInstalmentCashFacts(runView, user, order.ID));

            // One billing entry per product company. The row records the first: the order company's
            // when it has lines, otherwise the first company's. Every entry links to the row
            // (LinkedRecordID), so the others are found from it.
            let journalEntryID: string | null = null;
            const billedByLine = new Map<string, number>();
            const billedParts: InstalmentBilledPart[] = [];
            for (const billing of billings) {
                const result = await EmitInstalmentInvoiceEntry(
                    {
                        OrderHeaderPaymentScheduleID: row.ID,
                        OrderHeaderID: order.ID,
                        OrderNumber: order.OrderNumber,
                        CompanyID: billing.CompanyID,
                        InstallmentNumber: Number(row.InstallmentNumber),
                        DocumentNumber: documentNumber,
                        Amount: billing.Amount,
                        InvoiceDay: invoiceDay,
                        DepositApplied: released.get(billing.CompanyID.toLowerCase()) ?? 0,
                        Siblings: billing.Siblings,
                        Lines: billing.Lines,
                        BilledSoFar: billing.BilledSoFar,
                        Pieces: billing.Pieces,
                    },
                    provider,
                    user,
                );
                journalEntryID = journalEntryID ?? result.JournalEntryID;
                for (const [lineID, billed] of result.BilledByLine) billedByLine.set(lineID, billed);
                billedParts.push(...result.BilledParts);
            }
            // What this instalment billed, part by part, in the same transaction as the entry (#681).
            await RecordInstalmentLineBillings(row.ID, billedParts, provider, user);
            if (journalEntryID) {
                // Reloaded first: the rollup rewrote AmountPaid and Status when the row became
                // billed (a fully prepaid row is Paid by now), and saving the stale copy would write
                // them back.
                if (!(await entity.Load(row.ID))) throw new Error(`Installment ${row.ID} could not be reloaded to record its billing entry.`);
                entity.JournalEntryID = journalEntryID;
                if (!(await entity.Save())) {
                    throw new Error(entity.LatestResult?.CompleteMessage ?? 'The billing entry could not be recorded on the installment.');
                }
            }

            // ADVANCE BilledToDate IN THIS TRANSACTION (D92). The totals are the ledger's own
            // summary of itself, so they are written by the same act that books the entry and roll
            // back with it. A separate writer — a trigger, a later sweep — is how a total and the
            // journal lines it summarises drift apart, and nothing downstream would report it.
            for (const [orderLineID, billed] of billedByLine) {
                // Signed: a reversal line's piece is negative and must still be applied, so the
                // guard is "did this bill anything", not "is it positive".
                if (billed === 0) continue;
                const lineEntity = await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, user);
                if (!(await lineEntity.Load(orderLineID))) {
                    throw new Error(`Order line ${orderLineID} could not be loaded to advance its BilledToDate.`);
                }
                // Orders' own bookkeeping, so an external freeze on the line does not stop it: a
                // closed deal locks its order's lines, and without this an order behind one could
                // not issue an instalment, at confirm or afterwards.
                MarkAsOrdersOwnWrite(lineEntity);
                lineEntity.BilledToDate = Number(lineEntity.BilledToDate ?? 0) + billed;
                if (!(await lineEntity.Save())) {
                    throw new Error(
                        lineEntity.LatestResult?.CompleteMessage ??
                            `BilledToDate could not be advanced on order line ${orderLineID}.`,
                    );
                }
            }

            return {
                Success: true,
                AlreadyInvoiced: false,
                Message: `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} issued as ${documentNumber}.`,
                DocumentNumber: documentNumber,
                InvoicedAt: invoicedAt.toISOString(),
                JournalEntryID: journalEntryID,
                ...echo,
            };
        } finally {
            EndInstalmentIssue(row.ID);
        }
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.IssueInstalmentInvoice')
export class IssueInstalmentInvoiceOperation extends OrdersIssueInstalmentInvoiceOperationBase {
    /**
     * Owns the transaction; {@link IssueInstalment} does the work. A refusal rolls back too — a
     * business refusal leaves nothing written, so committing one would persist a half-issued row.
     */
    protected async InternalExecute(
        input: OrdersIssueInstalmentInvoiceInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersIssueInstalmentInvoiceOutput> {
        const scheduleID = RequireUUID(input?.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID');
        const dbProvider = provider as unknown as DatabaseProviderBase;
        await dbProvider.BeginTransaction();
        try {
            const out = await IssueInstalment(scheduleID, provider, user);
            if (out.Success) await dbProvider.CommitTransaction();
            else await dbProvider.RollbackTransaction();
            return out;
        } catch (err) {
            LogError(`Orders.IssueInstalmentInvoice failed for ${scheduleID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after IssueInstalmentInvoice error: ${rollbackErr}`);
            }
            return refuse(err instanceof Error ? err.message : String(err));
        }
    }
}

/** Registers {@link IssueInstalmentInvoiceOperation}. Called from the server bootstrap. */
export function LoadIssueInstalmentInvoiceOperation(): void {
    void IssueInstalmentInvoiceOperation;
}
