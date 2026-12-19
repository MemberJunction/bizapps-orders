/**
 * Renewing a subscription sold at a price typed against a revenue band the rep picked, while the buyer
 * still has no revenue on record (golive #509). The pricer asked the engine for the prior list price,
 * the engine refused because it cannot choose a band, and the renewal was skipped. The band on the line
 * is the list price, as it was at confirm.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

const { mockResolve, mockApplicable } = vi.hoisted(() => ({ mockResolve: vi.fn(), mockApplicable: vi.fn() }));

const PRODUCT = '11111111-1111-4111-8111-111111111111';
const SUCCESSOR = '22222222-2222-4222-8222-222222222222';
const COMPANY = '44444444-4444-4444-8444-444444444444';
const ORDER = '55555555-5555-4555-8555-555555555555';
const LINE = '66666666-6666-4666-8666-666666666666';
const TYPE = '77777777-7777-4777-8777-777777777777';
const BAND = 'a0000000-0000-4000-8000-000000000005';

const annual = {
    ID: TYPE,
    Code: 'ANNUAL',
    SubscriberScope: 'Either',
    BenefitModel: 'Holder',
    StartMode: 'Immediate',
    DefaultTermMonths: 12,
    BillingCadence: 'Annual',
    RecognitionCadence: 'Monthly',
    TrialDays: 0,
    ConcurrencyMode: 'ExtendExisting',
    ReactivationMode: 'ReactivateExisting',
    AutoRenewDefault: true,
    RenewalLeadDays: 0,
    CancellationMode: 'EndOfTerm',
    CancellationRefundMode: 'NoRefund',
    GracePeriodDays: 0,
};

vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/orders-entities')>();
    return {
        ...actual,
        LoadOrdersEngine: async () => undefined,
        OrdersEngine: { Instance: { ProductTypeByID: () => undefined, SubscriptionTypeByID: () => annual } },
        BuildLinePriceContext: async (line: { ProductID: string }) => ({ ProductID: line.ProductID }),
        ResolvePrice: (...args: unknown[]) => mockResolve(...args),
        ListApplicablePrices: (...args: unknown[]) => mockApplicable(...args),
    };
});

const { RevenueBandRequiredError } = await import('@mj-biz-apps/orders-entities');
const { RenewalPricer } = await import('../RenewalPricing.js');
type Subject = import('../RenewalPricing.js').RenewalSubjectRow;
type Source = import('../RenewalPricing.js').RenewalSourceLineRow;

const user = {} as UserInfo;

function provider(withSuccessor: boolean): IMetadataProvider {
    const product = (ID: string, Name: string) => ({
        ID,
        Name,
        Status: 'Active',
        ProductCategoryID: null,
        RenewalIncreasePercent: null,
        SuccessorProductID: null,
        SubscriptionTypeID: TYPE,
        ProductTypeID: null,
    });
    const chain = [product(PRODUCT, 'Betty.Pro'), ...(withSuccessor ? [product(SUCCESSOR, 'Betty.Max')] : [])];
    return {
        ExecuteSQL: async () => chain,
        RunView: async () => ({ Success: true, Results: [] }),
    } as unknown as IMetadataProvider;
}

const due: Subject = {
    SubscriptionID: 'b0000000-0000-4000-8000-000000000001',
    SubscriptionNumber: 'SUB-1',
    SubscriptionStatus: 'Active',
    SubscriptionTypeID: TYPE,
    CompanyID: COMPANY,
    ProductID: PRODUCT,
    HolderOrganizationID: null,
    BeneficiaryPersonID: null,
    SubscriptionRenewalLeadDays: null,
    TypeRenewalLeadDays: null,
    TermID: 'c0000000-0000-4000-8000-000000000001',
    TermNumber: 1,
    TermStartDate: '2026-11-03',
    TermEndDate: '2027-11-02',
    TermQuantity: 1,
    OrderLineID: LINE,
    LineFirstTermStartDate: null,
    SubscriptionStartDate: '2026-11-03',
    SubscriptionIncreasePercent: null,
    CarryDiscountOnRenewal: false,
    DefaultCustomerPaymentMethodID: null,
    AutoRenew: true,
};

/** $8,000 typed against the $9,000 band. */
const negotiated: Source = {
    ID: LINE,
    OrderHeaderID: ORDER,
    ProductID: PRODUCT,
    Quantity: 1,
    UnitPrice: 8000,
    DiscountPct: 0,
    PriceOverridden: true,
    ProductPriceID: BAND,
    ServicePeriodStart: null,
    ServicePeriodEnd: null,
};

const price = async (source: Partial<Source> = {}, subject: Partial<Subject> = {}, withSuccessor = false) =>
    (
        await new RenewalPricer(provider(withSuccessor), user).Price(
            { ...due, ...subject },
            { SourceLine: { ...negotiated, ...source }, IncludePromotions: false },
        )
    ).Price;

beforeEach(() => {
    mockResolve.mockReset().mockRejectedValue(new RevenueBandRequiredError(PRODUCT, ['$5M-$10M']));
    mockApplicable.mockReset().mockResolvedValue([{ ID: BAND.toUpperCase(), Name: '$5M-$10M', UnitPrice: 9000, BandUndecided: true }]);
});

describe('RenewalPricer — a price typed against a picked revenue band (golive #509)', () => {
    it('lapses a price typed below the band to the band’s price', async () => {
        expect(await price()).toMatchObject({ BaseSource: 'PriorList', UnitPrice: 9000 });
    });

    it('carries a price typed above the band forward', async () => {
        expect(await price({ UnitPrice: 10000 })).toMatchObject({ BaseSource: 'PriorPrice', UnitPrice: 10000 });
    });

    it('keeps the typed price when the subscription carries its discount', async () => {
        expect(await price({}, { CarryDiscountOnRenewal: true })).toMatchObject({ BaseSource: 'PriorPrice', UnitPrice: 8000 });
    });

    it('keeps the typed price when the band has been retired since the sale', async () => {
        mockApplicable.mockResolvedValue([{ ID: 'another-band', Name: '$5M-$10M (2027)', UnitPrice: 9500, BandUndecided: true }]);
        expect(await price()).toMatchObject({ BaseSource: 'PriorPrice', UnitPrice: 8000 });
    });

    it('uses the engine’s price once the buyer’s revenue is known', async () => {
        mockResolve.mockResolvedValue({ UnitPrice: 9200 });
        expect(await price()).toMatchObject({ BaseSource: 'PriorList', UnitPrice: 9200 });
        expect(mockApplicable).not.toHaveBeenCalled();
    });

    it('still refuses a typed price with no band', async () => {
        await expect(price({ ProductPriceID: null })).rejects.toBeInstanceOf(RevenueBandRequiredError);
    });

    it('still refuses a successor priced by band, which nobody has picked a band on', async () => {
        await expect(price({}, {}, true)).rejects.toBeInstanceOf(RevenueBandRequiredError);
    });

    it('passes any other pricing failure through', async () => {
        mockResolve.mockRejectedValue(new Error('Could not read price rules'));
        await expect(price()).rejects.toThrow('Could not read price rules');
    });
});
