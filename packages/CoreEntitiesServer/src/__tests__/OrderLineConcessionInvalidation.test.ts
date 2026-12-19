/**
 * Withdrawing a Price or Scope concession that an edit to its draft line has put out of date (golive #511).
 *
 * Three parts: which concessions an edit puts out of date (`FindOutdatedLineConcessions`), a line saved on its own
 * (`OrderLineEntityServer.Save`), and an order saved with its lines (`OrderEntityServer.savePendingLines`).
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { NoApplicablePriceRuleError, RevenueBandRequiredError } from '@mj-biz-apps/orders-entities';

interface ConcessionRow {
    ID: string;
    OrderLineID: string;
    DeliveryForm: string;
    ComputedValue: number;
}

const mocks = vi.hoisted(() => ({
    /** What the line gives away now: a concession, null for none, or an error the pricing throws. */
    current: null as { Form: 'Price' | 'Scope'; Valuation: { Value: number; Percent: number | null } } | Error | null,
    held: new Map<string, number>(),
    saleApproval: new Set<string>(),
    log: [] as string[],
}));

vi.mock('../ConcessionGate.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../ConcessionGate.js')>()),
    HeldManualDiscounts: vi.fn(async () => mocks.held),
    LinePriceConcessionFor: vi.fn(async () => {
        mocks.log.push('measure');
        if (mocks.current instanceof Error) throw mocks.current;
        return mocks.current;
    }),
    ProductsRequiringSaleApproval: vi.fn(async () => mocks.saleApproval),
}));

const { LinePriceConcessionFor } = await import('../ConcessionGate.js');
const { AsEditedLine, FindOutdatedLineConcessions } = await import('../LineConcessionWithdrawal.js');
const { OrderLineEntityServer } = await import('../OrderLineEntityServer.js');
const { OrderEntityServer } = await import('../OrderEntityServer.js');

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const LINE_ID = '22222222-2222-4222-8222-222222222222';
const PRODUCT_ID = '33333333-3333-4333-8333-333333333333';
const CONC_ID = '44444444-4444-4444-8444-444444444444';
const USER = { ID: 'u-1' } as unknown as UserInfo;

const approvedAt = (ComputedValue: number, DeliveryForm = 'Price'): ConcessionRow => ({ ID: CONC_ID, OrderLineID: LINE_ID, DeliveryForm, ComputedValue });
const givesAway = (Value: number, Form: 'Price' | 'Scope' = 'Price') => ({ Form, Valuation: { Value, Percent: null } });

/** A provider holding the line's concessions, logging each withdrawal and transaction step. */
function providerWith(concessions: ConcessionRow[], opts: { readFails?: boolean; withdrawalFails?: boolean } = {}) {
    const withdrawn: { ID: string; Status: string; Reason: string | null }[] = [];
    const scope = {
        Commit: vi.fn(async () => void mocks.log.push('commit')),
        Rollback: vi.fn(async () => void mocks.log.push('rollback')),
    };
    const provider = {
        RunView: vi.fn(async (params: { EntityName: string }) => {
            if (params.EntityName !== 'MJ_BizApps_Orders: Order Concessions') return { Success: true, Results: [] };
            return opts.readFails ? { Success: false, ErrorMessage: 'timeout', Results: [] } : { Success: true, Results: concessions };
        }),
        GetEntityObject: vi.fn(async () => {
            const row = {
                ID: '',
                Status: 'Approved',
                LineEditWithdrawalReason: null as string | null,
                LatestResult: { CompleteMessage: 'the task could not be closed' },
                Load: async (id: string) => {
                    row.ID = id;
                    return true;
                },
                Save: async () => {
                    if (opts.withdrawalFails) return false;
                    mocks.log.push('withdraw');
                    withdrawn.push({ ID: row.ID, Status: row.Status, Reason: row.LineEditWithdrawalReason });
                    return true;
                },
            };
            return row;
        }),
        BeginEntityTransaction: vi.fn(async () => {
            mocks.log.push('begin');
            return scope;
        }),
    };
    return { provider, withdrawn, scope };
}

const WITHDRAWN = {
    ID: CONC_ID,
    Status: 'Withdrawn',
    Reason: 'Withdrawn because line 2 was edited: it now gives away $40,000.00, more than the $30,000.00 this concession covers.',
};

const LINE_VALUES = {
    ID: LINE_ID,
    LineNumber: 2,
    ProductID: PRODUCT_ID as string | null,
    Quantity: 1,
    UnitPrice: 90000,
    ExtendedAmount: null as number | null,
    ProductPriceID: null,
    DiscountPct: 0,
    DiscountAmount: 0,
    RenewsSubscriptionID: null as string | null,
};

beforeEach(() => {
    mocks.current = null;
    mocks.held = new Map();
    mocks.saleApproval = new Set();
    mocks.log = [];
});
afterEach(() => {
    vi.restoreAllMocks();
    vi.mocked(LinePriceConcessionFor).mockClear();
});

describe('FindOutdatedLineConcessions', () => {
    async function reasonFor(row: ConcessionRow, line: Partial<typeof LINE_VALUES> = {}): Promise<string | null> {
        const { provider } = providerWith([row]);
        const found = await FindOutdatedLineConcessions(
            ORDER_ID,
            [AsEditedLine({ ...LINE_VALUES, ...line })],
            provider as unknown as IMetadataProvider,
            USER,
        );
        return found[0]?.Reason ?? null;
    }
    const outdated = async (...args: Parameters<typeof reasonFor>) => (await reasonFor(...args)) !== null;

    it.each([
        ['gives away more', approvedAt(30000), givesAway(40000), true],
        ['gives away less', approvedAt(30000), givesAway(10000), true],
        ['gives away a cent less', approvedAt(30000), givesAway(29999.99), true],
        ['gives away the same', approvedAt(30000), givesAway(30000), false],
        ['gives nothing away any more', approvedAt(30000), null, true],
        ['is now given away whole, approved as a price', approvedAt(30000), givesAway(30000, 'Scope'), true],
        ['is charged again, approved as given away', approvedAt(120000, 'Scope'), givesAway(10000), true],
    ])('a line that %s', async (_label, row, current, expected) => {
        mocks.current = current;
        expect(await outdated(row)).toBe(expected);
    });

    it.each([
        ['gives away more', givesAway(40000), 'it now gives away $40,000.00, more than the $30,000.00 this concession covers'],
        ['gives away less', givesAway(10000), 'it now gives away $10,000.00, less than the $30,000.00 this concession covers'],
        ['changes form', givesAway(90000, 'Scope'), 'what it gives away is now a Scope concession, not a Price one'],
        ['gives nothing away', null, 'it no longer gives anything away'],
        ['cannot be priced', new RevenueBandRequiredError(PRODUCT_ID, ['Small', 'Large']), 'no price applies to it now, so what it gives away cannot be measured'],
    ])('says why when the line %s', async (_label, current, why) => {
        mocks.current = current;
        expect(await reasonFor(approvedAt(30000))).toBe(`Withdrawn because line 2 was edited: ${why}.`);
    });

    it('counts a manual discount held for approval', async () => {
        mocks.held = new Map([[LINE_ID, 5000]]);
        mocks.current = givesAway(35000);
        expect(await outdated(approvedAt(30000))).toBe(true);
        expect(vi.mocked(LinePriceConcessionFor).mock.calls[0][0]).toMatchObject({ HeldDiscount: 5000, PriceStated: true });
    });

    it.each([
        ['needs a revenue band', new RevenueBandRequiredError(PRODUCT_ID, ['Small', 'Large'])],
        ['has no price rule that applies', new NoApplicablePriceRuleError(PRODUCT_ID, 'No rule applies.', [])],
    ])('withdraws when the line %s, so its concession cannot be measured', async (_label, error) => {
        mocks.current = error;
        expect(await outdated(approvedAt(30000))).toBe(true);
    });

    it('throws when the line could not be measured for any other reason', async () => {
        mocks.current = new Error('Timeout: the request failed to complete');
        await expect(outdated(approvedAt(30000))).rejects.toThrow(/Timeout/);
    });

    it('throws when the concessions cannot be read', async () => {
        const { provider } = providerWith([], { readFails: true });
        await expect(
            FindOutdatedLineConcessions(ORDER_ID, [AsEditedLine(LINE_VALUES)], provider as unknown as IMetadataProvider, USER),
        ).rejects.toThrow(/timeout/);
    });

    describe('on a product that always needs approval, with nothing given away', () => {
        beforeEach(() => {
            mocks.saleApproval = new Set([PRODUCT_ID]);
        });

        it('keeps an approval of the sale at the same price', async () => {
            expect(await outdated(approvedAt(90000))).toBe(false);
        });

        it('withdraws it when the sale shrinks', async () => {
            expect(await reasonFor(approvedAt(90000), { UnitPrice: 80000 })).toContain('its sale is now worth $80,000.00, less than the $90,000.00');
        });

        it('withdraws it when the sale grows', async () => {
            expect(await reasonFor(approvedAt(90000), { UnitPrice: 95000 })).toContain('its sale is now worth $95,000.00, more than the $90,000.00');
        });

        it('accepts either form', async () => {
            expect(await outdated(approvedAt(90000, 'Scope'))).toBe(false);
        });

        it('does not apply to a renewal, whose sale was approved when first sold', async () => {
            expect(await outdated(approvedAt(90000), { RenewsSubscriptionID: PRODUCT_ID })).toBe(true);
        });
    });
});

interface SavableLine {
    Save(): Promise<boolean>;
    ConcessionsCheckedByOrder: boolean;
    RegisterResultHistoryEntry: ReturnType<typeof vi.fn>;
}

describe('a line saved on its own', () => {
    function editedLine(
        provider: unknown,
        opts: { dirty?: string[]; orderStatus?: string; journalEntryID?: string | null; rowSaves?: boolean } = {},
    ): SavableLine {
        const dirty = new Set(opts.dirty ?? ['UnitPrice']);
        const line = Object.create(OrderLineEntityServer.prototype) as SavableLine;
        for (const [k, v] of Object.entries({
            ...LINE_VALUES,
            OrderHeaderID: ORDER_ID,
            JournalEntryID: opts.journalEntryID ?? null,
            IsSaved: true,
            ContextCurrentUser: USER,
            ProviderToUse: provider,
            Fields: [],
            ConcessionsCheckedByOrder: false,
            FieldIsDirty: (...names: string[]) => names.some((n) => dirty.has(n)),
            PrepareForSave: async () => undefined,
            storedOrderStatus: async () => opts.orderStatus ?? 'Draft',
            persistExtension: async () => undefined,
            RegisterResultHistoryEntry: vi.fn(),
        })) {
            Object.defineProperty(line, k, { value: v, writable: true });
        }
        vi.spyOn(Object.getPrototypeOf(OrderLineEntityServer.prototype) as { Save(): Promise<boolean> }, 'Save').mockImplementation(async () => {
            mocks.log.push('save-line');
            return opts.rowSaves ?? true;
        });
        return line;
    }

    it('withdraws an outdated concession and writes the line in one transaction', async () => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = givesAway(40000);

        expect(await editedLine(provider).Save()).toBe(true);
        expect(withdrawn).toEqual([WITHDRAWN]);
        expect(mocks.log).toEqual(['measure', 'begin', 'withdraw', 'save-line', 'commit']);
    });

    it('keeps the approval when the line gives away the same', async () => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = givesAway(30000);

        expect(await editedLine(provider).Save()).toBe(true);
        expect(withdrawn).toEqual([]);
        expect(mocks.log).toEqual(['measure', 'save-line']);
    });

    it('fails the save and withdraws nothing when the line cannot be measured', async () => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = new Error('Timeout: the request failed to complete');
        const line = editedLine(provider);

        expect(await line.Save()).toBe(false);
        expect(withdrawn).toEqual([]);
        expect(mocks.log).not.toContain('save-line');
        expect(line.RegisterResultHistoryEntry).toHaveBeenCalledWith(
            expect.objectContaining({ Success: false, Message: expect.stringContaining('Timeout') }),
        );
    });

    it('puts the withdrawal back when the line is refused', async () => {
        const { provider, scope } = providerWith([approvedAt(30000)]);
        mocks.current = givesAway(40000);

        expect(await editedLine(provider, { rowSaves: false }).Save()).toBe(false);
        expect(scope.Rollback).toHaveBeenCalledTimes(1);
        expect(scope.Commit).not.toHaveBeenCalled();
    });

    it('does not write the line when the withdrawal is refused', async () => {
        const { provider, scope } = providerWith([approvedAt(30000)], { withdrawalFails: true });
        mocks.current = givesAway(40000);
        const line = editedLine(provider);

        expect(await line.Save()).toBe(false);
        expect(mocks.log).not.toContain('save-line');
        expect(scope.Rollback).toHaveBeenCalledTimes(1);
        expect(line.RegisterResultHistoryEntry).toHaveBeenCalledWith(
            expect.objectContaining({ Message: expect.stringMatching(/line 2 .*could not be withdrawn: the task could not be closed/) }),
        );
    });

    it.each([
        ['the order is confirmed', { orderStatus: 'Confirmed' }],
        ['the line is booked', { journalEntryID: CONC_ID }],
        ['the edit leaves the price alone', { dirty: ['Notes'] }],
    ])('checks nothing when %s', async (_label, opts) => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);

        expect(await editedLine(provider, opts).Save()).toBe(true);
        expect(withdrawn).toEqual([]);
        expect(mocks.log).toEqual(['save-line']);
    });

    it('leaves the check to the order when the order is saving it', async () => {
        const { provider } = providerWith([approvedAt(30000)]);
        const line = editedLine(provider);
        line.ConcessionsCheckedByOrder = true;

        expect(await line.Save()).toBe(true);
        expect(mocks.log).toEqual(['save-line']);
    });
});

describe('an order saved with its lines', () => {
    interface FakeLeg {
        ConcessionsCheckedByOrder?: boolean;
        ISAParent: FakeLeg | null;
    }

    function orderSaving(provider: unknown, opts: { booking?: boolean; status?: string; dirty?: string[]; applications?: object[] } = {}) {
        const dirty = new Set(opts.dirty ?? ['Quantity']);
        // An event line is saved through its own entity, whose parent leg is the OrderLine row.
        const parentLeg: FakeLeg = { ISAParent: null };
        const flagsDuringSave: (boolean | undefined)[] = [];
        const line = {
            ...LINE_VALUES,
            IsSaved: true,
            JournalEntryID: null,
            ISAParent: parentLeg,
            GetFieldByName: (name: string) => ({ Dirty: dirty.has(name) }),
            Save: async () => {
                mocks.log.push('save-line');
                flagsDuringSave.push((line as FakeLeg).ConcessionsCheckedByOrder, parentLeg.ConcessionsCheckedByOrder);
                dirty.clear(); // as a real save does
                return true;
            },
        };
        const order = Object.create(OrderEntityServer.prototype) as { savePendingLines(): Promise<void> };
        const logs = (name: string) => async () => void mocks.log.push(name);
        for (const [k, v] of Object.entries({
            ID: ORDER_ID,
            Status: opts.status ?? 'Draft',
            ContextCurrentUser: USER,
            ProviderToUse: provider,
            MoneyLocked: false,
            bookingInFlight: opts.booking ?? false,
            _pendingPromotions: { Applications: opts.applications ?? [] },
            _pendingCharges: [],
            Lines: { Items: [line] },
            saveTaxReasons: async () => undefined,
            stampLineDimensions: async () => undefined,
            deletePromotionRecords: async () => undefined,
            deleteTaxRecords: async () => undefined,
            writePromotionRecords: logs('write-discounts'),
            writeChargeRecords: logs('write-charges'),
        })) {
            Object.defineProperty(order, k, { value: v, writable: true });
        }
        return { order, line: line as FakeLeg, parentLeg, flagsDuringSave };
    }

    it('checks the concessions once the held discount rows are written', async () => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = givesAway(40000);

        await orderSaving(provider, { dirty: ['DiscountAmount'] }).order.savePendingLines();
        expect(withdrawn).toEqual([WITHDRAWN]);
        expect(mocks.log).toEqual(['save-line', 'write-discounts', 'write-charges', 'measure', 'withdraw']);
    });

    describe('given a manual discount that leaves its DiscountAmount as it was', () => {
        // The pricing pass names a line by its position on the order.
        const manual = { PromotionID: null, OrderLineID: '0', Amount: 100 };
        const save = async (applications: object[], over: object = {}) => {
            const { provider, withdrawn } = providerWith([approvedAt(30000)]);
            mocks.current = givesAway(30100);
            await orderSaving(provider, { dirty: [], applications, ...over }).order.savePendingLines();
            return withdrawn.length;
        };

        it('checks the line', async () => expect(await save([manual])).toBe(1));
        it('checks nothing for a promotion, or a discount on another line', async () => {
            expect(await save([{ ...manual, PromotionID: CONC_ID }])).toBe(0);
            expect(await save([{ ...manual, OrderLineID: '1' }])).toBe(0);
        });
        it('checks nothing while confirming, or once confirmed', async () => {
            expect(await save([manual], { booking: true })).toBe(0);
            expect(await save([manual], { status: 'Confirmed' })).toBe(0);
        });
    });

    it('withdraws nothing while confirming, when the prorated quantities are written', async () => {
        // The header is still stored as Draft at this point, so the write looks like a draft edit. The gate
        // has already passed the order on this approval.
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = givesAway(60000);
        const { order, flagsDuringSave } = orderSaving(provider, { booking: true });

        await order.savePendingLines();
        expect(withdrawn).toEqual([]);
        expect(mocks.log).not.toContain('measure');
        // Without this the line's own save would check it instead.
        expect(flagsDuringSave).toEqual([true, true]);
    });

    it('marks the line and its parent leg only for the length of the save', async () => {
        const { provider } = providerWith([]);
        const { order, line, parentLeg, flagsDuringSave } = orderSaving(provider);

        await order.savePendingLines();
        expect(flagsDuringSave).toEqual([true, true]);
        expect([line.ConcessionsCheckedByOrder, parentLeg.ConcessionsCheckedByOrder]).toEqual([false, false]);
    });

    it.each([
        ['the order is confirmed', { status: 'Confirmed' }],
        ['no line changed value', { dirty: ['Notes'] }],
    ])('reads nothing when %s', async (_label, opts) => {
        const { provider } = providerWith([approvedAt(30000)]);

        await orderSaving(provider, opts).order.savePendingLines();
        expect(provider.RunView).not.toHaveBeenCalled();
    });

    it('fails the order save when a line cannot be measured', async () => {
        const { provider, withdrawn } = providerWith([approvedAt(30000)]);
        mocks.current = new Error('Timeout: the request failed to complete');

        await expect(orderSaving(provider).order.savePendingLines()).rejects.toThrow(/Timeout/);
        expect(withdrawn).toEqual([]);
    });
});
