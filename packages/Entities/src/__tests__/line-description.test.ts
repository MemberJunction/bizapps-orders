import { describe, expect, it } from 'vitest';
import type { mjBizAppsOrdersOrderLineEntity } from '../generated/entities/__mj_BizAppsOrders';
import {
    InvoiceHoldingLineText,
    NormalizeLineDescription,
    ORDER_LINE_DESCRIPTION_MAX_LENGTH,
    ORDER_LINE_INVOICE_TEXT_MAX_LENGTH,
    SetLineDescription,
    SetLineInvoiceText,
} from '../line-description';

/** A line that counts how often Description is assigned, so a no-op is visible. */
function lineWith(description: string | null): { line: mjBizAppsOrdersOrderLineEntity; writes: () => number } {
    let value = description;
    let writes = 0;
    const stub = {
        get Description(): string | null {
            return value;
        },
        set Description(next: string | null) {
            value = next;
            writes += 1;
        },
    };
    return { line: stub as unknown as mjBizAppsOrdersOrderLineEntity, writes: () => writes };
}

describe('order line description', () => {
    it('stores the trimmed text', () => {
        const { line } = lineWith(null);
        SetLineDescription(line, '  Support, November 2026 ');
        expect(line.Description).toBe('Support, November 2026');
    });

    it('stores blank text as no description', () => {
        const { line } = lineWith('Support');
        SetLineDescription(line, '   ');
        expect(line.Description).toBeNull();
    });

    it('does not write when nothing changed', () => {
        const held = lineWith('Support');
        SetLineDescription(held.line, 'Support ');
        expect(held.writes(), 'the same text with a trailing space').toBe(0);
        const empty = lineWith(null);
        SetLineDescription(empty.line, '   ');
        expect(empty.writes(), 'a blank field on a line with no description').toBe(0);
    });

    it('stores one line: a line break or a run of spaces becomes a single space', () => {
        const { line } = lineWith(null);
        SetLineDescription(line, 'Support,\n  November   2026');
        expect(line.Description).toBe('Support, November 2026');
    });

    it('does not truncate: the input enforces the column length', () => {
        const long = 'x'.repeat(ORDER_LINE_DESCRIPTION_MAX_LENGTH + 10);
        expect(NormalizeLineDescription(long)).toBe(long);
    });
});

describe('order line invoice text', () => {
    /** A line that counts how often InvoiceText is assigned, so a no-op is visible. */
    function lineWithText(text: string | null): { line: mjBizAppsOrdersOrderLineEntity; writes: () => number } {
        let value = text;
        let writes = 0;
        const stub = {
            get InvoiceText(): string | null {
                return value;
            },
            set InvoiceText(next: string | null) {
                value = next;
                writes += 1;
            },
        };
        return { line: stub as unknown as mjBizAppsOrdersOrderLineEntity, writes: () => writes };
    }

    it('stores one trimmed line of text, and blank as none', () => {
        const { line } = lineWithText(null);
        SetLineInvoiceText(line, '  Annual support\n plan ');
        expect(line.InvoiceText).toBe('Annual support plan');
        SetLineInvoiceText(line, '   ');
        expect(line.InvoiceText).toBeNull();
    });

    it('does not write when nothing changed', () => {
        const held = lineWithText('Annual support plan');
        SetLineInvoiceText(held.line, 'Annual support plan ');
        expect(held.writes()).toBe(0);
        const empty = lineWithText(null);
        SetLineInvoiceText(empty.line, '');
        expect(empty.writes()).toBe(0);
    });

    it('allows what the column holds', () => {
        expect(ORDER_LINE_INVOICE_TEXT_MAX_LENGTH).toBe(500);
    });
});

describe('the invoice that printed a line’s invoice text', () => {
    const row = (Status: string, DocumentNumber: string | null = null) => ({ Status, DocumentNumber });

    it.each(['Invoiced', 'Paid', 'WrittenOff'])('is the order’s one installment once it is %s', (status) => {
        expect(InvoiceHoldingLineText([row(status, 'INV-000123')])?.DocumentNumber).toBe('INV-000123');
    });

    it('is none while that installment is Scheduled', () => {
        expect(InvoiceHoldingLineText([row('Scheduled')])).toBeNull();
    });

    it('sets canceled installments aside before counting', () => {
        expect(InvoiceHoldingLineText([row('Canceled'), row('Invoiced', 'INV-000123')])?.DocumentNumber).toBe('INV-000123');
        expect(InvoiceHoldingLineText([row('Canceled')])).toBeNull();
    });

    it('is none on an order with several installments, whose documents do not print the line’s text', () => {
        expect(InvoiceHoldingLineText([row('Invoiced', 'INV-000123'), row('Scheduled')])).toBeNull();
    });

    it('is none without a schedule', () => {
        expect(InvoiceHoldingLineText([])).toBeNull();
        expect(InvoiceHoldingLineText(null)).toBeNull();
    });
});
