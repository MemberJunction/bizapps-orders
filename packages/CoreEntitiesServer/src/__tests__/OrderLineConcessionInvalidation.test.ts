/**
 * Auto-invalidation of stale Pending/Approved Price or Scope concessions when an unconfirmed
 * order line's price, quantity, discount, or product changes (golive #511).
 *
 * Whether the concession grows larger, shrinks, or is eliminated back to list price, the prior
 * concession is marked Withdrawn (preserving audit history and closing its open tasks) so a fresh
 * approval is required whenever a concession still remains.
 */
import { afterEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    orderStatus: 'Draft' as string,
    concessionRows: [] as Array<{ ID: string; DeliveryForm: string; ComputedValue: number }>,
    currentConcession: null as { Form: 'Price' | 'Scope'; Valuation: { Value: number; Percent: number | null } } | null,
    withdrawnIDs: [] as Array<{ ID: string; Status: string; WithdrawnByLineEdit: boolean }>,
}));

vi.mock('../ConcessionGate.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../ConcessionGate.js')>()),
    HeldManualDiscounts: vi.fn(async () => new Map<string, number>()),
    LinePriceConcessionFor: vi.fn(async () => mocks.currentConcession),
}));

import { OrderLineEntityServer } from '../OrderLineEntityServer.js';

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const LINE_ID = '22222222-2222-4222-8222-222222222222';
const PRODUCT_ID = '33333333-3333-4333-8333-333333333333';
const CONC_ID = '44444444-4444-4444-8444-444444444444';

function makeLine(dirtyFields: string[], opts: { isSaved?: boolean; journalEntryID?: string | null } = {}) {
    const dirty = new Set(dirtyFields);
    const provider = {
        RunView: vi.fn(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                return { Success: true, Results: [{ ID: ORDER_ID, Status: mocks.orderStatus }] };
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Order Concessions') {
                return { Success: true, Results: mocks.concessionRows };
            }
            return { Success: true, Results: [] };
        }),
        GetEntityObject: vi.fn(async () => {
            const rec = {
                ID: '',
                Status: 'Approved',
                WithdrawnByLineEdit: false,
                Load: vi.fn(async (id: string) => {
                    rec.ID = id;
                    return true;
                }),
                Save: vi.fn(async () => {
                    mocks.withdrawnIDs.push({
                        ID: rec.ID,
                        Status: rec.Status,
                        WithdrawnByLineEdit: rec.WithdrawnByLineEdit,
                    });
                    return true;
                }),
            };
            return rec;
        }),
    };

    const line = Object.create(OrderLineEntityServer.prototype) as OrderLineEntityServer & {
        invalidateStaleLineConcessions(): Promise<void>;
    };
    for (const [k, v] of Object.entries({
        ID: LINE_ID,
        OrderHeaderID: ORDER_ID,
        LineNumber: 2,
        ProductID: PRODUCT_ID,
        Quantity: 1,
        UnitPrice: 90000,
        ProductPriceID: null,
        DiscountPct: 0,
        DiscountAmount: 0,
        ParentOrderLineID: null,
        ReversesOrderLineID: null,
        RenewsSubscriptionID: null,
        JournalEntryID: opts.journalEntryID ?? null,
        IsSaved: opts.isSaved ?? true,
        ContextCurrentUser: { ID: 'u-1' },
        ProviderToUse: provider,
        FieldIsDirty: (...names: string[]) => names.some((n) => dirty.has(n)),
    })) {
        Object.defineProperty(line, k, { value: v, writable: true });
    }
    return line;
}

afterEach(() => {
    mocks.orderStatus = 'Draft';
    mocks.concessionRows = [];
    mocks.currentConcession = null;
    mocks.withdrawnIDs = [];
    vi.clearAllMocks();
});

describe('OrderLineEntityServer — auto-invalidate stale concessions on price edit (golive #511)', () => {
    it('withdraws an approved concession when the concession becomes larger', async () => {
        mocks.concessionRows = [{ ID: CONC_ID, DeliveryForm: 'Price', ComputedValue: 30000 }];
        mocks.currentConcession = { Form: 'Price', Valuation: { Value: 40000, Percent: 0.33 } };
        const line = makeLine(['UnitPrice']);

        await line.invalidateStaleLineConcessions();
        expect(mocks.withdrawnIDs).toEqual([{ ID: CONC_ID, Status: 'Withdrawn', WithdrawnByLineEdit: true }]);
    });

    it('withdraws an approved concession when the concession is reduced (requiring fresh approval)', async () => {
        mocks.concessionRows = [{ ID: CONC_ID, DeliveryForm: 'Price', ComputedValue: 30000 }];
        mocks.currentConcession = { Form: 'Price', Valuation: { Value: 10000, Percent: 0.08 } };
        const line = makeLine(['UnitPrice']);

        await line.invalidateStaleLineConcessions();
        expect(mocks.withdrawnIDs).toEqual([{ ID: CONC_ID, Status: 'Withdrawn', WithdrawnByLineEdit: true }]);
    });

    it('withdraws an approved concession when the concession is eliminated (back to list price)', async () => {
        mocks.concessionRows = [{ ID: CONC_ID, DeliveryForm: 'Price', ComputedValue: 30000 }];
        mocks.currentConcession = null;
        const line = makeLine(['UnitPrice']);

        await line.invalidateStaleLineConcessions();
        expect(mocks.withdrawnIDs).toEqual([{ ID: CONC_ID, Status: 'Withdrawn', WithdrawnByLineEdit: true }]);
    });

    it('keeps a matching concession intact when the concession amount and form did not change', async () => {
        mocks.concessionRows = [{ ID: CONC_ID, DeliveryForm: 'Price', ComputedValue: 30000 }];
        mocks.currentConcession = { Form: 'Price', Valuation: { Value: 30000, Percent: 0.25 } };
        const line = makeLine(['UnitPrice']);

        await line.invalidateStaleLineConcessions();
        expect(mocks.withdrawnIDs).toEqual([]);
    });

    it('does not touch concessions on a confirmed order', async () => {
        mocks.orderStatus = 'Confirmed';
        mocks.concessionRows = [{ ID: CONC_ID, DeliveryForm: 'Price', ComputedValue: 30000 }];
        mocks.currentConcession = null;
        const line = makeLine(['UnitPrice']);

        await line.invalidateStaleLineConcessions();
        expect(mocks.withdrawnIDs).toEqual([]);
    });
});
