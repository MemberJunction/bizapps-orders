import { afterEach, describe, expect, it, vi } from 'vitest';
import { RunView } from '@memberjunction/core';
import { RegisterOrderLineEditVeto } from '@mj-biz-apps/orders-entities';
import { OrderLineEntityServer } from '../OrderLineEntityServer.js';

/**
 * A LINE'S WORDING IS NOT WHAT WAS SOLD (bc-aidp-next-golive#526).
 *
 * The deal lock refuses order-line edits while the deal is closed. The internal note and the invoice
 * text are wording: nothing booked is derived from them, and invoice text is often settled after the
 * close. A save that changes only those two passes the lock, on a confirmed order too.
 *
 * Orders keeps its own rule beside that: on an order billed in one installment the line's invoice
 * text is what the invoice prints, so it stops changing once that installment is issued.
 *
 * The entity is held with `Object.create`, as the sibling veto tests do; the dirty-field list and the
 * schedule read are the inputs and are the only things supplied.
 */

const ORDER = 'c5261111-0000-4000-8000-000000000001';
const FROZEN = 'This deal is closed. Set the status back to Open before changing what was sold.';

type Dirty = { Name: string; Dirty: boolean; OldValue?: unknown };
type Result = { Success: boolean; Errors: Array<{ Source?: string; Message?: string }> };

afterEach(() => {
    RegisterOrderLineEditVeto(null);
    vi.restoreAllMocks();
});

function line(dirty: Dirty[], saved = true) {
    const entity = Object.create(OrderLineEntityServer.prototype) as OrderLineEntityServer & {
        refuseVetoedEdit(result: unknown, kind: string): Promise<void>;
        refuseInvoiceTextOfIssuedInvoice(result: unknown): Promise<void>;
    };
    for (const [k, v] of Object.entries({
        OrderHeaderID: ORDER,
        ID: 'c5261111-0000-4000-8000-000000000002',
        IsSaved: saved,
        BypassExternalEditVeto: false,
        ContextCurrentUser: { ID: 'user-1' },
        ProviderToUse: {},
        InvoiceText: 'New wording',
        Fields: dirty,
    })) {
        Object.defineProperty(entity, k, { value: v, writable: true });
    }
    // Never reached by a wording-only save; a status is supplied so any other path is still judged.
    Object.defineProperty(entity, 'storedOrderStatus', { value: async () => 'Confirmed', writable: true });
    return entity;
}

async function askLock(dirty: Dirty[], kind = 'update') {
    let asked = 0;
    RegisterOrderLineEditVeto({
        MayEdit: async () => {
            asked++;
            return FROZEN;
        },
    });
    const r: Result = { Success: true, Errors: [] };
    await line(dirty).refuseVetoedEdit(r, kind);
    return { refused: !r.Success, asked };
}

const NOTE: Dirty = { Name: 'Description', Dirty: true, OldValue: 'Old note' };
const TEXT: Dirty = { Name: 'InvoiceText', Dirty: true, OldValue: 'Old wording' };

describe('rewording a line on the confirmed order of a closed deal', () => {
    it('allows a change to the invoice text alone, without asking the lock', async () => {
        const out = await askLock([TEXT]);
        expect(out.refused).toBe(false);
        expect(out.asked).toBe(0);
    });

    it('allows a change to the internal note alone', async () => {
        const out = await askLock([NOTE]);
        expect(out.refused).toBe(false);
        expect(out.asked).toBe(0);
    });

    it('allows both together, and a value that was already set may change or be cleared', async () => {
        const out = await askLock([NOTE, TEXT]);
        expect(out.refused).toBe(false);
        expect(out.asked).toBe(0);
    });

    it('ignores fields that are not dirty', async () => {
        const out = await askLock([TEXT, { Name: 'Quantity', Dirty: false, OldValue: 1 }]);
        expect(out.refused).toBe(false);
        expect(out.asked).toBe(0);
    });
});

describe('the lock still covers what was sold', () => {
    it.each(['Quantity', 'UnitPrice', 'ProductID', 'DimensionValueID', 'PriceOverrideReason', 'CoverageOverlapReason'])(
        'refuses a save that rewords the line and also changes %s',
        async (name) => {
            const out = await askLock([TEXT, { Name: name, Dirty: true, OldValue: 'before' }]);
            expect(out.refused).toBe(true);
            expect(out.asked).toBe(1);
        },
    );

    it('refuses a save with nothing dirty: no change is no claim on the exemption', async () => {
        const out = await askLock([{ Name: 'InvoiceText', Dirty: false }]);
        expect(out.refused).toBe(true);
        expect(out.asked).toBe(1);
    });

    it('refuses a new line that carries only wording: adding a product is not rewording one', async () => {
        const out = await askLock([TEXT], 'create');
        expect(out.refused).toBe(true);
        expect(out.asked).toBe(1);
    });
});

describe("invoice text the customer's invoice was printed from", () => {
    function schedule(rows: Array<{ Status: string; DocumentNumber: string | null }> | null) {
        return vi.spyOn(RunView.prototype, 'RunView').mockResolvedValue(
            (rows ? { Success: true, Results: rows } : { Success: false, ErrorMessage: 'timeout', Results: [] }) as never,
        );
    }

    async function check(dirty: Dirty[], saved = true): Promise<Result> {
        const r: Result = { Success: true, Errors: [] };
        await line(dirty, saved).refuseInvoiceTextOfIssuedInvoice(r);
        return r;
    }

    it('may change while the order’s one installment is still Scheduled', async () => {
        schedule([{ Status: 'Scheduled', DocumentNumber: null }]);
        expect((await check([TEXT])).Success).toBe(true);
    });

    it.each(['Invoiced', 'Paid', 'WrittenOff'])('is refused once that installment is %s, naming the document', async (status) => {
        schedule([{ Status: status, DocumentNumber: 'INV-000123' }]);
        const r = await check([TEXT]);
        expect(r.Success).toBe(false);
        expect(r.Errors[0].Source).toBe('InvoiceText');
        expect(r.Errors[0].Message).toContain('INV-000123');
    });

    it('may change on an order with several installments: the line’s text is not what they print', async () => {
        schedule([
            { Status: 'Invoiced', DocumentNumber: 'INV-000123' },
            { Status: 'Scheduled', DocumentNumber: null },
        ]);
        expect((await check([TEXT])).Success).toBe(true);
    });

    it('may change on an order with no schedule rows', async () => {
        schedule([]);
        expect((await check([TEXT])).Success).toBe(true);
    });

    it('reads only installments that are not canceled', async () => {
        const read = schedule([{ Status: 'Scheduled', DocumentNumber: null }]);
        await check([TEXT]);
        const params = read.mock.calls[0][0] as { ExtraFilter: string };
        expect(params.ExtraFilter).toContain(`OrderHeaderID='${ORDER}'`);
        expect(params.ExtraFilter).toContain("Status<>'Canceled'");
    });

    it('is refused when the schedule cannot be read', async () => {
        schedule(null);
        const r = await check([TEXT]);
        expect(r.Success).toBe(false);
        expect(r.Errors[0].Message).toContain('could not be read');
    });

    it('does not read the schedule for the internal note, which no invoice prints', async () => {
        const read = schedule([{ Status: 'Invoiced', DocumentNumber: 'INV-000123' }]);
        expect((await check([NOTE])).Success).toBe(true);
        expect(read).not.toHaveBeenCalled();
    });

    it('does not apply to a line that is not saved yet', async () => {
        const read = schedule([{ Status: 'Invoiced', DocumentNumber: 'INV-000123' }]);
        expect((await check([TEXT], false)).Success).toBe(true);
        expect(read).not.toHaveBeenCalled();
    });
});
