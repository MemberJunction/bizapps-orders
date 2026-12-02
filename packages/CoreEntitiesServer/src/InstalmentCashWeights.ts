/**
 * InstalmentCashWeights — whose lines a payment on an instalment order settles (golive #505).
 *
 * A payment line is divided between the order's product companies, and each company's share between
 * its lines' dimension tags, in proportion to an `OrderLineShare.Amount` per line
 * (./PaymentAllocationFactory.ts). That weight has always been the line's gross, which is right while
 * every instalment bills every line in the same proportion. Once an instalment can bill chosen lines
 * (./InstalmentAllocation.ts) it is wrong: cash on a service-fee instalment would credit a share to
 * a licence line, in another company, that the instalment never billed.
 *
 * So on an order where that can happen, the weights become WHAT THE CASH'S INSTALMENTS BILL EACH LINE:
 *   - cash naming an instalment: that instalment's lines;
 *   - unnamed cash going in: the instalments it lands on, billed ones first and then by due date, as
 *     the database cascade places it; anything beyond the schedule by gross, as before;
 *   - unnamed cash coming back: the instalments the cascade took it off.
 * What an instalment bills a line is its billing record once invoiced, its line allocations before
 * that, and otherwise its share of what the lines have left.
 *
 * NOTHING CHANGES for an order with one product company and no allocations, or for a payment that
 * names an order line: the lines come back as they were given.
 *
 * CONNECTS TO:
 *   CALLER: PaymentLineEntityServer · PaymentHeaderEntityServer (before `AllocateByCompany`)
 *   USES:   ./InstalmentAllocation.ts · ./InstalmentBilledSoFar.ts · ./ReversalScheduleReduction.ts
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

import { SplitExactly } from './BundleBehavior.js';
import { OpenAllocations, ReadInstalmentBillingFacts, type LineAllocation } from './InstalmentAllocation.js';
import type { RecordedBilledPart } from './InstalmentBilledSoFar.js';
import type { OrderLineShare } from './PaymentAllocationFactory.js';
import type { InstalmentCashFacts } from './PaymentScheduleBehavior.js';
import { AppliedScheduleReductions } from './ReversalScheduleReduction.js';

const cents = (n: number): number => Math.round(Number(n) * 100);
const lower = (id: string | null | undefined): string => String(id ?? '').toLowerCase();

/** A line as the weights read it: its company and its gross after returns and amount changes. */
export interface WeightLine {
    ID: string;
    CompanyID: string;
    Gross: number;
}

/**
 * What each instalment bills each line, in cents: row id (lower-cased) → line id (lower-cased) → cents. Pure.
 *
 * `facts` are the schedule as the payment side reads it: one copy of each live row per product company,
 * carrying that company's piece of the row, in the order the cascade fills them. An invoiced row is
 * read from its billing record and an allocated one from its allocations; any other row's piece is
 * spread over what its company's lines have left once those are set aside, each in turn.
 */
export function RowLineWeights(
    facts: InstalmentCashFacts[],
    lines: WeightLine[],
    recorded: Array<Pick<RecordedBilledPart, 'OrderHeaderPaymentScheduleID' | 'OrderLineID' | 'Amount'>>,
    allocations: LineAllocation[],
): Map<string, Map<string, number>> {
    const rows = facts.map((f) => ({ ID: f.ID, CompanyID: f.CompanyID, InstallmentNumber: 0, Amount: f.Amount, Status: f.Status, DocumentNumber: f.DocumentNumber }));
    const open = OpenAllocations(rows, allocations);
    const out = new Map<string, Map<string, number>>();
    const add = (rowID: string, lineID: string, amount: number): void => {
        const row = out.get(lower(rowID)) ?? new Map<string, number>();
        row.set(lower(lineID), (row.get(lower(lineID)) ?? 0) + amount);
        out.set(lower(rowID), row);
    };

    for (const company of new Set(lines.map((l) => lower(l.CompanyID)))) {
        const mine = lines.filter((l) => lower(l.CompanyID) === company);
        const lineIDs = new Set(mine.map((l) => lower(l.ID)));
        const left = new Map(mine.map((l) => [lower(l.ID), cents(l.Gross)]));
        const pieces = facts.filter((f) => lower(f.CompanyID) === company);
        const said = new Map<string, Array<{ OrderLineID: string; Amount: number }>>();
        for (const piece of pieces) {
            const source = (piece.DocumentNumber ? recorded : open).filter(
                (s) => lower(s.OrderHeaderPaymentScheduleID) === lower(piece.ID) && lineIDs.has(lower(s.OrderLineID)),
            );
            // A record or allocation that does not account for the company's whole piece decides nothing.
            if (!source.length || source.reduce((t, s) => t + cents(s.Amount), 0) !== cents(piece.Amount)) continue;
            said.set(lower(piece.ID), source);
            for (const s of source) left.set(lower(s.OrderLineID), (left.get(lower(s.OrderLineID)) ?? 0) - cents(s.Amount));
        }
        for (const piece of pieces) {
            const source = said.get(lower(piece.ID));
            if (source) {
                for (const s of source) add(piece.ID, s.OrderLineID, cents(s.Amount));
                continue;
            }
            const room = mine.map((l) => Math.max(0, left.get(lower(l.ID)) ?? 0));
            // Nothing left to say where it goes (a schedule that does not tie): by gross, as it always was.
            const weights = room.some((r) => r > 0) ? room : mine.map((l) => Math.max(0, cents(l.Gross)));
            const split = SplitExactly(Number(piece.Amount), weights.map((w) => w / 100)).map(cents);
            mine.forEach((l, j) => {
                if (split[j] === 0) return;
                add(piece.ID, l.ID, split[j]);
                left.set(lower(l.ID), (left.get(lower(l.ID)) ?? 0) - split[j]);
            });
        }
    }
    return out;
}

/** One live row across its company pieces, as the cascade sees it. */
interface WholeRow {
    ID: string;
    Amount: number;
    AmountPaid: number;
    AmountCredited: number;
    Billed: boolean;
}

function wholeRows(facts: InstalmentCashFacts[]): WholeRow[] {
    const out = new Map<string, WholeRow>();
    for (const f of facts) {
        if (f.Status === 'Canceled') continue;
        const row = out.get(lower(f.ID)) ?? { ID: f.ID, Amount: 0, AmountPaid: 0, AmountCredited: 0, Billed: !!f.DocumentNumber };
        row.Amount += cents(f.Amount);
        row.AmountPaid += cents(f.AmountPaid);
        row.AmountCredited += cents(f.AmountCredited ?? 0);
        out.set(lower(f.ID), row);
    }
    return [...out.values()];
}

/**
 * How much of a payment line lands on (or comes off) each instalment, in cents, and what is left for
 * no instalment. Pure.
 *
 * Named cash is all the named row's. Unnamed cash going in fills billed rows up to what they still owe,
 * then unbilled rows up to their amount, in the order given. Unnamed cash coming back is read from how
 * each row's paid amount fell between `before` and `after`.
 */
export function CashByRow(
    amount: number,
    namedRowID: string | null | undefined,
    isReversal: boolean,
    before: InstalmentCashFacts[],
    after?: InstalmentCashFacts[] | null,
): { ByRow: Map<string, number>; Unplaced: number } {
    const total = Math.abs(cents(amount));
    const byRow = new Map<string, number>();
    const rows = wholeRows(before);
    if (namedRowID && rows.some((r) => lower(r.ID) === lower(namedRowID))) {
        byRow.set(lower(namedRowID), total);
        return { ByRow: byRow, Unplaced: 0 };
    }
    let left = total;
    const take = (rowID: string, room: number): void => {
        const used = Math.min(left, Math.max(0, room));
        if (used <= 0) return;
        byRow.set(lower(rowID), (byRow.get(lower(rowID)) ?? 0) + used);
        left -= used;
    };
    if (isReversal) {
        const later = new Map(wholeRows(after ?? []).map((r) => [lower(r.ID), r.AmountPaid]));
        for (const row of rows) take(row.ID, row.AmountPaid - (later.get(lower(row.ID)) ?? row.AmountPaid));
    } else {
        for (const row of rows.filter((r) => r.Billed)) take(row.ID, row.Amount - row.AmountCredited - row.AmountPaid);
        for (const row of rows.filter((r) => !r.Billed)) take(row.ID, row.Amount - row.AmountPaid);
    }
    return { ByRow: byRow, Unplaced: left };
}

/**
 * The order's lines re-weighted by what the cash's instalments bill them. Pure.
 *
 * Each row's share of the cash is spread over that row's lines; what no row takes is spread by gross.
 * The lines come back unchanged when the cash reaches no instalment that says what it bills.
 */
export function WeightLinesByCash(
    orderLines: OrderLineShare[],
    cash: { ByRow: Map<string, number>; Unplaced: number },
    rowWeights: Map<string, Map<string, number>>,
): OrderLineShare[] {
    const weight = new Map<string, number>();
    const gross = orderLines.map((l) => Math.max(0, Number(l.Amount ?? 0)));
    const spread = (amountCents: number, weights: number[]): void => {
        if (amountCents <= 0) return;
        const split = SplitExactly(amountCents / 100, weights).map(cents);
        orderLines.forEach((l, j) => weight.set(lower(l.OrderLineID), (weight.get(lower(l.OrderLineID)) ?? 0) + split[j]));
    };
    for (const [rowID, amount] of cash.ByRow) {
        const billed = rowWeights.get(rowID);
        const weights = orderLines.map((l) => (billed?.get(lower(l.OrderLineID)) ?? 0) / 100);
        spread(amount, weights.some((w) => w > 0) ? weights : gross);
    }
    spread(cash.Unplaced, gross);
    if (![...weight.values()].some((w) => w > 0)) return orderLines;
    return orderLines.map((l) => ({ ...l, Amount: (weight.get(lower(l.OrderLineID)) ?? 0) / 100 }));
}

/**
 * The order's lines as one payment line should weigh them. Reads only.
 *
 * `before` is the schedule read before the payment line was saved (`LoadInstalmentCashFacts`); `after`,
 * for cash coming back, the same read once it was. The lines come back as given for an order with no
 * schedule, a payment naming an order line, and an order none of whose instalments was ever allocated.
 */
export async function WeightOrderLinesForCash(input: {
    OrderHeaderID: string;
    OrderLines: OrderLineShare[];
    Amount: number;
    NamedRowID?: string | null;
    TargetOrderLineID?: string | null;
    IsReversal: boolean;
    Before: InstalmentCashFacts[];
    After?: InstalmentCashFacts[] | null;
    Provider: IMetadataProvider;
    User: UserInfo;
}): Promise<OrderLineShare[]> {
    if (input.TargetOrderLineID || !input.Before.length || !input.OrderLines.length) return input.OrderLines;
    const { Allocations: allocations, Recorded: recorded } = await ReadInstalmentBillingFacts(input.OrderHeaderID, input.Provider, input.User);
    if (!allocations.length) return input.OrderLines;

    const reductions = await AppliedScheduleReductions(input.OrderHeaderID, { Provider: input.Provider, User: input.User });
    const lines: WeightLine[] = input.OrderLines.map((l) => ({
        ID: l.OrderLineID,
        CompanyID: l.CompanyID,
        Gross: (cents(Number(l.Amount ?? 0)) - reductions.filter((r) => lower(r.OrderLineID) === lower(l.OrderLineID)).reduce((t, r) => t + cents(r.Gross), 0)) / 100,
    }));
    return WeightLinesByCash(
        input.OrderLines,
        CashByRow(input.Amount, input.NamedRowID, input.IsReversal, input.Before, input.After),
        RowLineWeights(input.Before, lines, recorded, allocations),
    );
}
