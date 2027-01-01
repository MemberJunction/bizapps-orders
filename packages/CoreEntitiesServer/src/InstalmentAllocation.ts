/**
 * InstalmentAllocation — which order lines an instalment bills, when the contract says so (golive #505).
 *
 * A schedule row with no allocation bills what is left of the order's lines pro rata, as it always has.
 * A row WITH allocations (`InstalmentLineAllocation`: row, order line, gross amount) bills exactly those
 * amounts. "Half of each licence fee with the first quarter, the rest on a later date, the service fee quarterly"
 * is three kinds of row on one order, and pro rata cannot express it.
 *
 * THE RULES, checked by {@link AllocationProblems} wherever the schedule is checked (replace, confirm, issue):
 *   1. All or nothing per row: a row's allocations sum to its amount.
 *   2. No line over-allocated: what its invoiced rows billed plus what its uninvoiced rows allocate is
 *      no more than the line, after returns and amount changes.
 *   3. Rows without allocations split what is left, in instalment order, the last taking the remainder.
 *   4. An invoiced row is what it billed (`InstalmentLineBilling`); its allocation is history.
 *   5. Not on a legacy order: one where a product company kept rows of its own, or where an invoiced
 *      row has no billing record to say what it billed.
 *
 * WHAT READS IT. The split of a row between product companies (`CompanySlices`, through
 * {@link FixedCompanyPieces}), the billing entry (`IssueInstalmentInvoiceOperation`, through
 * {@link CommittedParts}), and how cash on a row divides between companies and lines
 * (./InstalmentCashWeights.ts). Each used to assume pro rata by gross.
 *
 * The amount is GROSS, as the row's own amount is: a line's tax and charges follow its net in the
 * proportion the line still carries them.
 *
 * CONNECTS TO:
 *   CALLER: IssueInstalmentInvoiceOperation · ReplacePaymentScheduleOperation · OrderEntityServer (confirm,
 *           returns) · AmountChange · PaymentAllocationInputs · ReversalScheduleReduction
 *   USES:   ./InstalmentInvoiceEntry.ts (the slice layout) · ./BundleBehavior.ts (exact splits)
 */
import { RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';

import { SplitExactly } from './BundleBehavior.js';
import { SliceLayout, SliceLayoutParts, type InstalmentLineFacts } from './InstalmentInvoiceEntry.js';
import type { RecordedBilledPart } from './InstalmentBilledSoFar.js';
import { INSTALMENT_LINE_ALLOCATION_ENTITY, INSTALMENT_LINE_BILLING_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from './entity-names.js';
import { RequireUUID, RequireUUIDs } from './sql-guards.js';

/** One allocation: this row bills this much (gross) of this line. */
export interface LineAllocation {
    OrderHeaderPaymentScheduleID: string;
    OrderLineID: string;
    Amount: number;
    /** What the user typed, as a percent of the line. Display only; `Amount` is what is billed. */
    Percent?: number | null;
    /** Optional per-allocation invoice wording (golive #510); falls back to OrderLine.InvoiceText, then product name. */
    InvoiceText?: string | null;
}

/** A schedule row as the allocation rules read it. */
export interface AllocationRow {
    ID: string;
    CompanyID: string;
    InstallmentNumber: number;
    Amount: number;
    Status: string;
    /** Set once invoiced, and never cleared. */
    DocumentNumber?: string | null;
}

/** An order line as the allocation rules read it: its gross after returns and amount changes. */
export interface AllocationLine {
    ID: string;
    CompanyID: string;
    LineNumber?: number | null;
    Gross: number;
}

const cents = (n: number): number => Math.round(Number(n) * 100);
const lower = (id: string | null | undefined): string => String(id ?? '').toLowerCase();
const dollars = (c: number): string => (c / 100).toFixed(2);

const isLive = (r: Pick<AllocationRow, 'Status'>): boolean => r.Status !== 'Canceled';
const isInvoiced = (r: Pick<AllocationRow, 'DocumentNumber'>): boolean => !!r.DocumentNumber;

/** The allocations that still decide something: those of live rows not yet invoiced. */
export function OpenAllocations<T extends LineAllocation>(rows: AllocationRow[], allocations: T[]): T[] {
    const open = new Set(rows.filter((r) => isLive(r) && !isInvoiced(r)).map((r) => lower(r.ID)));
    return allocations.filter((a) => open.has(lower(a.OrderHeaderPaymentScheduleID)));
}

/**
 * The order's lines as the rules read them: each line's gross less what returns and amount changes took off it.
 */
export function AllocationLinesOf(
    lines: Array<{ ID: string; CompanyID: string; LineNumber?: number | null; LineTotalGross: number | null }>,
    reductions: Array<{ OrderLineID: string; Gross: number }>,
): AllocationLine[] {
    return lines.map((l) => ({
        ID: String(l.ID),
        CompanyID: String(l.CompanyID),
        LineNumber: l.LineNumber ?? null,
        Gross: (cents(Number(l.LineTotalGross ?? 0)) - reductions.filter((r) => lower(r.OrderLineID) === lower(l.ID)).reduce((t, r) => t + cents(r.Gross), 0)) / 100,
    }));
}

/**
 * Why an order's allocations cannot stand, one sentence each; empty when they can. Pure.
 *
 * Nothing is reported for an order with no open allocation, whatever else is true of it, so an order
 * that never used the feature is never refused by it.
 */
export function AllocationProblems(input: {
    Rows: AllocationRow[];
    Lines: AllocationLine[];
    Allocations: LineAllocation[];
    Recorded: Array<Pick<RecordedBilledPart, 'OrderHeaderPaymentScheduleID' | 'OrderLineID' | 'Amount'>>;
    OrderCompanyID: string;
}): string[] {
    const open = OpenAllocations(input.Rows, input.Allocations);
    if (open.length === 0) return [];

    const problems: string[] = [];
    const live = input.Rows.filter(isLive);
    const rowByID = new Map(live.map((r) => [lower(r.ID), r]));
    const lineByID = new Map(input.Lines.map((l) => [lower(l.ID), l]));
    const lineLabel = (id: string): string => {
        const line = lineByID.get(lower(id));
        return line?.LineNumber != null ? `line ${line.LineNumber}` : `line ${id}`;
    };

    if (live.some((r) => lower(r.CompanyID) !== lower(input.OrderCompanyID))) {
        problems.push('This order has installments that belong to a product company, from before schedules moved to the order\'s company. Installments on it cannot be allocated to lines.');
    }
    const recordedRows = new Set(input.Recorded.map((p) => lower(p.OrderHeaderPaymentScheduleID)));
    for (const row of live) {
        if (isInvoiced(row) && cents(row.Amount) !== 0 && !recordedRows.has(lower(row.ID))) {
            problems.push(`Installment ${row.InstallmentNumber} was invoiced before the system recorded what each invoice billed, so the other installments cannot be allocated to lines.`);
        }
    }

    const perRow = new Map<string, number>();
    const perLine = new Map<string, number>();
    const seen = new Set<string>();
    for (const a of open) {
        const row = rowByID.get(lower(a.OrderHeaderPaymentScheduleID)) as AllocationRow;
        const line = lineByID.get(lower(a.OrderLineID));
        if (!line) {
            problems.push(`Installment ${row.InstallmentNumber} is allocated to a line that is not on this order.`);
            continue;
        }
        const key = `${lower(row.ID)}|${lower(line.ID)}`;
        if (seen.has(key)) problems.push(`Installment ${row.InstallmentNumber} is allocated to ${lineLabel(line.ID)} twice.`);
        seen.add(key);
        if (!(cents(a.Amount) > 0)) problems.push(`Installment ${row.InstallmentNumber}'s allocation to ${lineLabel(line.ID)} must be more than zero.`);
        if (!(cents(line.Gross) > 0)) problems.push(`Installment ${row.InstallmentNumber} is allocated to ${lineLabel(line.ID)}, which has nothing to bill.`);
        perRow.set(lower(row.ID), (perRow.get(lower(row.ID)) ?? 0) + cents(a.Amount));
        perLine.set(lower(line.ID), (perLine.get(lower(line.ID)) ?? 0) + cents(a.Amount));
    }

    for (const [rowID, allocated] of perRow) {
        const row = rowByID.get(rowID) as AllocationRow;
        if (allocated !== cents(row.Amount)) {
            problems.push(
                `Installment ${row.InstallmentNumber} is ${dollars(cents(row.Amount))} but its line allocations add up to ` +
                    `${dollars(allocated)}. An allocated installment's lines must add up to its amount.`,
            );
        }
    }

    const billed = new Map<string, number>();
    for (const p of input.Recorded) billed.set(lower(p.OrderLineID), (billed.get(lower(p.OrderLineID)) ?? 0) + cents(p.Amount));
    for (const [lineID, allocated] of perLine) {
        const line = lineByID.get(lineID) as AllocationLine;
        const already = billed.get(lineID) ?? 0;
        if (already + allocated > cents(line.Gross)) {
            problems.push(
                `${lineLabel(line.ID).replace(/^l/, 'L')} is ${dollars(cents(line.Gross))}: ${dollars(already)} already invoiced plus ` +
                    `${dollars(allocated)} allocated to installments not yet invoiced is ${dollars(already + allocated - cents(line.Gross))} too much.`,
            );
        }
    }
    return problems;
}

/**
 * Each row's piece per product company where the row itself says what it bills: an invoiced row from
 * its billing record, an uninvoiced row from its allocations. Keyed by lower-cased row id, then
 * lower-cased company id. `CompanySlices` takes these as given and splits the other rows across what
 * each company has left. Pure.
 *
 * A row whose pieces do not sum to its amount is left out, so it is split as it always was: the record
 * of a legacy invoice can cover less than the row, and a half-entered allocation is refused elsewhere.
 */
export function FixedCompanyPieces(
    rows: AllocationRow[],
    lineCompany: Map<string, string>,
    recorded: Array<Pick<RecordedBilledPart, 'OrderHeaderPaymentScheduleID' | 'OrderLineID' | 'Amount'>>,
    allocations: LineAllocation[],
): Map<string, Map<string, number>> {
    const out = new Map<string, Map<string, number>>();
    const open = OpenAllocations(rows, allocations);
    for (const row of rows.filter(isLive)) {
        const source = isInvoiced(row)
            ? recorded.filter((p) => lower(p.OrderHeaderPaymentScheduleID) === lower(row.ID))
            : open.filter((a) => lower(a.OrderHeaderPaymentScheduleID) === lower(row.ID));
        if (!source.length) continue;
        const pieces = new Map<string, number>();
        let total = 0;
        let unknownLine = false;
        for (const s of source) {
            const company = lineCompany.get(lower(s.OrderLineID));
            if (!company) {
                unknownLine = true;
                break;
            }
            pieces.set(lower(company), (pieces.get(lower(company)) ?? 0) + cents(s.Amount));
            total += cents(s.Amount);
        }
        if (unknownLine || total !== cents(row.Amount)) continue;
        out.set(lower(row.ID), new Map([...pieces].map(([c, v]) => [c, v / 100])));
    }
    return out;
}

type SlicedLine = Pick<InstalmentLineFacts, 'ID' | 'Quantity' | 'Net' | 'Tax' | 'Charges' | 'ChargeCredits'>;

/**
 * What the uninvoiced allocated rows are committed to bill, part by part, for one company's lines. Pure.
 *
 * An allocation is a gross amount of a line; an invoice bills a line in parts (its net, its tax and
 * charges, each allocated charge type). Each allocation is divided across what the line's parts still
 * have unbilled, in instalment order, and an allocation that takes all that is left of a line takes
 * every part's remainder exactly. The result is in the shape of a billing record, so the slicing of
 * the other rows reads it as already billed, and the allocated row itself is invoiced for exactly it.
 *
 * @param lines       the company's lines as the next invoice reads them (reductions applied)
 * @param rows        the order's live rows in instalment order
 * @param billedSoFar what the invoiced rows billed, aligned with `lines.map(SliceLayout).flat()`
 * @param allocations the order's allocations; those of other companies' lines are ignored
 */
export function CommittedParts(lines: SlicedLine[], rows: AllocationRow[], billedSoFar: number[], allocations: LineAllocation[]): RecordedBilledPart[] {
    const open = OpenAllocations(rows, allocations);
    if (!open.length) return [];
    const layout = lines.map(SliceLayout);
    const parts = lines.map(SliceLayoutParts);
    const offsets: number[] = [];
    let at = 0;
    for (const l of layout) {
        offsets.push(at);
        at += l.length;
    }
    const remaining = layout.map((amounts, j) => amounts.map((a, k) => cents(a) - cents(billedSoFar[offsets[j] + k] ?? 0)));
    const out: RecordedBilledPart[] = [];
    const ordered = rows.filter((r) => isLive(r) && !isInvoiced(r)).sort((a, b) => Number(a.InstallmentNumber) - Number(b.InstallmentNumber));
    for (const row of ordered) {
        for (const a of open.filter((x) => lower(x.OrderHeaderPaymentScheduleID) === lower(row.ID))) {
            const j = lines.findIndex((l) => lower(l.ID) === lower(a.OrderLineID));
            if (j < 0) continue;
            const left = remaining[j].map((r) => Math.max(0, r));
            const total = left.reduce((t, r) => t + r, 0);
            const wanted = cents(a.Amount);
            if (wanted > total) {
                throw new Error(
                    `Installment ${row.InstallmentNumber} is allocated ${dollars(wanted)} of a line that has only ${dollars(total)} left to bill. Nothing was posted.`,
                );
            }
            const pieces = wanted === total ? left : SplitExactly(wanted / 100, left.map((r) => r / 100)).map(cents);
            pieces.forEach((p, k) => {
                remaining[j][k] -= p;
                if (p !== 0) out.push({ OrderHeaderPaymentScheduleID: row.ID, ...parts[j][k], Amount: p / 100 });
            });
        }
    }
    return out;
}

/** One row's committed parts laid out as an invoice's pieces: aligned with `lines.map(SliceLayout).flat()`. Pure. */
export function PiecesOfRow(lines: SlicedLine[], rowID: string, committed: RecordedBilledPart[]): number[] {
    const key = (p: { OrderLineID: string; Part: string; ChargeTypeID: string | null }): string => `${lower(p.OrderLineID)}|${p.Part}|${lower(p.ChargeTypeID)}`;
    const mine = new Map<string, number>();
    for (const p of committed) {
        if (lower(p.OrderHeaderPaymentScheduleID) === lower(rowID)) mine.set(key(p), (mine.get(key(p)) ?? 0) + cents(p.Amount));
    }
    return lines.flatMap(SliceLayoutParts).map((p) => (mine.get(key(p)) ?? 0) / 100);
}

/** What an order's instalments are allocated to bill, and what its invoiced ones billed. */
export interface InstalmentBillingFacts {
    Allocations: LineAllocation[];
    Recorded: RecordedBilledPart[];
}

/**
 * An order's line allocations and its billing records, in one round trip. Reads only.
 *
 * `Allocations` is empty for an order that never used the feature, and every caller reads that as
 * "nothing changes": the split between companies, the billing entry and the cash split are then
 * computed exactly as they were before allocations existed.
 */
export async function ReadInstalmentBillingFacts(orderHeaderID: string, provider: IMetadataProvider, user: UserInfo): Promise<InstalmentBillingFacts> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = RunView.FromMetadataProvider(provider);
    const schedules = await rv.RunView<{ ID: string }>(
        {
            EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
            ExtraFilter: `OrderHeaderID = '${orderID}'`,
            Fields: ['ID'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!schedules?.Success) throw new Error(`The installments of order ${orderID} could not be read: ${schedules?.ErrorMessage ?? 'unknown error'}`);
    const scheduleIDs = (schedules.Results ?? []).map((s) => s.ID).filter((id): id is string => !!id);
    if (!scheduleIDs.length) return { Allocations: [], Recorded: [] };
    const idList = RequireUUIDs(scheduleIDs, 'OrderHeaderPaymentScheduleID').map((id) => `'${id}'`).join(',');
    const ofOrder = `OrderHeaderPaymentScheduleID IN (${idList})`;
    const [allocations, recorded] = await rv.RunViews(
        [
            { EntityName: INSTALMENT_LINE_ALLOCATION_ENTITY, ExtraFilter: ofOrder, Fields: ['OrderHeaderPaymentScheduleID', 'OrderLineID', 'Amount', 'Percent', 'InvoiceText'], ResultType: 'simple', BypassCache: true },
            { EntityName: INSTALMENT_LINE_BILLING_ENTITY, ExtraFilter: ofOrder, Fields: ['OrderHeaderPaymentScheduleID', 'OrderLineID', 'Part', 'ChargeTypeID', 'Amount'], ResultType: 'simple', BypassCache: true },
        ],
        user,
    );
    if (!allocations?.Success) throw new Error(`The line allocations of order ${orderID}'s installments could not be read: ${allocations?.ErrorMessage ?? 'unknown error'}`);
    if (!recorded?.Success) throw new Error(`What order ${orderID}'s installments billed could not be read: ${recorded?.ErrorMessage ?? 'unknown error'}`);
    return {
        Allocations: ((allocations.Results ?? []) as LineAllocation[]).map((a) => ({
            ...a,
            Amount: Number(a.Amount),
            Percent: a.Percent == null ? null : Number(a.Percent),
            ...(a.InvoiceText ? { InvoiceText: String(a.InvoiceText) } : {}),
        })),
        Recorded: ((recorded.Results ?? []) as RecordedBilledPart[]).map((p) => ({ ...p, Amount: Number(p.Amount) })),
    };
}

/**
 * {@link FixedCompanyPieces} for an order that has allocations, and nothing for one that has none, so
 * an order that never used the feature is split between its companies exactly as before.
 */
export function FixedPiecesWhenAllocated(
    rows: AllocationRow[],
    lines: Array<{ ID: string; CompanyID: string }>,
    facts: InstalmentBillingFacts,
): Map<string, Map<string, number>> | undefined {
    if (!facts.Allocations.length) return undefined;
    return FixedCompanyPieces(rows, new Map(lines.map((l) => [lower(l.ID), String(l.CompanyID)])), facts.Recorded, facts.Allocations);
}

/**
 * Why a change that lowers an order's uninvoiced instalments cannot go ahead while some of them are
 * allocated to lines, or null when it can. Reads only.
 *
 * A partial return or an amount change spreads its reduction over the uninvoiced instalments by their
 * amounts, without regard to which lines each one bills. On an allocated instalment that would leave
 * the allocations adding up to more than the instalment, and the line over-allocated. Until the spread
 * follows the lines, the allocations are cleared first and re-entered on the lowered schedule.
 */
export async function OpenAllocationRefusal(
    orderHeaderID: string,
    change: 'return' | 'amount change',
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = RunView.FromMetadataProvider(provider);
    const rows = await rv.RunView<AllocationRow>(
        {
            EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
            ExtraFilter: `OrderHeaderID = '${orderID}'`,
            Fields: ['ID', 'CompanyID', 'InstallmentNumber', 'Amount', 'Status', 'DocumentNumber'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!rows?.Success) throw new Error(`The installments of order ${orderID} could not be read: ${rows?.ErrorMessage ?? 'unknown error'}`);
    const scheduleRows = (rows.Results ?? []) as AllocationRow[];
    if (!scheduleRows.length) return null;
    const idList = RequireUUIDs(scheduleRows.map((r) => r.ID), 'OrderHeaderPaymentScheduleID').map((id) => `'${id}'`).join(',');
    const held = await rv.RunView<LineAllocation>(
        {
            EntityName: INSTALMENT_LINE_ALLOCATION_ENTITY,
            ExtraFilter: `OrderHeaderPaymentScheduleID IN (${idList})`,
            Fields: ['OrderHeaderPaymentScheduleID', 'OrderLineID', 'Amount'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!held?.Success) throw new Error(`The line allocations of order ${orderID}'s installments could not be read: ${held?.ErrorMessage ?? 'unknown error'}`);
    const allocations = (held.Results ?? []) as LineAllocation[];
    if (!allocations.length) return null;
    const open = OpenAllocations(scheduleRows, allocations);
    if (!open.length) return null;
    const numbers = [...new Set(open.map((a) => scheduleRows.find((r) => lower(r.ID) === lower(a.OrderHeaderPaymentScheduleID))?.InstallmentNumber))]
        .filter((n): n is number => n != null)
        .sort((a, b) => a - b);
    return (
        `This ${change} would lower installments that are allocated to specific lines (installment ${numbers.join(', ')}), and the allocations would no ` +
        `longer add up. Clear the line allocations on the installments not yet invoiced, record the ${change}, then set the installment amounts ` +
        `and re-enter the allocations.`
    );
}
