// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import type { mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';
import { MJOOrderLinesEditorComponent } from '../order-lines-editor.component';

/**
 * bc-aidp-next-golive#526: the internal note and the invoice text stay editable on a confirmed
 * order. The order form turns the editor's `EditMode` off once money is locked and passes its own
 * Edit toggle as `TextEditMode`.
 */

type Row = { Status: string };

function editor(state: { EditMode: boolean; TextEditMode?: boolean; Instalments?: Row[] }): MJOOrderLinesEditorComponent {
    const c = Object.create(MJOOrderLinesEditorComponent.prototype) as MJOOrderLinesEditorComponent;
    Object.assign(c as object, { TextEditMode: false, Instalments: null, ...state });
    return c;
}

const line = () => ({ ID: 'l1', Description: 'Old note', InvoiceText: 'Old wording' }) as unknown as mjBizAppsOrdersOrderLineEntity;

function typed(text: string): Event {
    const area = document.createElement('textarea');
    area.value = text;
    return { target: area } as unknown as Event;
}

describe('line wording on a confirmed order', () => {
    it('writes the internal note and the invoice text when only TextEditMode is on', () => {
        const l = line();
        const c = editor({ EditMode: false, TextEditMode: true });
        expect(c.CanEditText).toBe(true);
        c.SetDescription(l, typed('New note'));
        c.SetInvoiceText(l, typed('New wording'));
        expect(l.Description).toBe('New note');
        expect(l.InvoiceText).toBe('New wording');
    });

    it('writes neither when both modes are off', () => {
        const l = line();
        const c = editor({ EditMode: false });
        expect(c.CanEditText).toBe(false);
        c.TypeDescription(l, typed('New note'));
        c.TypeInvoiceText(l, typed('New wording'));
        expect(l.Description).toBe('Old note');
        expect(l.InvoiceText).toBe('Old wording');
    });

    it('still writes both on a draft, where EditMode alone is on', () => {
        const l = line();
        const c = editor({ EditMode: true });
        c.SetDescription(l, typed('New note'));
        c.SetInvoiceText(l, typed('New wording'));
        expect(l.Description).toBe('New note');
        expect(l.InvoiceText).toBe('New wording');
    });
});

describe('invoice text once the order is invoiced', () => {
    it.each(['Invoiced', 'Paid', 'WrittenOff'])('is locked when the one installment is %s, and the note is not', (status) => {
        const l = line();
        const c = editor({ EditMode: false, TextEditMode: true, Instalments: [{ Status: status }] });
        expect(c.InvoiceTextLocked).toBe(true);
        expect(c.InvoiceTextLockedReason).toBe('This order has been invoiced, so its invoice text cannot change.');
        c.SetInvoiceText(l, typed('New wording'));
        c.SetDescription(l, typed('New note'));
        expect(l.InvoiceText).toBe('Old wording');
        expect(l.Description).toBe('New note');
    });

    it('is open while the one installment is Scheduled, ignoring canceled rows', () => {
        const c = editor({ EditMode: false, TextEditMode: true, Instalments: [{ Status: 'Canceled' }, { Status: 'Scheduled' }] });
        expect(c.InvoiceTextLocked).toBe(false);
        expect(c.InvoiceTextLockedReason).toBeNull();
    });

    it('keeps the payment-schedule reason when the order has several installments', () => {
        const c = editor({ EditMode: true, Instalments: [{ Status: 'Invoiced' }, { Status: 'Scheduled' }] });
        expect(c.InvoiceTextLocked).toBe(true);
        expect(c.InvoiceTextLockedReason).toContain('Edit it on the payment schedule.');
    });
});

describe('the templates', () => {
    const read = (name: string): string => readFileSync(resolve(__dirname, '..', name), 'utf8');

    it('show the two boxes by CanEditText and lock the invoice text by InvoiceTextLocked', () => {
        const html = read('order-lines-editor.component.html');
        const boxes = html.slice(html.indexOf('@if (CanEditText)'), html.indexOf('data-testid="order-line-invoice-text"'));
        expect(boxes).toContain('data-testid="order-line-description"');
        expect(boxes).toContain('[disabled]="InvoiceTextLocked"');
        expect(boxes).toContain('[attr.title]="InvoiceTextLockedReason"');
    });

    it('pass the order form’s Edit toggle as TextEditMode and keep money on ComposeMode', () => {
        const html = read('order-header-form.component.html');
        const tag = html.slice(html.indexOf('<mjo-order-lines-editor'), html.indexOf('</mjo-order-lines-editor>'));
        expect(tag).toContain('[EditMode]="ComposeMode"');
        expect(tag).toContain('[TextEditMode]="EditMode"');
    });
});
