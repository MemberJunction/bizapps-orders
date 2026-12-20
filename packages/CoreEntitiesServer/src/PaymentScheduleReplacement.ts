/**
 * @fileoverview Replacing an order's payment schedule from a supplied list, with no database near it
 * (golive #290). `Orders.ReplacePaymentSchedule` reads the order, calls {@link PlanScheduleReplacement},
 * and writes what the plan says.
 *
 * WHY A REPLACEMENT AND NOT AN APPEND. The caller (Sales, copying a deal's schedule at Close Won and
 * again whenever a won deal's schedule is edited) holds the whole schedule it wants. Sending the whole
 * list and letting orders work out the difference means a second call with the same list changes
 * nothing, and a reopened deal closed again does not double the rows.
 *
 * THE RULE FOR ROWS ALREADY INVOICED. A row past `Scheduled` (Invoiced, Paid, WrittenOff) is frozen by
 * `trg_OrderHeaderPaymentSchedule_Immutable`: the customer holds its number. So each such row must
 * appear in the supplied list with the same due date and the same amount, and is then kept as it is.
 * If one is missing or changed the whole replacement is refused and nothing is written, naming the
 * instalment. Skipping it instead would leave the caller's list and the order disagreeing with
 * nothing to show for it. Cancelled rows have left the schedule and are left alone.
 *
 * WHAT HAPPENS TO THE REST. The supplied rows not matched to a frozen row become the order's
 * `Scheduled` rows, in due-date order. Existing `Scheduled` rows are reused by position, lowest
 * number first (re-dated, re-amounted, renumbered), before any is deleted or created. Reuse is by
 * position, not content: a reused row takes whatever date and amount falls to it.
 *
 * A ROW A PAYMENT NAMES. A payment line can name an instalment (`PaymentLine.OrderHeaderPaymentScheduleID`).
 * Reusing such a row by position would move that payment to a different date and amount, and deleting
 * it would fail on the foreign key. So a plan that deletes a named row, re-dates one, or lowers one
 * below its `AmountPaid` is refused (`PAID_ROW_CHANGED`), naming the instalment, and nothing is
 * written. Renumbering, a description change or a higher amount are allowed. Payments that name no
 * instalment are spread over the rows by `spRecalcOrderHeaderPaymentSchedule` and do not limit the plan.
 *
 * NUMBERING. A frozen or cancelled row keeps its `InstallmentNumber`: it is part of a document number
 * the customer may hold. The live `Scheduled` rows take the lowest numbers no frozen or cancelled row
 * holds, in due-date order. Reused rows are assigned in their current number order, so each update
 * moves a row to a number at or below its own and never onto one another row still holds; that keeps
 * `UQ_OrderHeaderPaymentSchedule_Installment` satisfied after every single statement.
 *
 * A BOOKED ORDER HAS TWO EXTRA LIMITS. A confirmed order with no schedule was billed in full at
 * confirm (D92), so adding rows would bill it twice; and a confirmed order with a schedule booked
 * nothing for its unissued rows, so removing them all would leave that value with nothing to bill it.
 * Both are refused.
 *
 * THE TIE is checked by the caller with `ScheduleShortfalls` on {@link ScheduleReplacementPlan.Final},
 * the same check confirm and invoicing run, so all three refuse in the same words.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */

import { ToISODate } from '@mj-biz-apps/orders-entities';
import type { ScheduleRowFacts } from './PaymentScheduleBehavior.js';
import { RequireDate } from './sql-guards.js';

const Money = (n: number): number => Math.round((Number(n) + Number.EPSILON) * 100) / 100;
const cents = (n: number): number => Math.round(Money(n) * 100);
const lower = (id: string | null | undefined): string => String(id ?? '').toLowerCase();

/** Statuses a person can no longer change: the customer holds the document. */
const FROZEN_STATUSES = new Set(['Invoiced', 'Paid', 'WrittenOff']);

/** One order line a row bills, and how much of it (golive #505, #510). */
export interface ScheduleReplacementAllocation {
    OrderLineID: string;
    Amount: number;
    Percent?: number | null;
    /** Optional invoice text for this allocated line on this instalment, up to 500 characters. */
    InvoiceText?: string | null;
}

/** One row as the caller wants it. */
export interface ScheduleReplacementRow {
    /** `YYYY-MM-DD`. */
    DueDate: string;
    Amount: number;
    Description?: string | null;
    /**
     * What the instalment's invoice prints in place of "Installment 2 of 4". Null: nothing, so the standard
     * wording prints. Absent: the text of the scheduled row that has this due date and amount today, when
     * there is one, so a caller that knows nothing about it does not clear it.
     */
    InvoiceText?: string | null;
    /**
     * The lines the row bills. Empty: what is left of the order's lines, pro rata. Absent: the allocations
     * of the scheduled row that has this due date and amount today, when there is one.
     */
    Allocations?: ScheduleReplacementAllocation[];
}

/** One row the order already has, as the planner reads it. */
export interface ExistingScheduleRow extends ScheduleRowFacts {
    ID: string;
    InstallmentNumber: number;
    DueDate: string | Date;
    DocumentNumber?: string | null;
    Description?: string | null;
    InvoiceText?: string | null;
    /** What the row has been paid, named and spread payments together. */
    AmountPaid?: number | null;
    /** True when at least one payment line names this row. */
    NamedByPayment?: boolean;
}

/** A row the plan leaves on the order after it is applied. */
export interface PlannedScheduleRow extends ScheduleRowFacts {
    /** Null for a row the plan creates. */
    ID: string | null;
    InstallmentNumber: number;
    DueDate: string;
    Description: string | null;
    InvoiceText: string | null;
    DocumentNumber: string | null;
    /** True for a frozen row kept exactly as it was. */
    Kept: boolean;
    /** The lines the row bills once the plan is applied; empty when it bills what is left pro rata. */
    Allocations: ScheduleReplacementAllocation[];
}

/** Why a replacement is refused. */
export type ScheduleReplacementRefusalCode =
    | 'INVALID_ROW'
    | 'ALLOCATION_INVALID'
    | 'ORDER_VOIDED'
    | 'PER_COMPANY_SCHEDULE'
    | 'INVOICED_ROW_CHANGED'
    | 'PAID_ROW_CHANGED'
    | 'BILLED_WITHOUT_SCHEDULE'
    | 'SCHEDULE_REQUIRED';

export interface ScheduleReplacementRefusal {
    Refused: true;
    Code: ScheduleReplacementRefusalCode;
    Message: string;
}

/** What to write, in the order it must be written: deletes, then updates, then inserts. */
export interface ScheduleReplacementPlan {
    Delete: string[];
    Update: Array<{ ID: string; InstallmentNumber: number; DueDate: string; Amount: number; Description: string | null; InvoiceText: string | null }>;
    Insert: Array<{ InstallmentNumber: number; DueDate: string; Amount: number; Description: string | null; InvoiceText: string | null }>;
    /** The order's schedule once the plan is applied, cancelled rows excluded, by instalment number. */
    Final: PlannedScheduleRow[];
    /** True when some scheduled row's line allocations differ from what the order holds now. */
    AllocationsChanged: boolean;
    /**
     * The numbers of the instalments whose allocations were let go without being asked: the row was sent
     * with no `Allocations` and its day or amount no longer matches the one they were entered for.
     */
    AllocationsDropped: number[];
    /**
     * The numbers of the instalments whose invoice text was let go the same way: the row was sent with no
     * `InvoiceText` and its date or amount changed, so no row of the new schedule carries the text.
     */
    InvoiceTextDropped: number[];
    /** True when applying the plan writes nothing. */
    Unchanged: boolean;
}

export interface ScheduleReplacementOrder {
    OrderNumber: string;
    Status: string;
    CompanyID: string;
}

/**
 * Check the supplied rows: a real day, an amount above zero to the cent, a description that fits.
 * Returns the rows normalised, or the first problem found.
 */
export function NormaliseReplacementRows(
    rows: ReadonlyArray<{ DueDate?: unknown; Amount?: unknown; Description?: unknown; InvoiceText?: unknown; Allocations?: unknown }> | null | undefined,
): ScheduleReplacementRow[] | ScheduleReplacementRefusal {
    if (!Array.isArray(rows)) return refusal('INVALID_ROW', 'Rows must be a list; send an empty list to remove the schedule.');
    const out: ScheduleReplacementRow[] = [];
    for (const [i, row] of rows.entries()) {
        const n = i + 1;
        const day = suppliedDay(row?.DueDate);
        if (!day) return refusal('INVALID_ROW', `Row ${n} has no valid due date (YYYY-MM-DD).`);
        const amount = row?.Amount;
        if (typeof amount !== 'number' || !Number.isFinite(amount) || Money(amount) <= 0) {
            return refusal('INVALID_ROW', `Row ${n} (due ${day}) needs an amount greater than zero.`);
        }
        const description = row?.Description === null || row?.Description === undefined ? null : String(row.Description).trim() || null;
        if (description && description.length > 500) {
            return refusal('INVALID_ROW', `Row ${n} (due ${day}) has a description longer than 500 characters.`);
        }
        const normalised: ScheduleReplacementRow = { DueDate: day, Amount: Money(amount), Description: description };
        // Absent is not the same as empty: absent keeps what the row has, empty clears it.
        if (row?.InvoiceText !== undefined) {
            // One line, as a line's invoice text is stored: it is printed as a label and sent as one rail line.
            const invoiceText = row.InvoiceText === null ? null : String(row.InvoiceText).replace(/\s+/g, ' ').trim() || null;
            if (invoiceText && invoiceText.length > 500) {
                return refusal('INVALID_ROW', `Row ${n} (due ${day}) has invoice text longer than 500 characters.`);
            }
            normalised.InvoiceText = invoiceText;
        }
        const allocations = normaliseAllocations(row?.Allocations, `Row ${n} (due ${day})`);
        if (Array.isArray(allocations)) normalised.Allocations = allocations;
        else if (allocations) return allocations;
        out.push(normalised);
    }
    return out;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** A row's supplied allocations, checked one by one; undefined when none were supplied. */
function normaliseAllocations(value: unknown, which: string): ScheduleReplacementAllocation[] | ScheduleReplacementRefusal | undefined {
    if (value === undefined || value === null) return undefined;
    if (!Array.isArray(value)) return refusal('ALLOCATION_INVALID', `${which}: Allocations must be a list.`);
    const out: ScheduleReplacementAllocation[] = [];
    const seen = new Set<string>();
    for (const item of value as Array<{ OrderLineID?: unknown; Amount?: unknown; Percent?: unknown; InvoiceText?: unknown }>) {
        const lineID = typeof item?.OrderLineID === 'string' ? item.OrderLineID.trim() : '';
        if (!UUID.test(lineID)) return refusal('ALLOCATION_INVALID', `${which}: an allocation does not name an order line.`);
        if (seen.has(lineID.toLowerCase())) return refusal('ALLOCATION_INVALID', `${which}: the same order line is allocated twice.`);
        seen.add(lineID.toLowerCase());
        const amount = item?.Amount;
        if (typeof amount !== 'number' || !Number.isFinite(amount) || Money(amount) <= 0) {
            return refusal('ALLOCATION_INVALID', `${which}: each allocation needs an amount greater than zero.`);
        }
        const percent = item?.Percent;
        if (percent !== undefined && percent !== null && (typeof percent !== 'number' || !Number.isFinite(percent) || percent <= 0 || percent > 100)) {
            return refusal('ALLOCATION_INVALID', `${which}: an allocation's percent must be above 0 and no more than 100.`);
        }
        const invoiceText =
            item?.InvoiceText === undefined || item?.InvoiceText === null
                ? null
                : String(item.InvoiceText).replace(/\s+/g, ' ').trim() || null;
        if (invoiceText && invoiceText.length > 500) {
            return refusal('ALLOCATION_INVALID', `${which}: an allocation's invoice text is longer than 500 characters.`);
        }
        out.push({
            OrderLineID: lineID,
            Amount: Money(amount),
            Percent: typeof percent === 'number' ? Math.round(percent * 10000) / 10000 : null,
            ...(invoiceText !== null ? { InvoiceText: invoiceText } : {}),
        });
    }
    return out;
}

/**
 * Work out how to turn the order's schedule into the supplied one, or why it cannot be done.
 *
 * `supplied` must already be normalised ({@link NormaliseReplacementRows}). The tie is not checked
 * here; the caller runs `ScheduleShortfalls` on `Final` against the order's lines.
 */
export function PlanScheduleReplacement(
    order: ScheduleReplacementOrder,
    existing: readonly ExistingScheduleRow[],
    supplied: readonly ScheduleReplacementRow[],
    existingAllocations: ReadonlyMap<string, readonly ScheduleReplacementAllocation[]> = new Map(),
): ScheduleReplacementPlan | ScheduleReplacementRefusal {
    if (order.Status === 'Voided') {
        return refusal('ORDER_VOIDED', `Order ${order.OrderNumber} is Voided, so its payment schedule cannot change.`);
    }
    const orderCompany = lower(order.CompanyID);
    const notCancelled = existing.filter((r) => r.Status !== 'Canceled');
    if (notCancelled.some((r) => lower(r.CompanyID) !== orderCompany)) {
        return refusal(
            'PER_COMPANY_SCHEDULE',
            `Order ${order.OrderNumber} is billed by a schedule per product company, kept from before one schedule per ` +
                `order because it had already invoiced under it. Change that schedule on the order itself.`,
        );
    }

    const booked = order.Status === 'Confirmed';
    if (booked && notCancelled.length === 0 && supplied.length > 0) {
        return refusal(
            'BILLED_WITHOUT_SCHEDULE',
            `Order ${order.OrderNumber} was confirmed with no payment schedule, so its full value was billed at confirm. ` +
                `Adding installments now would bill it twice.`,
        );
    }
    if (booked && notCancelled.length > 0 && supplied.length === 0) {
        return refusal(
            'SCHEDULE_REQUIRED',
            `Order ${order.OrderNumber} is confirmed and billed by its payment schedule, so the schedule cannot be removed: ` +
                `the installments not yet invoiced would have nothing to bill them.`,
        );
    }

    const matched = matchFrozenRows(order, existing, supplied);
    if ('Refused' in matched) return matched;

    const plan = buildPlan(order, existing, supplied, matched.Used, existingAllocations);
    return checkNamedRows(order, existing, plan) ?? plan;
}

/**
 * Refuse a plan that deletes a row a payment names, re-dates one, or lowers one below what is paid
 * on it. See "A ROW A PAYMENT NAMES" above.
 */
function checkNamedRows(
    order: ScheduleReplacementOrder,
    existing: readonly ExistingScheduleRow[],
    plan: ScheduleReplacementPlan,
): ScheduleReplacementRefusal | null {
    for (const row of existing.filter((r) => r.Status === 'Scheduled' && r.NamedByPayment).sort(byNumber)) {
        const day = ToISODate(row.DueDate);
        const paid = Money(Number(row.AmountPaid ?? 0));
        const which = `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} (due ${day}, ${Money(row.Amount).toFixed(2)})`;
        const fix = `Keep that row's due date and an amount of at least ${paid.toFixed(2)}, or move the payment off it first.`;
        if (plan.Delete.includes(row.ID)) {
            return refusal('PAID_ROW_CHANGED', `${which} has a payment applied to it (${paid.toFixed(2)} paid), but the new schedule removes it. ${fix}`);
        }
        const change = plan.Update.find((u) => u.ID === row.ID);
        if (!change) continue;
        if (change.DueDate !== day) {
            return refusal(
                'PAID_ROW_CHANGED',
                `${which} has a payment applied to it (${paid.toFixed(2)} paid), but the new schedule moves it to ${change.DueDate}. ${fix}`,
            );
        }
        if (cents(change.Amount) < cents(paid)) {
            return refusal(
                'PAID_ROW_CHANGED',
                `${which} has a payment applied to it (${paid.toFixed(2)} paid), but the new schedule lowers it to ${Money(change.Amount).toFixed(2)}. ${fix}`,
            );
        }
    }
    return null;
}

/** Pair each frozen row with a supplied row of the same day and amount, or refuse naming it. */
function matchFrozenRows(
    order: ScheduleReplacementOrder,
    existing: readonly ExistingScheduleRow[],
    supplied: readonly ScheduleReplacementRow[],
): { Used: Set<number> } | ScheduleReplacementRefusal {
    const used = new Set<number>();
    const frozen = existing.filter((r) => FROZEN_STATUSES.has(r.Status)).sort(byNumber);
    for (const row of frozen) {
        const day = ToISODate(row.DueDate);
        const match = supplied.findIndex((s, i) => !used.has(i) && s.DueDate === day && cents(s.Amount) === cents(row.Amount));
        if (match < 0) {
            const document = row.DocumentNumber ? ` as ${row.DocumentNumber}` : '';
            return refusal(
                'INVOICED_ROW_CHANGED',
                `Installment ${row.InstallmentNumber} of order ${order.OrderNumber} (due ${day}, ${Money(row.Amount).toFixed(2)}) ` +
                    `was invoiced${document} and cannot change, but the new schedule has no row with that date and amount. ` +
                    `Keep that row as it is and change only the installments not yet invoiced.`,
            );
        }
        used.add(match);
    }
    return { Used: used };
}

function buildPlan(
    order: ScheduleReplacementOrder,
    existing: readonly ExistingScheduleRow[],
    supplied: readonly ScheduleReplacementRow[],
    usedBySupplied: Set<number>,
    existingAllocations: ReadonlyMap<string, readonly ScheduleReplacementAllocation[]>,
): ScheduleReplacementPlan {
    const allocationsOf = (id: string | null | undefined): ScheduleReplacementAllocation[] => [...(existingAllocations.get(lower(id)) ?? [])];
    const held = new Set(existing.filter((r) => r.Status !== 'Scheduled').map((r) => Number(r.InstallmentNumber)));
    const wanted = supplied
        .map((row, index) => ({ row, index }))
        .filter(({ index }) => !usedBySupplied.has(index))
        .sort((a, b) => (a.row.DueDate < b.row.DueDate ? -1 : a.row.DueDate > b.row.DueDate ? 1 : a.index - b.index))
        .map(({ row }) => row);
    const numbers = freeNumbers(held, wanted.length);
    const reusable = existing.filter((r) => r.Status === 'Scheduled').sort(byNumber);

    const plan: ScheduleReplacementPlan = { Delete: [], Update: [], Insert: [], Final: [], AllocationsChanged: false, AllocationsDropped: [], InvoiceTextDropped: [], Unchanged: true };
    for (const row of reusable.slice(wanted.length)) plan.Delete.push(row.ID);
    // A row sent without allocations keeps those of the scheduled row with its day and amount (golive #505):
    // rows are reused by position, so the allocations are matched by content and rewritten, never left to
    // ride on whichever row a position happens to land on. A row still in its place keeps its own, so two
    // rows with one day and amount do not trade theirs; each existing row is carried over once.
    const sameContent = (r: ExistingScheduleRow, row: ScheduleReplacementRow): boolean =>
        ToISODate(r.DueDate) === row.DueDate && cents(r.Amount) === cents(row.Amount);
    const carried = new Set<string>(reusable.filter((r, i) => wanted[i] && sameContent(r, wanted[i])).map((r) => r.ID));
    const kept = new Set<string>();
    const carryOver = (row: ScheduleReplacementRow, current: ExistingScheduleRow | undefined): ScheduleReplacementAllocation[] => {
        if (current && sameContent(current, row)) {
            kept.add(current.ID);
            return allocationsOf(current.ID);
        }
        const from = reusable.find((r) => !carried.has(r.ID) && sameContent(r, row) && allocationsOf(r.ID).length > 0);
        if (!from) return [];
        carried.add(from.ID);
        kept.add(from.ID);
        return allocationsOf(from.ID);
    };
    // Invoice text left out by the caller follows the same rule, on its own count: a row still in its place
    // keeps its own, and a row that moved takes that of an unclaimed scheduled row with its day and amount.
    // The two are matched separately, so when several rows share a day and amount and all of them move, a
    // row can take its allocations from one of them and its text from another.
    const textClaimed = new Set<string>(reusable.filter((r, i) => wanted[i] && sameContent(r, wanted[i])).map((r) => r.ID));
    const textKept = new Set<string>();
    const carryText = (row: ScheduleReplacementRow, current: ExistingScheduleRow | undefined): string | null => {
        if (current && sameContent(current, row)) {
            textKept.add(current.ID);
            return current.InvoiceText ?? null;
        }
        const from = reusable.find((r) => !textClaimed.has(r.ID) && sameContent(r, row) && !!r.InvoiceText);
        if (!from) return null;
        textClaimed.add(from.ID);
        textKept.add(from.ID);
        return from.InvoiceText ?? null;
    };
    wanted.forEach((row, i) => {
        const current = reusable[i];
        const target = {
            InstallmentNumber: numbers[i],
            DueDate: row.DueDate,
            Amount: row.Amount,
            Description: row.Description ?? null,
            InvoiceText: row.InvoiceText !== undefined ? row.InvoiceText : carryText(row, current),
        };
        // A text the caller set or cleared on this row was asked for, not dropped.
        if (current && row.InvoiceText !== undefined) textKept.add(current.ID);
        if (!current) {
            plan.Insert.push(target);
        } else if (!sameRow(current, target)) {
            plan.Update.push({ ID: current.ID, ...target });
        }
        const allocations = row.Allocations ?? carryOver(row, current);
        if (current && row.Allocations != null) kept.add(current.ID);
        if (!sameAllocations(allocationsOf(current?.ID), allocations)) plan.AllocationsChanged = true;
        plan.Final.push({
            ...target,
            ID: current?.ID ?? null,
            CompanyID: order.CompanyID,
            Status: 'Scheduled',
            DocumentNumber: null,
            Kept: false,
            Allocations: allocations,
        });
    });
    for (const row of existing.filter((r) => FROZEN_STATUSES.has(r.Status))) {
        plan.Final.push({
            ID: row.ID,
            CompanyID: row.CompanyID,
            Status: row.Status,
            InstallmentNumber: Number(row.InstallmentNumber),
            DueDate: ToISODate(row.DueDate) as string,
            Amount: Money(row.Amount),
            Description: row.Description ?? null,
            InvoiceText: row.InvoiceText ?? null,
            DocumentNumber: row.DocumentNumber ?? null,
            Kept: true,
            Allocations: allocationsOf(row.ID),
        });
    }
    // Asked for (an explicit list, even an empty one) is `kept`; so is a row that went with its instalment.
    plan.AllocationsDropped = reusable
        .slice(0, wanted.length)
        .filter((r) => allocationsOf(r.ID).length > 0 && !kept.has(r.ID))
        .map((r) => Number(r.InstallmentNumber));
    plan.InvoiceTextDropped = reusable
        .slice(0, wanted.length)
        .filter((r) => !!r.InvoiceText && !textKept.has(r.ID))
        .map((r) => Number(r.InstallmentNumber));
    plan.Final.sort(byNumber);
    plan.Unchanged = !plan.Delete.length && !plan.Update.length && !plan.Insert.length && !plan.AllocationsChanged;
    return plan;
}

/** The lowest `count` positive numbers not in `held`, ascending. */
function freeNumbers(held: Set<number>, count: number): number[] {
    const out: number[] = [];
    for (let n = 1; out.length < count; n++) if (!held.has(n)) out.push(n);
    return out;
}

function sameRow(
    current: ExistingScheduleRow,
    target: { InstallmentNumber: number; DueDate: string; Amount: number; Description: string | null; InvoiceText: string | null },
): boolean {
    return (
        Number(current.InstallmentNumber) === target.InstallmentNumber &&
        ToISODate(current.DueDate) === target.DueDate &&
        cents(current.Amount) === cents(target.Amount) &&
        (current.Description ?? null) === target.Description &&
        (current.InvoiceText ?? null) === target.InvoiceText
    );
}

/** True when two rows' allocations name the same lines for the same amounts, percents and invoice text. */
function sameAllocations(a: readonly ScheduleReplacementAllocation[], b: readonly ScheduleReplacementAllocation[]): boolean {
    if (a.length !== b.length) return false;
    const key = (x: ScheduleReplacementAllocation): string => `${lower(x.OrderLineID)}|${cents(x.Amount)}|${x.Percent ?? ''}|${x.InvoiceText ?? ''}`;
    const left = a.map(key).sort();
    const right = b.map(key).sort();
    return left.every((k, i) => k === right[i]);
}

function byNumber(a: { InstallmentNumber: number }, b: { InstallmentNumber: number }): number {
    return Number(a.InstallmentNumber) - Number(b.InstallmentNumber);
}

/**
 * The supplied due date as `YYYY-MM-DD`, or null. A string must be exactly `YYYY-MM-DD` and a day that
 * exists (`RequireDate` refuses `2026-02-30` rather than rolling it into March); any other string,
 * such as `11/01/2026` or `2026-11-01 junk`, is refused rather than parsed in the server's time zone.
 * A `Date` is read as its UTC day.
 */
function suppliedDay(value: unknown): string | null {
    if (value instanceof Date) return Number.isNaN(value.getTime()) ? null : ToISODate(value);
    if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
    try {
        return RequireDate(value, 'DueDate');
    } catch {
        return null;
    }
}

function refusal(code: ScheduleReplacementRefusalCode, message: string): ScheduleReplacementRefusal {
    return { Refused: true, Code: code, Message: message };
}
