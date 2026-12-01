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
 * percent is turned into dollars as it is typed and kept beside them so the screen can say "50%";
 * it is never recalculated behind the user's back.
 *
 * CONNECTS TO:
 *   CALLER: the orders app's payment schedule editor · the sales app's deal form
 *   USES:   Orders.ReplacePaymentSchedule (generated operation class)
 */
import { RunView, type IRunViewProvider, type UserInfo } from '@memberjunction/core';

import type { OrdersReplacePaymentScheduleInput, ReplacePaymentScheduleRow } from './generated/remote_operations.js';
import { RequireUUID } from './sql-guards.js';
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
    /** The product, and the line's description when it has one. */
    Label: string;
    /** The line's total, tax and charges included. */
    Gross: number;
    /** What instalments already invoiced billed of it. */
    Invoiced: number;
}

/** One line an instalment bills. */
export interface ScheduleDraftAllocation {
    OrderLineID: string;
    Amount: number;
    /** Set while the amount is the one the percent produced; cleared when the amount is typed. */
    Percent: number | null;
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
 * What a line has left for this instalment to bill: its total, less what invoices already billed of it
 * and what the other instalments not yet invoiced are allocated.
 */
export function LineLeftFor(draft: PaymentScheduleDraft, lineID: string, row: ScheduleDraftRow): number {
    const line = draft.Lines.find((l) => lower(l.ID) === lower(lineID));
    if (!line) return 0;
    const elsewhere = draft.Rows.filter((r) => r !== row && !r.Locked)
        .flatMap((r) => r.Allocations)
        .filter((a) => lower(a.OrderLineID) === lower(lineID))
        .reduce((t, a) => t + cents(a.Amount), 0);
    return money(cents(line.Gross) - cents(line.Invoiced) - elsewhere);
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

function setAllocation(row: ScheduleDraftRow, lineID: string, amount: number | null, percent: number | null): void {
    const at = row.Allocations.findIndex((a) => lower(a.OrderLineID) === lower(lineID));
    if (amount == null || !(cents(amount) > 0)) {
        if (at >= 0) row.Allocations.splice(at, 1);
        return;
    }
    const value = { OrderLineID: lineID, Amount: money(cents(amount)), Percent: percent };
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

/**
 * What would stop the schedule being saved, one sentence each. The server checks all of this again;
 * this is so the screen can say it before the round trip.
 */
export function ScheduleDraftProblems(draft: PaymentScheduleDraft): string[] {
    const problems: string[] = [];
    draft.Rows.forEach((row, i) => {
        if (row.Locked) return;
        const which = `Installment ${i + 1}`;
        if (!/^\d{4}-\d{2}-\d{2}$/.test(row.DueDate)) problems.push(`${which} needs a due date.`);
        if (!(cents(row.Amount) > 0)) problems.push(`${which} needs an amount greater than zero.`);
        const gap = AllocationGap(row);
        if (gap !== 0) {
            problems.push(`${which} is ${money(cents(row.Amount)).toFixed(2)} but its lines add up to ${AllocatedTotal(row).toFixed(2)}.`);
        }
        for (const a of row.Allocations) {
            const line = draft.Lines.find((l) => lower(l.ID) === lower(a.OrderLineID));
            if (line && cents(LineLeftFor(draft, a.OrderLineID, row)) < cents(a.Amount)) {
                problems.push(`${which} bills ${a.Amount.toFixed(2)} of line ${line.LineNumber}, which has ${LineLeftFor(draft, a.OrderLineID, row).toFixed(2)} left.`);
            }
        }
    });
    return problems;
}

/** The draft as `Orders.ReplacePaymentSchedule` takes it. Every row says which lines it bills, even when none. */
export function ToReplaceScheduleInput(draft: PaymentScheduleDraft, preview = false): OrdersReplacePaymentScheduleInput {
    const rows: ReplacePaymentScheduleRow[] = draft.Rows.map((r) => ({
        DueDate: r.DueDate,
        Amount: Number(r.Amount ?? 0),
        Description: r.Description?.trim() || null,
        InvoiceText: r.InvoiceText?.replace(/\s+/g, ' ').trim() || null,
        ...(r.Locked ? {} : { Allocations: r.Allocations.map((a) => ({ OrderLineID: a.OrderLineID, Amount: a.Amount, Percent: a.Percent })) }),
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

/** Read an order's schedule, lines and allocations into a draft. Reads only. */
export async function LoadPaymentScheduleDraft(orderHeaderID: string, provider?: IRunViewProvider, user?: UserInfo): Promise<PaymentScheduleDraft> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = provider ? new RunView(provider) : new RunView();
    const onRows = `OrderHeaderPaymentScheduleID IN (SELECT ID FROM __mj_BizAppsOrders.OrderHeaderPaymentSchedule WHERE OrderHeaderID = '${orderID}')`;
    const [header, rows, lines, allocations, billings, returns, changes] = await rv.RunViews(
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
                Fields: ['ID', 'LineNumber', 'Product', 'Description', 'LineTotalGross'],
                OrderBy: 'LineNumber',
                ResultType: 'simple',
            },
            { EntityName: ALLOCATION_ENTITY, ExtraFilter: onRows, Fields: ['OrderHeaderPaymentScheduleID', 'OrderLineID', 'Amount', 'Percent'], ResultType: 'simple' },
            { EntityName: BILLING_ENTITY, ExtraFilter: onRows, Fields: ['OrderLineID', 'Amount'], ResultType: 'simple' },
            // What returns and approved amount changes took off the instalments, and so off what each line
            // still has to bill: the server checks the schedule against the lines less these.
            {
                EntityName: LINE_ENTITY,
                ExtraFilter: `ScheduleReduction > 0 AND ReversesOrderLineID IN (SELECT ID FROM __mj_BizAppsOrders.OrderLine WHERE OrderHeaderID = '${orderID}')`,
                Fields: ['ReversesOrderLineID', 'ScheduleReduction'],
                ResultType: 'simple',
            },
            {
                EntityName: CONCESSION_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}' AND Status = 'Approved' AND NewAmount IS NOT NULL AND ScheduleReduction > 0`,
                Fields: ['OrderLineID', 'ScheduleReduction'],
                ResultType: 'simple',
            },
        ],
        user,
    );
    const failed = [header, rows, lines, allocations, billings, returns, changes].find((r) => !r.Success);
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
    for (const a of (allocations.Results ?? []) as Array<{ OrderHeaderPaymentScheduleID: string; OrderLineID: string; Amount: number; Percent: number | null }>) {
        const key = lower(a.OrderHeaderPaymentScheduleID);
        byRow.set(key, [...(byRow.get(key) ?? []), { OrderLineID: a.OrderLineID, Amount: Number(a.Amount), Percent: a.Percent == null ? null : Number(a.Percent) }]);
    }
    return {
        OrderHeaderID: orderID,
        OrderNumber: order.OrderNumber ?? '',
        OrderStatus: order.Status,
        OrderTotal: money(cents(Number(order.TotalGross ?? 0)) - reducedTotal),
        Lines: ((lines.Results ?? []) as Array<{ ID: string; LineNumber: number; Product: string | null; Description: string | null; LineTotalGross: number | null }>).map((l) => ({
            ID: l.ID,
            LineNumber: Number(l.LineNumber),
            Label: [l.Product, l.Description].filter((s) => !!s && String(s).trim()).join(' — ') || `Line ${l.LineNumber}`,
            Gross: money(cents(Number(l.LineTotalGross ?? 0)) - (reduced.get(lower(l.ID)) ?? 0)),
            Invoiced: money(invoiced.get(lower(l.ID)) ?? 0),
        })),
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
