/**
 * The external-invoicing screens' decisions.
 *
 * ONE OF THESE COSTS MONEY WHEN IT IS WRONG. `CanSend` gates the button that puts an invoice in front
 * of a customer; offering it against a unit already live on the rail — or one whose last send was
 * never confirmed — is how a single billing unit becomes two invoices in somebody's inbox. That is not
 * hypothetical: the server-side version of the same mistake reached the sandbox (design §13.9).
 */
import { describe, expect, it } from 'vitest';
import {
    BilledOnScheduleFromRows,
    CanCancel,
    CanResolveInFlight,
    CanSend,
    DispositionChipClass,
    NothingToBill,
    SendApplies,
    SendDisabledReason,
    SendIsReissue,
    DispositionLabel,
    StateChipClass,
    StateLabel,
    type ExternalInvoiceLike,
    type PaymentExceptionDisposition,
    type SendButtonState,
} from '../external-invoice-view';

const row = (Status: ExternalInvoiceLike['Status'], ExternalStatus: string | null = null): ExternalInvoiceLike => ({ Status, ExternalStatus });

describe('SendIsReissue', () => {
    it('is a first send when nothing ever reached the rail, even after a Failed row', () => {
        expect(SendIsReissue([])).toBe(false);
        expect(SendIsReissue([{ Status: 'Failed', ExternalInvoiceRef: null }])).toBe(false);
    });

    it('is a re-issue once the rail held an invoice for the order: cancelled, or failed after creating one', () => {
        expect(SendIsReissue([{ Status: 'Canceled', ExternalInvoiceRef: '00e0A' }])).toBe(true);
        expect(SendIsReissue([{ Status: 'Failed', ExternalInvoiceRef: '00e0B' }, { Status: 'Failed', ExternalInvoiceRef: null }])).toBe(true);
    });

    it('ignores installment rows: the panel sends only the whole-order unit', () => {
        expect(SendIsReissue([{ Status: 'Canceled', ExternalInvoiceRef: '00e0C', OrderHeaderPaymentScheduleID: 'sched-1' }])).toBe(false);
    });
});

describe('CanSend', () => {
    it('allows a send on a confirmed order with a rail and nothing live', () => {
        expect(CanSend('Confirmed', [], true)).toBe(true);
    });

    it('refuses while a unit is already Sent', () => {
        expect(CanSend('Confirmed', [row('Sent')], true)).toBe(false);
    });

    it('refuses while a unit is in flight — the rail may already hold that invoice', () => {
        expect(CanSend('Confirmed', [row('Sending')], true)).toBe(false);
    });

    it('refuses when ANY unit is live, even beside finished ones', () => {
        expect(CanSend('Confirmed', [row('Canceled'), row('Sent')], true)).toBe(false);
        expect(CanSend('Confirmed', [row('Failed'), row('Sending')], true)).toBe(false);
    });

    it('allows a re-send after a failure or a cancellation', () => {
        expect(CanSend('Confirmed', [row('Failed')], true)).toBe(true);
        expect(CanSend('Confirmed', [row('Canceled')], true)).toBe(true);
    });

    it('refuses on any order that is not confirmed', () => {
        for (const status of ['Draft', 'Quoted', 'Voided', '', null, undefined]) {
            expect(CanSend(status, [], true)).toBe(false);
        }
    });

    it('refuses when no company on the order has a rail', () => {
        expect(CanSend('Confirmed', [], false)).toBe(false);
    });

    it('refuses an order with nothing left to bill, and allows a credit or an unknown balance (#457)', () => {
        expect(CanSend('Confirmed', [], true, false, 0)).toBe(false);
        expect(CanSend('Confirmed', [], true, false, -25)).toBe(true);
        expect(CanSend('Confirmed', [], true, false, 120)).toBe(true);
        expect(CanSend('Confirmed', [], true, false, null)).toBe(true);
    });
});

describe('NothingToBill', () => {
    it('is true only for an exact zero balance', () => {
        expect(NothingToBill(0)).toBe(true);
        expect(NothingToBill(-0)).toBe(true);
        expect(NothingToBill(0.01)).toBe(false);
        expect(NothingToBill(-0.01)).toBe(false);
        expect(NothingToBill(1500)).toBe(false);
    });

    it('treats a credit as something to show, not as nothing to bill', () => {
        expect(NothingToBill(-250)).toBe(false);
    });

    it('does not read a missing balance as zero', () => {
        expect(NothingToBill(null)).toBe(false);
        expect(NothingToBill(undefined)).toBe(false);
    });
});

describe('SendApplies', () => {
    it('applies on any status, so an unconfirmed order still shows the button', () => {
        expect(SendApplies([], true)).toBe(true);
        expect(SendApplies([row('Failed'), row('Canceled')], true)).toBe(true);
    });

    it('does not apply without a rail, on a scheduled order, or with a unit live or in flight', () => {
        expect(SendApplies([], false)).toBe(false);
        expect(SendApplies([], true, true)).toBe(false);
        expect(SendApplies([row('Sent')], true)).toBe(false);
        expect(SendApplies([row('Sending')], true)).toBe(false);
    });

    it('does not apply when the balance is zero: paid in full or free, whatever the status (#457)', () => {
        expect(SendApplies([], true, false, 0)).toBe(false);
        expect(SendApplies([row('Failed')], true, false, 0)).toBe(false);
    });

    it('still applies on a credit balance and when the balance is not known', () => {
        expect(SendApplies([], true, false, -40)).toBe(true);
        expect(SendApplies([], true, false, undefined)).toBe(true);
        expect(SendApplies([], true, false, null)).toBe(true);
    });
});

describe('SendDisabledReason', () => {
    const ready: SendButtonState = { OrderStatus: 'Confirmed', EditMode: false, Dirty: false, Busy: false, Blocked: null };

    it('is enabled on a saved, confirmed order with nothing running and nothing blocking', () => {
        expect(SendDisabledReason(ready)).toBe(false);
    });

    it('waits for confirmation on every other status', () => {
        for (const OrderStatus of ['Draft', 'Quoted', 'Voided', '', null, undefined]) {
            expect(SendDisabledReason({ ...ready, OrderStatus })).toBe('Available once the order is confirmed');
        }
    });

    it('asks for edits to be saved or discarded, in edit mode or with unsaved changes', () => {
        expect(SendDisabledReason({ ...ready, EditMode: true })).toBe('Save or discard your edits first');
        expect(SendDisabledReason({ ...ready, Dirty: true })).toBe('Save or discard your edits first');
    });

    it('says it is working while a rail call runs', () => {
        expect(SendDisabledReason({ ...ready, Busy: true })).toBe('Working…');
    });

    it("repeats the send preview's refusal", () => {
        expect(SendDisabledReason({ ...ready, Blocked: 'The bill-to party has no billing email.' })).toBe('The bill-to party has no billing email.');
    });

    it('names the most fundamental reason first', () => {
        const all: SendButtonState = { OrderStatus: 'Draft', EditMode: true, Dirty: true, Busy: true, Blocked: 'No email.' };
        expect(SendDisabledReason(all)).toBe('Available once the order is confirmed');
        expect(SendDisabledReason({ ...all, OrderStatus: 'Confirmed' })).toBe('Save or discard your edits first');
        expect(SendDisabledReason({ ...all, OrderStatus: 'Confirmed', EditMode: false, Dirty: false })).toBe('Working…');
    });
});

describe('CanCancel', () => {
    it('allows it only for a selected, live invoice', () => {
        expect(CanCancel(row('Sent'), true)).toBe(true);
    });

    it('refuses for anything not live, and for nothing selected', () => {
        expect(CanCancel(null, true)).toBe(false);
        expect(CanCancel(undefined, true)).toBe(false);
        for (const s of ['Sending', 'Failed', 'Canceled'] as const) expect(CanCancel(row(s), true)).toBe(false);
    });

    it('refuses without a rail, whatever is selected', () => {
        expect(CanCancel(row('Sent'), false)).toBe(false);
    });
});

describe('how a row reads', () => {
    it("carries the rail's own status beside Sent, when there is one", () => {
        expect(StateLabel(row('Sent', 'OPEN'))).toBe('Sent · OPEN');
        expect(StateLabel(row('Sent'))).toBe('Sent');
    });

    it('calls an unconfirmed send "in flight", not sent and not failed', () => {
        expect(StateLabel(row('Sending'))).toBe('In flight');
    });

    it('spells cancelled the way the rest of the product does', () => {
        expect(StateLabel(row('Canceled'))).toBe('Cancelled');
    });

    it('styles a failure as danger and a live invoice as success', () => {
        expect(StateChipClass(row('Failed'))).toBe('mjo-chip--error');
        expect(StateChipClass(row('Sent'))).toBe('mjo-chip--success');
        expect(StateChipClass(row('Sending'))).toBe('mjo-chip--info');
        expect(StateChipClass(row('Canceled'))).toBe('mjo-chip--outline');
    });
});

describe('why a payment is waiting', () => {
    it('says what an Unmatched payment actually means — the money is fine, the invoice is ours', () => {
        expect(DispositionLabel('Unmatched')).toBe('No invoice here');
    });

    it('gives every disposition plain words', () => {
        const all: PaymentExceptionDisposition[] = ['Held', 'Unmatched', 'Refused', 'ReversalNeeded'];
        for (const d of all) {
            expect(DispositionLabel(d)).toBeTruthy();
            expect(DispositionLabel(d)).not.toBe(d);
        }
    });

    it('marks only a needed reversal as danger', () => {
        expect(DispositionChipClass('ReversalNeeded')).toBe('mjo-chip--error');
        expect(DispositionChipClass('Held')).toBe('mjo-chip--info');
        expect(DispositionChipClass('Unmatched')).toBe('mjo-chip--outline');
        expect(DispositionChipClass('Refused')).toBe('mjo-chip--outline');
    });
});

describe('the vendor is never named in this module', () => {
    it('keeps the rail a seam — the provider row supplies its own name', async () => {
        const source = await import('node:fs').then((fs) =>
            fs.readFileSync(new URL('../external-invoice-view.ts', import.meta.url), 'utf8'),
        );
        // The file header may cite the design note; no label, class or branch may name a vendor.
        const code = source.split('\n').filter((l) => !l.trimStart().startsWith('*') && !l.trimStart().startsWith('/*')).join('\n');
        expect(code).not.toMatch(/Bill\.?com/i);
    });
});

describe('CanResolveInFlight', () => {
    it('offers the resolution only for a send that was never confirmed', () => {
        expect(CanResolveInFlight({ Status: 'Sending' }, true)).toBe(true);
    });

    it('refuses every settled state — those have their own answers', () => {
        for (const Status of ['Sent', 'Canceled', 'Failed'] as const) {
            expect(CanResolveInFlight({ Status }, true)).toBe(false);
        }
    });

    it('refuses when nothing is selected, or when the company has no rail', () => {
        expect(CanResolveInFlight(null, true)).toBe(false);
        expect(CanResolveInFlight(undefined, true)).toBe(false);
        expect(CanResolveInFlight({ Status: 'Sending' }, false)).toBe(false);
    });
});

describe('CanSend on an order billed in installments', () => {
    // The whole-order Send has no unit to act on when the order bills on a schedule: the server
    // refuses it with "name the instalment". The case that made it visible is an order whose only
    // rail invoice was a CANCELLED instalment — no Sent or Sending row, so every other test passed.
    it('is refused when the order bills on a schedule', () => {
        expect(CanSend('Confirmed', [{ Status: 'Canceled' }], true, true)).toBe(false);
        expect(CanSend('Confirmed', [], true, true)).toBe(false);
    });

    it('is still offered for an order billed as a whole', () => {
        expect(CanSend('Confirmed', [{ Status: 'Canceled' }], true, false)).toBe(true);
        expect(CanSend('Confirmed', [], true)).toBe(true);
    });
});

describe('BilledOnScheduleFromRows', () => {
    it('reads an installment row as proof the order bills on a schedule', () => {
        expect(BilledOnScheduleFromRows([{ Status: 'Canceled', OrderHeaderPaymentScheduleID: 'sched-1' }])).toBe(true);
    });

    it('does not claim the opposite from rows that name no installment', () => {
        // Absence is not proof — a scheduled order that has never been sent has no rail row at all,
        // which is why the panel also asks the schedule table.
        expect(BilledOnScheduleFromRows([{ Status: 'Sent', OrderHeaderPaymentScheduleID: null }])).toBe(false);
        expect(BilledOnScheduleFromRows([])).toBe(false);
    });
});
