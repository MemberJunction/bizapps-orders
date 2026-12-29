/**
 * @fileoverview What the order form's Payment tab says about when this order raises AR.
 *
 * An order with a payment schedule raises Accounts Receivable one instalment at a time, when each
 * instalment is invoiced; an order without one raises the whole order value when it is confirmed.
 * The journals only show AR that has already been raised, so without these lines a reader cannot
 * tell from the order which of the two is happening, or when the next increase comes.
 *
 * Pure functions over the row fields, so the wording is testable without Angular or a database.
 *
 * @module @mj-biz-apps/orders-ng
 */

import type { mjBizAppsOrdersOrderHeaderEntity, mjBizAppsOrdersOrderHeaderPaymentScheduleEntity } from '@mj-biz-apps/orders-entities';
import { FormatInstantDate, FormatMoney } from '../../panels/money-format';

/** The schedule row fields the AR column reads. */
export type InstalmentARFacts = Pick<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity, 'Status' | 'InvoicedAt' | 'JournalEntryID'>;

/**
 * The note shown when the order has no schedule rows.
 *
 * @param booked Whether the order has been confirmed (its value entry already posted).
 */
export function NoScheduleARNote(booked: boolean): string {
    return booked
        ? 'No payment schedule: the full order value was raised to AR when the order was confirmed.'
        : 'No payment schedule: confirming raises the full order value to AR.';
}

/**
 * When one instalment raises AR.
 *
 * A row with a journal entry has been invoiced, and that entry is the AR increase. A `Scheduled`
 * row raises AR when it is invoiced. A row canceled before invoicing never raises any.
 */
export function InstalmentARLabel(row: InstalmentARFacts): string {
    if (row.JournalEntryID) return row.InvoicedAt ? `Raised ${FormatInstantDate(row.InvoicedAt)}` : 'Raised';
    if (row.Status === 'Scheduled') return 'When invoiced';
    return 'Not raised';
}

/**
 * The field values a new instalment opens with (#801): this order, the next instalment number, the
 * order's company, and Scheduled. Everything else is the user's to enter.
 */
export function NewInstalmentDefaults(
    order: Pick<mjBizAppsOrdersOrderHeaderEntity, 'ID' | 'CompanyID'>,
    existing: ReadonlyArray<Pick<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity, 'InstallmentNumber'>>,
): Record<string, unknown> {
    const last = existing.reduce((max, row) => Math.max(max, Number(row.InstallmentNumber ?? 0)), 0);
    return {
        OrderHeaderID: order.ID,
        InstallmentNumber: last + 1,
        CompanyID: order.CompanyID,
        Status: 'Scheduled',
    };
}

/**
 * Why an unconfirmed order's payment schedule holds its confirm: the installments do not add up to
 * the order total. Null when they do, or when the order has no schedule. Compared to the cent.
 *
 * A mirror of the server's tie check, which is what refuses the confirm; this puts the reason on the
 * form before anyone presses the button.
 */
export function ScheduleMismatchMessage(orderTotal: number | null | undefined, instalments: ReadonlyArray<{ Amount: number | null; Status?: string | null }> | null): string | null {
    const rows = (instalments ?? []).filter((r) => r.Status !== 'Canceled');
    if (!rows.length) return null;
    const scheduled = rows.reduce((t, r) => t + Math.round(Number(r.Amount ?? 0) * 100), 0);
    const total = Math.round(Number(orderTotal ?? 0) * 100);
    if (scheduled === total) return null;
    const gap = Math.abs(scheduled - total) / 100;
    return `The payment schedule totals ${FormatMoney(scheduled / 100)}, ${FormatMoney(gap)} ${scheduled > total ? 'more' : 'less'} than the order total of ${FormatMoney(total / 100)}.`;
}

/** A column of the order form's journal Entries view that can be sorted. */
export type JournalSortKey = 'effective' | 'posting' | 'debit' | 'credit' | 'net' | 'batch' | 'entry' | 'description';

/** The fields of an entry row the sort reads. */
export interface JournalSortRow {
    EffectiveDate: unknown;
    BatchPostingDate: unknown;
    Debit: number;
    Credit: number;
    EntryNumber: string;
}

/**
 * Entry rows sorted by one column. Dates sort by day, amounts by value, text without regard to case
 * and with numbers in number order (JE-9 before JE-10). An entry with no date sorts last whichever
 * way the column runs. Ties keep their incoming order. Returns a new array.
 */
export function SortJournalEntryRows<T extends JournalSortRow>(
    rows: readonly T[],
    key: JournalSortKey,
    descending: boolean,
    batchOf: (row: T) => string,
    descriptionOf: (row: T) => string,
): T[] {
    const day = (value: unknown): string => {
        if (!value) return '';
        if (value instanceof Date) return Number.isNaN(value.getTime()) ? '' : value.toISOString().slice(0, 10);
        return String(value).slice(0, 10);
    };
    const text = new Intl.Collator('en', { numeric: true, sensitivity: 'base' });
    const compare = (a: T, b: T): number => {
        switch (key) {
            case 'debit': return a.Debit - b.Debit;
            case 'credit': return a.Credit - b.Credit;
            case 'net': return a.Debit - a.Credit - (b.Debit - b.Credit);
            case 'batch': return text.compare(batchOf(a), batchOf(b));
            case 'entry': return text.compare(a.EntryNumber, b.EntryNumber);
            case 'description': return text.compare(descriptionOf(a), descriptionOf(b));
            default: {
                const [x, y] = key === 'effective' ? [day(a.EffectiveDate), day(b.EffectiveDate)] : [day(a.BatchPostingDate), day(b.BatchPostingDate)];
                // No date sorts last in both directions: undo the flip the caller applies.
                if (!x || !y) return x === y ? 0 : (!x ? 1 : -1) * (descending ? -1 : 1);
                return x < y ? -1 : x > y ? 1 : 0;
            }
        }
    };
    return rows
        .map((row, index) => ({ row, index }))
        .sort((a, b) => (descending ? -1 : 1) * compare(a.row, b.row) || a.index - b.index)
        .map((entry) => entry.row);
}
