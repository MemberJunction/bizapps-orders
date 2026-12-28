import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    deals: [] as Array<{ ID: string; DealStatusTypeID: string | null; ActualCloseDate: Date | string | null }>,
    statuses: [] as Array<{ ID: string; IsWon: boolean | number | null }>,
    failDeals: false,
    failStatuses: false,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogError: vi.fn(),
        RunView: class {
            RunView = vi.fn().mockImplementation((params: { EntityName: string }) => {
                if (params.EntityName === 'MJ_BizApps_Sales: Deals') {
                    if (mocks.failDeals) return Promise.resolve({ Success: false, ErrorMessage: 'db error', Results: [] });
                    return Promise.resolve({ Success: true, Results: mocks.deals });
                }
                if (params.EntityName === 'MJ_BizApps_Sales: Deal Status Types') {
                    if (mocks.failStatuses) return Promise.resolve({ Success: false, ErrorMessage: 'status error', Results: [] });
                    return Promise.resolve({ Success: true, Results: mocks.statuses });
                }
                return Promise.resolve({ Success: true, Results: [] });
            });
        },
    };
});

import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { AlignOrderDateToWonDeal, SalesDealsReadable, WonDealCloseDateForOrder, type OrderDateAlignSubject } from '../WonDealOrderDate.js';

const USER = { ID: 'user-1' } as unknown as UserInfo;
const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const DEAL_1 = '22222222-2222-4222-8222-222222222222';
const DEAL_2 = '33333333-3333-4333-8333-333333333333';
const WON_STATUS = '44444444-4444-4444-8444-444444444444';
const OPEN_STATUS = '55555555-5555-4555-8555-555555555555';

function makeProvider(hasSales = true): IMetadataProvider {
    return {
        EntityByName: (name: string) =>
            hasSales && (name === 'MJ_BizApps_Sales: Deals' || name === 'MJ_BizApps_Sales: Deal Status Types')
                ? { ID: name, Name: name }
                : undefined,
    } as unknown as IMetadataProvider;
}

function makeOrder(overrides?: Partial<OrderDateAlignSubject> & { orderDateDirty?: boolean }): OrderDateAlignSubject {
    const dirty = overrides?.orderDateDirty ?? false;
    return {
        ID: ORDER_ID,
        IsSaved: true,
        OrderDate: new Date('2026-11-02T00:00:00.000Z'),
        GetFieldByName: (name: string) => (name === 'OrderDate' ? { Dirty: dirty } : undefined),
        ...overrides,
    };
}

beforeEach(() => {
    mocks.deals = [];
    mocks.statuses = [];
    mocks.failDeals = false;
    mocks.failStatuses = false;
});

describe('WonDealOrderDate (bc-aidp-next-golive#570)', () => {
    it('returns false / null when Sales entities are not installed', async () => {
        const provider = makeProvider(false);
        expect(SalesDealsReadable(provider)).toBe(false);
        expect(await WonDealCloseDateForOrder(provider, USER, ORDER_ID)).toBeNull();
        const order = makeOrder();
        expect(await AlignOrderDateToWonDeal(order, provider, USER)).toBe(false);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-11-02');
    });

    it('aligns OrderDate to the linked won deal ActualCloseDate on confirm', async () => {
        mocks.deals = [{ ID: DEAL_1, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-12-09' }];
        mocks.statuses = [{ ID: WON_STATUS, IsWon: true }];
        const order = makeOrder();
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(true);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-12-09');
    });

    it('preserves explicit Finance override when OrderDate field is Dirty on this save', async () => {
        mocks.deals = [{ ID: DEAL_1, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-12-09' }];
        mocks.statuses = [{ ID: WON_STATUS, IsWon: true }];
        const order = makeOrder({ OrderDate: new Date('2026-12-15T00:00:00.000Z'), orderDateDirty: true });
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(false);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-12-15');
    });

    it('ignores open or non-won deals', async () => {
        mocks.deals = [{ ID: DEAL_1, DealStatusTypeID: OPEN_STATUS, ActualCloseDate: '2026-12-09' }];
        mocks.statuses = [{ ID: OPEN_STATUS, IsWon: false }];
        const order = makeOrder();
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(false);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-11-02');
    });

    it('picks the earliest won date deterministically when multiple won deals link to one order', async () => {
        mocks.deals = [
            { ID: DEAL_1, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-12-12' },
            { ID: DEAL_2, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-12-05' },
        ];
        mocks.statuses = [{ ID: WON_STATUS, IsWon: 1 }];
        const order = makeOrder();
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(true);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-12-05');
    });

    it('returns false without overwriting when OrderDate already matches the won date', async () => {
        mocks.deals = [{ ID: DEAL_1, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-11-02' }];
        mocks.statuses = [{ ID: WON_STATUS, IsWon: true }];
        const order = makeOrder();
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(false);
    });

    it('skips unsaved orders', async () => {
        mocks.deals = [{ ID: DEAL_1, DealStatusTypeID: WON_STATUS, ActualCloseDate: '2026-12-09' }];
        mocks.statuses = [{ ID: WON_STATUS, IsWon: true }];
        const order = makeOrder({ IsSaved: false });
        expect(await AlignOrderDateToWonDeal(order, makeProvider(true), USER)).toBe(false);
    });

    it('logs and swallows Sales read failures so order confirmation is never blocked', async () => {
        mocks.failDeals = true;
        const order = makeOrder();
        const changed = await AlignOrderDateToWonDeal(order, makeProvider(true), USER);
        expect(changed).toBe(false);
        expect(order.OrderDate?.toISOString().slice(0, 10)).toBe('2026-11-02');
    });
});
