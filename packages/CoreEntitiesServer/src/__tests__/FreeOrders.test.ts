import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AuthorizationInfo, AuthorizationRoleInfo, UserInfo, type IMetadataProvider } from '@memberjunction/core';
import {
    FREE_ORDER_REASON_REQUIRED,
    ORDER_FREE_ORDER_AUTH,
    OrdersEngine,
    type OrderHeaderEntity,
    type mjBizAppsOrdersOrderHeaderEntity,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { AssessConcessionGate } from '../ConcessionGate.js';
import {
    FreeOrderGate,
    IsSystemFreeOrderWrite,
    MarkSystemFreeOrder,
    WithSystemFreeOrder,
} from '../FreeOrderAuthority.js';
import { BuildDocuments } from '../InvoiceBehavior.js';
import { IssueOneUnit } from '../IssueExternalInvoiceOperation.js';
import { OrderEntityServer } from '../OrderEntityServer.js';
import { OrderJournalEntryFactory } from '../OrderJournalEntryFactory.js';
import { OrderLineEntityServer } from '../OrderLineEntityServer.js';
import { RaisePriceBelowEngineExceptions } from '../PriceBelowEngineExceptions.js';
import { InheritedTerms } from '../ReversalBehavior.js';
import type { GLAccountResolver } from '../GLAccountResolver.js';

const ROLE_FINANCE = '11111111-1111-4111-8111-111111111111';
const ROLE_REP = '22222222-2222-4222-8222-222222222222';
const COMPANY_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const PRODUCT_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const ORDER_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const LINE_ID = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';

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

function makeProvider(roleIDs: string[], runViewResults: unknown[] = []): IMetadataProvider {
    return {
        Authorizations: [makeAuth(roleIDs)],
        Entities: [],
        RunView: vi.fn().mockResolvedValue({ Success: true, Results: runViewResults }),
    } as unknown as IMetadataProvider;
}

function seedCatalog(): void {
    const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
    engine._loaded = true;
    engine._products = [
        {
            ID: PRODUCT_ID,
            Name: 'CEO Welcome Box',
            CompanyID: COMPANY_ID,
            ProductCategoryID: null,
            ProductTypeID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
            RevenueRecognitionTypeID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
            Status: 'Active',
        },
    ];
    engine._productPrices = [
        {
            ID: '99999999-9999-4999-8999-999999999999',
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
    engine._productTypes = [];
    engine._productCategories = [];
    engine._revenueRecognitionTypes = [];
    engine._eventProducts = [];
}

beforeEach(() => seedCatalog());
afterEach(() => {
    vi.restoreAllMocks();
    const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
    engine._loaded = false;
    engine._products = [];
    engine._productPrices = [];
});

describe('FreeOrderAuthority — permission & system workflow gate', () => {
    it('refuses interactive users without MJ.BizApps.Orders.Order.FreeOrder', () => {
        const provider = makeProvider([ROLE_FINANCE]);
        const rep = makeUser([ROLE_REP]);
        const refusal = FreeOrderGate(
            { IsFreeOrder: true, FreeOrderReason: 'CEO welcome box' },
            provider,
            rep,
        );
        expect(refusal).toMatch(/do not have permission/i);
    });

    it('refuses even an authorized user when FreeOrderReason is missing', () => {
        const provider = makeProvider([ROLE_FINANCE]);
        const finance = makeUser([ROLE_FINANCE]);
        const refusal = FreeOrderGate({ IsFreeOrder: true, FreeOrderReason: '   ' }, provider, finance);
        expect(refusal).toBe(FREE_ORDER_REASON_REQUIRED);
    });

    it('allows an authorized user with a non-empty FreeOrderReason', () => {
        const provider = makeProvider([ROLE_FINANCE]);
        const finance = makeUser([ROLE_FINANCE]);
        expect(
            FreeOrderGate({ IsFreeOrder: true, FreeOrderReason: 'Standing partner giveaway' }, provider, finance),
        ).toBeNull();
    });

    it('allows approved server system workflows via MarkSystemFreeOrder and WithSystemFreeOrder', async () => {
        const provider = makeProvider([ROLE_FINANCE]);
        const unprivilegedUser = makeUser([ROLE_REP]);

        // Per-instance mark (e.g., CEO welcome box workflow)
        const order = { IsFreeOrder: false, FreeOrderReason: null as string | null } as unknown as OrderHeaderEntity;
        MarkSystemFreeOrder(order, 'CEO welcome box');
        expect(order.IsFreeOrder).toBe(true);
        expect(order.FreeOrderReason).toBe('CEO welcome box');
        expect(IsSystemFreeOrderWrite(order)).toBe(true);
        expect(FreeOrderGate(order, provider, unprivilegedUser)).toBeNull();

        // Scoped workflow (e.g., free standing order automation)
        await WithSystemFreeOrder(async () => {
            const standingOrder = { IsFreeOrder: true, FreeOrderReason: 'Free standing order' };
            expect(IsSystemFreeOrderWrite(standingOrder)).toBe(true);
            expect(FreeOrderGate(standingOrder, provider, unprivilegedUser)).toBeNull();

            // Even a system workflow must supply a non-empty reason
            expect(FreeOrderGate({ IsFreeOrder: true, FreeOrderReason: '' }, provider, unprivilegedUser)).toBe(
                FREE_ORDER_REASON_REQUIRED,
            );
        });
    });

    it('throws from MarkSystemFreeOrder when reason is blank', () => {
        const order = {} as OrderHeaderEntity;
        expect(() => MarkSystemFreeOrder(order, '   ')).toThrow(/FreeOrderReason is required/i);
    });
});

describe('OrderLineEntityServer — free order $0 totals while preserving catalog UnitPrice', () => {
    function makeServerLine(parentIsFreeOrder: boolean): OrderLineEntityServer {
        const line = {
            ID: LINE_ID,
            OrderHeaderID: ORDER_ID,
            LineNumber: 1,
            ProductID: PRODUCT_ID,
            CompanyID: COMPANY_ID,
            Quantity: 2,
            UnitPrice: 150,
            ExtendedAmount: 300,
            DiscountPct: 0.25,
            DiscountAmount: 10,
            LineTax: 12,
            ChargeAmount: 5,
            LineTotalNet: 0,
            LineTotalGross: 0,
            JournalEntryID: null,
            IsRollupParent: false,
            IsSaved: false,
            ParentIsFreeOrder: parentIsFreeOrder,
            GetFieldByName: () => ({ Dirty: false, OldValue: null }),
        };
        Object.setPrototypeOf(line, OrderLineEntityServer.prototype);
        return line as unknown as OrderLineEntityServer;
    }

    it('applies a 100% giveaway discount (DiscountPct = 1) with $0 net/gross while keeping catalog UnitPrice ($150) on a free order', async () => {
        const line = makeServerLine(true);
        await line.PrepareForSave();

        expect(line.UnitPrice).toBe(150);
        expect(line.ExtendedAmount).toBe(300);
        expect(line.DiscountPct).toBe(1);
        expect(line.DiscountAmount).toBe(0);
        expect(line.LineTax).toBe(0);
        expect(line.ChargeAmount).toBe(0);
        expect(line.LineTotalNet).toBe(0);
        expect(line.LineTotalGross).toBe(0);
    });

    it('charges normal price on a non-free order for the exact same product', async () => {
        const line = makeServerLine(false);
        line.DiscountPct = 0;
        line.DiscountAmount = 0;
        line.LineTax = 0;
        line.ChargeAmount = 0;
        await line.PrepareForSave();

        expect(line.UnitPrice).toBe(150);
        expect(line.LineTotalNet).toBe(300);
        expect(line.LineTotalGross).toBe(300);
    });
});

describe('ConcessionGate & OrderEntityServer confirm checks for Free Orders', () => {
    it('allows a free order with reason to pass AssessConcessionGate with zero concessions', async () => {
        const provider = makeProvider([ROLE_FINANCE], []);
        const finance = makeUser([ROLE_FINANCE]);
        const report = await AssessConcessionGate(
            ORDER_ID,
            [
                {
                    ID: LINE_ID,
                    LineNumber: 1,
                    ParentOrderLineID: null,
                    ReversesOrderLineID: null,
                    ProductID: PRODUCT_ID,
                    OrderHeaderID: ORDER_ID,
                    Quantity: 1,
                    UnitPrice: 0,
                    ProductPriceID: null,
                    DiscountPct: 0,
                    PriceStated: true,
                    LineTotalNet: 0,
                },
            ],
            true,
            provider,
            finance,
            {
                OrderDate: '2026-12-31',
                CompanyID: COMPANY_ID,
                BillToOrganizationID: null,
                BillToPersonID: null,
                DueDate: null,
                PaymentTermsTypeID: null,
                IsFreeOrder: true,
                FreeOrderReason: 'CEO welcome box',
            },
        );
        expect(report.Problems).toEqual([]);
        expect(report.Notes).toEqual([]);
    });

    it('refuses a free order in AssessConcessionGate when FreeOrderReason is missing', async () => {
        const provider = makeProvider([ROLE_FINANCE], []);
        const finance = makeUser([ROLE_FINANCE]);
        const report = await AssessConcessionGate(
            ORDER_ID,
            [],
            true,
            provider,
            finance,
            {
                OrderDate: '2026-12-31',
                CompanyID: COMPANY_ID,
                BillToOrganizationID: null,
                BillToPersonID: null,
                DueDate: null,
                PaymentTermsTypeID: null,
                IsFreeOrder: true,
                FreeOrderReason: '',
            },
        );
        expect(report.Problems).toEqual([FREE_ORDER_REASON_REQUIRED]);
    });

    it('blocks OrderEntityServer.passesFreeOrderGate for unauthorized user, missing reason, active schedules or concessions, allows authorized', async () => {
        const makeServerOrder = (
            fields: Record<string, { Dirty: boolean; OldValue: unknown; Value: unknown }>,
            user: UserInfo,
            extra: Record<string, unknown> = {},
        ): { order: OrderEntityServer; failures: string[] } => {
            const failures: string[] = [];
            const order = {
                ID: ORDER_ID,
                IsSaved: false,
                Status: 'Draft',
                IsFreeOrder: true,
                FreeOrderReason: 'CEO welcome box',
                AmountPaid: 0,
                ProviderToUse: makeProvider([ROLE_FINANCE]),
                ContextCurrentUser: user,
                Fields: Object.entries(fields).map(([Name, f]) => ({ Name, ...f })),
                GetFieldByName: (name: string) => fields[name] ?? { Dirty: false, OldValue: null, Value: null },
                RegisterResultHistoryEntry: (res: { Message?: string }) => failures.push(res.Message ?? ''),
                ...extra,
            };
            Object.setPrototypeOf(order, OrderEntityServer.prototype);
            return { order: order as unknown as OrderEntityServer, failures };
        };

        type GateOrder = { passesFreeOrderGate: () => Promise<boolean> };

        // 1. Unauthorized user refused
        const unauth = makeServerOrder(
            {
                Status: { Dirty: false, OldValue: 'Draft', Value: 'Draft' },
                IsFreeOrder: { Dirty: true, OldValue: false, Value: true },
                FreeOrderReason: { Dirty: true, OldValue: null, Value: 'CEO welcome box' },
            },
            makeUser([ROLE_REP]),
        );
        expect(await (unauth.order as unknown as GateOrder).passesFreeOrderGate()).toBe(false);
        expect(unauth.failures[0]).toMatch(/do not have permission/i);

        // 2. Authorized user with missing reason refused
        const noReason = makeServerOrder(
            {
                Status: { Dirty: false, OldValue: 'Draft', Value: 'Draft' },
                IsFreeOrder: { Dirty: true, OldValue: false, Value: true },
                FreeOrderReason: { Dirty: false, OldValue: null, Value: '' },
            },
            makeUser([ROLE_FINANCE]),
            { FreeOrderReason: '' },
        );
        expect(await (noReason.order as unknown as GateOrder).passesFreeOrderGate()).toBe(false);
        expect(noReason.failures[0]).toBe(FREE_ORDER_REASON_REQUIRED);

        // 3. Authorized user with reason allowed
        const ok = makeServerOrder(
            {
                Status: { Dirty: true, OldValue: 'Draft', Value: 'Confirmed' },
                ConfirmedAt: { Dirty: false, OldValue: null, Value: null },
                IsFreeOrder: { Dirty: true, OldValue: false, Value: true },
                FreeOrderReason: { Dirty: true, OldValue: null, Value: 'CEO welcome box' },
            },
            makeUser([ROLE_FINANCE]),
            { Status: 'Confirmed' },
        );
        expect(await (ok.order as unknown as GateOrder).passesFreeOrderGate()).toBe(true);
        expect(ok.failures).toEqual([]);

        // 4. Unrelated post-confirm update (e.g., Notes) by unprivileged user allowed
        const postConfirm = makeServerOrder(
            {
                Status: { Dirty: false, OldValue: 'Confirmed', Value: 'Confirmed' },
                ConfirmedAt: { Dirty: false, OldValue: new Date(), Value: new Date() },
                IsFreeOrder: { Dirty: false, OldValue: true, Value: true },
                FreeOrderReason: { Dirty: false, OldValue: 'CEO welcome box', Value: 'CEO welcome box' },
                Notes: { Dirty: true, OldValue: null, Value: 'Shipped via FedEx' },
            },
            makeUser([ROLE_REP]),
            { IsSaved: true, Status: 'Confirmed' },
        );
        expect(await (postConfirm.order as unknown as GateOrder).passesFreeOrderGate()).toBe(true);

        // 5. Saved draft with active payment schedule is refused
        const withScheduleProvider = {
            Authorizations: [makeAuth([ROLE_FINANCE])],
            RunViews: vi.fn().mockResolvedValue([
                { Success: true, Results: [{ ID: 'sched-1' }] },
                { Success: true, Results: [] },
            ]),
        } as unknown as IMetadataProvider;
        const withSchedule = makeServerOrder(
            {
                Status: { Dirty: false, OldValue: 'Draft', Value: 'Draft' },
                IsFreeOrder: { Dirty: true, OldValue: false, Value: true },
                FreeOrderReason: { Dirty: true, OldValue: null, Value: 'CEO welcome box' },
            },
            makeUser([ROLE_FINANCE]),
            { IsSaved: true, ProviderToUse: withScheduleProvider },
        );
        expect(await (withSchedule.order as unknown as GateOrder).passesFreeOrderGate()).toBe(false);
        expect(withSchedule.failures[0]).toMatch(/payment schedule/i);

        // 6. Saved draft with pending/approved concessions is refused
        const withConcessionProvider = {
            Authorizations: [makeAuth([ROLE_FINANCE])],
            RunViews: vi.fn().mockResolvedValue([
                { Success: true, Results: [] },
                { Success: true, Results: [{ ID: 'conc-1' }] },
            ]),
        } as unknown as IMetadataProvider;
        const withConcession = makeServerOrder(
            {
                Status: { Dirty: false, OldValue: 'Draft', Value: 'Draft' },
                IsFreeOrder: { Dirty: true, OldValue: false, Value: true },
                FreeOrderReason: { Dirty: true, OldValue: null, Value: 'CEO welcome box' },
            },
            makeUser([ROLE_FINANCE]),
            { IsSaved: true, ProviderToUse: withConcessionProvider },
        );
        expect(await (withConcession.order as unknown as GateOrder).passesFreeOrderGate()).toBe(false);
        expect(withConcession.failures[0]).toMatch(/concessions/i);
    });

    it('returns $0 from OrderEntityServer.pendingLineNet on a free order even with catalog UnitPrice $150', () => {
        const order = {
            IsFreeOrder: true,
            _priceComponents: new Map(),
        };
        Object.setPrototypeOf(order, OrderEntityServer.prototype);
        const line = { Quantity: 2, UnitPrice: 150, ExtendedAmount: 300, DiscountPct: 0, DiscountAmount: 0 } as mjBizAppsOrdersOrderLineEntity;
        expect((order as unknown as { pendingLineNet: (l: mjBizAppsOrdersOrderLineEntity) => number }).pendingLineNet(line)).toBe(0);
    });
});

describe('Accounting & AR — 100% giveaway discount GL booking (Dr Sales Discounts / Cr Sales, $0 AR)', () => {
    it('OrderJournalEntryFactory.BuildDrafts books balanced Dr Sales Discounts / Cr Sales for gross value with $0 AR on a free order', async () => {
        const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
        engine._revenueRecognitionTypes = [
            {
                ID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
                Code: 'UpFront',
                DriverClass: 'UpFrontRevenueRecognitionDriver',
                IsDeferred: false,
                ScheduleBasis: 'AtBooking',
            },
        ];
        engine._productTypes = [
            {
                ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
                Code: 'Physical',
                DefaultRevenueRecognitionTypeID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
            },
        ];

        const resolveSpy = vi.fn().mockImplementation(async (role: string) => {
            if (role === 'Accounts Receivable') return 'gl-ar';
            if (role === 'Sales') return 'gl-sales';
            if (role === 'Sales Discounts') return 'gl-discounts';
            throw new Error(`Unexpected role: ${role}`);
        });
        const resolver = {
            Resolve: resolveSpy,
            ResolveForRecord: resolveSpy,
            TakeResolved: vi.fn().mockReturnValue([]),
        } as unknown as GLAccountResolver;
        const provider = makeProvider([ROLE_FINANCE], []);
        const user = makeUser([ROLE_FINANCE]);

        const factory = new OrderJournalEntryFactory(
            resolver,
            'entity-order-line',
            'entity-sub-term',
            'entity-charge-type',
            provider,
            user,
        );

        const freeOrder = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-FREE-001',
            CompanyID: COMPANY_ID,
            OrderDate: new Date('2026-12-31T00:00:00.000Z'),
            IsFreeOrder: true,
            FreeOrderReason: 'CEO welcome box',
        } as unknown as mjBizAppsOrdersOrderHeaderEntity;

        const line = {
            ID: LINE_ID,
            LineNumber: 1,
            ProductID: PRODUCT_ID,
            CompanyID: COMPANY_ID,
            Quantity: 2,
            UnitPrice: 150,
            ExtendedAmount: 300,
            DiscountPct: 1,
            DiscountAmount: 0,
            LineTax: 0,
            ChargeAmount: 0,
            LineTotalNet: 0,
            LineTotalGross: 0,
        } as unknown as mjBizAppsOrdersOrderLineEntity;

        const drafts = await factory.BuildDrafts(freeOrder, [line]);
        expect(drafts).toHaveLength(1);
        expect(drafts[0].IsBooking).toBe(true);
        const jeLines = drafts[0].Draft.Lines;
        expect(jeLines).toHaveLength(2);
        // Zero AR line — only Dr Sales Discounts 300 / Cr Sales 300
        expect(jeLines.find((l) => l.GLAccountID === 'gl-ar')).toBeUndefined();
        expect(jeLines.find((l) => l.GLAccountID === 'gl-discounts')?.DebitAmount).toBe(300);
        expect(jeLines.find((l) => l.GLAccountID === 'gl-sales')?.CreditAmount).toBe(300);
        expect(factory.DrainBilled().get(LINE_ID)).toBe(0);
        expect(factory.DrainRecognized().size).toBe(0);
    });

    it('OrderJournalEntryFactory.BuildDrafts mirrors Dr Sales / Cr Sales Discounts with $0 AR when reversing a free order line', async () => {
        const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
        engine._revenueRecognitionTypes = [
            {
                ID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
                Code: 'UpFront',
                DriverClass: 'UpFrontRevenueRecognitionDriver',
                IsDeferred: false,
                ScheduleBasis: 'AtBooking',
            },
        ];
        engine._productTypes = [
            {
                ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
                Code: 'Physical',
                DefaultRevenueRecognitionTypeID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
            },
        ];

        const resolveSpy = vi.fn().mockImplementation(async (role: string) => {
            if (role === 'Accounts Receivable') return 'gl-ar';
            if (role === 'Sales') return 'gl-sales';
            if (role === 'Sales Discounts') return 'gl-discounts';
            throw new Error(`Unexpected role: ${role}`);
        });
        const resolver = {
            Resolve: resolveSpy,
            ResolveForRecord: resolveSpy,
            TakeResolved: vi.fn().mockReturnValue([]),
        } as unknown as GLAccountResolver;
        const provider = makeProvider([ROLE_FINANCE], []);
        const user = makeUser([ROLE_FINANCE]);

        const factory = new OrderJournalEntryFactory(
            resolver,
            'entity-order-line',
            'entity-sub-term',
            'entity-charge-type',
            provider,
            user,
        );

        const reversalOrder = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-FREE-REV-001',
            CompanyID: COMPANY_ID,
            OrderDate: new Date('2026-12-31T00:00:00.000Z'),
            IsFreeOrder: false,
        } as unknown as mjBizAppsOrdersOrderHeaderEntity;

        const reversalLine = {
            ID: LINE_ID,
            LineNumber: 1,
            ProductID: PRODUCT_ID,
            CompanyID: COMPANY_ID,
            Quantity: -2,
            UnitPrice: 150,
            ExtendedAmount: -300,
            DiscountPct: 1,
            DiscountAmount: 0,
            LineTax: 0,
            ChargeAmount: 0,
            LineTotalNet: 0,
            LineTotalGross: 0,
        } as unknown as mjBizAppsOrdersOrderLineEntity;

        const drafts = await factory.BuildDrafts(reversalOrder, [reversalLine]);
        expect(drafts).toHaveLength(1);
        const jeLines = drafts[0].Draft.Lines;
        expect(jeLines).toHaveLength(2);
        expect(jeLines.find((l) => l.GLAccountID === 'gl-ar')).toBeUndefined();
        expect(jeLines.find((l) => l.GLAccountID === 'gl-sales')?.DebitAmount).toBe(300);
        expect(jeLines.find((l) => l.GLAccountID === 'gl-discounts')?.CreditAmount).toBe(300);
    });

    it('RaisePriceBelowEngineExceptions skips free orders with zero exceptions raised', async () => {
        const outcome = await RaisePriceBelowEngineExceptions(
            {
                OrderHeaderID: ORDER_ID,
                OrderNumber: 'ORD-FREE-001',
                IsFreeOrder: true,
                Lines: [],
                BusinessDay: async () => '2026-12-31',
            },
            makeProvider([ROLE_FINANCE]),
            makeUser([ROLE_FINANCE]),
        );
        expect(outcome).toEqual({ Uncovered: 0, Created: 0 });
    });

    it('InvoiceBehavior.BuildDocuments shows catalog ListSubtotal with a 100% Discount and $0.00 AmountDue on a free order', () => {
        const docs = BuildDocuments({
            Order: {
                ID: ORDER_ID,
                OrderNumber: 'ORD-FREE-001',
                OrderType: 'Sale',
                OrderDate: '2026-12-31',
                Status: 'Confirmed',
                CompanyID: COMPANY_ID,
                CompanyName: 'Acme Corp',
                TotalGross: 0,
                AmountPaid: 0,
                Balance: 0,
                DueDate: null,
                ExternalDocumentNumber: null,
                ReversesOrderHeaderID: null,
                ReversesOrderNumber: null,
                ReversalReason: null,
                Description: null,
                PaymentTermsName: null,
                PaymentTermsNetDays: null,
                IsFreeOrder: true,
                FreeOrderReason: 'CEO welcome box',
            },
            Lines: [
                {
                    ID: LINE_ID,
                    LineNumber: 1,
                    ProductID: PRODUCT_ID,
                    ProductName: 'CEO Welcome Box',
                    ProductSKU: 'WB-01',
                    Description: null,
                    CompanyID: COMPANY_ID,
                    CompanyName: 'Acme Corp',
                    Quantity: 2,
                    UnitPrice: 150,
                    ExtendedAmount: 300,
                    DiscountPct: 1,
                    DiscountAmount: 0,
                    LineTotalNet: 0,
                    ChargeAmount: 0,
                    LineTax: 0,
                    LineTotalGross: 0,
                    ServicePeriodStart: null,
                    ServicePeriodEnd: null,
                    ParentOrderLineID: null,
                    IsRollupParent: false,
                    ReversesOrderLineID: null,
                },
            ],
            Charges: [],
            Adjustments: [],
            Payments: [],
            BillTo: { Name: 'Recipient Inc', AttentionOf: null, AddressLines: [], Email: null },
            ShipTo: null,
            AsOf: '2026-12-31',
        });

        expect(docs).toHaveLength(1);
        expect(docs[0].ListSubtotal).toBe(300);
        expect(docs[0].DiscountTotal).toBe(300);
        expect(docs[0].NetTotal).toBe(0);
        expect(docs[0].Gross).toBe(0);
        expect(docs[0].AmountDue).toBe(0);
        expect(docs[0].PaymentStatusLabel).toBe('Free');
        expect(docs[0].Ladder.some((r) => r.Kind === 'Discount')).toBe(true);
    });

    it('IssueOneUnit refuses to send an external invoice for a free order', async () => {
        const provider = makeProvider([ROLE_FINANCE], [
            {
                ID: ORDER_ID,
                OrderNumber: 'ORD-FREE-001',
                Status: 'Confirmed',
                CompanyID: COMPANY_ID,
                IsFreeOrder: true,
            },
        ]);
        const result = await IssueOneUnit(
            { OrderHeaderID: ORDER_ID, CompanyID: COMPANY_ID, OrderHeaderPaymentScheduleID: null },
            { Preview: false, AllowReissue: false },
            provider,
            makeUser([ROLE_FINANCE]),
        );
        expect(result.Success).toBe(false);
        expect(result.Message).toMatch(/free order/i);
    });

    it('reversing a line from a free order inherits catalog UnitPrice with a 100% discount (zero AR credit)', () => {
        const terms = InheritedTerms(
            {
                ID: 'line-free-1',
                ProductID: PRODUCT_ID,
                Quantity: 2,
                UnitPrice: 150,
                DiscountPct: 1,
                DiscountAmount: 0,
                ExtendedAmount: 300,
                LineTotalNet: 0,
                IsFreeOrder: true,
                ServicePeriodStart: new Date('2026-01-01T00:00:00.000Z'),
                ServicePeriodEnd: new Date('2026-12-31T00:00:00.000Z'),
            },
            -2,
            0,
        );
        expect(terms.UnitPrice).toBe(150);
        expect(terms.DiscountPct).toBe(1);
        expect(terms.DiscountAmount).toBe(0);
        expect(terms.ExtendedAmount).toBe(-300);
        expect(terms.ServicePeriodStart).toEqual(new Date('2026-01-01T00:00:00.000Z'));
        expect(terms.ServicePeriodEnd).toEqual(new Date('2026-12-31T00:00:00.000Z'));
    });

    it('reversing a paid order line still refunds its paid UnitPrice normally', () => {
        const terms = InheritedTerms(
            {
                ID: 'line-paid-1',
                ProductID: PRODUCT_ID,
                Quantity: 2,
                UnitPrice: 150,
                DiscountPct: 0,
                DiscountAmount: 0,
                ExtendedAmount: 300,
                LineTotalNet: 300,
                IsFreeOrder: false,
            },
            -2,
            0,
        );
        expect(terms.UnitPrice).toBe(150);
        expect(terms.ExtendedAmount).toBe(-300);
    });
});
