import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    products: new Map<string, Record<string, unknown>>(),
    terms: [] as Array<Record<string, unknown>>,
    prices: [] as Array<Record<string, unknown>>,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogError: vi.fn(),
        RunView: class {
            RunViews = vi.fn().mockImplementation((specs: Array<{ EntityName: string; ExtraFilter?: string }>) =>
                Promise.resolve(
                    specs.map((spec) => {
                        if (spec.EntityName === 'MJ_BizApps_Orders: Products') {
                            const id = /ID='([^']+)'/.exec(spec.ExtraFilter ?? '')?.[1]?.toLowerCase() ?? '';
                            const p = mocks.products.get(id);
                            return { Success: true, Results: p ? [p] : [] };
                        }
                        if (spec.EntityName === 'MJ_BizApps_Orders: Subscription Terms') {
                            return { Success: true, Results: mocks.terms };
                        }
                        if (spec.EntityName === 'MJ_BizApps_Orders: Product Prices') {
                            return { Success: true, Results: mocks.prices };
                        }
                        return { Success: true, Results: [] };
                    }),
                ),
            );
        },
    };
});

vi.mock('../calendar-day.js', () => ({
    CalendarDayOrToday: vi.fn().mockResolvedValue(new Date('2026-07-02T00:00:00.000Z')),
}));

import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { OrdersChangeSubscriptionPlanInput, OrdersChangeSubscriptionPlanOutput } from '@mj-biz-apps/orders-entities';
import { ChangeSubscriptionPlanOperation } from '../ChangeSubscriptionPlanOperation.js';

const USER = { ID: 'user-1' } as unknown as UserInfo;
const SUB_ID = '11111111-1111-4111-8111-111111111111';
const NEW_SUB_ID = '99999999-9999-4999-8999-999999999999';
const PROD_5K = '22222222-2222-4222-8222-222222222222';
const PROD_3K = '33333333-3333-4333-8333-333333333333';
const PROD_8K = '44444444-4444-4444-8444-444444444444';
const PROD_MONTHLY = '55555555-5555-4555-8555-555555555555';
const TYPE_ANNUAL = '66666666-6666-4666-8666-666666666666';
const TYPE_MONTHLY = '77777777-7777-4777-8777-777777777777';

interface SubRecord {
    ID: string;
    SubscriptionNumber: string;
    CompanyID: string;
    OrderLineID: string;
    ProductID: string;
    SubscriptionTypeID: string;
    HolderOrganizationID: string | null;
    BeneficiaryPersonID: string | null;
    Status: string;
    StartDate: Date;
    EndDate: Date | null;
    AutoRenew: boolean;
    RenewalLeadDays: number | null;
    RenewalIncreasePercent: number | null;
    DefaultCustomerPaymentMethodID: string | null;
    MigratesFromSubscriptionID: string | null;
    MigratesToSubscriptionID: string | null;
}

function makeWorld(overrides?: Partial<SubRecord>) {
    const existing: SubRecord = {
        ID: SUB_ID,
        SubscriptionNumber: 'SUB-000100',
        CompanyID: 'co-1',
        OrderLineID: 'line-1',
        ProductID: PROD_5K,
        SubscriptionTypeID: TYPE_ANNUAL,
        HolderOrganizationID: 'org-1',
        BeneficiaryPersonID: null,
        Status: 'Active',
        StartDate: new Date('2026-01-01T00:00:00.000Z'),
        EndDate: new Date('2026-12-31T00:00:00.000Z'),
        AutoRenew: true,
        RenewalLeadDays: 30,
        RenewalIncreasePercent: 5,
        DefaultCustomerPaymentMethodID: null,
        MigratesFromSubscriptionID: null,
        MigratesToSubscriptionID: null,
        ...overrides,
    };
    const created: SubRecord[] = [];
    const updated: SubRecord[] = [];

    const provider = {
        GetEntityObject: vi.fn().mockImplementation(async () => {
            let isNew = false;
            const entity: Record<string, unknown> = {
                ID: '',
                SubscriptionNumber: '',
                LatestResult: null,
                NewRecord() {
                    isNew = true;
                    entity.ID = NEW_SUB_ID;
                    entity.SubscriptionNumber = 'SUB-000101';
                },
                async Load(id: string) {
                    if (id.toLowerCase() !== existing.ID.toLowerCase()) return false;
                    Object.assign(entity, existing);
                    return true;
                },
                async Save() {
                    if (isNew) {
                        created.push({ ...(entity as unknown as SubRecord) });
                    } else {
                        Object.assign(existing, entity);
                        updated.push({ ...existing });
                    }
                    return true;
                },
            };
            return entity;
        }),
    } as unknown as IMetadataProvider;

    return { provider, existing, created, updated };
}

async function exec(
    input: OrdersChangeSubscriptionPlanInput,
    provider: IMetadataProvider,
): Promise<OrdersChangeSubscriptionPlanOutput> {
    const op = new ChangeSubscriptionPlanOperation();
    return (
        op as unknown as {
            InternalExecute(i: OrdersChangeSubscriptionPlanInput, p: IMetadataProvider, u: UserInfo): Promise<OrdersChangeSubscriptionPlanOutput>;
        }
    ).InternalExecute(input, provider, USER);
}

beforeEach(() => {
    mocks.products = new Map([
        [PROD_5K, { ID: PROD_5K, Name: 'Foundation $5K Band', Status: 'Active', CompanyID: 'co-1', SubscriptionTypeID: TYPE_ANNUAL }],
        [PROD_3K, { ID: PROD_3K, Name: 'Foundation $3K Band', Status: 'Active', CompanyID: 'co-1', SubscriptionTypeID: TYPE_ANNUAL }],
        [PROD_8K, { ID: PROD_8K, Name: 'Foundation $8K Band', Status: 'Active', CompanyID: 'co-1', SubscriptionTypeID: TYPE_ANNUAL }],
        [PROD_MONTHLY, { ID: PROD_MONTHLY, Name: 'Foundation Monthly', Status: 'Active', CompanyID: 'co-1', SubscriptionTypeID: TYPE_MONTHLY }],
    ]);
    mocks.terms = [
        {
            ID: 'term-1',
            StartDate: '2026-01-01',
            EndDate: '2026-12-31',
            Amount: 5000,
            Status: 'Active',
            TermNumber: 1,
        },
    ];
    mocks.prices = [{ ID: 'price-1', Amount: 3000, Status: 'Active', Priority: 1 }];
});

describe('Orders.ChangeSubscriptionPlan (bc-aidp-next-golive#319)', () => {
    it('NextTerm mode switches ProductID on existing subscription without creating a new subscription', async () => {
        const { provider, existing, created } = makeWorld();
        const out = await exec({ SubscriptionID: SUB_ID, NewProductID: PROD_3K, Mode: 'NextTerm' }, provider);
        expect(out).toMatchObject({
            Success: true,
            ResultCode: 'CHANGED',
            Mode: 'NextTerm',
            OldSubscriptionID: SUB_ID,
            NewSubscriptionID: SUB_ID,
            PreviousProductName: 'Foundation $5K Band',
            NewProductName: 'Foundation $3K Band',
            Proration: null,
        });
        expect(existing.ProductID).toBe(PROD_3K);
        expect(created).toHaveLength(0);
    });

    it('refuses Immediate mode until mid-term term/billing support lands in a follow-up PR', async () => {
        const { provider, existing, created } = makeWorld();
        const out = await exec(
            {
                SubscriptionID: SUB_ID,
                NewProductID: PROD_3K,
                Mode: 'Immediate',
                EffectiveDate: '2026-07-02',
            },
            provider,
        );
        expect(out.Success).toBe(false);
        expect(out.ResultCode).toBe('INVALID_STATUS');
        expect(existing.Status).toBe('Active');
        expect(existing.ProductID).toBe(PROD_5K);
        expect(created).toHaveLength(0);
    });

    it('refuses NextTerm when a pending renewal draft order exists', async () => {
        const { provider, existing } = makeWorld();
        (provider as unknown as { ExecuteSQL: ReturnType<typeof vi.fn> }).ExecuteSQL = vi
            .fn()
            .mockResolvedValue([{ OrderNumber: 'ORD-000999', Status: 'Draft' }]);
        const out = await exec(
            { SubscriptionID: SUB_ID, NewProductID: PROD_3K, Mode: 'NextTerm' },
            provider,
        );
        expect(out.Success).toBe(false);
        expect(out.ResultCode).toBe('INVALID_STATUS');
        expect(out.Message).toContain('ORD-000999');
        expect(existing.ProductID).toBe(PROD_5K);
    });

    it('refuses subscription type mismatch unless AdoptProductType is true', async () => {
        const { provider } = makeWorld();
        const refused = await exec(
            { SubscriptionID: SUB_ID, NewProductID: PROD_MONTHLY, Mode: 'NextTerm' },
            provider,
        );
        expect(refused.Success).toBe(false);
        expect(refused.ResultCode).toBe('TYPE_MISMATCH');

        const allowed = await exec(
            { SubscriptionID: SUB_ID, NewProductID: PROD_MONTHLY, Mode: 'NextTerm', AdoptProductType: true },
            provider,
        );
        expect(allowed.Success).toBe(true);
        expect(allowed.TypeMoved).toBe(true);
    });

    it('refuses Canceled subscriptions', async () => {
        const { provider: canceledProvider } = makeWorld({ Status: 'Canceled' });
        const badStatus = await exec(
            { SubscriptionID: SUB_ID, NewProductID: PROD_3K, Mode: 'NextTerm' },
            canceledProvider,
        );
        expect(badStatus.ResultCode).toBe('INVALID_STATUS');
    });
});
