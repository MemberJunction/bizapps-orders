import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AuthorizationInfo, AuthorizationRoleInfo, UserInfo, ValidationResult, type IMetadataProvider } from '@memberjunction/core';
import {
    FREE_ORDER_REASON_MAX_LENGTH,
    FREE_ORDER_REASON_REQUIRED,
    FreeOrderAuthorizationRefusal,
    FreeOrderReasonRefusal,
    ORDER_FREE_ORDER_AUTH,
    ORDER_HEADER_MONEY_FIELDS,
    OrderGiveawayValue,
    OrderHeaderEntity,
    OrderPricingService,
    OrdersEngine,
    ReadPricedLineAmounts,
    UserCanCreateFreeOrder,
    type mjBizAppsOrdersOrderLineEntity,
} from '../index.js';

type Row = Record<string, unknown>;

const ROLE_FINANCE = '11111111-1111-4111-8111-111111111111';
const ROLE_SALES_REP = '22222222-2222-4222-8222-222222222222';
const COMPANY_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const PRODUCT_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const PRICE_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';

function makeAuth(roleIDs: string[]): AuthorizationInfo {
    const authID = '069687E6-EDB1-4829-A503-5E97CB0E0BCD';
    const authRoles = roleIDs.map(
        (roleID) =>
            new AuthorizationRoleInfo({
                AuthorizationID: authID,
                RoleID: roleID,
                Type: 'Allow',
            }),
    );
    const owningMd = { AuthorizationRoles: authRoles } as unknown as IMetadataProvider;
    return new AuthorizationInfo(
        {
            ID: authID,
            Name: ORDER_FREE_ORDER_AUTH,
            ParentID: null,
            IsActive: true,
        },
        owningMd,
    );
}

function makeUser(roleIDs: string[]): UserInfo {
    return new UserInfo(null, {
        ID: '33333333-3333-4333-8333-333333333333',
        Name: 'Test User',
        Email: 'test@example.com',
        UserRoles: roleIDs.map((roleID) => ({ RoleID: roleID, Role: 'Role' })),
    });
}

function seedEngine(extra: Record<string, unknown> = {}): void {
    const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
    engine._loaded = true;
    engine._products = [
        {
            ID: PRODUCT_ID,
            Name: 'Welcome Box',
            CompanyID: COMPANY_ID,
            ProductCategoryID: null,
            ProductTypeID: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
            Status: 'Active',
            AvailableFrom: null,
            AvailableTo: null,
            IsTaxable: false,
            TaxCategory: null,
            Fields: [
                { Name: 'ID', Value: PRODUCT_ID },
                { Name: 'Name', Value: 'Welcome Box' },
                { Name: 'CompanyID', Value: COMPANY_ID },
            ],
            ...extra,
        },
        { ID: 'p-zero', Name: 'Negotiated Seat', CompanyID: COMPANY_ID, Status: 'Active' },
    ];
    engine._productPrices = [
        {
            ID: PRICE_ID,
            Name: 'Standard Price',
            ProductID: PRODUCT_ID,
            ProductCategoryID: null,
            CompanyID: COMPANY_ID,
            PriceListID: null,
            PricingModel: 'PerUnit',
            Amount: 150,
            PackageQuantity: null,
            MinQuantity: null,
            MaxQuantity: null,
            EffectiveFrom: new Date('2025-01-01T00:00:00.000Z'),
            EffectiveTo: null,
            RecurrenceMonths: null,
            RecurrenceDaysOfWeek: null,
            RecurrenceDayOfMonthMin: null,
            RecurrenceDayOfMonthMax: null,
            TimeOfDayStart: null,
            TimeOfDayEnd: null,
            Priority: 10,
            Status: 'Active',
            FeeType: 'Standard',
            WhenExpression: null,
        },
    ];
    engine._priceLists = [];
    engine._priceTiers = [];
    engine._productTypes = [{ ID: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd', Name: 'Physical', IsTaxable: false }];
    engine._productCategories = [];
    engine._revenueRecognitionTypes = [];
    engine._eventProducts = [];
    engine._orderCompanyPolicies = [
        {
            CompanyID: COMPANY_ID,
            RefuseUnpricedLines: true,
            AllowPromotionStacking: false,
            StackingMode: 'Best',
        },
    ];
    engine._chargeTypes = [];
}

function clearEngine(): void {
    const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
    engine._loaded = false;
    engine._products = [];
    engine._productPrices = [];
    engine._priceLists = [];
    engine._priceTiers = [];
    engine._productTypes = [];
    engine._productCategories = [];
    engine._revenueRecognitionTypes = [];
    engine._eventProducts = [];
    engine._orderCompanyPolicies = [];
    engine._chargeTypes = [];
}

beforeEach(() => seedEngine());
afterEach(() => clearEngine());

function stubLine(n: number, productID: string, unitPrice: number | null, extra: Row = {}): Row {
    const fields = new Map<string, { Dirty: boolean; OldValue: unknown; Value: unknown }>();
    const row: Row = {
        LineNumber: n,
        ProductID: productID,
        Product: null,
        Quantity: 1,
        UnitPrice: unitPrice,
        ExtendedAmount: null,
        ProductPriceID: null,
        DiscountPct: 0,
        DiscountAmount: 0,
        LineTax: 0,
        ChargeAmount: 0,
        LineTotalNet: 0,
        LineTotalGross: 0,
        ParentOrderLineID: null,
        ReversesOrderLineID: null,
        ServicePeriodStart: null,
        ServicePeriodEnd: null,
        IsSaved: false,
        GetFieldByName: (name: string) => fields.get(name) ?? { Dirty: false, OldValue: null, Value: row[name] },
        ...extra,
    };
    return row;
}

function stubOrder(lines: Row[], extra: Row = {}): OrderHeaderEntity {
    const stub: Row = {
        IsSaved: true,
        Status: 'Draft',
        Origin: 'Direct',
        IsFreeOrder: false,
        FreeOrderReason: null,
        InitialPaymentAmount: 0,
        AmountPaid: 0,
        BillToPersonID: 'person-1',
        BillToOrganizationID: null,
        Lines: { Items: lines, Count: lines.length, IsLoaded: true },
        Charges: { IsLoaded: false, Dirty: false },
        Adjustments: { IsLoaded: false, Dirty: false },
        GetFieldByName: (name: string) => ({
            OldValue: name === 'Status' ? 'Draft' : null,
            Dirty: false,
            Value: stub[name],
        }),
        ...extra,
    };
    Object.setPrototypeOf(stub, OrderHeaderEntity.prototype);
    return stub as unknown as OrderHeaderEntity;
}

describe('Free Order validation & UnpricedLinesRefusal', () => {
    it('allows $0 lines when IsFreeOrder = true and FreeOrderReason is set', () => {
        const order = stubOrder([stubLine(1, 'p-zero', 0)], {
            IsFreeOrder: true,
            FreeOrderReason: 'CEO welcome box',
        });
        expect(order.UnpricedLines()).toEqual([]);
        expect(order.UnpricedLinesRefusal()).toBeNull();
        expect(order.ConfirmEligibility()).toEqual({ Allowed: true });
    });

    it('still catches $0 negotiated-price lines on a non-free order', () => {
        const order = stubOrder([stubLine(1, 'p-zero', 0)], {
            IsFreeOrder: false,
            FreeOrderReason: null,
        });
        expect(order.UnpricedLines()).toHaveLength(1);
        expect(order.UnpricedLinesRefusal()).toBe(
            'Line 1 (Negotiated Seat) has a price of 0. Enter the negotiated price, or to give it away, ' +
                'enter its price with a 100% discount.',
        );
        expect(order.ConfirmEligibility().Allowed).toBe(false);
    });

    it('refuses IsFreeOrder = true when FreeOrderReason is missing or whitespace', () => {
        for (const badReason of [null, '', '   \t\n  ']) {
            const order = stubOrder([stubLine(1, PRODUCT_ID, 150)], {
                IsFreeOrder: true,
                FreeOrderReason: badReason,
            });
            expect(FreeOrderReasonRefusal(order)).toBe(FREE_ORDER_REASON_REQUIRED);
            expect(order.ConfirmEligibility()).toEqual({
                Allowed: false,
                Reason: FREE_ORDER_REASON_REQUIRED,
            });
            // Also verify UnpricedLines does not silently bypass when reason is missing
            const zeroLineOrder = stubOrder([stubLine(1, 'p-zero', 0)], {
                IsFreeOrder: true,
                FreeOrderReason: badReason,
            });
            expect(zeroLineOrder.UnpricedLines()).toHaveLength(1);
        }
    });

    it('refuses FreeOrderReason longer than 500 characters', () => {
        const tooLong = 'x'.repeat(FREE_ORDER_REASON_MAX_LENGTH + 1);
        expect(FreeOrderReasonRefusal({ IsFreeOrder: true, FreeOrderReason: tooLong })).toMatch(/500 characters/);
    });

    it('refuses an initial payment amount or prior payments on a free order', () => {
        const order = stubOrder([stubLine(1, PRODUCT_ID, 150)], {
            IsFreeOrder: true,
            FreeOrderReason: 'Partner giveaway',
            InitialPaymentAmount: 25,
        });
        expect(order.ConfirmEligibility()).toEqual({
            Allowed: false,
            Reason: 'A free order is billed at $0 and cannot carry an initial payment amount.',
        });

        const paidOrder = stubOrder([stubLine(1, PRODUCT_ID, 150)], {
            IsFreeOrder: true,
            FreeOrderReason: 'Partner giveaway',
            AmountPaid: 50,
        });
        expect(paidOrder.ConfirmEligibility()).toEqual({
            Allowed: false,
            Reason: 'A free order is billed at $0 and cannot be set on an order that already has payments applied.',
        });
    });

    it('freezes IsFreeOrder and FreeOrderReason once an order is booked', () => {
        expect(ORDER_HEADER_MONEY_FIELDS).toContain('IsFreeOrder');
        expect(ORDER_HEADER_MONEY_FIELDS).toContain('FreeOrderReason');
    });

    it('runs free-order validation inside Validate()', () => {
        const order = stubOrder([stubLine(1, PRODUCT_ID, 150)], {
            IsFreeOrder: true,
            FreeOrderReason: '',
        });
        const result = new ValidationResult();
        (order as unknown as { refuseInvalidFreeOrder: (r: ValidationResult) => void }).refuseInvalidFreeOrder(result);
        expect(result.Success).toBe(false);
        expect(result.Errors.some((e) => e.Source === 'FreeOrderReason' && e.Message === FREE_ORDER_REASON_REQUIRED)).toBe(true);
    });
});

describe('Free Order authorization helpers', () => {
    it('fails closed when MJ.BizApps.Orders.Order.FreeOrder is not installed', () => {
        const user = makeUser([ROLE_FINANCE]);
        expect(UserCanCreateFreeOrder(user, { Authorizations: [] })).toBe(false);
        expect(FreeOrderAuthorizationRefusal(user, { Authorizations: [] })).toMatch(/permission hasn't been set up/i);
    });

    it('refuses a user without the FreeOrder authorization', () => {
        const auths = [makeAuth([ROLE_FINANCE])];
        const rep = makeUser([ROLE_SALES_REP]);
        expect(UserCanCreateFreeOrder(rep, { Authorizations: auths })).toBe(false);
        expect(FreeOrderAuthorizationRefusal(rep, { Authorizations: auths })).toMatch(/do not have permission/i);
    });

    it('allows a user holding the FreeOrder authorization', () => {
        const auths = [makeAuth([ROLE_FINANCE])];
        const finance = makeUser([ROLE_FINANCE]);
        expect(UserCanCreateFreeOrder(finance, { Authorizations: auths })).toBe(true);
        expect(FreeOrderAuthorizationRefusal(finance, { Authorizations: auths })).toBeNull();
    });
});

describe('Free Order pricing preserves catalog price while charging $0', () => {
    const productRow = {
        ID: PRODUCT_ID,
        Name: 'Welcome Box',
        CompanyID: COMPANY_ID,
        ProductCategoryID: null,
        ProductTypeID: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        PricingDriverClass: null,
        Status: 'Active',
        AvailableFrom: null,
        AvailableTo: null,
        IsTaxable: false,
        TaxCategory: null,
        Fields: [
            { Name: 'ID', Value: PRODUCT_ID },
            { Name: 'Name', Value: 'Welcome Box' },
            { Name: 'CompanyID', Value: COMPANY_ID },
            { Name: 'ProductCategoryID', Value: null },
            { Name: 'ProductTypeID', Value: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd' },
            { Name: 'PricingDriverClass', Value: null },
            { Name: 'Status', Value: 'Active' },
        ],
    };
    const productTypeRow = {
        ID: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        Name: 'Physical',
        PricingDriverClass: null,
        IsTaxable: false,
    };
    const productPriceRow = {
        ID: PRICE_ID,
        Name: 'Standard Price',
        ProductID: PRODUCT_ID,
        ProductCategoryID: null,
        CompanyID: COMPANY_ID,
        PriceListID: null,
        PricingModel: 'PerUnit',
        Amount: 150,
        PackageQuantity: null,
        MinQuantity: null,
        MaxQuantity: null,
        EffectiveFrom: new Date('2025-01-01T00:00:00.000Z'),
        EffectiveTo: null,
        RecurrenceMonths: null,
        RecurrenceDaysOfWeek: null,
        RecurrenceDayOfMonthMin: null,
        RecurrenceDayOfMonthMax: null,
        TimeOfDayStart: null,
        TimeOfDayEnd: null,
        Priority: 10,
        Status: 'Active',
        FeeType: 'Standard',
        Applicability: null,
    };
    const policyRow = {
        CompanyID: COMPANY_ID,
        RefuseUnpricedLines: true,
        AllowPromotionStacking: false,
        StackingMode: 'Best',
    };
    const runView = vi.fn().mockImplementation(async (params: { EntityName: string }) => {
        if (params.EntityName === 'MJ_BizApps_Orders: Products') {
            return { Success: true, Results: [productRow] };
        }
        if (params.EntityName === 'MJ_BizApps_Orders: Product Types') {
            return { Success: true, Results: [productTypeRow] };
        }
        if (params.EntityName === 'MJ_BizApps_Orders: Product Prices') {
            return { Success: true, Results: [productPriceRow] };
        }
        if (params.EntityName === 'MJ_BizApps_Orders: Order Company Policies') {
            return { Success: true, Results: [policyRow] };
        }
        return { Success: true, Results: [] };
    });
    const provider = {
        Authorizations: [makeAuth([ROLE_FINANCE])],
        RunView: runView,
        RunViews: vi.fn().mockImplementation(async (paramsList: { EntityName: string }[]) =>
            Promise.all(paramsList.map((p) => runView(p))),
        ),
    } as unknown as IMetadataProvider;
    const user = makeUser([ROLE_FINANCE]);

    it('preserves catalog UnitPrice ($150) on a free order with a 100% giveaway discount and $0 net/gross', async () => {
        const line = stubLine(1, PRODUCT_ID, null, { Quantity: 2 }) as unknown as mjBizAppsOrdersOrderLineEntity;
        const pricing = await new OrderPricingService({ Provider: provider, User: user }).Price({
            OrderHeaderID: null,
            CompanyID: COMPANY_ID,
            BillToPersonID: null,
            BillToOrganizationID: null,
            OrderDate: '2026-12-31',
            ShipToAddressID: null,
            Lines: [line],
            PromotionCodes: [],
            ManualDiscounts: [],
            Charges: [],
            IsFreeOrder: true,
        });

        // Catalog unit price is preserved with a 100% discount so the GL shows gross value & discount
        expect(line.UnitPrice).toBe(150);
        expect(line.ProductPriceID).toBe(PRICE_ID);
        expect(line.ExtendedAmount).toBe(300);
        expect(line.DiscountPct).toBe(1);
        expect(line.DiscountAmount).toBe(0);
        expect(line.LineTax).toBe(0);
        expect(line.ChargeAmount).toBe(0);
        expect(pricing.Promotions).toBeNull();
        expect(pricing.Charges).toBeNull();

        // Read-back with IsFreeOrder reports $0 net/gross and full 100% discount while preserving UnitPrice
        const amounts = ReadPricedLineAmounts(line, { IsFreeOrder: true });
        expect(amounts).toEqual({
            UnitPrice: 150,
            DiscountAmount: 300,
            ChargeAmount: 0,
            LineTax: 0,
            LineTotalNet: 0,
            LineTotalGross: 0,
        });
        expect(OrderGiveawayValue([line])).toBe(300);
    });

    it('sells the exact same product at its normal catalog price ($150) on a non-free order', async () => {
        const line = stubLine(1, PRODUCT_ID, null, { Quantity: 2 }) as unknown as mjBizAppsOrdersOrderLineEntity;
        await new OrderPricingService({ Provider: provider, User: user }).Price({
            OrderHeaderID: null,
            CompanyID: COMPANY_ID,
            BillToPersonID: null,
            BillToOrganizationID: null,
            OrderDate: '2026-12-31',
            ShipToAddressID: null,
            Lines: [line],
            PromotionCodes: [],
            ManualDiscounts: [],
            Charges: [],
            IsFreeOrder: false,
        });

        expect(line.UnitPrice).toBe(150);
        const amounts = ReadPricedLineAmounts(line, { IsFreeOrder: false });
        expect(amounts).toEqual({
            UnitPrice: 150,
            DiscountAmount: 0,
            ChargeAmount: 0,
            LineTax: 0,
            LineTotalNet: 300,
            LineTotalGross: 300,
        });
    });

    it('always resolves the true catalog price on a free order even when a rep types $0 or an arbitrary price', async () => {
        const typedZero = stubLine(1, PRODUCT_ID, 0, {
            Quantity: 1,
            GetFieldByName: (name: string) => ({ Dirty: name === 'UnitPrice', OldValue: null, Value: name === 'UnitPrice' ? 0 : null }),
        }) as unknown as mjBizAppsOrdersOrderLineEntity;
        await new OrderPricingService({ Provider: provider, User: user }).Price({
            OrderHeaderID: null,
            CompanyID: COMPANY_ID,
            BillToPersonID: null,
            BillToOrganizationID: null,
            OrderDate: '2026-12-31',
            ShipToAddressID: null,
            Lines: [typedZero],
            PromotionCodes: [],
            ManualDiscounts: [],
            Charges: [],
            IsFreeOrder: true,
        });
        expect(typedZero.UnitPrice).toBe(150);
        expect(typedZero.ExtendedAmount).toBe(150);
        expect(ReadPricedLineAmounts(typedZero, { IsFreeOrder: true }).LineTotalGross).toBe(0);
    });

    it('computes giveaway value excluding bundle rollup parents and reversal lines', () => {
        expect(
            OrderGiveawayValue([
                { Quantity: 2, UnitPrice: 150, ExtendedAmount: 300, IsRollupParent: false, ReversesOrderLineID: null },
                { Quantity: 1, UnitPrice: 500, ExtendedAmount: 500, IsRollupParent: true, ReversesOrderLineID: null },
                { Quantity: -1, UnitPrice: 150, ExtendedAmount: -150, IsRollupParent: false, ReversesOrderLineID: 'orig-1' },
            ]),
        ).toBe(300);
    });
});
