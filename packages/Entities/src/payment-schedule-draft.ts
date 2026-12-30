/**
 * PaymentScheduleDraft — an order's payment schedule as a person edits it (golive #505, #507).
 *
 * The schedule editor works on a copy: the instalments, and for each one the order lines it bills when
 * the contract ties the payment to specific products. Nothing is written until the whole schedule is
 * sent to `Orders.ReplacePaymentSchedule`, which checks it and writes it in one transaction. So there
 * is never a half-entered schedule on the order, and the same editor serves the order form and the
 * deal form, which edits its order's schedule.
 *
 * This file is the editor without Angular: load the draft, the arithmetic the screen shows (what an
 * instalment's lines add up to, what a line has left), what would be refused, and the operation input.
 * A component binds to it and calls the operation.
 *
 * AMOUNTS ARE ENTERED IN DOLLARS OR AS A PERCENT OF THE LINE. The dollars are what is billed. A
 * percent is turned into dollars as it is typed. The percent the screen shows is always what those
 * dollars are of the line's total (`AllocationPercent`): the typed percent while it still gives that
 * amount, and the amount over the total otherwise, so a line whose price moved is not left claiming
 * a share it no longer is.
 *
 * CONNECTS TO:
 *   CALLER: the orders app's payment schedule editor · the sales app's deal form
 *   USES:   Orders.ReplacePaymentSchedule (generated operation class)
 */
import { RunView, type IRunViewProvider, type UserInfo } from '@memberjunction/core';

import type { OrdersReplacePaymentScheduleInput, ReplacePaymentScheduleRow } from './generated/remote_operations.js';
import { RequireUUID, RequireUUIDs } from './sql-guards.js';
import { ToISODate } from './date-cell.js';

const SCHEDULE_ENTITY = 'MJ_BizApps_Orders: Order Header Payment Schedules';
const ALLOCATION_ENTITY = 'MJ_BizApps_Orders: Instalment Line Allocations';
const BILLING_ENTITY = 'MJ_BizApps_Orders: Instalment Line Billings';
const LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';

const cents = (n: number | null | undefined): number => Math.round(Number(n ?? 0) * 100);
const money = (c: number): number => c / 100;
const lower = (id: string | null | undefined): string => String(id ?? '').toLowerCase();

/** An order line as the editor shows it. */
export interface ScheduleDraftLine {
    ID: string;
    LineNumber: number;
    /** The product name. The line's Description is an internal note and is not part of it. */
    Label: string;
    /** The order line's own invoice text, used as the fallback when an allocation has none of its own (golive #510). */
    InvoiceText?: string | null;
    /** The line's total, tax and charges included. */
    Gross: number;
    /** What instalments already invoiced billed of it. */
    Invoiced: number;
}

/** One line an instalment bills. */
export interface ScheduleDraftAllocation {
    OrderLineID: string;
    Amount: number;
    /** The percent as typed, or null when the amount was typed. Shown and sent through {@link AllocationPercent}. */
    Percent: number | null;
    /** Optional invoice text for this allocated line on this instalment (golive #510). */
    InvoiceText?: string | null;
}

/** One instalment in the editor. */
export interface ScheduleDraftRow {
    /** Stable while editing; a new row has no ID yet. */
    Key: string;
    ID: string | null;
    InstallmentNumber: number | null;
    /** `YYYY-MM-DD`, or empty while the user has not picked one. */
    DueDate: string;
    Amount: number | null;
    /** An internal note. Not printed on the invoice. */
    Description: string | null;
    /** What the invoice prints in place of "Installment 2 of 4", exactly as written; null for the standard wording. */
    InvoiceText: string | null;
    Status: string;
    DocumentNumber: string | null;
    AmountPaid: number;
    /** Invoiced, paid or written off: the customer holds the document, so nothing about it changes. */
    Locked: boolean;
    /** The lines it bills. Empty: what is left of the order's lines, pro rata. */
    Allocations: ScheduleDraftAllocation[];
}

export interface PaymentScheduleDraft {
    OrderHeaderID: string;
    OrderNumber: string;
    OrderStatus: string;
    /** The order's total, which the instalments must add up to. */
    OrderTotal: number;
    Lines: ScheduleDraftLine[];
    Rows: ScheduleDraftRow[];
}

let nextKey = 0;
const newKey = (): string => `row-${++nextKey}`;

/** A blank instalment at the end of the schedule, for the part of the order not yet scheduled. */
export function AddScheduleRow(draft: PaymentScheduleDraft): ScheduleDraftRow {
    const left = cents(draft.OrderTotal) - draft.Rows.reduce((t, r) => t + cents(r.Amount), 0);
    const row: ScheduleDraftRow = {
        Key: newKey(),
        ID: null,
        InstallmentNumber: null,
        DueDate: '',
        Amount: left > 0 ? money(left) : null,
        Description: null,
        InvoiceText: null,
        Status: 'Scheduled',
        DocumentNumber: null,
        AmountPaid: 0,
        Locked: false,
        Allocations: [],
    };
    draft.Rows.push(row);
    return row;
}

/** What the instalment's lines add up to. */
export function AllocatedTotal(row: ScheduleDraftRow): number {
    return money(row.Allocations.reduce((t, a) => t + cents(a.Amount), 0));
}

/** The instalment's amount less what its lines add up to: zero when they agree, and when it has no lines. */
export function AllocationGap(row: ScheduleDraftRow): number {
    if (row.Allocations.length === 0) return 0;
    return money(cents(row.Amount) - cents(AllocatedTotal(row)));
}

/**
 * Largest-remainder penny split matching `SplitExactly` in CoreEntitiesServer: spreads `totalCents`
 * across `weights` so the shares sum to `totalCents` exactly, breaking ties by earliest index.
 */
function splitCents(totalCents: number, weights: number[]): number[] {
    const n = weights.length;
    if (n === 0 || totalCents <= 0) return new Array<number>(n).fill(0);
    const weightSum = weights.reduce((s, w) => s + w, 0);
    if (!(weightSum > 0)) {
        const base = Math.floor(totalCents / n);
        const out = new Array<number>(n).fill(base);
        for (let i = 0; i < totalCents - base * n; i++) out[i] += 1;
        return out;
    }
    const exact = weights.map((w) => (totalCents * w) / weightSum);
    const floors = exact.map((e) => Math.floor(e));
    let remainder = totalCents - floors.reduce((s, f) => s + f, 0);
    const order = exact
        .map((e, i) => ({ i, rem: e - Math.floor(e) }))
        .sort((a, b) => (b.rem === a.rem ? a.i - b.i : b.rem - a.rem));
    const out = [...floors];
    for (let k = 0; k < order.length && remainder > 0; k++, remainder--) out[order[k].i] += 1;
    return out;
}

/**
 * How each open "Remaining balance" installment (one with no explicit line allocations) spreads
 * across what is left of the order's lines after invoiced amounts and explicit open allocations
 * (golive #513). Uses the same instalment-order largest-remainder split the invoicing server uses.
 *
 * Returns a map keyed by `row.Key`, then lower-cased `line.ID`, to the share in dollars.
 */
export function RemainingBalanceShares(draft: PaymentScheduleDraft): Map<string, Map<string, number>> {
    const out = new Map<string, Map<string, number>>();
    const remainingRows = draft.Rows.filter((r) => !r.Locked && r.Allocations.length === 0 && cents(r.Amount) > 0);
    if (!remainingRows.length || !draft.Lines.length) return out;

    const lineIDs = draft.Lines.map((l) => lower(l.ID));
    const pool = draft.Lines.map((line) => {
        const allocated = draft.Rows.filter((r) => !r.Locked)
            .flatMap((r) => r.Allocations)
            .filter((a) => lower(a.OrderLineID) === lower(line.ID))
            .reduce((t, a) => t + cents(a.Amount), 0);
        return Math.max(0, cents(line.Gross) - cents(line.Invoiced) - allocated);
    });

    remainingRows.forEach((row, idx) => {
        const rowCents = cents(row.Amount);
        const poolSum = pool.reduce((s, p) => s + p, 0);
        const isLast = idx === remainingRows.length - 1;
        let shares: number[];
        if (poolSum <= 0) {
            shares = new Array<number>(lineIDs.length).fill(0);
        } else if (isLast && rowCents === poolSum) {
            shares = [...pool];
        } else {
            shares = splitCents(rowCents, pool);
        }
        const byLine = new Map<string, number>();
        for (let i = 0; i < lineIDs.length; i++) {
            byLine.set(lineIDs[i], money(shares[i]));
            pool[i] = Math.max(0, pool[i] - shares[i]);
        }
        out.set(row.Key, byLine);
    });
    return out;
}

/**
 * The computed share (in dollars) a Remaining balance installment bills of `lineID`, or null when
 * the installment is locked or already has explicit line allocations (golive #513).
 */
export function RemainingBalanceShareOf(
    draft: PaymentScheduleDraft,
    row: ScheduleDraftRow,
    lineID: string,
): number | null {
    if (row.Locked || row.Allocations.length > 0) return null;
    const shares = RemainingBalanceShares(draft).get(row.Key);
    if (!shares) return null;
    return shares.get(lower(lineID)) ?? 0;
}

/**
 * The computed percent of `line.Gross` a Remaining balance installment bills of `lineID`, rounded to
 * four decimal places, or null when not applicable (golive #513).
 */
export function RemainingBalancePercentOf(
    draft: PaymentScheduleDraft,
    row: ScheduleDraftRow,
    lineID: string,
): number | null {
    const share = RemainingBalanceShareOf(draft, row, lineID);
    if (share == null || !(share > 0)) return null;
    const line = draft.Lines.find((l) => lower(l.ID) === lower(lineID));
    const gross = line ? cents(line.Gross) : 0;
    if (!(gross > 0)) return null;
    return Math.round((cents(share) / gross) * 1000000) / 10000;
}

/**
 * What a line has left for this instalment to allocate explicitly: its total, less what invoices
 * already billed of it and what the other open instalments explicitly allocate.
 */
export function LineLeftFor(draft: PaymentScheduleDraft, lineID: string, row: ScheduleDraftRow): number {
    const line = draft.Lines.find((l) => lower(l.ID) === lower(lineID));
    if (!line) return 0;
    const key = lower(lineID);
    const elsewhereAllocated = draft.Rows.filter((r) => r !== row && !r.Locked)
        .flatMap((r) => r.Allocations)
        .filter((a) => lower(a.OrderLineID) === key)
        .reduce((t, a) => t + cents(a.Amount), 0);
    return money(cents(line.Gross) - cents(line.Invoiced) - elsewhereAllocated);
}

/**
 * What a line has left unbilled across the entire schedule — subtracting invoiced amounts, all
 * explicit open allocations, and all open Remaining balance shares (golive #513).
 */
export function LineLeftAfterSchedule(draft: PaymentScheduleDraft, lineID: string): number {
    const line = draft.Lines.find((l) => lower(l.ID) === lower(lineID));
    if (!line) return 0;
    const key = lower(lineID);
    const allocated = draft.Rows.filter((r) => !r.Locked)
        .flatMap((r) => r.Allocations)
        .filter((a) => lower(a.OrderLineID) === key)
        .reduce((t, a) => t + cents(a.Amount), 0);
    const shares = RemainingBalanceShares(draft);
    let remaining = 0;
    for (const row of draft.Rows) {
        if (row.Locked || row.Allocations.length > 0) continue;
        remaining += cents(shares.get(row.Key)?.get(key) ?? 0);
    }
    return money(cents(line.Gross) - cents(line.Invoiced) - allocated - remaining);
}

/** What an instalment bills a line, or null when it does not name it. */
export function AllocationOf(row: ScheduleDraftRow, lineID: string): ScheduleDraftAllocation | null {
    return row.Allocations.find((a) => lower(a.OrderLineID) === lower(lineID)) ?? null;
}

/** Set what an instalment bills a line, in dollars. Zero or blank takes the line off the instalment. */
export function SetAllocationAmount(row: ScheduleDraftRow, lineID: string, amount: number | null): void {
    setAllocation(row, lineID, amount, null);
}

/** Set what an instalment bills a line as a percent of the line. Zero or blank takes the line off the instalment. */
export function SetAllocationPercent(draft: PaymentScheduleDraft, row: ScheduleDraftRow, lineID: string, percent: number | null): void {
    const line = draft.Lines.find((l) => lower(l.ID) === lower(lineID));
    if (!line || percent == null || !(percent > 0)) return setAllocation(row, lineID, null, null);
    const capped = Math.min(100, Math.round(percent * 10000) / 10000);
    // Each percent is rounded to the cent by itself, so two halves of 100.01 would come to 100.02 and
    // three thirds of 100.00 to 99.99. The instalment that finishes the line takes exactly what is left.
    const share = Math.round((cents(line.Gross) * capped) / 100);
    const left = cents(LineLeftFor(draft, lineID, row));
    setAllocation(row, lineID, money(Math.abs(share - left) <= 1 && left > 0 ? left : share), capped);
}

/**
 * What percent of its line an allocation is, as the screen shows it and as it is stored: the percent
 * the user typed while it still gives this amount, and otherwise the amount over the line's total, to
 * four places, which is what the operation keeps. So a typed dollar amount shows its percent, and a
 * percent typed before the line's price changed is restated instead of left claiming a share the
 * amount no longer is. Null when the line is not on the order, has no total to take a share of, or
 * the share is not a percent the operation accepts (it rounds to nothing, or is over 100).
 */
export function AllocationPercent(draft: PaymentScheduleDraft, allocation: ScheduleDraftAllocation): number | null {
    const line = draft.Lines.find((l) => lower(l.ID) === lower(allocation.OrderLineID));
    const gross = line ? cents(line.Gross) : 0;
    if (!(gross > 0)) return null;
    const typed = allocation.Percent;
    if (typed != null && typed > 0 && Math.abs(Math.round((gross * typed) / 100) - cents(allocation.Amount)) <= 1) return typed;
    const derived = Math.round((cents(allocation.Amount) / gross) * 1000000) / 10000;
    return derived > 0 && derived <= 100 ? derived : null;
}

/** Set the optional invoice text for a line already allocated to this instalment (golive #510). */
export function SetAllocationInvoiceText(row: ScheduleDraftRow, lineID: string, text: string | null): void {
    const existing = AllocationOf(row, lineID);
    if (!existing) return;
    const cleaned = text == null ? null : text.replace(/\s+/g, ' ').trim() || null;
    if (cleaned === null) delete existing.InvoiceText;
    else existing.InvoiceText = cleaned;
}

function setAllocation(row: ScheduleDraftRow, lineID: string, amount: number | null, percent: number | null): void {
    const at = row.Allocations.findIndex((a) => lower(a.OrderLineID) === lower(lineID));
    if (amount == null || !(cents(amount) > 0)) {
        if (at >= 0) row.Allocations.splice(at, 1);
        return;
    }
    const priorText = at >= 0 ? row.Allocations[at].InvoiceText : undefined;
    const value: ScheduleDraftAllocation = {
        OrderLineID: lineID,
        Amount: money(cents(amount)),
        Percent: percent,
        ...(priorText ? { InvoiceText: priorText } : {}),
    };
    if (at >= 0) row.Allocations[at] = value;
    else row.Allocations.push(value);
}

/** Make the instalment's amount what its lines add up to. */
export function SetAmountToAllocated(row: ScheduleDraftRow): void {
    if (row.Allocations.length) row.Amount = AllocatedTotal(row);
}

/** The instalments' total less the order's: zero when the schedule adds up to the order. */
export function ScheduleGap(draft: PaymentScheduleDraft): number {
    return money(draft.Rows.reduce((t, r) => t + cents(r.Amount), 0) - cents(draft.OrderTotal));
}

/** One thing the operation would refuse a draft for. */
export interface ScheduleDraftIssue {
    Text: string;
    /**
     * The index in `draft.Rows` of an installment whose lines do not add up to its amount, which the
     * editor can fix in one step by setting the amount to the lines' total. Null for every other issue.
     */
    MismatchedRow: number | null;
}

/** What the operation would refuse this draft for, in the order the screen lists it. Empty when it can be saved. */
export function ScheduleDraftIssues(draft: PaymentScheduleDraft): ScheduleDraftIssue[] {
    const issues: ScheduleDraftIssue[] = [];
    draft.Rows.forEach((row, i) => {
        if (row.Locked) return;
        const which = `Installment ${i + 1}`;
        if (!/^\d{4}-\d{2}-\d{2}$/.test(row.DueDate)) issues.push({ Text: `${which} needs a due date.`, MismatchedRow: null });
        if (!(cents(row.Amount) > 0)) issues.push({ Text: `${which} needs an amount greater than zero.`, MismatchedRow: null });
        if (AllocationGap(row) !== 0) {
            issues.push({ Text: `${which} is ${usd(money(cents(row.Amount)))}, but its lines total ${usd(AllocatedTotal(row))}.`, MismatchedRow: i });
        }
    });
    // One sentence per over-billed line, not one per installment that names it: the line is what is
    // wrong, and every installment on it would otherwise repeat the same fact with different numbers.
    for (const line of draft.Lines) {
        const billed = draft.Rows.filter((r) => !r.Locked)
            .flatMap((r) => r.Allocations)
            .filter((a) => lower(a.OrderLineID) === lower(line.ID))
            .reduce((t, a) => t + cents(a.Amount), 0);
        const available = cents(line.Gross) - cents(line.Invoiced);
        if (billed > available) {
            issues.push({
                Text:
                    `Line ${line.LineNumber} (${line.Label}) is billed ${usd(money(billed))} across its installments, ` +
                    `${usd(money(billed - available))} more than the ${usd(money(available))} it has to bill.`,
                MismatchedRow: null,
            });
        }
    }
    return issues;
}

/** {@link ScheduleDraftIssues} as sentences. */
export function ScheduleDraftProblems(draft: PaymentScheduleDraft): string[] {
    return ScheduleDraftIssues(draft).map((issue) => issue.Text);
}

/** Dollars as the forms print them: `$12,500.00`. */
function usd(amount: number): string {
    return amount.toLocaleString('en-US', { style: 'currency', currency: 'USD' });
}

/** The draft as `Orders.ReplacePaymentSchedule` takes it. Every row says which lines it bills, even when none. */
export function ToReplaceScheduleInput(draft: PaymentScheduleDraft, preview = false): OrdersReplacePaymentScheduleInput {
    const rows: ReplacePaymentScheduleRow[] = draft.Rows.map((r) => ({
        DueDate: r.DueDate,
        Amount: Number(r.Amount ?? 0),
        Description: r.Description?.trim() || null,
        InvoiceText: r.InvoiceText?.replace(/\s+/g, ' ').trim() || null,
        ...(r.Locked
            ? {}
            : {
                  Allocations: r.Allocations.map((a) => {
                      const text = a.InvoiceText?.replace(/\s+/g, ' ').trim() || null;
                      return {
                          OrderLineID: a.OrderLineID,
                          Amount: a.Amount,
                          Percent: AllocationPercent(draft, a),
                          ...(text ? { InvoiceText: text } : {}),
                      };
                  }),
              }),
    }));
    return { OrderHeaderID: draft.OrderHeaderID, Rows: rows, ...(preview ? { Preview: true } : {}) };
}

/** True when the order has an instalment not yet invoiced that is allocated to lines. */
export function HasOpenAllocations(draft: PaymentScheduleDraft): boolean {
    return draft.Rows.some((r) => !r.Locked && r.Allocations.length > 0);
}

interface RowRecord {
    ID: string;
    InstallmentNumber: number;
    DueDate: string | Date;
    Amount: number;
    AmountPaid: number | null;
    Status: string;
    DocumentNumber: string | null;
    Description: string | null;
    InvoiceText: string | null;
}

/** `column IN (ids)` for rows already read, each ID checked; a filter that matches nothing when there are none. */
function idList(column: string, records: ReadonlyArray<{ ID: string }>): string {
    if (!records.length) return '1 = 0';
    return `${column} IN (${RequireUUIDs(records.map((r) => r.ID), column).map((id) => `'${id}'`).join(', ')})`;
}

/** Read an order's schedule, lines and allocations into a draft. Reads only. */
export async function LoadPaymentScheduleDraft(orderHeaderID: string, provider?: IRunViewProvider, user?: UserInfo): Promise<PaymentScheduleDraft> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = provider ? new RunView(provider) : new RunView();
    // Two steps. The server refuses a client filter whose subquery reads a table, so the rows that hang
    // off the instalments and the lines are read by ID once those are known.
    const [header, rows, lines, changes] = await rv.RunViews(
        [
            { EntityName: HEADER_ENTITY, ExtraFilter: `ID = '${orderID}'`, Fields: ['ID', 'OrderNumber', 'Status', 'TotalGross'], ResultType: 'simple' },
            {
                EntityName: SCHEDULE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}' AND Status <> 'Canceled'`,
                Fields: ['ID', 'InstallmentNumber', 'DueDate', 'Amount', 'AmountPaid', 'Status', 'DocumentNumber', 'Description', 'InvoiceText'],
                OrderBy: 'InstallmentNumber',
                ResultType: 'simple',
            },
            {
                EntityName: LINE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'LineNumber', 'Product', 'Description', 'InvoiceText', 'LineTotalGross'],
                OrderBy: 'LineNumber',
                ResultType: 'simple',
            },
            // What approved amount changes took off the instalments, and so off what each line still
            // has to bill: the server checks the schedule against the lines less these and the returns.
            {
                EntityName: CONCESSION_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}' AND Status = 'Approved' AND NewAmount IS NOT NULL AND ScheduleReduction > 0`,
                Fields: ['OrderLineID', 'ScheduleReduction'],
                ResultType: 'simple',
            },
        ],
        user,
    );
    const firstFailed = [header, rows, lines, changes].find((r) => !r.Success);
    if (firstFailed) throw new Error(`Could not read this order's payment schedule: ${firstFailed.ErrorMessage ?? 'unknown error'}`);

    const onRows = idList('OrderHeaderPaymentScheduleID', (rows.Results ?? []) as Array<{ ID: string }>);
    const onLines = idList('ReversesOrderLineID', (lines.Results ?? []) as Array<{ ID: string }>);
    const [allocations, billings, returns] = await rv.RunViews(
        [
            { EntityName: ALLOCATION_ENTITY, ExtraFilter: onRows, Fields: ['OrderHeaderPaymentScheduleID', 'OrderLineID', 'Amount', 'Percent', 'InvoiceText'], ResultType: 'simple' },
            { EntityName: BILLING_ENTITY, ExtraFilter: onRows, Fields: ['OrderLineID', 'Amount'], ResultType: 'simple' },
            { EntityName: LINE_ENTITY, ExtraFilter: `ScheduleReduction > 0 AND ${onLines}`, Fields: ['ReversesOrderLineID', 'ScheduleReduction'], ResultType: 'simple' },
        ],
        user,
    );
    const failed = [allocations, billings, returns].find((r) => !r.Success);
    if (failed) throw new Error(`Could not read this order's payment schedule: ${failed.ErrorMessage ?? 'unknown error'}`);
    const order = (header.Results ?? [])[0] as { OrderNumber: string | null; Status: string; TotalGross: number | null } | undefined;
    if (!order) throw new Error('The order could not be found.');

    const invoiced = new Map<string, number>();
    for (const b of (billings.Results ?? []) as Array<{ OrderLineID: string; Amount: number }>) {
        invoiced.set(lower(b.OrderLineID), (invoiced.get(lower(b.OrderLineID)) ?? 0) + cents(b.Amount));
    }
    const reduced = new Map<string, number>();
    for (const r of (returns.Results ?? []) as Array<{ ReversesOrderLineID: string; ScheduleReduction: number }>) {
        reduced.set(lower(r.ReversesOrderLineID), (reduced.get(lower(r.ReversesOrderLineID)) ?? 0) + cents(r.ScheduleReduction));
    }
    for (const c of (changes.Results ?? []) as Array<{ OrderLineID: string; ScheduleReduction: number }>) {
        reduced.set(lower(c.OrderLineID), (reduced.get(lower(c.OrderLineID)) ?? 0) + cents(c.ScheduleReduction));
    }
    const reducedTotal = [...reduced.values()].reduce((t, c) => t + c, 0);
    const byRow = new Map<string, ScheduleDraftAllocation[]>();
    for (const a of (allocations.Results ?? []) as Array<{
        OrderHeaderPaymentScheduleID: string;
        OrderLineID: string;
        Amount: number;
        Percent: number | null;
        InvoiceText?: string | null;
    }>) {
        const key = lower(a.OrderHeaderPaymentScheduleID);
        const text = a.InvoiceText && String(a.InvoiceText).trim() ? String(a.InvoiceText).trim() : null;
        byRow.set(key, [
            ...(byRow.get(key) ?? []),
            {
                OrderLineID: a.OrderLineID,
                Amount: Number(a.Amount),
                Percent: a.Percent == null ? null : Number(a.Percent),
                ...(text ? { InvoiceText: text } : {}),
            },
        ]);
    }
    return {
        OrderHeaderID: orderID,
        OrderNumber: order.OrderNumber ?? '',
        OrderStatus: order.Status,
        OrderTotal: money(cents(Number(order.TotalGross ?? 0)) - reducedTotal),
        Lines: ((lines.Results ?? []) as Array<{
            ID: string;
            LineNumber: number;
            Product: string | null;
            Description: string | null;
            InvoiceText?: string | null;
            LineTotalGross: number | null;
        }>).map((l) => {
            const lineText = l.InvoiceText && String(l.InvoiceText).trim() ? String(l.InvoiceText).trim() : null;
            return {
                ID: l.ID,
                LineNumber: Number(l.LineNumber),
                // The product alone: a line's Description is an internal note, and the line number already tells two lines of one product apart.
                Label: (l.Product && String(l.Product).trim()) || `Line ${l.LineNumber}`,
                ...(lineText ? { InvoiceText: lineText } : {}),
                Gross: money(cents(Number(l.LineTotalGross ?? 0)) - (reduced.get(lower(l.ID)) ?? 0)),
                Invoiced: money(invoiced.get(lower(l.ID)) ?? 0),
            };
        }),
        Rows: ((rows.Results ?? []) as RowRecord[]).map((r) => ({
            Key: newKey(),
            ID: r.ID,
            InstallmentNumber: Number(r.InstallmentNumber),
            DueDate: ToISODate(r.DueDate) ?? '',
            Amount: Number(r.Amount),
            Description: r.Description ?? null,
            InvoiceText: r.InvoiceText ?? null,
            Status: r.Status,
            DocumentNumber: r.DocumentNumber ?? null,
            AmountPaid: Number(r.AmountPaid ?? 0),
            Locked: r.Status !== 'Scheduled',
            Allocations: byRow.get(lower(r.ID)) ?? [],
        })),
    };
}
