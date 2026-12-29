/**
 * What save and confirm make of every price a line on a revenue-band product can carry (golive #509): the
 * band's own, one typed against it, one typed with no band, and one from a band retired since. Each is
 * judged while the buyer's revenue is unknown and once it is known, since a tax return can arrive between
 * the two.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { ValidationResult, type IMetadataProvider, type UserInfo } from '@memberjunction/core';

const PRODUCT = '11111111-1111-4111-8111-111111111111';
const COMPANY = '44444444-4444-4444-8444-444444444444';
const ORDER = '55555555-5555-4555-8555-555555555555';
const LOW = 'a0000000-0000-4000-8000-000000000001';
const HIGH = 'a0000000-0000-4000-8000-000000000002';
const RETIRED = 'a0000000-0000-4000-8000-000000000009';

const mocks = vi.hoisted(() => ({ revenue: null as number | null, kind: 'none' as 'none' | 'list' | 'any' }));

vi.mock('../pricing/OrdersEngine.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../pricing/OrdersEngine.js')>()),
    LoadOrdersEngine: async () => undefined,
    OrdersEngineReady: async () => false,
    OrdersEngine: { Instance: { ProductByID: () => ({ ID: PRODUCT, CompanyID: COMPANY, ProductCategoryID: null, Name: 'Care' }) } },
}));
vi.mock('../pricing/applicability.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../pricing/applicability.js')>()),
    loadApplicabilityContext: async () => ({
        BillToOrganizationRevenue: mocks.revenue == null ? null : { AnnualRevenue: mocks.revenue, Source: 'tax return' },
    }),
}));
vi.mock('../PricingDriverResolver.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../PricingDriverResolver.js')>()),
    ResolvePricingDriver: async () => ({ DriverClass: null, Level: null, Unresolved: null }),
}));
vi.mock('../pricing/priceOverride.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../pricing/priceOverride.js')>()),
    priceOverrideCatalogInstalled: () => true,
    userPriceOverrideKind: () => mocks.kind,
}));

const { RevenueBandRequiredError } = await import('../pricing/PriceResolver.js');
const { ResolveLinePriceStanding } = await import('../pricing/linePriceContext.js');
const { OrderLineEntity } = await import('../OrderLineEntity.js');

const band = (ID: string, Name: string, Amount: number, min: number, max: number) => ({
    ID,
    Name,
    ProductID: PRODUCT,
    ProductCategoryID: null,
    PriceListID: null,
    PricingModel: 'PerUnit',
    FeeType: 'Standard',
    Amount,
    EffectiveFrom: '2020-01-01',
    EffectiveTo: null,
    Priority: 0,
    Status: 'Active',
    Applicability: JSON.stringify({
        logic: 'and',
        filters: [
            { field: 'BillToOrganizationRevenue.AnnualRevenue', operator: 'gte', value: min },
            { field: 'BillToOrganizationRevenue.AnnualRevenue', operator: 'lt', value: max },
        ],
    }),
});
const TABLES: Record<string, unknown[]> = {
    'MJ_BizApps_Orders: Product Prices': [band(LOW, 'Under $1M', 11000, 0, 1_000_000), band(HIGH, '$1M-$2M', 14000, 1_000_000, 2_000_000)],
    'MJ_BizApps_Orders: Order Headers': [{ CompanyID: COMPANY, OrderDate: '2026-11-03' }],
};
const provider = {
    RunView: async (params: { EntityName: string }) => ({ Success: true, Results: TABLES[params.EntityName] ?? [] }),
} as unknown as IMetadataProvider;
const user = { ID: 'u1' } as unknown as UserInfo;

const IN_LOW = 500_000;
const IN_HIGH = 1_500_000;

beforeEach(() => {
    mocks.revenue = null;
    mocks.kind = 'none';
});

describe('confirm', () => {
    const standing = (UnitPrice: number, ProductPriceID: string | null) =>
        ResolveLinePriceStanding({ ProductID: PRODUCT, OrderHeaderID: ORDER, Quantity: 1, UnitPrice, ProductPriceID }, provider, user);

    it('measures a price typed against a band by that band until the revenue is known, then by the buyer’s own', async () => {
        expect(await standing(12000, HIGH)).toEqual({ EngineUnitPrice: 14000, IsEnginePrice: false, IsNamedListPick: false });
        mocks.revenue = IN_HIGH;
        expect(await standing(12000, HIGH)).toEqual({ EngineUnitPrice: 14000, IsEnginePrice: false, IsNamedListPick: false });
        mocks.revenue = IN_LOW;
        expect(await standing(12000, HIGH)).toEqual({ EngineUnitPrice: 11000, IsEnginePrice: false, IsNamedListPick: false });
    });

    it('measures a typed price with no band, or on a retired one, only once the revenue is known', async () => {
        for (const id of [null, RETIRED]) {
            mocks.revenue = null;
            await expect(standing(12000, id)).rejects.toBeInstanceOf(RevenueBandRequiredError);
            mocks.revenue = IN_HIGH;
            expect(await standing(12000, id)).toMatchObject({ EngineUnitPrice: 14000, IsEnginePrice: false });
        }
    });

    it('measures a line saved before its band was repriced by the new price', async () => {
        expect(await standing(13000, HIGH)).toMatchObject({ EngineUnitPrice: 14000, IsEnginePrice: false });
        expect(await standing(14000, HIGH)).toMatchObject({ EngineUnitPrice: 14000, IsEnginePrice: true });
    });
});

describe('save', () => {
    async function refused(UnitPrice: number, ProductPriceID: string | null, dirty = true): Promise<boolean> {
        const line = Object.create(OrderLineEntity.prototype) as { assertPriceOverride(result: ValidationResult): Promise<void> };
        const values = { IsSaved: true, ProductID: PRODUCT, OrderHeaderID: ORDER, Quantity: 1, UnitPrice, ProductPriceID, ProviderToUse: provider, ContextCurrentUser: user };
        for (const [name, value] of Object.entries(values)) Object.defineProperty(line, name, { value });
        Object.defineProperty(line, 'FieldIsDirty', { value: () => dirty });
        const result = new ValidationResult();
        result.Success = true;
        await line.assertPriceOverride(result);
        return !result.Success;
    }

    it.each([
        ['none', false, true, true],
        ['list', false, true, true],
        ['any', false, false, false],
    ] as const)('with %s, refuses: the band’s price %s, a price typed against it %s, one with no band %s', async (kind, atBand, againstBand, noBand) => {
        mocks.kind = kind;
        expect(await refused(14000, HIGH)).toBe(atBand);
        expect(await refused(12000, HIGH)).toBe(againstBand);
        expect(await refused(12000, null)).toBe(noBand);
    });

    it('leaves a typed price alone when another user saves the line without touching it, revenue known or not', async () => {
        for (const revenue of [null, IN_HIGH, IN_LOW]) {
            mocks.revenue = revenue;
            expect(await refused(12000, HIGH, false)).toBe(false);
        }
    });

    it('lets anyone put the line on the buyer’s own price once the revenue is known', async () => {
        mocks.revenue = IN_HIGH;
        expect(await refused(14000, HIGH)).toBe(false);
        expect(await refused(12000, HIGH)).toBe(true);
    });
});
