/**
 * Unit tests for CheckoutSessionService
 */
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import type { UserInfo } from '@memberjunction/core';

// The post-payment step record (#326): observed, not exercised — CheckoutStepLog has its own suite.
const stepMocks = vi.hoisted(() => {
    type Attempt = { Step: { StepName: string } | null; PreviousStatus: string | null; PreviousRetryable: boolean | null };
    return {
        Begin: vi.fn(async (_sessionID: string, stepName: string): Promise<Attempt> => ({ Step: { StepName: stepName }, PreviousStatus: null, PreviousRetryable: null })),
        Succeed: vi.fn(async () => undefined),
        Fail: vi.fn(async () => undefined),
        CloseIfOpen: vi.fn(async () => undefined),
        IsNewTerminalFailure: vi.fn((a: Attempt) => !(a.PreviousStatus === 'Failed' && a.PreviousRetryable === false)),
        Alert: vi.fn(async () => undefined),
    };
});

const mocks = vi.hoisted(() => {
    const mockWidgetSave = vi.fn().mockResolvedValue(true);
    const mockWidgetLoad = vi.fn().mockResolvedValue(true);
    const mockSessionSave = vi.fn().mockResolvedValue(true);
    const mockSessionLoad = vi.fn().mockResolvedValue(true);
    const mockOrderSave = vi.fn().mockResolvedValue(true);
    const mockOrderLoad = vi.fn().mockResolvedValue(true);
    const mockProductLoad = vi.fn().mockResolvedValue(true);
    const mockProductTypeLoad = vi.fn().mockResolvedValue(true);
    const mockPersonSave = vi.fn().mockResolvedValue(true);
    const mockIntentLoad = vi.fn().mockResolvedValue(true);
    const mockIntentSave = vi.fn().mockResolvedValue(true);
    const mockCaptureExecute = vi.fn().mockResolvedValue({
        Success: true,
        Output: { Success: true, PaymentHeaderID: 'ph-1', Status: 'Captured' }
    });

    const DEFAULT_WIDGET_CONFIG = JSON.stringify({
        productId: 'prod-1',
        theme: { primaryColor: '#2563eb' },
        allowCoupons: true,
        customUI: {
            css: '.custom-summit { border: 2px solid red; }',
            js: 'console.log("Summit Widget Loaded");',
            theme: { primaryColor: '#059669' }
        }
    });

    class MockCheckoutWidget {
        ID = 'widget-1';
        Name = 'Annual AI Summit Registration';
        CompanyID = 'c0000000-0000-4000-8000-000000000010';
        Status = 'Active';
        Configuration = DEFAULT_WIDGET_CONFIG;
        CustomCSS: string | null = null;
        CustomJS: string | null = null;
        Load = mockWidgetLoad;
        Save = mockWidgetSave;
        Validate() {
            return { Success: true, Errors: [] as unknown[] };
        }
    }

    class MockCheckoutSession {
        ID = 'sess-123';
        CheckoutWidgetID = 'widget-1';
        DistributionID = 'dist-1';
        ClientSessionKey = 'client-xyz';
        Email: string | null = null;
        PersonID: string | null = null;
        DraftOrderID: string | null = null;
        Status = 'Open';
        PaymentIntentID: string | null = null;
        MetadataJSON: string | null = null;
        ExpiresAt = new Date(Date.now() + 7200000);
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
        NewRecord = vi.fn();
        Load = mockSessionLoad;
        Save = mockSessionSave;
    }

    class MockProduct {
        ID = 'prod-1';
        Name = 'Conference VIP Pass';
        ProductTypeID = 'ptype-event';
        CompanyID = 'c0000000-0000-4000-8000-000000000010';
        MaxQuantityPerLine: number | null = null;
        Load = mockProductLoad;
    }

    class MockProductType {
        ID = 'ptype-event';
        Name = 'Event Registration';
        OrderLineExtensionEntity = 'MJ_BizApps_Orders: Event Order Lines';
        Configuration = JSON.stringify({
            unitMode: 'perUnit',
            customUI: {
                css: '.event-line { background: #f0fdf4; }',
                js: 'console.log("Event Type Hook");'
            }
        });
        Load = mockProductTypeLoad;
    }

    class MockPerson {
        ID = 'a0000000-0000-4000-8000-000000000101';
        Set = vi.fn();
        Get = vi.fn().mockReturnValue('a0000000-0000-4000-8000-000000000101');
        NewRecord = vi.fn();
        Save = mockPersonSave;
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
    }

    class MockPaymentIntent {
        ID = 'pi-row-1';
        Status = 'Succeeded';
        Amount = 100;
        PaymentProviderID = 'pp-1';
        ProviderIntentID = 'pi_gw_1';
        OrderHeaderID: string | null = null;
        BillToPersonID: string | null = null;
        BillToOrganizationID: string | null = null;
        LastEventAt: Date | null = null;
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
        Load = mockIntentLoad;
        Save = mockIntentSave;
    }

    const mockAddressSave = vi.fn().mockResolvedValue(true);
    const mockAddressLinkSave = vi.fn().mockResolvedValue(true);

    class MockAddress {
        ID = 'addr-1';
        Country: string | null = null;
        StateProvince: string | null = null;
        PostalCode: string | null = null;
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
        NewRecord = vi.fn();
        Save = mockAddressSave;
    }

    class MockAddressLink {
        AddressID: string | null = null;
        EntityID: string | null = null;
        RecordID: string | null = null;
        AddressTypeID: string | null = null;
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
        NewRecord = vi.fn();
        Save = mockAddressLinkSave;
    }

    class MockExtensionEntity {
        Set = vi.fn();
        Get = vi.fn();
        EntityInfo = {
            Fields: [
                { Name: 'PersonID', Type: 'uniqueidentifier', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'CheckInAt', Type: 'datetime', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: '__mj_CreatedAt', Type: 'datetimeoffset', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'DietaryPreferences', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'Comments', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'CustomCount', Type: 'int', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'IsVIP', Type: 'bit', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                { Name: 'AttendanceStatus', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: false, HasDefaultValue: true },
                { Name: 'BadgeName', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: false, HasDefaultValue: false },
                { Name: 'BadgeCompany', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: true, HasDefaultValue: false },
                { Name: 'BadgeTitle', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: true, HasDefaultValue: false }
            ]
        };
    }

    class MockOrderLine {
        ID = 'line-1';
        OrderHeaderID = 'order-999';
        ProductID = 'prod-1';
        Quantity = 1;
        LineNumber = 1;
        UnitPrice = 0;
        DiscountAmount = 0;
        LineTax: number | null = null;
        LineTotalGross: number | null = 0;
        Description: string | null = null;
        // Mirrors OrderLineEntityServer.PrepareForSave: the line total nets out DiscountAmount and adds LineTax.
        PrepareForSave = vi.fn().mockImplementation(() => {
            this.LineTotalGross = (this.UnitPrice ?? 0) * this.Quantity - (this.DiscountAmount ?? 0) + (this.LineTax ?? 0);
            return Promise.resolve();
        });
        extensionInstance = new MockExtensionEntity();
        Extension = {
            EnsureEntity: vi.fn().mockImplementation(() => Promise.resolve(this.extensionInstance))
        };
        EnsureISAChild = vi.fn().mockImplementation(() => Promise.resolve(this.extensionInstance));
        Choices = {
            Items: [] as Array<{ GroupKey?: string; GroupLabel?: string; OptionValue?: string; OptionLabel?: string }>,
            Create: vi.fn().mockImplementation(() => {
                const row = {};
                this.Choices.Items.push(row);
                return Promise.resolve(row);
            })
        };
    }

    class MockOrderHeader {
        ID = 'order-999';
        PromotionCodes = { Codes: [] as string[] };
        OrderNumber = 'ORD-2026-0001';
        CompanyID = 'c0000000-0000-4000-8000-000000000010';
        Status = 'Draft';
        Origin = 'Widget';
        SourceCheckoutWidgetID = 'widget-1';
        BillToPersonID: string | null = null;
        BillToOrganizationID: string | null = null;
        ShipToPersonID: string | null = null;
        BillToAddressID: string | null = null;
        ShipToAddressID: string | null = null;
        TotalGross = 0;
        AmountPaid = 0;
        OrderDate: Date | null = null;
        LatestResult = { Success: true, Message: '', CompleteMessage: '' };
        NewRecord = vi.fn();
        Load = mockOrderLoad;
        LoadWithLines = vi.fn().mockResolvedValue(true);
        Save = mockOrderSave;
        Confirm = vi.fn().mockImplementation(() => {
            this.Status = 'Confirmed';
            return Promise.resolve();
        });
        Lines = {
            Items: [] as MockOrderLine[],
            Create: vi.fn().mockImplementation(() => {
                const line = new MockOrderLine();
                line.ID = `line-${this.Lines.Items.length + 1}`;
                this.Lines.Items.push(line);
                return Promise.resolve(line);
            }),
            Add: vi.fn().mockImplementation((line: MockOrderLine) => {
                this.Lines.Items.push(line);
            }),
            Clear: vi.fn().mockImplementation(() => {
                this.Lines.Items = [];
            })
        };
        CheckoutAnswers = {
            Items: [] as Array<{ QuestionKey?: string; QuestionLabel?: string; Answer?: string; OtherText?: string | null }>,
            Create: vi.fn().mockImplementation(() => {
                const row = {};
                this.CheckoutAnswers.Items.push(row);
                return Promise.resolve(row);
            })
        };
    }

    const mockPricingPrice = vi.fn().mockImplementation((ctx: { Lines: MockOrderLine[] }) => {
        for (const line of ctx.Lines) {
            const price = line.UnitPrice ?? 0;
            line.UnitPrice = price;
            line.LineTotalGross = price * line.Quantity;
        }
        return Promise.resolve({});
    });

    class MockOrderPricingService {
        Price = mockPricingPrice;
    }

    return {
        DEFAULT_WIDGET_CONFIG,
        MockCheckoutWidget,
        MockCheckoutSession,
        MockProduct,
        MockProductType,
        MockPerson,
        MockPaymentIntent,
        MockExtensionEntity,
        MockOrderLine,
        MockOrderHeader,
        MockOrderPricingService,
        MockAddress,
        MockAddressLink,
        mockAddressSave,
        mockAddressLinkSave,
        mockPricingPrice,
        mockWidgetSave,
        mockWidgetLoad,
        mockSessionSave,
        mockSessionLoad,
        mockOrderSave,
        mockOrderLoad,
        mockProductLoad,
        mockProductTypeLoad,
        mockPersonSave,
        mockIntentLoad,
        mockIntentSave,
        mockCaptureExecute,
        mockClaimCreate: vi.fn().mockResolvedValue({ ID: 'claim-1' }),
        billingLinkRows: [] as Array<{ AddressID: string }>,
        billingAddressRows: [] as Array<{ ID: string }>,
        addressRunViewParams: [] as Array<{ EntityName: string; ExtraFilter?: string }>,
        mockOpenPaymentIntent: vi.fn().mockResolvedValue({
            Success: true,
            PaymentIntentID: 'pi-row-1',
            ProviderIntentID: 'pi_gw_1',
            Status: 'Processing',
            ClientSecret: 'cs_test_secret'
        }),
        mockWidgetInstance: new MockCheckoutWidget(),
        mockSessionInstance: new MockCheckoutSession(),
        mockOrderInstance: new MockOrderHeader(),
        mockProductInstance: new MockProduct(),
        mockProductTypeInstance: new MockProductType(),
        mockPersonInstance: new MockPerson(),
        mockPaymentIntentInstance: new MockPaymentIntent(),
        mockAddressInstance: new MockAddress(),
        mockAddressLinkInstance: new MockAddressLink(),
        lastRunViewParams: undefined as { EntityName?: string; MaxRows?: number; Fields?: string[]; ExtraFilter?: string } | undefined,
        sessionRunViewResults: undefined as Array<{ ID: string }> | undefined,
        sessionRunViewQueue: [] as unknown[][],
        /** Existing Person rows the e-mail lookup finds, keyed by normalized e-mail. */
        peopleByEmail: {} as Record<string, string>,
        personLookups: 0,
        /** Replaces the Event Order Lines fields the discovery reads, for one test. */
        extensionFieldsOverride: undefined as Array<Record<string, unknown>> | undefined,
        subscriptionRunViewResults: [] as Array<{ ProductID: string; Product: string }>,
        eventProductsRequiringAttendees: [] as string[],
        subscriptionRunViewParams: [] as Array<{ ExtraFilter?: string }>,
        /** Answers the read for subscriptions a gateway bills (option E): its filter names ProviderSubscriptionID. */
        providerBilledRunViewResults: [] as Array<{ ID: string; ProductID: string }>,
        termRunViewResults: [] as Array<{ ID: string; SubscriptionID: string; EndDate: Date }>,
        bundleItemRunViewResults: [] as Array<{ BundleProductID: string; ComponentProductID: string; Quantity: number }>,
        mockLoadOrdersEngine: vi.fn().mockResolvedValue(undefined),
        mockMemberResolve: vi.fn(),
        mockLookupMemberResolver: vi.fn(),
        mockIsMemberCode: vi.fn().mockResolvedValue(false),
        mockSettledNotBookedAlert: vi.fn().mockResolvedValue(undefined),
        mockProductBySKU: vi.fn((sku: string | null | undefined) => {
            const wanted = sku?.trim().toLowerCase();
            if (wanted === 'conf-2027') return { ID: 'prod-1', SKU: 'CONF-2027' };
            return undefined;
        }),
    };
});

vi.mock('@memberjunction/core-entities-server', () => ({
    IdentityClaimEngineServer: {
        Instance: {
            Config: () => Promise.resolve(),
            CreateClaim: (params: unknown, user?: unknown) => mocks.mockClaimCreate(params, user)
        }
    }
}));

const describeMocks = vi.hoisted(() => ({
    mockDescribeCheckoutSnapshot: vi.fn(),
    mockSendOrderDescription: vi.fn(),
}));

vi.mock('../IntentDescription.js', () => ({
    DescribeCheckoutSnapshot: (...args: unknown[]) => describeMocks.mockDescribeCheckoutSnapshot(...args),
    SendOrderDescriptionToGateway: (...args: unknown[]) => describeMocks.mockSendOrderDescription(...args),
}));

vi.mock('../CheckoutMemberDiscountResolver.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../CheckoutMemberDiscountResolver.js')>()),
    ResolveCheckoutMemberDiscountResolver: (key: string) => mocks.mockLookupMemberResolver(key),
    IsRegisteredMemberPromotionCode: (...args: unknown[]) => mocks.mockIsMemberCode(...args)
}));

vi.mock('../PaymentIntentService.js', () => ({
    SUPPORTED_PAYMENT_CURRENCY: 'USD',
    OpenPaymentIntent: (request: unknown, provider: unknown, user: unknown) => mocks.mockOpenPaymentIntent(request, provider, user)
}));

vi.mock('../CheckoutStepLog.js', () => ({
    CheckoutStepLog: {
        Begin: (...args: Parameters<typeof stepMocks.Begin>) => stepMocks.Begin(...args),
        Succeed: (...args: unknown[]) => stepMocks.Succeed(...args),
        Fail: (...args: unknown[]) => stepMocks.Fail(...args),
        CloseIfOpen: (...args: unknown[]) => stepMocks.CloseIfOpen(...args),
        IsNewTerminalFailure: (...args: Parameters<typeof stepMocks.IsNewTerminalFailure>) => stepMocks.IsNewTerminalFailure(...args),
    },
}));

vi.mock('../checkoutCaptureAlert.js', () => ({
    raiseCheckoutCaptureTerminalAlert: (...args: unknown[]) => stepMocks.Alert(...args),
    raiseCheckoutSettledNotBookedAlert: (...args: unknown[]) => mocks.mockSettledNotBookedAlert(...args),
}));

const renewalMocks = vi.hoisted(() => ({
    sellsSubscription: vi.fn().mockResolvedValue(false),
    findCustomer: vi.fn().mockResolvedValue(null),
    saveInstrument: vi.fn().mockResolvedValue({ Saved: false }),
    ensureCustomer: vi.fn().mockResolvedValue({ Success: true, ProviderCustomerRef: 'cus_new', WasExisting: false }),
    resolveProvider: null as null | ((...args: unknown[]) => unknown),
}));

const providerSubscriptionMocks = vi.hoisted(() => ({
    ensure: vi.fn().mockResolvedValue({ Success: true, Outcomes: [], Linked: 0, Deferred: 0, Alerts: 0, Message: '' }),
}));

vi.mock('../ProviderSubscriptions.js', () => ({
    EnsureProviderSubscriptionsOnOwnProvider: (...args: unknown[]) => providerSubscriptionMocks.ensure(...args),
}));

vi.mock('../CheckoutSavedInstrument.js', () => ({
    SnapshotSellsSubscription: (...args: unknown[]) => renewalMocks.sellsSubscription(...args),
    // The returning-buyer refusal's product test (./CheckoutPrePurchaseCheck.ts): every drafted product here renews.
    SellsSubscription: async () => true,
    FindReusableProviderCustomerRef: (...args: unknown[]) => renewalMocks.findCustomer(...args),
    SaveCheckoutInstrumentForRenewals: (...args: unknown[]) => renewalMocks.saveInstrument(...args),
}));

vi.mock('../PaymentProviderResolver.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../PaymentProviderResolver.js')>();
    return {
        ...actual,
        ResolvePaymentProvider: (...args: unknown[]) =>
            renewalMocks.resolveProvider
                ? renewalMocks.resolveProvider(...args)
                : (actual.ResolvePaymentProvider as (...a: unknown[]) => unknown)(...args),
    };
});

// The browser's publishable key (ResolveCheckoutPublishableKey has its own suite). Null runs the real one.
const publishableKeyMocks = vi.hoisted(() => ({
    resolve: null as null | ((...args: unknown[]) => unknown),
}));

vi.mock('../CheckoutPublishableKey.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../CheckoutPublishableKey.js')>();
    return {
        ...actual,
        ResolveCheckoutPublishableKey: (...args: unknown[]) =>
            publishableKeyMocks.resolve
                ? publishableKeyMocks.resolve(...args)
                : (actual.ResolveCheckoutPublishableKey as (...a: unknown[]) => unknown)(...args),
    };
});

// The update-card link's reads (#289). Null by default: an ordinary checkout's order is not a renewal.
const renewalPayMocks = vi.hoisted(() => ({
    verify: vi.fn(),
    loadOrder: vi.fn().mockResolvedValue(null),
    alreadyConfirmed: vi.fn().mockResolvedValue(false),
}));

vi.mock('../CheckoutRenewalPayment.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../CheckoutRenewalPayment.js')>();
    return {
        ...actual,
        VerifyRenewalPaymentToken: (...args: unknown[]) => renewalPayMocks.verify(...args),
        LoadRenewalPaymentOrder: (...args: unknown[]) => renewalPayMocks.loadOrder(...args),
        RenewalPaymentAlreadyConfirmed: (...args: unknown[]) => renewalPayMocks.alreadyConfirmed(...args),
        RenewalPaymentLinkSecret: () => 'test-secret',
    };
});

vi.mock('../CapturePaymentOperation.js', () => ({
    CapturePaymentOperation: class {
        ExecuteServer = (...args: unknown[]) => mocks.mockCaptureExecute(...args);
    }
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        Metadata: class {
            Entities = [
                {
                    Name: 'MJ_BizApps_Orders: Event Order Lines',
                    Fields: [
                        { Name: 'PersonID', Type: 'uniqueidentifier', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false },
                        { Name: 'DietaryPreferences', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: true, DisplayName: 'Dietary Preferences' },
                        { Name: 'Comments', Type: 'nvarchar', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: true, DisplayName: 'Special Requests' },
                        { Name: 'CustomCount', Type: 'int', AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: true, DisplayName: 'Custom Count' }
                    ],
                    ParentEntityFieldNames: new Set(['ID', 'ProductID', 'Quantity', 'UnitPrice'])
                },
                { Name: 'MJ_BizApps_Orders: Order Headers', ID: 'entity-order-headers-id', Fields: [] },
                { Name: 'MJ_BizApps_Common: People', ID: 'entity-people-id', Fields: [] }
            ];
            EntityByName = vi.fn().mockImplementation((name: string) => {
                if (mocks.extensionFieldsOverride && name === 'MJ_BizApps_Orders: Event Order Lines') {
                    return { Name: name, Fields: mocks.extensionFieldsOverride, ParentEntityFieldNames: new Set<string>() };
                }
                return this.Entities.find((e: { Name: string }) => e.Name.toLowerCase() === name.toLowerCase());
            });
            GetEntityObject = vi.fn().mockImplementation((name: string) => {
                if (name.includes('Address Links')) return Promise.resolve(mocks.mockAddressLinkInstance);
                if (name.includes('Addresses')) return Promise.resolve(mocks.mockAddressInstance);
                if (name.includes('Checkout Widgets')) return Promise.resolve(mocks.mockWidgetInstance);
                if (name.includes('Checkout Sessions')) return Promise.resolve(mocks.mockSessionInstance);
                if (name.includes('Order Headers')) return Promise.resolve(mocks.mockOrderInstance);
                if (name.includes('Payment Intents')) return Promise.resolve(mocks.mockPaymentIntentInstance);
                if (name.includes('Products') && !name.includes('Product Types')) return Promise.resolve(mocks.mockProductInstance);
                if (name.includes('Product Types')) return Promise.resolve(mocks.mockProductTypeInstance);
                if (name.includes('People') || name.includes('Persons')) return Promise.resolve(mocks.mockPersonInstance);
                return Promise.resolve({});
            });
        },
        RunView: class {
            RunView = vi.fn().mockImplementation((params: { EntityName: string; MaxRows?: number; Fields?: string[]; ExtraFilter?: string }) => {
                mocks.lastRunViewParams = params;
                if (params.EntityName.includes('Checkout Widget Distributions')) {
                    return Promise.resolve({
                        Success: true,
                        Results: [{ ID: 'dist-1', CheckoutWidgetID: 'widget-1', IsActive: true }]
                    });
                }
                if (params.EntityName.includes('Checkout Sessions')) {
                    return Promise.resolve({
                        Success: true,
                        Results: mocks.sessionRunViewQueue.shift() ?? mocks.sessionRunViewResults ?? [mocks.mockSessionInstance]
                    });
                }
                if (params.EntityName.includes('Address Types')) {
                    return Promise.resolve({ Success: true, Results: [{ ID: 'addrtype-billing' }] });
                }
                if (params.EntityName.includes('Address Links')) {
                    mocks.addressRunViewParams.push(params);
                    return Promise.resolve({ Success: true, Results: mocks.billingLinkRows });
                }
                if (params.EntityName.includes('Addresses')) {
                    mocks.addressRunViewParams.push(params);
                    return Promise.resolve({ Success: true, Results: mocks.billingAddressRows });
                }
                if (params.EntityName.includes('People') || params.EntityName.includes('Persons')) {
                    mocks.personLookups++;
                    const email = /Email = '(.*)'/.exec(params.ExtraFilter ?? '')?.[1];
                    const id = email ? mocks.peopleByEmail[email] : undefined;
                    return Promise.resolve({
                        Success: true,
                        Results: id ? [{ ID: id }] : []
                    });
                }
                if (params.EntityName.includes('Subscriptions')) {
                    mocks.subscriptionRunViewParams.push(params);
                    return Promise.resolve({
                        Success: true,
                        Results: (params.ExtraFilter ?? '').includes('ProviderSubscriptionID IS NOT NULL')
                            ? mocks.providerBilledRunViewResults
                            : mocks.subscriptionRunViewResults
                    });
                }
                if (params.EntityName.includes('Subscription Terms')) {
                    return Promise.resolve({ Success: true, Results: mocks.termRunViewResults });
                }
                if (params.EntityName.includes('Product Bundle Items')) {
                    return Promise.resolve({ Success: true, Results: mocks.bundleItemRunViewResults });
                }
                if (params.EntityName.includes('Event Products')) {
                    return Promise.resolve({
                        Success: true,
                        Results: mocks.eventProductsRequiringAttendees.map((ID) => ({ ID }))
                    });
                }
                if (params.EntityName.includes('Products') && !params.EntityName.includes('Product Types')) {
                    return Promise.resolve({
                        Success: true,
                        Results: [{ ID: 'prod-1' }]
                    });
                }
                return Promise.resolve({ Success: true, Results: [] });
            });
        }
    };
});

// `...actual` keeps the REAL `TodayAsDateValue`/`Today`/`ToISODate` (plain functions in
// `date-cell.ts`, backed by the real `BusinessTimeZoneEngine` singleton) live for these tests,
// exactly as the `@memberjunction/core` mock below does for `BaseEngine`/`LogStatus`. Only the
// entity/service classes the fixtures below construct are swapped for mocks.
vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/orders-entities')>();
    return {
        ...actual,
        OrderHeaderEntity: mocks.MockOrderHeader,
        OrderLineEntity: mocks.MockOrderLine,
        OrderPricingService: mocks.MockOrderPricingService,
        mjBizAppsOrdersOrderLineEntity: mocks.MockOrderLine,
        mjBizAppsOrdersCheckoutSessionEntity: mocks.MockCheckoutSession,
        mjBizAppsOrdersCheckoutWidgetDistributionEntity: class {},
        mjBizAppsOrdersCheckoutWidgetEntity: mocks.MockCheckoutWidget,
        mjBizAppsOrdersPaymentIntentEntity: mocks.MockPaymentIntent,
        mjBizAppsOrdersProductEntity: mocks.MockProduct,
        mjBizAppsOrdersProductTypeEntity: mocks.MockProductType,
        LoadOrdersEngine: mocks.mockLoadOrdersEngine,
        OrdersEngine: {
            Instance: {
                ProductBySKU: mocks.mockProductBySKU,
            },
        },
    };
});

import { CheckoutSessionService, NormalizeCheckoutPromotionCodes, PlanCheckoutPromotionCodes } from '../CheckoutSessionService.js';
import { CheckoutWidgetEntityServer } from '../CheckoutWidgetEntityServer.js';
import { CheckoutMemberDiscountNotConfiguredError } from '../CheckoutMemberDiscountResolver.js';
import { Metadata } from '@memberjunction/core';
import { BusinessTimeZoneEngine, type InstanceConfigurationRow } from '@mj-biz-apps/common-entities';
import { ToISODate } from '@mj-biz-apps/orders-entities';

const KEY = 'client-xyz';
const BILLING = { Country: 'US', StateProvince: 'IL', PostalCode: '60601' };
const testUser = { ID: 'test-user-1', Email: 'service@example.com' } as unknown as UserInfo;

/** A subscription the buyer's gateway bills (option E). */
const GATEWAY_BILLED_SUB = 'b0000000-0000-4000-8000-000000000110';

describe('CheckoutSessionService', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        (Metadata as unknown as { Provider: unknown }).Provider = {
            PlatformKey: 'sqlserver',
            ExecuteSQL: vi.fn().mockResolvedValue([{ ID: 'sess-123' }])
        };
        mocks.mockSessionInstance.Status = 'Open';
        mocks.mockSessionInstance.DraftOrderID = null;
        mocks.mockSessionInstance.PersonID = null;
        mocks.mockSessionInstance.Email = null;
        mocks.mockSessionInstance.PaymentIntentID = null;
        mocks.mockSessionInstance.MetadataJSON = null;
        mocks.mockSessionInstance.ClientSessionKey = KEY;
        mocks.mockSessionInstance.ExpiresAt = new Date(Date.now() + 7200000);
        mocks.mockOrderInstance.Status = 'Draft';
        mocks.mockOrderInstance.TotalGross = 0;
        mocks.mockOrderInstance.BillToPersonID = null;
        mocks.mockOrderInstance.ShipToPersonID = null;
        mocks.mockOrderInstance.BillToAddressID = null;
        mocks.mockOrderInstance.ShipToAddressID = null;
        mocks.mockAddressInstance = new mocks.MockAddress();
        mocks.mockAddressLinkInstance = new mocks.MockAddressLink();
        mocks.mockAddressSave.mockResolvedValue(true);
        mocks.mockAddressLinkSave.mockResolvedValue(true);
        mocks.mockOrderInstance.Lines.Items = [];
        mocks.mockOrderInstance.PromotionCodes.Codes = [];
        mocks.mockLookupMemberResolver.mockImplementation(() => ({ Resolve: mocks.mockMemberResolve }));
        mocks.mockMemberResolve.mockReset();
        mocks.mockIsMemberCode.mockReset().mockResolvedValue(false);
        mocks.mockOrderInstance.CheckoutAnswers.Items = [];
        mocks.mockWidgetInstance.Configuration = mocks.DEFAULT_WIDGET_CONFIG;
        mocks.mockWidgetInstance.CompanyID = 'c0000000-0000-4000-8000-000000000010';
        mocks.mockProductInstance.CompanyID = 'c0000000-0000-4000-8000-000000000010';
        mocks.mockProductInstance.ID = 'prod-1';
        mocks.lastRunViewParams = undefined;
        mocks.sessionRunViewResults = undefined;
        mocks.sessionRunViewQueue = [];
        mocks.peopleByEmail = {};
        mocks.personLookups = 0;
        mocks.billingLinkRows = [];
        mocks.billingAddressRows = [];
        mocks.addressRunViewParams = [];
        mocks.subscriptionRunViewResults = [];
        mocks.eventProductsRequiringAttendees = [];
        mocks.subscriptionRunViewParams = [];
        mocks.providerBilledRunViewResults = [];
        mocks.termRunViewResults = [];
        mocks.bundleItemRunViewResults = [];
        mocks.mockPaymentIntentInstance.Status = 'Succeeded';
        mocks.mockPaymentIntentInstance.Amount = 100;
        mocks.mockPaymentIntentInstance.PaymentProviderID = 'pp-1';
        mocks.mockPaymentIntentInstance.OrderHeaderID = null;
        mocks.mockPaymentIntentInstance.BillToPersonID = null;
        mocks.mockPaymentIntentInstance.LastEventAt = null;
        mocks.mockOrderInstance.AmountPaid = 0;
        mocks.mockIntentSave.mockResolvedValue(true);
        mocks.mockCaptureExecute.mockResolvedValue({
            Success: true,
            Output: { Success: true, PaymentHeaderID: 'ph-1', Status: 'Captured' }
        });
        mocks.mockWidgetLoad.mockResolvedValue(true);
        mocks.mockSessionLoad.mockResolvedValue(true);
        mocks.mockOrderLoad.mockResolvedValue(true);
        mocks.mockProductLoad.mockResolvedValue(true);
        mocks.mockProductTypeLoad.mockResolvedValue(true);
        mocks.mockIntentLoad.mockResolvedValue(true);
        mocks.mockSessionSave.mockResolvedValue(true);
        mocks.mockClaimCreate.mockResolvedValue({ ID: 'claim-1' });
        mocks.mockLoadOrdersEngine.mockResolvedValue(undefined);
        describeMocks.mockDescribeCheckoutSnapshot.mockResolvedValue(null);
        describeMocks.mockSendOrderDescription.mockResolvedValue(undefined);
        mocks.mockProductBySKU.mockImplementation((sku: string | null | undefined) => {
            const wanted = sku?.trim().toLowerCase();
            if (wanted === 'conf-2027') return { ID: 'prod-1', SKU: 'CONF-2027' };
            return undefined;
        });
    });

    describe('pay-renewal mode — the update-card link (#289)', () => {
        const SUB = '11111111-2222-4333-8444-555555555555';
        const ORDER_ID = 'aaaaaaaa-0000-4000-8000-000000000999';
        const RENEWAL = {
            OrderID: ORDER_ID,
            OrderNumber: 'ORD-000123',
            Status: 'Confirmed',
            CompanyID: 'c0000000-0000-4000-8000-000000000010',
            TotalGross: 1200,
            AmountPaid: 0,
            Balance: 1200,
            BillToPersonID: 'a0000000-0000-4000-8000-000000000007',
            BillToOrganizationID: null,
            NextDueDate: '2027-01-01',
            SubscriptionIDs: [SUB],
            Description: 'Annual Plan',
            SubscriptionNumber: 'SUB-000045',
            SourceCheckoutWidgetID: 'widget-1',
            RenewalCardProviderCustomerRef: 'cus_old',
            RenewalCardPaymentProviderID: 'pp-1',
            RenewalCardOwnerPersonID: 'a0000000-0000-4000-8000-000000000007',
            RenewalCardOwnerOrganizationID: null,
            Subscriptions: [{ ID: SUB, Status: 'Active', AutoRenew: true }],
            PayerPersonID: 'a0000000-0000-4000-8000-000000000007',
            PayerOrganizationID: null,
        };
        /** A gift: the renewal bills the beneficiary, person-7; the card is the buyer's, person-3. */
        const GIFT = { ...RENEWAL, RenewalCardOwnerPersonID: 'a0000000-0000-4000-8000-000000000003', PayerPersonID: 'a0000000-0000-4000-8000-000000000003' };
        const LINK_EXPIRES = new Date(Date.now() + 30 * 60_000);

        beforeEach(() => {
            renewalPayMocks.verify.mockReset().mockResolvedValue({ Valid: true, OrderID: ORDER_ID, SubscriptionID: SUB, ExpiresAt: LINK_EXPIRES });
            renewalPayMocks.loadOrder.mockReset().mockResolvedValue({ ...RENEWAL });
            renewalPayMocks.alreadyConfirmed.mockReset().mockResolvedValue(false);
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ paymentProviderId: 'pp-1', productId: 'prod-1' });
            mocks.sessionRunViewResults = [];
        });

        afterEach(() => {
            renewalPayMocks.loadOrder.mockReset().mockResolvedValue(null);
        });

        it('refuses a link whose token does not check out, saying only that it is invalid or expired', async () => {
            renewalPayMocks.verify.mockResolvedValue({ Valid: false, Reason: 'signature' });
            const res = await CheckoutSessionService.InitializeRenewalPaymentSession('bad.token', KEY, testUser);
            expect(res).toEqual({ Success: false, ErrorMessage: 'This payment link is not valid.' });
            renewalPayMocks.verify.mockResolvedValue({ Valid: false, Reason: 'expired' });
            expect((await CheckoutSessionService.InitializeRenewalPaymentSession('old.token', KEY, testUser)).ErrorMessage).toContain('expired');
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('refuses an order that is already paid, or already paid through a link', async () => {
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, Balance: 0 });
            expect((await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser)).ErrorMessage).toBe('This renewal is already paid.');
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL });
            renewalPayMocks.alreadyConfirmed.mockResolvedValue(true);
            expect((await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser)).ErrorMessage).toBe(
                'This renewal has already been paid through this link.'
            );
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('opens a session on the renewal order, in the widget that sold it, ending no later than the link', async () => {
            Object.assign(mocks.mockPersonInstance, { Load: vi.fn().mockResolvedValue(true), Email: 'buyer@example.com' });
            const res = await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser);
            expect(mocks.mockSessionInstance.Email).toBe('buyer@example.com');
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.DraftOrderID).toBe(ORDER_ID);
            expect(mocks.mockSessionInstance.CheckoutWidgetID).toBe('widget-1');
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-000000000007');
            expect(mocks.mockSessionInstance.ExpiresAt.getTime()).toBeLessThanOrEqual(LINK_EXPIRES.getTime());
            expect(res.RenewalPayment).toEqual({ OrderNumber: 'ORD-000123', Amount: 1200, Description: 'Annual Plan', SubscriptionNumber: 'SUB-000045', DueDate: '2027-01-01' });
            // The browser gets the public configuration only.
            expect(res.Configuration?.paymentProviderId).toBeUndefined();
        });

        it("hands the renewal browser the same resolved publishable key as an ordinary checkout", async () => {
            const resolve = vi.fn().mockResolvedValue({ Key: 'pk_test_from_env', Source: 'environment' });
            publishableKeyMocks.resolve = resolve;
            try {
                mocks.mockWidgetInstance.Configuration = JSON.stringify({
                    paymentProviderId: 'pp-1',
                    productId: 'prod-1',
                    stripePublishableKey: 'pk_test_from_widget',
                });
                const res = await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(res.Configuration?.stripePublishableKey).toBe('pk_test_from_env');
                expect(resolve).toHaveBeenCalledWith(expect.objectContaining({ paymentProviderId: 'pp-1' }), expect.any(String), testUser);
            } finally {
                publishableKeyMocks.resolve = null;
            }
        });

        it('a pay-renewal session cannot be drafted: the order is not re-priced', async () => {
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'buyer@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('This checkout pays an existing renewal order and cannot be changed.');
        });

        it('opens the intent for the open balance on the renewal order, keeping the card under the old card\'s customer', async () => {
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, AmountPaid: 200, Balance: 1000 });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.Amount).toBe(1000);
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as Record<string, unknown>;
            expect(request).toMatchObject({
                PaymentProviderID: 'pp-1',
                Amount: 1000,
                OrderHeaderID: ORDER_ID,
                BillToPersonID: 'a0000000-0000-4000-8000-000000000007',
                ProviderCustomerRef: 'cus_old',
                SaveInstrumentForReuse: true,
            });
            expect(String(request.IdempotencyKey)).toMatch(/^renewal-pay-sess-123-100000-k/);
            expect(mocks.mockSessionInstance.PaymentIntentID).toBe('pi-row-1');
        });

        it('refuses to open an intent once the renewal is paid', async () => {
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, Balance: 0 });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res).toMatchObject({ Success: false, ErrorMessage: 'This renewal is already paid.' });
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('completing refuses an unsettled payment and leaves the session open', async () => {
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockPaymentIntentInstance.Status = 'Processing';
            mocks.mockPaymentIntentInstance.ProviderIntentID = '';
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('has not settled');
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
            mocks.mockPaymentIntentInstance.ProviderIntentID = 'pi_gw_1';
        });

        it('completing books the payment against the renewal order and replaces the renewal card, creating no order', async () => {
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockPaymentIntentInstance.Amount = 1200;
            mocks.mockOrderInstance.Status = 'Confirmed';
            mocks.mockOrderInstance.TotalGross = 1200;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000007';
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res).toMatchObject({ Success: true, Status: 'Confirmed', OrderID: ORDER_ID, OrderNumber: 'ORD-000123' });
            expect(mocks.mockOrderSave).not.toHaveBeenCalled();
            const capture = mocks.mockCaptureExecute.mock.calls[0][0] as { Amount: number; Allocations: Array<{ OrderHeaderID: string; Amount: number }>; IdempotencyKey: string };
            expect(capture.Amount).toBe(1200);
            expect(capture.Allocations).toEqual([{ OrderHeaderID: 'order-999', Amount: 1200 }]);
            expect(capture.IdempotencyKey).toBe('checkout-complete:sess-123');
            expect(renewalMocks.saveInstrument).toHaveBeenCalledWith(
                expect.objectContaining({ OrderHeaderID: 'order-999', OwnerPersonID: 'a0000000-0000-4000-8000-000000000007', ReplaceCardOnSubscriptionIDs: [SUB] }),
                expect.anything(),
                testUser
            );
            // An update-card renewal creates no subscription, so nothing is handed to the gateway (option E).
            expect(providerSubscriptionMocks.ensure).not.toHaveBeenCalled();
        });

        it('refuses a cancelled subscription, or one no longer set to renew, on open and on pay (#683)', async () => {
            const refused = 'This subscription is no longer set to renew, so this renewal cannot be paid here. Contact us to renew.';
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, Subscriptions: [{ ID: SUB, Status: 'Canceled', AutoRenew: true }] });
            expect((await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser)).ErrorMessage).toBe(refused);
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, Subscriptions: [{ ID: SUB, Status: 'Active', AutoRenew: false }] });
            expect(await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser)).toMatchObject({ Success: false, ErrorMessage: refused });
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('on a gift, the session, the intent and the payment are the buyer\'s, who owns the declined card (#683)', async () => {
            renewalPayMocks.loadOrder.mockResolvedValue({ ...GIFT });
            Object.assign(mocks.mockPersonInstance, { Load: vi.fn().mockResolvedValue(true), Email: 'gift-buyer@example.com' });
            await CheckoutSessionService.InitializeRenewalPaymentSession('t.s', KEY, testUser);
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-000000000003');
            expect(mocks.mockSessionInstance.Email).toBe('gift-buyer@example.com');

            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            // The old card's customer is the buyer's own, so the new card joins it.
            expect(mocks.mockOpenPaymentIntent.mock.calls[0][0]).toMatchObject({ BillToPersonID: 'a0000000-0000-4000-8000-000000000003', ProviderCustomerRef: 'cus_old' });
        });

        it('completing a gift renewal books the payment to the buyer and files the card in the buyer\'s wallet (#683)', async () => {
            renewalPayMocks.loadOrder.mockResolvedValue({ ...GIFT });
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockPaymentIntentInstance.Amount = 1200;
            mocks.mockOrderInstance.Status = 'Confirmed';
            mocks.mockOrderInstance.TotalGross = 1200;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000007';
            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(mocks.mockCaptureExecute.mock.calls[0][0]).toMatchObject({ BillToPersonID: 'a0000000-0000-4000-8000-000000000003', BillToOrganizationID: null });
            expect(renewalMocks.saveInstrument).toHaveBeenCalledWith(
                expect.objectContaining({ OwnerPersonID: 'a0000000-0000-4000-8000-000000000003', ReplaceCardOnSubscriptionIDs: [SUB] }),
                expect.anything(),
                testUser
            );
        });

        it('a card the payer does not own never joins its gateway customer: the payer gets their own (#683)', async () => {
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, RenewalCardOwnerPersonID: null, RenewalCardOwnerOrganizationID: 'org-1' });
            renewalMocks.resolveProvider = async () => ({ EnsureCustomer: renewalMocks.ensureCustomer });
            try {
                mocks.mockSessionInstance.DraftOrderID = 'order-999';
                await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
                expect(renewalMocks.ensureCustomer).toHaveBeenCalledWith(expect.objectContaining({ BillToPersonID: 'a0000000-0000-4000-8000-000000000007' }));
                expect(mocks.mockOpenPaymentIntent.mock.calls[0][0]).toMatchObject({ BillToPersonID: 'a0000000-0000-4000-8000-000000000007', ProviderCustomerRef: 'cus_new' });
            } finally {
                renewalMocks.resolveProvider = null;
            }
        });

        it('an ordinary checkout capture passes no card to replace', async () => {
            renewalPayMocks.loadOrder.mockResolvedValue({ ...RENEWAL, SubscriptionIDs: [] });
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.Status = 'Confirmed';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000007';
            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(renewalMocks.saveInstrument).toHaveBeenCalledWith(
                expect.objectContaining({ ReplaceCardOnSubscriptionIDs: undefined }),
                expect.anything(),
                testUser
            );
        });
    });

    describe('InitializeSession', () => {
        it('requires a distribution slug and clientSessionKey', async () => {
            const res1 = await CheckoutSessionService.InitializeSession('', 'key-1');
            expect(res1.Success).toBe(false);

            const res2 = await CheckoutSessionService.InitializeSession('summit-2026', '');
            expect(res2.Success).toBe(false);
        });

        it('refuses a widget configured with a non-USD currency at widget load and on widget save (#818)', async () => {
            mocks.sessionRunViewResults = [];
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', currency: 'CAD' });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res).toEqual({
                Success: false,
                ErrorMessage: "Payments can only be taken in USD — 'CAD' is not supported, because orders do not yet record a currency.",
            });
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();

            const widget = new CheckoutWidgetEntityServer();
            widget.Configuration = JSON.stringify({ productId: 'prod-1', currency: 'EUR' });
            const validation = widget.Validate();
            expect(validation.Success).toBe(false);
            expect(validation.Errors[0]?.Message).toBe(
                "Payments can only be taken in USD — 'EUR' is not supported, because orders do not yet record a currency."
            );

            widget.Configuration = JSON.stringify({ productId: 'prod-1', currency: 'usd' });
            expect(widget.Validate().Success).toBe(true);
        });

        it('resumes only an open sale session, never a pay-renewal session for the same key (#782)', async () => {
            await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            const params = mocks.lastRunViewParams as { EntityName: string; ExtraFilter?: string } | undefined;
            expect(params?.EntityName).toContain('Checkout Sessions');
            expect(params?.ExtraFilter).toContain("Status = 'Open' AND DraftOrderID IS NULL");
        });

        it('resumes the session a concurrent call created when its own insert is refused (#782)', async () => {
            const concurrent = new mocks.MockCheckoutSession();
            concurrent.ID = 'sess-concurrent';
            mocks.sessionRunViewQueue = [[], [concurrent]];
            mocks.mockSessionSave.mockResolvedValueOnce(false);

            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);

            expect(res.Success).toBe(true);
            expect(res.SessionID).toBe('sess-concurrent');
        });

        it('fails when the insert is refused and no open session exists to resume', async () => {
            mocks.sessionRunViewQueue = [[], []];
            mocks.mockSessionSave.mockResolvedValueOnce(false);

            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('Checkout could not start just now. Please try again in a minute.');
        });

        it('expires a stale open session for the key instead of resuming it (#782)', async () => {
            const stale = new mocks.MockCheckoutSession();
            stale.ID = 'sess-stale';
            stale.ExpiresAt = new Date(Date.now() - 1000);
            stale.Save = vi.fn().mockResolvedValue(true);
            mocks.sessionRunViewQueue = [[stale]];

            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);

            expect(stale.Status).toBe('Expired');
            expect(stale.Save).toHaveBeenCalled();
            expect(res.Success).toBe(true);
            expect(res.SessionID).not.toBe('sess-stale');
        });

        it('retries marking a stale session Expired once, so it stops holding the index (#782)', async () => {
            const stale = new mocks.MockCheckoutSession();
            stale.ID = 'sess-stale';
            stale.ExpiresAt = new Date(Date.now() - 1000);
            stale.Save = vi.fn().mockResolvedValueOnce(false).mockResolvedValueOnce(true);
            mocks.sessionRunViewQueue = [[stale]];

            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);

            expect(stale.Save).toHaveBeenCalledTimes(2);
            expect(res.Success).toBe(true);
            expect(res.SessionID).not.toBe('sess-stale');
        });

        it('asks the buyer to retry shortly when a stale session cannot be expired (#782)', async () => {
            const stale = new mocks.MockCheckoutSession();
            stale.ID = 'sess-stale';
            stale.ExpiresAt = new Date(Date.now() - 1000);
            stale.Save = vi.fn().mockResolvedValue(false);
            mocks.sessionRunViewQueue = [[stale], [stale]];
            mocks.mockSessionSave.mockResolvedValueOnce(false);

            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('Checkout could not start just now. Please try again in a minute.');
        });

        it('initializes a session and extracts customUI configuration', async () => {
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.SessionID).toBe('sess-123');
            expect(res.WidgetName).toBe('Annual AI Summit Registration');
            expect(res.CustomCSS).toBe('.custom-summit { border: 2px solid red; }');
            expect(res.CustomJS).toBe('console.log("Summit Widget Loaded");');
            expect(res.Configuration?.customUI).toBeDefined();
        });

        it('merges ProductType customUI and unitMode under widget overlay, and fills productName', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productId: 'prod-1',
                title: 'Summit',
                customUI: { css: '.widget-wins { color: blue; }' },
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.productName).toBe('Conference VIP Pass');
            expect(res.Configuration?.unitMode).toBe('perUnit');
            expect(res.Configuration?.customUI?.css).toBe('.widget-wins { color: blue; }');
            expect(res.Configuration?.customUI?.js).toBe('console.log("Event Type Hook");');
        });

        it('auto-discovers extension fields from ProductType metadata when not explicitly specified', async () => {
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            const extFields = res.Configuration?.extensionFields as Array<{ name: string; label: string }>;
            expect(extFields).toBeDefined();
            expect(Array.isArray(extFields)).toBe(true);
            // Should contain core person fields plus discovered extension fields
            const names = extFields.map(f => f.name);
            expect(names).toContain('firstName');
            expect(names).toContain('lastName');
            expect(names).toContain('email');
            expect(names).toContain('dietaryPreferences');
            expect(names).toContain('comments');
            expect(names).toContain('customCount');
        });

        describe('field mapping (#583)', () => {
            type Discovered = { name: string; type: string; required: boolean; options?: Array<{ label: string; value: string }> };
            const discover = async (fields: Array<Record<string, unknown>>): Promise<Discovered[]> => {
                mocks.extensionFieldsOverride = fields;
                try {
                    const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
                    return res.Configuration?.extensionFields as Discovered[];
                } finally {
                    mocks.extensionFieldsOverride = undefined;
                }
            };
            const base = { AllowUpdateAPI: true, IsPrimaryKey: false, IsVirtual: false, AllowsNull: false };

            it('sends a value-list field its values as options, in sequence order', async () => {
                const fields = await discover([{
                    ...base, Name: 'AttendanceStatus', Type: 'nvarchar', Length: 40, MaxLength: 20, ValueListType: 'List',
                    EntityFieldValues: [
                        { Value: 'Attended', Sequence: 2 },
                        { Value: 'Registered', Sequence: 1 },
                        { Value: 'No Show', Sequence: 3 },
                    ],
                }]);
                const status = fields.find(f => f.name === 'attendanceStatus');
                expect(status?.type).toBe('select');
                expect(status?.options).toEqual([
                    { label: 'Registered', value: 'Registered' },
                    { label: 'Attended', value: 'Attended' },
                    { label: 'No Show', value: 'No Show' },
                ]);
            });

            it('does not require a NOT NULL field the database defaults', async () => {
                const fields = await discover([
                    { ...base, Name: 'AttendanceStatus', Type: 'nvarchar', MaxLength: 20, DefaultValue: 'Registered', HasDefaultValue: true },
                    { ...base, Name: 'BadgeName', Type: 'nvarchar', MaxLength: 100, DefaultValue: null, HasDefaultValue: false },
                ]);
                expect(fields.find(f => f.name === 'attendanceStatus')?.required).toBe(false);
                expect(fields.find(f => f.name === 'badgeName')?.required).toBe(true);
            });

            it('maps NVARCHAR(MAX) (Length -1) and long columns to a textarea, judged in characters', async () => {
                const fields = await discover([
                    { ...base, Name: 'Notes', Type: 'nvarchar', Length: -1, MaxLength: 0 },
                    { ...base, Name: 'Bio', Type: 'nvarchar', Length: 1000, MaxLength: 500 },
                    { ...base, Name: 'Nickname', Type: 'nvarchar', Length: 400, MaxLength: 200 },
                ]);
                expect(fields.find(f => f.name === 'notes')?.type).toBe('textarea');
                expect(fields.find(f => f.name === 'bio')?.type).toBe('textarea');
                expect(fields.find(f => f.name === 'nickname')?.type).toBe('text');
                expect(fields.find(f => f.name === 'nickname')?.options).toBeUndefined();
            });

            it('applies ProductTypeConfiguration.fieldOverrides (hidden, label, required, order) and inherits unitLabel', async () => {
                mocks.mockProductTypeInstance.Configuration = JSON.stringify({
                    unitMode: 'perUnit',
                    unitLabel: 'Attendee',
                    fieldOverrides: {
                        AttendanceStatus: { hidden: true },
                        BadgeName: { label: 'Preferred Badge Name', required: true, order: 1 },
                        DietaryPreferences: { label: 'Dietary Needs', order: 2 },
                    },
                });
                mocks.mockWidgetInstance.Configuration = JSON.stringify({
                    productId: 'prod-1',
                    allowDifferentBuyer: true,
                });
                mocks.extensionFieldsOverride = [
                    { ...base, Name: 'AttendanceStatus', Type: 'nvarchar', MaxLength: 20, DefaultValue: 'Registered', HasDefaultValue: true },
                    { ...base, Name: 'DietaryPreferences', Type: 'nvarchar', MaxLength: 500, AllowsNull: true },
                    { ...base, Name: 'BadgeName', Type: 'nvarchar', MaxLength: 100, AllowsNull: true },
                ];
                try {
                    const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
                    expect(res.Success).toBe(true);
                    expect(res.Configuration?.unitLabel).toBe('Attendee');
                    expect(res.Configuration?.allowDifferentBuyer).toBe(true);
                    const extFields = res.Configuration?.extensionFields as Array<{ name: string; label: string; required?: boolean }>;
                    expect(extFields.find(f => f.name === 'attendanceStatus')).toBeUndefined();
                    const badgeIdx = extFields.findIndex(f => f.name === 'badgeName');
                    const dietIdx = extFields.findIndex(f => f.name === 'dietaryPreferences');
                    expect(badgeIdx).toBeGreaterThanOrEqual(0);
                    expect(dietIdx).toBeGreaterThan(badgeIdx);
                    expect(extFields[badgeIdx].label).toBe('Preferred Badge Name');
                    expect(extFields[badgeIdx].required).toBe(true);
                } finally {
                    mocks.extensionFieldsOverride = undefined;
                }
            });
        });

        it('writes a SKU-resolved productId onto Configuration so the public host can draft a line', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productSku: 'CONF-2027',
                title: 'Summit',
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.productId).toBe('prod-1');
            expect(res.Configuration?.productSku).toBe('CONF-2027');
            expect(mocks.mockLoadOrdersEngine).toHaveBeenCalled();
            expect(mocks.mockProductBySKU).toHaveBeenCalledWith('CONF-2027');
        });

        it('still writes SKU-resolved productId when extensionFields are already authored', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productSku: 'CONF-2027',
                extensionFields: [{ name: 'seat', label: 'Seat', type: 'text' }],
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.productId).toBe('prod-1');
            expect(res.Configuration?.extensionFields).toEqual([
                { name: 'seat', label: 'Seat', type: 'text' },
            ]);
        });

        it('matches SKU case-insensitively through OrdersEngine.ProductBySKU', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productSku: 'conf-2027',
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.productId).toBe('prod-1');
        });

        it('does not invent a productId when the SKU is missing from the catalog cache', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productSku: 'NO-SUCH-SKU',
                title: 'Broken widget',
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.productId).toBeUndefined();
            expect(mocks.mockLoadOrdersEngine).toHaveBeenCalled();
        });

        it('allowlists public Configuration keys and drops secret-shaped and unknown keys', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productId: 'prod-1',
                stripePublishableKey: 'pk_test_ok',
                paymentWebhookSecret: 'whsec_leak_me',
                internalApiKey: 'sk_leak_me',
                accessToken: 'tok_leak',
                token: 'also_leak',
                paymentProviderId: 'pp-should-stay-server-side',
                signingKey: 'nope',
                allowAnyProduct: true,
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.stripePublishableKey).toBe('pk_test_ok');
            expect(res.Configuration?.productId).toBe('prod-1');
            expect(res.Configuration?.paymentWebhookSecret).toBeUndefined();
            expect(res.Configuration?.internalApiKey).toBeUndefined();
            expect(res.Configuration?.accessToken).toBeUndefined();
            expect(res.Configuration?.token).toBeUndefined();
            expect(res.Configuration?.paymentProviderId).toBeUndefined();
            expect(res.Configuration?.signingKey).toBeUndefined();
            expect(res.Configuration?.allowAnyProduct).toBeUndefined();
        });

        it('replaces the widget publishable key with the resolved one (the env key wins)', async () => {
            const resolve = vi.fn().mockResolvedValue({ Key: 'pk_live_from_env', Source: 'environment' });
            publishableKeyMocks.resolve = resolve;
            try {
                mocks.mockWidgetInstance.Configuration = JSON.stringify({
                    productId: 'prod-1',
                    paymentProviderId: '88eb5f2e-3005-4cab-ae24-a4fd48876e7b',
                    stripePublishableKey: 'pk_test_from_widget',
                });
                const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(res.Configuration?.stripePublishableKey).toBe('pk_live_from_env');
                expect(res.Configuration?.paymentProviderId).toBeUndefined();
                // The resolver sees the full server-side configuration, provider id included.
                expect(resolve).toHaveBeenCalledWith(
                    expect.objectContaining({ paymentProviderId: '88eb5f2e-3005-4cab-ae24-a4fd48876e7b' }),
                    'Annual AI Summit Registration',
                    testUser
                );
            } finally {
                publishableKeyMocks.resolve = null;
            }
        });

        it('omits stripePublishableKey when no key resolves', async () => {
            publishableKeyMocks.resolve = vi.fn().mockResolvedValue({ Key: undefined, Source: 'none' });
            try {
                mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', stripePublishableKey: '   ' });
                const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(res.Configuration && 'stripePublishableKey' in res.Configuration).toBe(false);
            } finally {
                publishableKeyMocks.resolve = null;
            }
        });

        it('still loads the checkout with the widget key when the provider id is unusable', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productId: 'prod-1',
                paymentProviderId: 'not-a-uuid',
                stripePublishableKey: 'pk_test_from_widget',
            });
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.Configuration?.stripePublishableKey).toBe('pk_test_from_widget');
        });
    });

    describe('UpdateDraft — promotion codes', () => {
        type PricedLine = { UnitPrice: number; LineTotalGross: number; Quantity: number; DiscountAmount?: number };
        /** Price each line at 599; a usable SAVE10 takes 59.90 off; anything else comes back unusable. */
        const priceWithCodes = (ctx: { Lines: PricedLine[]; PromotionCodes: string[] }) => {
            const unusable: Array<{ Code: string; Reason: string }> = [];
            for (const line of ctx.Lines) {
                line.UnitPrice = 599;
                line.DiscountAmount = 0;
                line.LineTotalGross = 599 * line.Quantity;
            }
            for (const code of ctx.PromotionCodes) {
                if (code.toUpperCase() === 'SAVE10') {
                    ctx.Lines[0].DiscountAmount = 59.9;
                    ctx.Lines[0].LineTotalGross -= 59.9;
                } else {
                    unusable.push({ Code: code, Reason: 'no such code' });
                }
            }
            return Promise.resolve({ UnusableCodes: unusable });
        };

        beforeEach(() => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', allowCoupons: true });
            mocks.mockPricingPrice.mockImplementation(priceWithCodes);
        });

        afterEach(() => {
            mocks.mockPricingPrice.mockImplementation((ctx: { Lines: PricedLine[] }) => {
                for (const line of ctx.Lines) {
                    line.LineTotalGross = (line.UnitPrice ?? 0) * line.Quantity;
                }
                return Promise.resolve({});
            });
        });

        it('prices the draft with a usable code, reports the discount, and keeps the code in the snapshot', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: [' SAVE10 '],
            });
            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(539.1);
            expect(res.Discount).toBe(59.9);
            expect(res.Subtotal).toBe(599);
            expect(res.Adjustments).toBe(-59.9);
            expect(res.AppliedPromotionCodes).toEqual(['SAVE10']);
            expect(res.UnusablePromotionCodes).toEqual([]);
            const priced = mocks.mockPricingPrice.mock.calls[0][0] as { PromotionCodes: string[] };
            expect(priced.PromotionCodes).toEqual(['SAVE10']);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!) as { PromotionCodes: string[]; TotalGross: number };
            expect(snapshot.PromotionCodes).toEqual(['SAVE10']);
            expect(snapshot.TotalGross).toBe(539.1);
        });

        it('prices at full price and says why when the code cannot be used, and does not keep it', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: ['NOPE'],
            });
            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(599);
            expect(res.UnusablePromotionCodes).toEqual([{ Code: 'NOPE', Reason: 'no such code' }]);
            expect(res.AppliedPromotionCodes).toEqual([]);
            expect((JSON.parse(mocks.mockSessionInstance.MetadataJSON!) as { PromotionCodes: string[] }).PromotionCodes).toEqual([]);
        });

        it('refuses a code when the widget does not take codes', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1' });
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: ['SAVE10'],
            });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/does not take promotion codes/i);
            expect(mocks.mockPricingPrice).not.toHaveBeenCalled();
        });

        it('refuses a typed code that a member resolver claims, before pricing (#358)', async () => {
            mocks.mockIsMemberCode.mockImplementation(async (ctx: { Code: string }) => ctx.Code === 'MEMBER20');
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: [' MEMBER20 '],
            });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/MEMBER20 cannot be entered/);
            expect(mocks.mockIsMemberCode.mock.calls[0][0]).toMatchObject({ Code: 'MEMBER20', CheckoutWidgetID: mocks.mockWidgetInstance.ID });
            expect(mocks.mockPricingPrice).not.toHaveBeenCalled();
        });

        it('refuses more than one code', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: ['SAVE10', 'OTHER'],
            });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/only 1 promotion code/i);
        });

        it('does not quote an undiscounted price when pricing fails with a code in play', async () => {
            mocks.mockPricingPrice.mockRejectedValueOnce(new Error('promotion lookup failed'));
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                PromotionCodes: ['SAVE10'],
            });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/could not be applied/i);
        });

        it('completes with the snapshot code: prices and books the order with it', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }],
                PromotionCodes: ['SAVE10'],
                TotalGross: 539.1,
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 539.1;

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            const priced = mocks.mockPricingPrice.mock.calls.at(-1)![0] as { PromotionCodes: string[] };
            expect(priced.PromotionCodes).toEqual(['SAVE10']);
            expect(mocks.mockOrderInstance.PromotionCodes.Codes).toEqual(['SAVE10']);
        });
    });

    describe('UpdateDraft', () => {
        it('rejects a ProductID that is not on the widget catalog', async () => {
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-other-campaign', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/does not sell that product/i);
        });

        it('rejects a draft when the widget catalog is empty (fail closed, not open catalog)', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ title: 'No product configured' });
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-1', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/not configured with a product/i);
        });

        it('allowlists a SKU-only widget from the OrdersEngine catalog cache', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productSku: 'CONF-2027' });
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-1', Quantity: 1 }],
                BILLING
            );
            expect(res.ErrorMessage ?? '').not.toMatch(/not configured with a product/i);
            expect(res.ErrorMessage ?? '').not.toMatch(/does not sell that product/i);
            expect(mocks.mockLoadOrdersEngine).toHaveBeenCalled();
            expect(mocks.mockProductBySKU).toHaveBeenCalledWith('CONF-2027');
        });

        it('rejects a product whose CompanyID is null even when the ProductID is in the catalog', async () => {
            mocks.mockProductInstance.CompanyID = null as unknown as string;
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-1', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/does not sell that product/i);
        });

        it('allowAnyProduct still requires the product to share the widget CompanyID', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ allowAnyProduct: true });
            mocks.mockProductInstance.CompanyID = 'other-company';
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-foreign', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/does not sell that product/i);
        });

        it('allowAnyProduct accepts a same-company ProductID that is not in productId/allowedProductIds', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ allowAnyProduct: true });
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-same-company-other-sku', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(true);
        });

        it('allowAnyProduct with no widget CompanyID refuses an arbitrary ProductID', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ allowAnyProduct: true });
            mocks.mockWidgetInstance.CompanyID = '' as unknown as string;
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-arbitrary', Quantity: 1 }],
                BILLING
            );
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/not configured for open-catalog sale/i);
        });

        it('rejects a mismatched client session key', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', 'wrong-key', 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('session key');
        });

        it('rejects and expires a session past its TTL', async () => {
            mocks.mockSessionInstance.ExpiresAt = new Date(Date.now() - 60_000);
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('expired');
            expect(mocks.mockSessionInstance.Status).toBe('Expired');
        });

        it('assembles draft order graph using order.Lines and saves state in session metadata', async () => {
            const linesInput = [
                { ProductID: 'prod-1', Quantity: 2 }
            ];

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'guest@example.com', linesInput, BILLING);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.Save).toHaveBeenCalled();
            expect(mocks.mockSessionInstance.MetadataJSON).toBeDefined();
            expect(res.Lines.length).toBe(1);
            expect(res.Lines[0].ProductID).toBe('prod-1');
        });

        it('does not create Person rows on the draft path (resolve-only)', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'guest@example.com', [
                { ProductID: 'prod-1', Quantity: 1, Attendees: [{ FirstName: 'Draft', LastName: 'Only', Email: 'draft@example.com' }] }
            ], BILLING);
            expect(res.Success).toBe(true);
            // The Person RunView lookup returns [] and creation must NOT run on drafts.
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
        });

        it('attaches attendee extension information for conference products', async () => {
            const linesInput = [
                {
                    ProductID: 'prod-1',
                    Quantity: 1,
                    Attendees: [
                        { FirstName: 'Alice', LastName: 'Smith', Email: 'alice@example.com', DietaryPreferences: 'Vegan' }
                    ]
                }
            ];

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'alice@example.com', linesInput, BILLING);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.Save).toHaveBeenCalled();
            expect(res.Lines[0].Description).toContain('Alice Smith');
        });

        it('handles generic polymorphic extension fields with type coercion, strictly enforces catalog derivation, and drops blocked fields', async () => {
            const linesInput = [
                {
                    ProductID: 'prod-1',
                    Quantity: 1,
                    ExtensionData: {
                        EntityName: 'AttackerMaliciousEntityOverride', // Client tries to override entity name
                        Fields: {
                            FirstName: 'Bob',
                            LastName: 'Jones',
                            Email: 'bob@example.com',
                            PersonID: 'attacker-injected-guid', // Blocked field
                            CheckInAt: '2026-01-01T00:00:00Z', // Blocked field
                            __mj_CreatedAt: '2026-01-01T00:00:00Z', // Blocked field
                            CustomCount: '42',
                            IsVIP: 'true'
                        }
                    }
                }
            ];

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'bob@example.com', linesInput, BILLING);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.Save).toHaveBeenCalled();
            expect(res.Lines[0].Description).toContain('Bob Jones');

            // Assert SubtypeSelector-backed zero-arg EnsureISAChild was used, NOT the client override
            const orderLine = mocks.mockOrderInstance.Lines.Items[0] as unknown as {
                EnsureISAChild: ReturnType<typeof vi.fn>;
                Extension: { EnsureEntity: ReturnType<typeof vi.fn> };
                extensionInstance: { Set: ReturnType<typeof vi.fn> };
            };
            expect(orderLine.EnsureISAChild).toHaveBeenCalledWith();
            expect(orderLine.EnsureISAChild).not.toHaveBeenCalledWith('AttackerMaliciousEntityOverride');

            // Assert blocked fields were never passed to Set
            expect(orderLine.extensionInstance.Set).not.toHaveBeenCalledWith('PersonID', 'attacker-injected-guid');
            expect(orderLine.extensionInstance.Set).not.toHaveBeenCalledWith('CheckInAt', expect.anything());
            expect(orderLine.extensionInstance.Set).not.toHaveBeenCalledWith('__mj_CreatedAt', expect.anything());
            // Assert allowed fields WERE set
            expect(orderLine.extensionInstance.Set).toHaveBeenCalledWith('CustomCount', 42);
            expect(orderLine.extensionInstance.Set).toHaveBeenCalledWith('IsVIP', true);
        });

        type ExtLine = { extensionInstance: { Set: ReturnType<typeof vi.fn> } };
        const draftWithFields = async (fields: Record<string, unknown>) => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'bob@example.com', [
                { ProductID: 'prod-1', Quantity: 1, ExtensionData: { Fields: fields } },
            ], BILLING);
            expect(res.Success).toBe(true);
            return (mocks.mockOrderInstance.Lines.Items[0] as unknown as ExtLine).extensionInstance.Set;
        };

        it('writes only the extension fields a widget lists, when it lists its own (#781)', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                ...JSON.parse(mocks.DEFAULT_WIDGET_CONFIG),
                extensionFields: [{ name: 'customCount', label: 'Count', type: 'number' }],
            });
            const set = await draftWithFields({ CustomCount: '7', IsVIP: 'true', Comments: 'staff only' });
            expect(set).toHaveBeenCalledWith('CustomCount', 7);
            expect(set).not.toHaveBeenCalledWith('IsVIP', expect.anything());
            expect(set).not.toHaveBeenCalledWith('Comments', expect.anything());
        });

        it('ignores a client key that is not an extension field the checkout presents (#781)', async () => {
            const set = await draftWithFields({ OrderLineID: 'x', NotAColumn: 'y', CustomCount: '3' });
            expect(set).toHaveBeenCalledWith('CustomCount', 3);
            expect(set.mock.calls.map(([name]) => name)).not.toContain('OrderLineID');
            expect(set.mock.calls.map(([name]) => name)).not.toContain('NotAColumn');
        });

        it('leaves a blank optional field to its database default and drops an unparseable number (#877)', async () => {
            const set = await draftWithFields({ AttendanceStatus: '', CustomCount: 'abc', BadgeName: 'Bob' });
            expect(set).not.toHaveBeenCalledWith('AttendanceStatus', expect.anything());
            expect(set).not.toHaveBeenCalledWith('CustomCount', expect.anything());
            expect(set).toHaveBeenCalledWith('BadgeName', 'Bob');
        });

        it('blocks writes to columns hidden by ProductTypeConfiguration.fieldOverrides', async () => {
            mocks.mockProductTypeInstance.Configuration = JSON.stringify({
                fieldOverrides: { Comments: { hidden: true } },
            });
            const set = await draftWithFields({ Comments: 'injected', CustomCount: '5' });
            expect(set).not.toHaveBeenCalledWith('Comments', expect.anything());
            expect(set).toHaveBeenCalledWith('CustomCount', 5);
        });

        it('maps auto-discovered company and title onto BadgeCompany and BadgeTitle', async () => {
            const set = await draftWithFields({ company: 'Sidecar', title: 'VP Innovation' });
            expect(set).toHaveBeenCalledWith('BadgeCompany', 'Sidecar');
            expect(set).toHaveBeenCalledWith('BadgeTitle', 'VP Innovation');
        });

        it('preserves explicit BadgeCompany and BadgeTitle over auto-discovered company and title', async () => {
            const set = await draftWithFields({ company: 'Fallback Co', BadgeCompany: 'Explicit Co', title: 'Fallback Title', BadgeTitle: 'Explicit Title' });
            expect(set).toHaveBeenCalledWith('BadgeCompany', 'Explicit Co');
            expect(set).toHaveBeenCalledWith('BadgeTitle', 'Explicit Title');
        });

        it('persists BuyerContact on the session snapshot when registering on behalf of someone else', async () => {
            const res = await CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'ea@example.com',
                [{ ProductID: 'prod-1', Quantity: 1, ExtensionData: { Fields: { FirstName: 'Taylor', LastName: 'Exec', Email: 'ceo@example.com' } } }],
                BILLING,
                undefined,
                { BuyerContact: { FirstName: 'Morgan', LastName: 'Assistant' } }
            );
            expect(res.Success).toBe(true);
            const snap = JSON.parse(mocks.mockSessionInstance.MetadataJSON) as { BuyerContact?: { FirstName?: string; LastName?: string } };
            expect(snap.BuyerContact).toEqual({ FirstName: 'Morgan', LastName: 'Assistant' });
        });

        it('rejects invalid or out-of-range quantities in UpdateDraft', async () => {
            // Negative quantity
            const resNeg = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: -1 }], BILLING);
            expect(resNeg.Success).toBe(false);
            expect(resNeg.ErrorMessage).toContain('positive integer');

            // Zero quantity
            const resZero = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 0 }], BILLING);
            expect(resZero.Success).toBe(false);
            expect(resZero.ErrorMessage).toContain('positive integer');

            // Float quantity
            const resFloat = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 2.5 }], BILLING);
            expect(resFloat.Success).toBe(false);
            expect(resFloat.ErrorMessage).toContain('positive integer');

            // Exceeds maxQuantityPerLine
            mocks.mockProductInstance.MaxQuantityPerLine = 5;
            const resMax = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 10 }], BILLING);
            expect(resMax.Success).toBe(false);
            expect(resMax.ErrorMessage).toContain('exceeds maximum allowed quantity of 5');
            mocks.mockProductInstance.MaxQuantityPerLine = null;
        });

        it('applies the default server-side quantity ceiling when no max is configured', async () => {
            mocks.mockProductInstance.MaxQuantityPerLine = null;
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 101 }], BILLING);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('exceeds maximum allowed quantity of 100');
        });

        it('detaches a previously opened payment intent when the priced total changes', async () => {
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 250, BillingAddress: BILLING });

            // New pricing walk yields 0 (default mock) — total changed → intent detaches
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.PaymentIntentID).toBeNull();
        });

        it('splits multi-unit purchases into discrete lines when ProductType Configuration unitMode is perUnit', async () => {
            mocks.mockProductTypeInstance.Configuration = JSON.stringify({ unitMode: 'perUnit' });
            const linesInput = [
                {
                    ProductID: 'prod-1',
                    Quantity: 2,
                    Units: [
                        { FirstName: 'Attendee1', LastName: 'User', Email: 'a1@test.com' },
                        { FirstName: 'Attendee2', LastName: 'User', Email: 'a2@test.com' }
                    ]
                }
            ];

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a1@test.com', linesInput, BILLING);
            expect(res.Success).toBe(true);
            expect(res.Lines.length).toBe(2);
        });
    });

    describe('pre-purchase checks (#323)', () => {
        it('refuses a draft when the resolved Person already holds an Active or Trialing subscription to the product', async () => {
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001' };
            mocks.subscriptionRunViewResults = [{ ProductID: 'prod-1', Product: 'Annual Membership' }];

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('Annual Membership');
            expect(res.Refusal).toEqual({ Code: 'AlreadySubscribed', Source: 'built-in', ProductIDs: ['prod-1'] });
            const filter = mocks.subscriptionRunViewParams.find((p) => !(p.ExtraFilter ?? '').includes('ProviderSubscriptionID'))?.ExtraFilter ?? '';
            expect(filter).toContain("BeneficiaryPersonID = 'a0000000-0000-4000-8000-000000000001'");
            expect(filter).toContain("Status IN ('Active', 'Trialing')");
            // A refused draft persists nothing, so no payment intent can be opened against it.
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('allows the draft when the Person holds no subscription to the product', async () => {
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001' };

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);

            expect(res.Success).toBe(true);
            expect(res.Refusal).toBeUndefined();
        });

        it('skips the subscription lookup for a buyer with no Person yet', async () => {
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'new@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);

            expect(res.Success).toBe(true);
            expect(mocks.subscriptionRunViewParams).toHaveLength(0);
        });

        it('drops the Person found for a previous e-mail when the buyer changes it', async () => {
            mocks.mockSessionInstance.Email = 'first@example.com';
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-0000000000f1';

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'second@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);

            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.PersonID).toBeNull();
            expect(mocks.subscriptionRunViewParams).toHaveLength(0);
        });

        it("refuses a draft for another subscription when the buyer's gateway already bills one in the company, with the widget's wording (option E)", async () => {
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001' };
            mocks.providerBilledRunViewResults = [{ ID: GATEWAY_BILLED_SUB, ProductID: 'prod-other' }];
            mocks.termRunViewResults = [{ ID: 't1', SubscriptionID: GATEWAY_BILLED_SUB, EndDate: new Date('2027-10-30T00:00:00Z') }];
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                ...JSON.parse(mocks.mockWidgetInstance.Configuration || '{}'),
                providerBilledSubscriptionMessage: 'Already renewing on {renewalDate}. Buying for someone else? Use their email.',
            });

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('Already renewing on October 30, 2027. Buying for someone else? Use their email.');
            expect(res.Refusal).toEqual({ Code: 'ProviderBilledSubscription', Source: 'built-in', ProductIDs: ['prod-other'] });
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it("refuses to open a payment intent when the buyer's gateway now bills a subscription, with the widget's wording (option E)", async () => {
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING, Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({
                productId: 'prod-1',
                paymentProviderId: 'pp-1',
                currency: 'USD',
                providerBilledSubscriptionMessage: 'Already renewing on {renewalDate}.',
            });
            mocks.providerBilledRunViewResults = [{ ID: GATEWAY_BILLED_SUB, ProductID: 'prod-other' }];
            mocks.termRunViewResults = [{ ID: 't1', SubscriptionID: GATEWAY_BILLED_SUB, EndDate: new Date('2027-10-30T00:00:00Z') }];

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);

            expect(res).toMatchObject({ Success: false, ErrorMessage: 'Already renewing on October 30, 2027.' });
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('refuses to open a payment intent when a subscription is now held for a drafted product', async () => {
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING, Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', currency: 'USD' });
            mocks.subscriptionRunViewResults = [{ ProductID: 'prod-1', Product: 'Annual Membership' }];

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.Refusal?.Code).toBe('AlreadySubscribed');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('refuses a bundle draft and intent when the resolved Person already holds a component subscription (#982)', async () => {
            const BUNDLE = 'prod-bundle-1';
            const COMP = 'prod-comp-1';
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001' };
            mocks.bundleItemRunViewResults = [{ BundleProductID: BUNDLE, ComponentProductID: COMP, Quantity: 1 }];
            mocks.subscriptionRunViewResults = [{ ProductID: COMP, Product: 'Journal Subscription' }];
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: BUNDLE, paymentProviderId: 'pp-1', currency: 'USD' });

            const draftRes = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: BUNDLE, Quantity: 1 }], BILLING);
            expect(draftRes.Success).toBe(false);
            expect(draftRes.ErrorMessage).toContain('Journal Subscription');
            expect(draftRes.Refusal).toEqual({ Code: 'AlreadySubscribed', Source: 'built-in', ProductIDs: [COMP] });
            const filter = mocks.subscriptionRunViewParams.find((p) => !(p.ExtraFilter ?? '').includes('ProviderSubscriptionID'))?.ExtraFilter ?? '';
            expect(filter).toContain(`'${COMP}'`);

            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING, Lines: [{ ProductID: BUNDLE, Quantity: 1 }] });
            const intentRes = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(intentRes.Success).toBe(false);
            expect(intentRes.Refusal).toEqual({ Code: 'AlreadySubscribed', Source: 'built-in', ProductIDs: [COMP] });
        });
    });

    describe('UpdateDraft — payer follows the e-mail (#393)', () => {
        const draft = (email: string) =>
            CheckoutSessionService.UpdateDraft('sess-123', KEY, email, [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);
        const personLookups = () => mocks.personLookups;

        it('re-resolves the payer when a later draft carries a different e-mail', async () => {
            mocks.peopleByEmail = { 'first@example.com': 'a0000000-0000-4000-8000-00000000000a', 'second@example.com': 'a0000000-0000-4000-8000-00000000000b' };

            expect((await draft('first@example.com')).Success).toBe(true);
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-00000000000a');

            expect((await draft('second@example.com')).Success).toBe(true);
            expect(mocks.mockSessionInstance.Email).toBe('second@example.com');
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-00000000000b');
            expect(mocks.mockOrderInstance.BillToPersonID).toBe('a0000000-0000-4000-8000-00000000000b');
            expect(mocks.mockOrderInstance.ShipToPersonID).toBe('a0000000-0000-4000-8000-00000000000b');
        });

        it('keeps the payer when the e-mail differs only in case or whitespace', async () => {
            mocks.peopleByEmail = { 'first@example.com': 'a0000000-0000-4000-8000-00000000000a' };

            await draft('first@example.com');
            const lookupsAfterFirst = personLookups();
            expect((await draft('  First@Example.COM ')).Success).toBe(true);

            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-00000000000a');
            expect(personLookups()).toBe(lookupsAfterFirst);
        });

        it('clears the payer for an unknown new e-mail, and completion resolves the new one', async () => {
            mocks.peopleByEmail = { 'first@example.com': 'a0000000-0000-4000-8000-00000000000a' };

            await draft('first@example.com');
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-00000000000a');
            expect((await draft('new@example.com')).Success).toBe(true);
            expect(mocks.mockSessionInstance.PersonID).toBeNull();
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();

            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: BILLING, Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockOrderInstance.BillToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockOrderInstance.ShipToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
        });
    });

    describe('UpdateDraft — attribution', () => {
        const draft = (attribution?: unknown) =>
            CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, undefined, { Attribution: attribution });
        const stored = () => JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Attribution;

        it('keeps where the checkout came from with the draft', async () => {
            const res = await draft({ source: 'voice_agent', reference: 'conv-9' });
            expect(res.Success).toBe(true);
            expect(stored()).toEqual({ Source: 'voice_agent', Reference: 'conv-9' });
        });

        it('keeps it across a later draft that names none', async () => {
            await draft({ source: 'voice_agent', reference: 'conv-9' });
            await draft(undefined);
            expect(stored()).toEqual({ Source: 'voice_agent', Reference: 'conv-9' });
        });

        it('drops an attribution it cannot read rather than refusing the checkout', async () => {
            const res = await draft({ source: 'not valid!' });
            expect(res.Success).toBe(true);
            expect(stored()).toBeUndefined();
        });
    });

    describe('UpdateDraft — tracking', () => {
        const draft = (tracking?: unknown) =>
            CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, undefined, { Tracking: tracking });
        const stored = () => JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Tracking;

        it('keeps the page URL and captured cookies with the draft', async () => {
            const res = await draft({ pageUrl: 'https://example.com/pricing', cookies: { visitor: 'abc' } });
            expect(res.Success).toBe(true);
            expect(stored()).toEqual({ PageURL: 'https://example.com/pricing', Cookies: { visitor: 'abc' }, ReferrerHost: null });
        });

        it('merges a cookie set after the first draft with what that draft stored', async () => {
            await draft({ pageUrl: 'https://example.com/pricing', cookies: {} });
            await draft({ pageUrl: 'https://example.com/pricing', cookies: { visitor: 'abc' } });
            await draft(undefined);
            expect(stored()).toEqual({ PageURL: 'https://example.com/pricing', Cookies: { visitor: 'abc' }, ReferrerHost: null });
        });

        it('keeps the referrer host across drafts, and strips personal data from the page URL', async () => {
            await draft({ pageUrl: 'https://example.com/pricing?email=a%40b.com&utm_source=ad', referrer: 'https://www.google.com/search?q=x', cookies: {} });
            await draft({ pageUrl: 'https://example.com/pricing', cookies: { visitor: 'abc' } });
            expect(stored()).toEqual({ PageURL: 'https://example.com/pricing', Cookies: { visitor: 'abc' }, ReferrerHost: 'www.google.com' });
            expect(mocks.mockSessionInstance.MetadataJSON).not.toContain('a%40b.com');
        });

        it('drops tracking it cannot read rather than refusing the checkout', async () => {
            const res = await draft({ pageUrl: 'javascript:void(0)', cookies: { 'bad name': 'x' } });
            expect(res.Success).toBe(true);
            expect(stored()).toBeUndefined();
        });
    });

    describe('OpenPaymentIntentForSession', () => {
        it('rejects a mismatched client session key', async () => {
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', 'wrong-key', testUser);
            expect(res.Success).toBe(false);
        });

        it('refuses when the session has no balance due', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 0, BillingAddress: BILLING });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('no balance due');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('refuses when the widget has no paymentProviderId configured', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('paymentProviderId');
        });

        it('opens an intent from the server-priced snapshot amount and stamps the session', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', currency: 'USD' });

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.PaymentIntentID).toBe('pi-row-1');
            expect(res.ClientSecret).toBe('cs_test_secret');
            expect(res.Amount).toBe(100);
            expect(mocks.mockSessionInstance.PaymentIntentID).toBe('pi-row-1');
            // The amount passed to the provider is the SNAPSHOT total, never a caller input
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { Amount: number; PaymentProviderID: string };
            expect(request.Amount).toBe(100);
            expect(request.PaymentProviderID).toBe('pp-1');
        });

        it('describes the charge from the snapshot, since the order does not exist yet (#327)', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' } });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', currency: 'USD' });
            describeMocks.mockDescribeCheckoutSnapshot.mockResolvedValue('Annual Membership +1 more');

            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(describeMocks.mockDescribeCheckoutSnapshot.mock.calls[0][0]).toBe(mocks.mockSessionInstance.MetadataJSON);
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { Description?: string | null };
            expect(request.Description).toBe('Annual Membership +1 more');
        });

        describe('gateway receipt (#295)', () => {
            const open = async (config: Record<string, unknown>, email: string | null) => {
                mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: BILLING, TotalGross: 100 });
                mocks.mockSessionInstance.Email = email;
                mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', currency: 'USD', ...config });
                mocks.mockOpenPaymentIntent.mockClear();
                await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
                return mocks.mockOpenPaymentIntent.mock.calls[0][0] as { ReceiptEmail?: string | null; IdempotencyKey: string };
            };

            it('asks for no receipt unless the widget sets sendReceipt', async () => {
                const request = await open({}, 'Buyer@Example.com');
                expect(request.ReceiptEmail).toBeNull();
                expect(request.IdempotencyKey).toBe('checkout-sess-123-10000');
            });

            it("sends the receipt to the buyer's e-mail when the widget asks", async () => {
                const request = await open({ sendReceipt: true }, ' Buyer@Example.com ');
                expect(request.ReceiptEmail).toBe('buyer@example.com');
            });

            it('gives a different e-mail a different idempotency key, so the gateway does not refuse the reopen', async () => {
                const first = await open({ sendReceipt: true }, 'a@example.com');
                const second = await open({ sendReceipt: true }, 'b@example.com');
                const again = await open({ sendReceipt: true }, 'A@example.com');
                expect(first.IdempotencyKey).toMatch(/^checkout-sess-123-10000-r[0-9a-f]{12}$/);
                expect(second.IdempotencyKey).not.toBe(first.IdempotencyKey);
                expect(again.IdempotencyKey).toBe(first.IdempotencyKey);
                expect(first.IdempotencyKey).not.toContain('example');
            });
        });
    });

    describe('OpenPaymentIntentForSession — event attendees', () => {
        const EVENT_ID = 'e1c2d3e4-0000-4000-8000-000000000001';
        const open = async (line: Record<string, unknown>) => {
            mocks.eventProductsRequiringAttendees = [EVENT_ID];
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING, Lines: [{ ProductID: EVENT_ID, ...line }] });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: EVENT_ID, paymentProviderId: 'pp-1', currency: 'USD' });
            mocks.mockOpenPaymentIntent.mockClear();
            return CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
        };

        it('refuses to take payment for tickets without an attendee each', async () => {
            const res = await open({ Quantity: 3, ExtensionData: { Fields: { email: 'a@example.com' } } });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('each of the 3 attendees');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('opens the intent when every ticket has an attendee with an e-mail', async () => {
            const res = await open({
                Quantity: 2,
                ExtensionData: { Units: [{ email: 'a@example.com', FirstName: 'A' }, { Email: 'b@example.com', FirstName: 'B' }] },
            });
            expect(res.Success).toBe(true);
            expect(mocks.mockOpenPaymentIntent).toHaveBeenCalledTimes(1);
        });

        it('leaves an event that does not require attendees alone', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING, Lines: [{ ProductID: EVENT_ID, Quantity: 3 }] });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: EVENT_ID, paymentProviderId: 'pp-1', currency: 'USD' });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
        });
    });

    describe('OpenPaymentIntentForSession — automatic renewal', () => {
        const CONSENT = 'I agree this plan renews automatically every year until I cancel.';

        beforeEach(() => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: BILLING, TotalGross: 599 });
            renewalMocks.sellsSubscription.mockResolvedValue(false);
            renewalMocks.findCustomer.mockResolvedValue(null);
            renewalMocks.ensureCustomer.mockResolvedValue({ Success: true, ProviderCustomerRef: 'cus_new', WasExisting: false });
            renewalMocks.resolveProvider = async () => ({ EnsureCustomer: renewalMocks.ensureCustomer });
            (mocks.mockSessionInstance as unknown as Record<string, unknown>).AutoRenewConsentAt = null;
            (mocks.mockSessionInstance as unknown as Record<string, unknown>).AutoRenewConsentText = null;
        });

        afterEach(() => {
            renewalMocks.resolveProvider = null;
        });

        it('refuses to open an intent when the widget asks for the renewal agreement and the buyer did not give it', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', autoRenewConsentText: CONSENT });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser, { AutoRenewConsent: false });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('automatic renewal');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('records the widget’s own wording and the time when the buyer agrees', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', autoRenewConsentText: `  ${CONSENT}  ` });
            const before = Date.now();
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser, { AutoRenewConsent: true });
            expect(res.Success).toBe(true);
            const session = mocks.mockSessionInstance as unknown as { AutoRenewConsentText: string; AutoRenewConsentAt: Date };
            expect(session.AutoRenewConsentText).toBe(CONSENT);
            expect(session.AutoRenewConsentAt.getTime()).toBeGreaterThanOrEqual(before);
        });

        it('asks for no agreement when the widget sets no wording', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect((mocks.mockSessionInstance as unknown as { AutoRenewConsentAt: Date | null }).AutoRenewConsentAt).toBeNull();
        });

        it('keeps the card for a subscription, creating a gateway customer when the buyer has none', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            mocks.mockSessionInstance.Email = 'buyer@example.com';
            renewalMocks.sellsSubscription.mockResolvedValue(true);

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(renewalMocks.ensureCustomer).toHaveBeenCalledWith(
                expect.objectContaining({ ExistingProviderCustomerRef: null, Email: 'buyer@example.com', BillToPersonID: 'a0000000-0000-4000-8000-000000000001' }),
            );
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as {
                ProviderCustomerRef?: string;
                SaveInstrumentForReuse?: boolean;
                IdempotencyKey: string;
            };
            expect(request.ProviderCustomerRef).toBe('cus_new');
            expect(request.SaveInstrumentForReuse).toBe(true);
            expect(request.IdempotencyKey).toMatch(/^checkout-sess-123-59900-k[0-9a-f]{12}$/);
            expect(request.IdempotencyKey).not.toContain('cus_new');
        });

        it('decides from the draft, with no order on the session — the order is only created after payment', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            const snapshot = JSON.stringify({ PricedLines: [{ ProductID: 'prod-1' }], TotalGross: 599, BillingAddress: BILLING });
            mocks.mockSessionInstance.MetadataJSON = snapshot;
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            renewalMocks.sellsSubscription.mockResolvedValue(true);

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockSessionInstance.DraftOrderID).toBeNull();
            expect(renewalMocks.sellsSubscription).toHaveBeenCalledWith(snapshot, testUser);
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { ProviderCustomerRef?: string; SaveInstrumentForReuse?: boolean };
            expect(request.ProviderCustomerRef).toBe('cus_new');
            expect(request.SaveInstrumentForReuse).toBe(true);
        });

        it('keeps the card for a first-time buyer with no person yet, on a customer opened for the checkout', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.Email = 'New@Example.com';
            renewalMocks.sellsSubscription.mockResolvedValue(true);
            renewalMocks.ensureCustomer.mockResolvedValue({ Success: true, ProviderCustomerRef: 'cus_checkout', WasExisting: false });

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(renewalMocks.findCustomer).not.toHaveBeenCalled();
            const customerRequest = renewalMocks.ensureCustomer.mock.calls[0][0] as Record<string, unknown>;
            expect(customerRequest).toMatchObject({ ExistingProviderCustomerRef: null, Email: 'new@example.com', CheckoutSessionID: 'sess-123' });
            expect(customerRequest.BillToPersonID).toBeUndefined();
            expect(customerRequest.IdempotencyKey).toMatch(/^customer-checkout-sess-123-pp-1-[0-9a-f]{12}$/);
            expect(customerRequest.IdempotencyKey).not.toContain('example');
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { ProviderCustomerRef?: string; SaveInstrumentForReuse?: boolean };
            expect(request.ProviderCustomerRef).toBe('cus_checkout');
            expect(request.SaveInstrumentForReuse).toBe(true);
        });

        it('opens a new checkout customer, and a new intent key, when the first-time buyer changes e-mail', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            renewalMocks.sellsSubscription.mockResolvedValue(true);
            renewalMocks.ensureCustomer
                .mockResolvedValueOnce({ Success: true, ProviderCustomerRef: 'cus_a', WasExisting: false })
                .mockResolvedValueOnce({ Success: true, ProviderCustomerRef: 'cus_b', WasExisting: false });

            mocks.mockSessionInstance.Email = 'a@example.com';
            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            mocks.mockSessionInstance.Status = 'Open';
            mocks.mockSessionInstance.Email = 'b@example.com';
            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);

            const [first, second] = renewalMocks.ensureCustomer.mock.calls.map((c) => (c[0] as { IdempotencyKey: string }).IdempotencyKey);
            expect(second).not.toBe(first);
            const [intentA, intentB] = mocks.mockOpenPaymentIntent.mock.calls.map((c) => (c[0] as { IdempotencyKey: string }).IdempotencyKey);
            expect(intentB).not.toBe(intentA);
        });

        it('does not ask the gateway for a customer when there is neither a person nor an e-mail', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            renewalMocks.sellsSubscription.mockResolvedValue(true);

            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(renewalMocks.ensureCustomer).not.toHaveBeenCalled();
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { SaveInstrumentForReuse?: boolean };
            expect(request.SaveInstrumentForReuse).toBe(false);
        });

        it('reuses the customer the buyer already has with this provider', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            renewalMocks.sellsSubscription.mockResolvedValue(true);
            renewalMocks.findCustomer.mockResolvedValue('cus_existing');
            renewalMocks.ensureCustomer.mockResolvedValue({ Success: true, ProviderCustomerRef: 'cus_existing', WasExisting: true });

            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(renewalMocks.findCustomer).toHaveBeenCalledWith('a0000000-0000-4000-8000-000000000001', 'pp-1', testUser);
            expect(renewalMocks.ensureCustomer).toHaveBeenCalledWith(expect.objectContaining({ ExistingProviderCustomerRef: 'cus_existing' }));
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { ProviderCustomerRef?: string };
            expect(request.ProviderCustomerRef).toBe('cus_existing');
        });

        it('still sells when no customer can be had — the card is simply not kept', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';
            renewalMocks.sellsSubscription.mockResolvedValue(true);
            renewalMocks.ensureCustomer.mockResolvedValue({ Success: false, Reason: 'gateway refused' });

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { ProviderCustomerRef?: string; SaveInstrumentForReuse?: boolean; IdempotencyKey: string };
            expect(request.ProviderCustomerRef).toBeUndefined();
            expect(request.SaveInstrumentForReuse).toBe(false);
            expect(request.IdempotencyKey).toBe('checkout-sess-123-59900');
        });

        it('does not ask the gateway for a customer when nothing on the order renews', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.PersonID = 'a0000000-0000-4000-8000-000000000001';

            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(renewalMocks.ensureCustomer).not.toHaveBeenCalled();
            const request = mocks.mockOpenPaymentIntent.mock.calls[0][0] as { SaveInstrumentForReuse?: boolean };
            expect(request.SaveInstrumentForReuse).toBe(false);
        });
    });

    describe('CompleteCheckout — Persons after payment and per-unit details (#583)', () => {
        const pricedAt = (amount: number) =>
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = amount;
                    line.LineTotalGross = amount * line.Quantity;
                }
                return Promise.resolve({});
            });
        const snapshot = (lines: unknown[]) => JSON.stringify({ BillingAddress: BILLING, Lines: lines });
        const attendee = { FirstName: 'Ada', LastName: 'Attendee', Email: 'ada@example.com' };

        it('creates no Person when the payment is refused', async () => {
            mocks.mockSessionInstance.Email = 'new-buyer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = null;
            mocks.mockSessionInstance.MetadataJSON = snapshot([{ ProductID: 'prod-1', Quantity: 1, Units: [attendee] }]);
            pricedAt(100);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('creates the new payer and attendee once payment checks out, pricing the new buyer with no Person', async () => {
            mocks.mockSessionInstance.Email = 'new-buyer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = snapshot([{ ProductID: 'prod-1', Quantity: 1, Units: [attendee] }]);
            pricedAt(100);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            const priceCtx = mocks.mockPricingPrice.mock.calls[0][0] as { BillToPersonID: string | null };
            expect(priceCtx.BillToPersonID).toBeNull();
            expect(mocks.mockPersonSave).toHaveBeenCalledTimes(2);
            expect(mocks.mockOrderInstance.BillToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockOrderInstance.ShipToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
            const ext = mocks.mockOrderInstance.Lines.Items[0].extensionInstance;
            expect(ext.Set).toHaveBeenCalledWith('PersonID', 'a0000000-0000-4000-8000-000000000101');
        });

        it('prices an existing buyer with their Person and creates nothing', async () => {
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001', 'ada@example.com': 'a0000000-0000-4000-8000-0000000000ad' };
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = snapshot([{ ProductID: 'prod-1', Quantity: 1, Units: [attendee] }]);
            pricedAt(100);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            const priceCtx = mocks.mockPricingPrice.mock.calls[0][0] as { BillToPersonID: string | null };
            expect(priceCtx.BillToPersonID).toBe('a0000000-0000-4000-8000-000000000001');
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
            expect(mocks.mockOrderInstance.Lines.Items[0].extensionInstance.Set).toHaveBeenCalledWith('PersonID', 'a0000000-0000-4000-8000-0000000000ad');
        });

        it('refuses a per-unit line whose quantity differs from its sets of unit details', async () => {
            mocks.mockProductTypeInstance.Configuration = JSON.stringify({ unitMode: 'perUnit' });
            const lines = [{ ProductID: 'prod-1', Quantity: 3, Units: [attendee] }];

            const draft = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', lines, BILLING);
            expect(draft.Success).toBe(false);
            expect(draft.ErrorMessage).toContain('each of the 3 items');

            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.MetadataJSON = snapshot(lines);
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toContain('each of the 3 items');
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
        });

        it('still splits a per-unit line whose quantity matches its sets of unit details', async () => {
            mocks.mockProductTypeInstance.Configuration = JSON.stringify({ unitMode: 'perUnit' });
            mocks.peopleByEmail = { 'member@example.com': 'a0000000-0000-4000-8000-000000000001' };
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.MetadataJSON = snapshot([
                { ProductID: 'prod-1', Quantity: 2, Units: [attendee, { ...attendee, FirstName: 'Bo', Email: 'bo@example.com' }] },
            ]);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockOrderInstance.Lines.Items.map((l) => l.Quantity)).toEqual([1, 1]);
        });
    });

    describe('CompleteCheckout', () => {
        it('rejects a mismatched client session key', async () => {
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', 'wrong-key');
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('session key');
        });

        it('replays a Confirmed session idempotently, returning the existing order without re-booking', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(res.Status).toBe('Confirmed');
            expect(res.OrderID).toBe('order-999');
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('rejects and expires a session past its TTL', async () => {
            mocks.mockSessionInstance.ExpiresAt = new Date(Date.now() - 60_000);
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Expired');
        });

        it('confirms $0 order immediately, resolves the payer Person, and creates identity claim via IdentityClaimEngineServer', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(res.Status).toBe('Confirmed');
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalled();
            // The payer Person was created from the session email (name derived from local part)
            expect(mocks.mockSessionInstance.PersonID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockOrderInstance.BillToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockOrderInstance.ShipToPersonID).toBe('a0000000-0000-4000-8000-000000000101');
            // The claim ships the entity GUID (not the entity name) and the buyer email
            expect(mocks.mockClaimCreate).toHaveBeenCalled();
            const claimParams = mocks.mockClaimCreate.mock.calls[0][0] as { ClaimTypeName: string; EntityID: string; NormalizedEmail: string; SendEmail: boolean };
            expect(claimParams.ClaimTypeName).toBe('GuestOrder');
            // Claim e-mails stay off until a template and the portal base URL are configured (#583).
            expect(claimParams.SendEmail).toBe(false);
            expect(claimParams.EntityID).toBe('entity-order-headers-id');
            expect(claimParams.NormalizedEmail).toBe('guest@example.com');
            expect(res.ClaimToken).toBe('claim-1');
        });

        it('refuses completion when no payer can be resolved (no email captured)', async () => {
            mocks.mockSessionInstance.Email = null;
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('buyer email');
            expect(res.Status).toBe('Open');
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('confirms paid order when the payment intent has settled and covers the total', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 100;
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.Status).toBe('Confirmed');
            expect(mocks.mockSessionInstance.Status).toBe('Confirmed');
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalled();
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
            const captureInput = mocks.mockCaptureExecute.mock.calls[0][0] as {
                PaymentIntentID: string;
                Amount: number;
                TenderCode: string;
                IdempotencyKey: string;
                Allocations: Array<{ OrderHeaderID: string; Amount: number }>;
                PaymentDetail: { PaymentProviderID: string } | null;
            };
            expect(captureInput.PaymentIntentID).toBe('pi-row-1');
            expect(captureInput.Amount).toBe(100);
            expect(captureInput.TenderCode).toBe('CreditCard');
            expect(captureInput.IdempotencyKey).toBe('checkout-complete:sess-123');
            expect(captureInput.Allocations).toEqual([{ OrderHeaderID: 'order-999', Amount: 100 }]);
            expect(captureInput.PaymentDetail).toEqual({ PaymentProviderID: 'pp-1' });
            expect(mocks.mockPaymentIntentInstance.OrderHeaderID).toBe('order-999');
            // Second step of the gateway description (#327): the order number exists only now.
            expect(describeMocks.mockSendOrderDescription).toHaveBeenCalledTimes(1);
            expect(describeMocks.mockSendOrderDescription.mock.calls[0][0]).toBe(mocks.mockPaymentIntentInstance);
            expect(describeMocks.mockSendOrderDescription.mock.calls[0][1]).toBe('order-999');
        });

        it('captures on its own provider, not the shared Metadata.Provider, and releases it (#927)', async () => {
            // The page and the webhook capture the same session within a second. On the one shared
            // provider their transactions nest, and a rollback on one side undid the other's payment.
            const release = vi.fn().mockResolvedValue(undefined);
            const isolated = { ReleaseIndependentInstance: release };
            const shared = Metadata.Provider as unknown as Record<string, unknown>;
            shared.CreateIndependentInstance = vi.fn().mockResolvedValue(isolated);
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 100;
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });
            let releasedDuringCapture: boolean | undefined;
            mocks.mockCaptureExecute.mockImplementationOnce(async () => {
                releasedDuringCapture = release.mock.calls.length > 0;
                return { Success: true, Output: { Success: true } };
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
            const ctx = mocks.mockCaptureExecute.mock.calls[0][1] as { provider: unknown };
            expect(ctx.provider).toBe(isolated);
            expect(ctx.provider).not.toBe(Metadata.Provider);
            expect(releasedDuringCapture).toBe(false);
            expect(release).toHaveBeenCalledTimes(1);
        });

        it('does not resend the gateway description for an intent already stamped with its order (#327)', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' },
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.OrderHeaderID = 'order-999';
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
            expect(describeMocks.mockSendOrderDescription).not.toHaveBeenCalled();
        });

        describe('VAT location evidence (#480)', () => {
            const paidSession = () => {
                mocks.mockSessionInstance.Email = 'payer@example.com';
                mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
                mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                    BillingAddress: BILLING,
                    Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
                });
                mocks.mockPaymentIntentInstance.Status = 'Succeeded';
                mocks.mockPaymentIntentInstance.Amount = 100;
                mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                    for (const line of ctx.Lines) {
                        line.UnitPrice = 100;
                        line.LineTotalGross = 100 * line.Quantity;
                    }
                    return Promise.resolve({});
                });
            };
            const order = () => mocks.mockOrderInstance as unknown as { IPCountry: string | null; CardIssuingCountry: string | null };
            let retrieve: ReturnType<typeof vi.fn>;

            beforeEach(() => {
                retrieve = vi.fn().mockResolvedValue({
                    Success: true,
                    Status: 'Succeeded',
                    Instrument: { ProviderCustomerRef: null, ProviderInstrumentRef: 'pm_1', IssuingCountry: 'DE' },
                });
                renewalMocks.resolveProvider = async () => ({ RetrieveIntent: retrieve });
            });
            afterEach(() => {
                renewalMocks.resolveProvider = null;
            });

            it('records the IP country the edge passed and the issuing country of the card that paid', async () => {
                paidSession();
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser, { IPCountry: 'fr' });
                expect(res.Success).toBe(true);
                expect(order().IPCountry).toBe('FR');
                expect(order().CardIssuingCountry).toBe('DE');
                // The webhook had already settled the intent, so the gateway is read once, for the card.
                expect(retrieve).toHaveBeenCalledTimes(1);
                expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalled();
            });

            it('completes with both null when the IP country is unknown and the gateway reports no card country', async () => {
                paidSession();
                retrieve.mockResolvedValue({ Success: true, Status: 'Succeeded', Instrument: { ProviderCustomerRef: null, ProviderInstrumentRef: 'pm_1' } });
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser, { IPCountry: 'XX' });
                expect(res.Success).toBe(true);
                expect(order().IPCountry).toBeNull();
                expect(order().CardIssuingCountry).toBeNull();
            });

            it('completes with no card country when the gateway read fails', async () => {
                paidSession();
                retrieve.mockRejectedValue(new Error('gateway down'));
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(order().IPCountry).toBeNull();
                expect(order().CardIssuingCountry).toBeNull();
            });

            it('reuses the read that settled the intent rather than reading the gateway twice', async () => {
                paidSession();
                mocks.mockPaymentIntentInstance.Status = 'RequiresPayment';
                retrieve.mockResolvedValue({
                    Success: true,
                    Status: 'Succeeded',
                    Amount: 100,
                    Instrument: { ProviderCustomerRef: null, ProviderInstrumentRef: 'pm_1', IssuingCountry: 'GB' },
                });
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(order().CardIssuingCountry).toBe('GB');
                // Once in the paid gate; the capture path finds the intent settled and does not read again.
                expect(retrieve).toHaveBeenCalledTimes(1);
            });
        });

        describe('gateway read stamps the intent (#475)', () => {
            const unpaidSession = () => {
                mocks.mockSessionInstance.Email = 'payer@example.com';
                mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
                mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                    BillingAddress: BILLING,
                    Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
                });
                mocks.mockPaymentIntentInstance.Status = 'RequiresPayment';
                mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                    for (const line of ctx.Lines) {
                        line.UnitPrice = 100;
                        line.LineTotalGross = 100 * line.Quantity;
                    }
                    return Promise.resolve({});
                });
            };
            const intent = () => mocks.mockPaymentIntentInstance as unknown as { Status: string; LastEventAt: Date | null };
            let retrieve: ReturnType<typeof vi.fn>;

            beforeEach(() => {
                retrieve = vi.fn();
                renewalMocks.resolveProvider = async () => ({ RetrieveIntent: retrieve });
            });
            afterEach(() => {
                renewalMocks.resolveProvider = null;
            });

            it('saves a changed status with LastEventAt at or after the read, so an older webhook event cannot move it back', async () => {
                unpaidSession();
                retrieve.mockResolvedValue({ Success: true, Status: 'Succeeded', Amount: 100 });
                const stampedAtSave: Array<Date | null> = [];
                mocks.mockIntentSave.mockImplementation(async () => {
                    stampedAtSave.push(intent().LastEventAt);
                    return true;
                });
                const before = new Date();

                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                expect(res.Success).toBe(true);
                expect(intent().Status).toBe('Succeeded');
                expect(stampedAtSave[0]).toBeInstanceOf(Date);
                expect(stampedAtSave[0]!.getTime()).toBeGreaterThanOrEqual(before.getTime());
            });

            it('does not save or stamp when the gateway reports the same status and no amount', async () => {
                unpaidSession();
                retrieve.mockResolvedValue({ Success: true, Status: 'RequiresPayment' });

                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                expect(res.Success).toBe(false);
                expect(retrieve).toHaveBeenCalled();
                expect(mocks.mockIntentSave).not.toHaveBeenCalled();
                expect(intent().LastEventAt).toBeNull();
            });

            it('leaves the intent unchanged when the gateway read fails', async () => {
                unpaidSession();
                retrieve.mockRejectedValue(new Error('gateway down'));

                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                expect(res.Success).toBe(false);
                expect(intent().Status).toBe('RequiresPayment');
                expect(intent().LastEventAt).toBeNull();
                expect(mocks.mockIntentSave).not.toHaveBeenCalled();
            });

            describe('the webhook stamps the intent while the page is at the gateway (#939)', () => {
                // The stored PaymentIntent row. MJ's Save sends EVERY updatable field of the entity
                // object to spUpdate, not only the dirty ones, and a null nullable field goes with
                // its _Clear flag (SQLServerDataProvider.RenderSaveCallBinding). So a save of an
                // object loaded before someone else's write puts the old values back. This fake
                // table does the same: Load copies the row in, Save copies every field out.
                const FIELDS = ['Status', 'Amount', 'OrderHeaderID', 'BillToPersonID', 'BillToOrganizationID', 'ProviderEventID', 'LastEventAt'] as const;
                type IntentRow = Record<(typeof FIELDS)[number], unknown>;
                let stored: IntentRow;
                /** The next Load reads nothing, as when the database read fails. */
                let failNextLoad = false;
                const pi = () => mocks.mockPaymentIntentInstance as unknown as IntentRow;
                const EVENT_AT = new Date('2026-10-21T21:45:03Z');
                /** What applyEvent writes for payment_intent.succeeded (PaymentWebhookHandler.applyEvent). */
                const webhookStamps = () => {
                    stored.Status = 'Succeeded';
                    stored.LastEventAt = EVENT_AT;
                    stored.ProviderEventID = 'evt_page_race';
                };

                beforeEach(() => {
                    stored = {
                        Status: 'RequiresPayment',
                        Amount: 100,
                        OrderHeaderID: null,
                        BillToPersonID: null,
                        BillToOrganizationID: null,
                        ProviderEventID: null,
                        LastEventAt: null,
                    };
                    failNextLoad = false;
                    mocks.mockIntentLoad.mockImplementation(async () => {
                        if (failNextLoad) {
                            failNextLoad = false;
                            return false;
                        }
                        for (const f of FIELDS) pi()[f] = stored[f];
                        return true;
                    });
                    mocks.mockIntentSave.mockImplementation(async () => {
                        for (const f of FIELDS) stored[f] = pi()[f] ?? null;
                        return true;
                    });
                });
                afterEach(() => {
                    delete (mocks.mockPaymentIntentInstance as unknown as Record<string, unknown>).ProviderEventID;
                });

                it('keeps the event id the webhook stamped during the paid-gate read (ORD-002465, ORD-002467)', async () => {
                    unpaidSession();
                    // The page loaded the intent as RequiresPayment, then asks the gateway; the
                    // webhook's payment_intent.succeeded lands during that round trip.
                    retrieve.mockImplementation(async () => {
                        webhookStamps();
                        return { Success: true, Status: 'Succeeded', Amount: 100 };
                    });

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(res.Success).toBe(true);
                    // The duplicate check reads exactly this (PaymentWebhookHandler AlreadySeen).
                    expect(stored.ProviderEventID).toBe('evt_page_race');
                    // And the ordering line stays the gateway's event time (#475), not the page's clock.
                    expect(stored.LastEventAt).toEqual(EVENT_AT);
                    expect(stored.Status).toBe('Succeeded');
                });

                it('keeps the event id when the webhook stamps while the order details go to the gateway', async () => {
                    // The capture step loads the intent, sends the order description to the gateway,
                    // then saves OrderHeaderID: the same load, network call, whole-row save.
                    unpaidSession();
                    stored.Status = 'Succeeded';
                    describeMocks.mockSendOrderDescription.mockImplementationOnce(async () => {
                        stored.ProviderEventID = 'evt_late_event';
                        stored.LastEventAt = EVENT_AT;
                    });

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(res.Success).toBe(true);
                    expect(stored.OrderHeaderID).toBe('order-999');
                    expect(stored.ProviderEventID).toBe('evt_late_event');
                    expect(stored.LastEventAt).toEqual(EVENT_AT);
                });

                it('control: with no webhook in between, the page still stamps what the gateway said', async () => {
                    unpaidSession();
                    retrieve.mockResolvedValue({ Success: true, Status: 'Succeeded', Amount: 100 });
                    const before = new Date();

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(res.Success).toBe(true);
                    expect(stored.Status).toBe('Succeeded');
                    expect(stored.ProviderEventID).toBeNull();
                    expect((stored.LastEventAt as Date).getTime()).toBeGreaterThanOrEqual(before.getTime());
                    expect(stored.OrderHeaderID).toBe('order-999');
                });

                it('writes only what the webhook left out: a new amount goes on the fresh row and the stamp stays', async () => {
                    unpaidSession();
                    retrieve.mockImplementation(async () => {
                        webhookStamps();
                        return { Success: true, Status: 'Succeeded', Amount: 120 };
                    });

                    await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(stored.Amount).toBe(120);
                    expect(stored.Status).toBe('Succeeded');
                    expect(stored.ProviderEventID).toBe('evt_page_race');
                });

                it('writes nothing when the intent cannot be re-read after the gateway read', async () => {
                    unpaidSession();
                    retrieve.mockImplementation(async () => {
                        webhookStamps();
                        failNextLoad = true;
                        return { Success: true, Status: 'Succeeded', Amount: 100 };
                    });

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    // The page's copy still says RequiresPayment, so the paid gate refuses this call,
                    // as it does when the gateway read itself fails; the webhook's row is untouched.
                    expect(res.Success).toBe(false);
                    expect(mocks.mockIntentSave).not.toHaveBeenCalled();
                    expect(stored.ProviderEventID).toBe('evt_page_race');
                    expect(stored.LastEventAt).toEqual(EVENT_AT);
                });

                it('still stamps the order on the intent when it cannot be re-read after the order details go out', async () => {
                    unpaidSession();
                    stored.Status = 'Succeeded';
                    describeMocks.mockSendOrderDescription.mockImplementationOnce(async () => {
                        failNextLoad = true;
                    });

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(res.Success).toBe(true);
                    expect(stored.OrderHeaderID).toBe('order-999');
                });

                it('does not move a Succeeded intent back when the gateway read returns a non-settled status (#943)', async () => {
                    unpaidSession();
                    retrieve.mockImplementation(async () => {
                        webhookStamps();
                        return { Success: true, Status: 'Processing', Amount: 100 };
                    });

                    const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

                    expect(res.Success).toBe(true);
                    expect(stored.Status).toBe('Succeeded');
                    expect(stored.ProviderEventID).toBe('evt_page_race');
                    expect(stored.LastEventAt).toEqual(EVENT_AT);
                });
            });
        });

        it('still confirms the order when CapturePayment fails after commit', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 100;
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });
            mocks.mockCaptureExecute.mockResolvedValueOnce({
                Success: true,
                Output: { Success: false, Message: 'UnknownTender', Blockers: [{ Message: 'nope' }] }
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.OrderID).toBe('order-999');
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalled();
        });

        it('on Confirmed replay, books CapturePayment when the order is still unpaid', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000101';
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.OrderID).toBe('order-999');
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
        });

        it('keeps the card for renewal after a successful capture, and never before', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000101';
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';

            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(renewalMocks.saveInstrument).toHaveBeenCalledTimes(1);
            expect(renewalMocks.saveInstrument).toHaveBeenCalledWith(
                expect.objectContaining({
                    OrderHeaderID: mocks.mockOrderInstance.ID,
                    OwnerPersonID: 'a0000000-0000-4000-8000-000000000101',
                    PaymentProviderID: 'pp-1',
                    ProviderIntentID: 'pi_gw_1',
                    TenderCode: 'CreditCard',
                }),
                expect.anything(),
                testUser,
            );
            const order = mocks.mockCaptureExecute.mock.invocationCallOrder[0];
            const save = renewalMocks.saveInstrument.mock.invocationCallOrder[0];
            expect(save).toBeGreaterThan(order);
            // Then the order's new subscriptions go to a gateway that bills renewals, once the card is kept (option E, E2).
            expect(providerSubscriptionMocks.ensure).toHaveBeenCalledTimes(1);
            expect(providerSubscriptionMocks.ensure).toHaveBeenCalledWith(
                { OrderHeaderID: mocks.mockOrderInstance.ID, CheckoutPaymentProviderID: 'pp-1' },
                expect.anything(),
                testUser,
            );
            expect(providerSubscriptionMocks.ensure.mock.invocationCallOrder[0]).toBeGreaterThan(save);
        });

        it('a fault handing subscriptions to the gateway never turns a booked capture into a failed one (option E, E2)', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000101';
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];
            providerSubscriptionMocks.ensure.mockRejectedValueOnce(new Error('gateway exploded'));

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book).toMatchObject({ Attempted: true, Booked: true });
            expect(providerSubscriptionMocks.ensure).toHaveBeenCalledTimes(1);
            expect(stepMocks.Alert).not.toHaveBeenCalled();
        });

        it('does not try to keep the card when the capture fails', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000101';
            mocks.mockCaptureExecute.mockResolvedValueOnce({ Success: false, ErrorMessage: 'declined' });

            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(renewalMocks.saveInstrument).not.toHaveBeenCalled();
            expect(providerSubscriptionMocks.ensure).not.toHaveBeenCalled();
        });

        it('BookSettledCheckoutPaymentIfNeeded books CapturePayment for a Confirmed unpaid session', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-000000000101';
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book.Attempted).toBe(true);
            expect(book.Booked).toBe(true);
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
        });

        it('BookSettledCheckoutPaymentIfNeeded restamps an intent opened for an earlier payer with the order bill-to (#393)', async () => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = 'a0000000-0000-4000-8000-00000000000b';
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.BillToPersonID = 'a0000000-0000-4000-8000-00000000000a';

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book.Booked).toBe(true);
            expect(mocks.mockPaymentIntentInstance.BillToPersonID).toBe('a0000000-0000-4000-8000-00000000000b');
            expect(mocks.mockIntentSave).toHaveBeenCalled();
            const captureInput = mocks.mockCaptureExecute.mock.calls[0][0] as { BillToPersonID: string | null };
            expect(captureInput.BillToPersonID).toBe('a0000000-0000-4000-8000-00000000000b');
        });

        it('BookSettledCheckoutPaymentIfNeeded is a no-op when no Confirmed checkout session owns the intent', async () => {
            mocks.sessionRunViewResults = [];
            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-unrelated', testUser);
            expect(book.Attempted).toBe(false);
            expect(book.Booked).toBe(false);
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
        });

        it('skips CapturePayment for a $0 order even when a context user is present', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
        });

        it('rejects paid order confirmation when payment capture is missing', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = null;
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            // Make pricing service set total gross > 0
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('Cannot confirm paid order');
        });

        it('rejects paid order confirmation when the intent exists but has NOT settled', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.Status = 'Processing'; // opened, not paid
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('not settled');
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('rejects paid order confirmation when the settled amount does not cover the total', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 40; // less than the re-priced 100
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({});
            });

            mocks.mockSettledNotBookedAlert.mockClear();
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            // The buyer gets the plain refund wording; the amounts go to staff.
            expect(res.ErrorMessage).toMatch(/price of this order changed after you paid.*arrange a refund/);
            expect(res.ErrorMessage).not.toMatch(/settled payment amount/);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            // Money moved and no order booked: staff are alerted to refund.
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            const [sessionArg, intentArg, reasonArg] = mocks.mockSettledNotBookedAlert.mock.calls[0];
            expect(sessionArg).toBe('sess-123');
            expect(intentArg).toBe('pi-row-1');
            expect(reasonArg).toContain('does not cover');
        });

        it('rejects duplicate or concurrent CompleteCheckout calls when status is not Open', async () => {
            mocks.mockSessionInstance.Status = 'Abandoned';

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('Session is not in an Open status');
        });

        it('refuses a session still Processing once the wait for the other completion runs out', async () => {
            vi.useFakeTimers();
            try {
                mocks.mockSessionInstance.Status = 'Processing';

                const pending = CheckoutSessionService.CompleteCheckout('sess-123', KEY);
                await vi.advanceTimersByTimeAsync(31_000);
                const res = await pending;
                expect(res.Success).toBe(false);
                expect(res.ErrorMessage).toContain('Session is not in an Open status');
                expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            } finally {
                vi.useRealTimers();
            }
        });

        it('creates a single order line with Quantity 3 when unitMode is perLine', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{
                    ProductID: 'prod-1',
                    Quantity: 3,
                    ExtensionFields: { DietaryPreferences: 'Vegetarian' }
                }]
            });

            // Mock Product without perUnit configuration
            mocks.mockProductTypeInstance.Configuration = JSON.stringify({ unitMode: 'perLine' });
            mocks.mockProductInstance.MaxQuantityPerLine = null;

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(mocks.mockOrderInstance.Lines.Items).toHaveLength(1);
            expect(mocks.mockOrderInstance.Lines.Items[0].Quantity).toBe(3);
        });

        it('rejects invalid or out-of-range quantities in CompleteCheckout and unlatches session to Open', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: -3 }]
            });

            const resNeg = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(resNeg.Success).toBe(false);
            expect(resNeg.ErrorMessage).toContain('positive integer');
            expect(resNeg.Status).toBe('Open');

            mocks.mockSessionInstance.Status = 'Open';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 0 }]
            });
            const resZero = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(resZero.Success).toBe(false);
            expect(resZero.ErrorMessage).toContain('positive integer');
            expect(resZero.Status).toBe('Open');
        });

        it('recovers and unlatches session to Open when pricing or order execution throws an unexpected error', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            // Make PricingService throw an unexpected exception
            mocks.mockPricingPrice.mockRejectedValueOnce(new Error('Downstream GL mapping service timeout'));

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toContain('Downstream GL mapping service timeout');
        });

        it('reports success and never reverts to Open when a failure happens AFTER the order committed', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            // The session save after Confirm() fails — the order EXISTS; a revert-to-Open here
            // would let a retry book a second order.
            mocks.mockSessionSave.mockResolvedValue(false);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(res.OrderID).toBe('order-999');
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalledTimes(1);
            // The atomic Confirmed stamp ran instead
            const provider = (Metadata as unknown as { Provider: { ExecuteSQL: ReturnType<typeof vi.fn> } }).Provider;
            const stampCall = provider.ExecuteSQL.mock.calls.find((c: unknown[]) => String(c[0]).includes("'Confirmed'"));
            expect(stampCall).toBeDefined();
        });

        it('spawns two concurrent CompleteCheckout calls and books exactly ONE order via database CAS', async () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            let latchCount = 0;
            const mockExecuteSQL = vi.fn().mockImplementation((sql: string) => {
                if (String(sql).includes("'Processing'") && String(sql).includes("'Open'")) {
                    latchCount++;
                    return Promise.resolve(latchCount === 1 ? [{ ID: 'sess-123' }] : []);
                }
                return Promise.resolve([{ ID: 'sess-123' }]);
            });

            (Metadata as unknown as { Provider: unknown }).Provider = {
                PlatformKey: 'sqlserver',
                ExecuteSQL: mockExecuteSQL
            };

            const [res1, res2] = await Promise.all([
                CheckoutSessionService.CompleteCheckout('sess-123', KEY),
                CheckoutSessionService.CompleteCheckout('sess-123', KEY)
            ]);

            // The invariant that matters: exactly one booking. (The loser either errors on the
            // latch or — if it observed the winner's Confirmed state — replays the same order.)
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalledTimes(1);
            expect(res1.Success || res2.Success).toBe(true);
        });
    });

    describe('Verified-member discount (#324)', () => {
        const MEMBER_CONFIG = JSON.stringify({ productId: 'prod-1', memberDiscountResolver: 'TEST-MEMBER' });
        const TOKEN = 'signed.member.token';

        // Prices every line at 100, and takes 20 off each when the member code is presented —
        // the shape the promotion engine leaves behind (DiscountAmount on the line).
        const priceWithMemberCode = (unusable: Array<{ Code: string; Reason: string }> = []) =>
            (ctx: { PromotionCodes: string[]; Lines: Array<{ UnitPrice: number; Quantity: number; DiscountAmount: number; LineTotalGross: number }> }) => {
                const applies = ctx.PromotionCodes.includes('MEMBER20') && unusable.length === 0;
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.DiscountAmount = applies ? 20 : 0;
                    line.LineTotalGross = 100 * line.Quantity;
                }
                return Promise.resolve({ UnusableCodes: unusable });
            };

        beforeEach(() => {
            mocks.mockWidgetInstance.Configuration = MEMBER_CONFIG;
        });

        it('a verified token drafts the discounted total and snapshots the code, never the token', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20' });
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(80);
            expect(res.MemberDiscountApplied).toBe(true);
            expect(res.MemberDiscountMessage).toBeUndefined();
            expect(mocks.mockLookupMemberResolver).toHaveBeenCalledWith('TEST-MEMBER');
            expect(mocks.mockMemberResolve.mock.calls[0][0]).toMatchObject({
                MemberToken: TOKEN, CheckoutWidgetID: 'widget-1', CompanyID: 'c0000000-0000-4000-8000-000000000010', SessionID: 'sess-123', Email: 'member@example.com'
            });
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['MEMBER20']);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBe('MEMBER20');
            expect(snapshot.TotalGross).toBe(80);
            expect(mocks.mockSessionInstance.MetadataJSON).not.toContain(TOKEN);
        });

        it('a rejected token prices at full rate with the resolver message', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: null, Message: 'Membership has lapsed.' });
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(100);
            expect(res.MemberDiscountApplied).toBe(false);
            expect(res.MemberDiscountMessage).toBe('Membership has lapsed.');
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual([]);
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON!).MemberPromotionCode).toBeNull();
        });

        it('a resolver that throws prices at full rate with a generic message instead of failing the draft', async () => {
            mocks.mockMemberResolve.mockRejectedValue(new Error('verifier unreachable'));
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(100);
            expect(res.MemberDiscountApplied).toBe(false);
            expect(res.MemberDiscountMessage).toMatch(/could not be verified/);
        });

        it('a code the promotion engine declines prices at full rate, says why, and is not snapshotted', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20' });
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode([{ Code: 'member20', Reason: 'the code is outside its valid dates' }]));

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.TotalGross).toBe(100);
            expect(res.MemberDiscountApplied).toBe(false);
            expect(res.MemberDiscountMessage).toContain('the code is outside its valid dates');
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON!).MemberPromotionCode).toBeNull();
        });

        it('no token prices at full rate with no member fields and no resolver call', async () => {
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'guest@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser);

            expect(res.TotalGross).toBe(100);
            expect(res.MemberDiscountApplied).toBeUndefined();
            expect(res.MemberDiscountMessage).toBeUndefined();
            expect(mocks.mockLookupMemberResolver).not.toHaveBeenCalled();
        });

        it('refuses a token sent to a widget with no member discount resolver configured', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1' });

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/not configured to verify member tokens/);
            expect(mocks.mockPricingPrice).not.toHaveBeenCalled();
        });

        it('refuses a token when the configured resolver is not registered', async () => {
            mocks.mockLookupMemberResolver.mockImplementation(() => {
                throw new CheckoutMemberDiscountNotConfiguredError('nothing registered');
            });

            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, { MemberToken: TOKEN });

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/not configured to verify member tokens/);
        });

        it('/complete re-prices from the snapshot code, carries it on the order, and charges the discounted total', async () => {
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }],
                TotalGross: 80,
                MemberPromotionCode: 'MEMBER20'
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 80;
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(80);
            expect(mocks.mockOrderInstance.PromotionCodes.Codes).toEqual(['MEMBER20']);
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['MEMBER20']);
            expect(mocks.mockMemberResolve).not.toHaveBeenCalled();
            const captureInput = mocks.mockCaptureExecute.mock.calls[0][0] as { Amount: number };
            expect(captureInput.Amount).toBe(80);
        });

        it('/complete refuses with a plain message and alerts staff when the member code is declined after payment', async () => {
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }],
                TotalGross: 80,
                MemberPromotionCode: 'MEMBER20'
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 80;
            mocks.mockSettledNotBookedAlert.mockClear();
            // The promotion ended between the draft and the payment.
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode([{ Code: 'MEMBER20', Reason: 'the code is outside its valid dates' }]));

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toMatch(/member discount no longer applies/);
            expect(res.ErrorMessage).not.toMatch(/settled payment amount/);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            const [sessionArg, intentArg, reasonArg, userArg] = mocks.mockSettledNotBookedAlert.mock.calls[0];
            expect(sessionArg).toBe('sess-123');
            expect(intentArg).toBe('pi-row-1');
            expect(reasonArg).toContain('MEMBER20');
            expect(reasonArg).toContain('the code is outside its valid dates');
            expect(reasonArg).toContain('does not cover the order total (100)');
            expect(userArg).toBe(testUser);
        });

        it('/complete refuses with a plain message and alerts staff when a typed promotion code is declined after payment', async () => {
            mocks.mockSessionInstance.Email = 'buyer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }],
                TotalGross: 80,
                PromotionCodes: ['SPRING20']
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 80;
            mocks.mockSettledNotBookedAlert.mockClear();
            // The code ran out of uses between the draft and the payment.
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode([{ Code: 'SPRING20', Reason: 'the redemption limit has been reached' }]));

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/promotion code no longer applies.*arrange a refund/);
            expect(res.ErrorMessage).not.toMatch(/settled payment amount/);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            const reasonArg = mocks.mockSettledNotBookedAlert.mock.calls[0][2] as string;
            expect(reasonArg).toContain('SPRING20');
            expect(reasonArg).toContain('the redemption limit has been reached');
            expect(reasonArg).toContain('does not cover the order total (100)');
        });

        it('/complete with a declined member code but an unsettled payment keeps the usual refusal and raises no alert', async () => {
            mocks.mockSessionInstance.Email = 'member@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }],
                TotalGross: 80,
                MemberPromotionCode: 'MEMBER20'
            });
            mocks.mockPaymentIntentInstance.Status = 'Pending';
            mocks.mockPaymentIntentInstance.Amount = 80;
            mocks.mockSettledNotBookedAlert.mockClear();
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode([{ Code: 'MEMBER20', Reason: 'the redemption limit has been reached' }]));

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('not settled');
            expect(mocks.mockSettledNotBookedAlert).not.toHaveBeenCalled();
        });

        it('/complete without a snapshot code carries no promotion code', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: BILLING, Lines: [{ ProductID: 'prod-1', Quantity: 1 }], TotalGross: 100 });
            mocks.mockPricingPrice.mockImplementationOnce(priceWithMemberCode());

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(true);
            expect(res.TotalGross).toBe(100);
            expect(mocks.mockOrderInstance.PromotionCodes.Codes).toEqual([]);
        });
    });

    describe('Typed code and verified member token together (#358)', () => {
        const TOKEN = 'signed.member.token';
        const draft = () =>
            CheckoutSessionService.UpdateDraft('sess-123', KEY, 'member@example.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, testUser, {
                MemberToken: TOKEN,
                PromotionCodes: ['SAVE10'],
            });

        // Prices every line at 100. MEMBER20 takes 20 and SAVE10 takes 10 unless named in `declined`;
        // any other code is unusable. Like the engine, it writes a discount only when a code applies.
        const priceCodes = (declined: Record<string, string> = {}) =>
            (ctx: { PromotionCodes: string[]; Lines: Array<{ UnitPrice: number; Quantity: number; DiscountAmount: number; LineTotalGross: number }> }) => {
                const unusable: Array<{ Code: string; Reason: string }> = [];
                let discount = 0;
                for (const code of ctx.PromotionCodes) {
                    const off = ({ MEMBER20: 20, SAVE10: 10 } as Record<string, number>)[code];
                    if (off && !declined[code]) discount += off;
                    else unusable.push({ Code: code, Reason: declined[code] ?? 'no such code' });
                }
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    line.LineTotalGross = 100 * line.Quantity;
                    if (discount) line.DiscountAmount = discount;
                }
                return Promise.resolve({ UnusableCodes: unusable });
            };

        beforeEach(() => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', allowCoupons: true, memberDiscountResolver: 'TEST-MEMBER' });
        });

        afterEach(() => {
            mocks.mockPricingPrice.mockImplementation((ctx: { Lines: Array<{ UnitPrice: number; Quantity: number; LineTotalGross: number }> }) => {
                for (const line of ctx.Lines) {
                    line.LineTotalGross = (line.UnitPrice ?? 0) * line.Quantity;
                }
                return Promise.resolve({});
            });
        });

        it('by default the member code replaces the typed code, and the typed code is reported as not used', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20' });
            mocks.mockPricingPrice.mockImplementation(priceCodes());

            const res = await draft();

            expect(res.Success).toBe(true);
            expect(mocks.mockPricingPrice).toHaveBeenCalledTimes(1);
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['MEMBER20']);
            expect(res.TotalGross).toBe(80);
            expect(res.MemberDiscountApplied).toBe(true);
            expect(res.AppliedPromotionCodes).toEqual([]);
            expect(res.UnusablePromotionCodes).toEqual([{ Code: 'SAVE10', Reason: expect.stringMatching(/member discount applies instead/) }]);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBe('MEMBER20');
            expect(snapshot.PromotionCodes).toEqual([]);
        });

        it("a resolver that yields lets the typed code price, and says the member discount was set aside", async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20', TypedCode: 'Yield' });
            mocks.mockPricingPrice.mockImplementation(priceCodes());

            const res = await draft();

            expect(mocks.mockPricingPrice).toHaveBeenCalledTimes(1);
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['SAVE10']);
            expect(res.TotalGross).toBe(90);
            expect(res.MemberDiscountApplied).toBe(false);
            expect(res.MemberDiscountMessage).toMatch(/code you entered is used instead/);
            expect(res.AppliedPromotionCodes).toEqual(['SAVE10']);
            expect(res.UnusablePromotionCodes).toEqual([]);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBeNull();
            expect(snapshot.PromotionCodes).toEqual(['SAVE10']);
        });

        it('a resolver that stacks prices both codes together, and keeps both for completion', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20', TypedCode: 'Stack' });
            mocks.mockPricingPrice.mockImplementation(priceCodes());

            const res = await draft();

            expect(mocks.mockPricingPrice).toHaveBeenCalledTimes(1);
            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['SAVE10', 'MEMBER20']);
            expect(res.TotalGross).toBe(70);
            expect(res.MemberDiscountApplied).toBe(true);
            expect(res.AppliedPromotionCodes).toEqual(['SAVE10']);
            expect(res.UnusablePromotionCodes).toEqual([]);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBe('MEMBER20');
            expect(snapshot.PromotionCodes).toEqual(['SAVE10']);
        });

        it('a misspelt precedence takes the default rather than stacking', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20', TypedCode: 'stack' });
            mocks.mockPricingPrice.mockImplementation(priceCodes());

            const res = await draft();

            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['MEMBER20']);
            expect(res.TotalGross).toBe(80);
        });

        it('when the member code wins but the engine declines it, the typed code is priced instead', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20' });
            mocks.mockPricingPrice.mockImplementation(priceCodes({ MEMBER20: 'the code is outside its valid dates' }));

            const res = await draft();

            expect(mocks.mockPricingPrice.mock.calls.map((c) => c[0].PromotionCodes)).toEqual([['MEMBER20'], ['SAVE10']]);
            expect(res.TotalGross).toBe(90);
            expect(res.MemberDiscountApplied).toBe(false);
            expect(res.MemberDiscountMessage).toContain('the code is outside its valid dates');
            expect(res.AppliedPromotionCodes).toEqual(['SAVE10']);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBeNull();
            expect(snapshot.PromotionCodes).toEqual(['SAVE10']);
        });

        it('when the typed code wins but the engine declines it, the member code is priced instead', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20', TypedCode: 'Yield' });
            mocks.mockPricingPrice.mockImplementation(priceCodes({ SAVE10: 'the redemption limit has been reached' }));

            const res = await draft();

            expect(mocks.mockPricingPrice.mock.calls.map((c) => c[0].PromotionCodes)).toEqual([['SAVE10'], ['MEMBER20']]);
            expect(res.TotalGross).toBe(80);
            expect(res.MemberDiscountApplied).toBe(true);
            expect(res.UnusablePromotionCodes).toEqual([{ Code: 'SAVE10', Reason: 'the redemption limit has been reached' }]);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBe('MEMBER20');
            expect(snapshot.PromotionCodes).toEqual([]);
        });

        it('when the engine declines both, the draft prices at full rate and explains each', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20' });
            mocks.mockPricingPrice.mockImplementation(priceCodes({ MEMBER20: 'ended', SAVE10: 'used up' }));

            const res = await draft();

            expect(res.TotalGross).toBe(100);
            expect(res.MemberDiscountMessage).toContain('ended');
            expect(res.UnusablePromotionCodes).toEqual([{ Code: 'SAVE10', Reason: 'used up' }]);
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON!);
            expect(snapshot.MemberPromotionCode).toBeNull();
            expect(snapshot.PromotionCodes).toEqual([]);
        });

        it('an unrecognised precedence value takes the default, so the member code replaces the typed one', async () => {
            mocks.mockMemberResolve.mockResolvedValue({ PromotionCode: 'MEMBER20', TypedCode: 'yield' });
            mocks.mockPricingPrice.mockImplementation(priceCodes());

            const res = await draft();

            expect(mocks.mockPricingPrice.mock.calls[0][0].PromotionCodes).toEqual(['MEMBER20']);
            expect(res.TotalGross).toBe(80);
        });
    });

    describe('Billing location (bc-aidp-next-golive#264)', () => {
        const draft = (billing: unknown) =>
            CheckoutSessionService.UpdateDraft(
                'sess-123',
                KEY,
                'a@b.com',
                [{ ProductID: 'prod-1', Quantity: 1 }],
                billing as Parameters<typeof CheckoutSessionService.UpdateDraft>[4],
                testUser
            );

        it('refuses a draft with no country, and saves nothing', async () => {
            for (const billing of [undefined, null, {}, { Country: '' }]) {
                const res = await draft(billing);
                expect(res.Success).toBe(false);
                expect(res.ErrorMessage).toMatch(/billing country is required/i);
            }
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('refuses a US draft with no state', async () => {
            const res = await draft({ Country: 'US', PostalCode: '60601' });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/state or province is required/i);
        });

        it('refuses a free-text state such as "Illinois" or "Washington"', async () => {
            for (const region of ['Illinois', 'Washington']) {
                const res = await draft({ Country: 'US', StateProvince: region, PostalCode: '60601' });
                expect(res.Success).toBe(false);
                expect(res.ErrorMessage).toMatch(/not a state or province code/i);
            }
        });

        it('stores the normalised location on the snapshot and prices tax from it inline', async () => {
            mocks.mockPricingPrice.mockImplementationOnce((ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number | null; LineTax?: number; Quantity: number }> }) => {
                for (const line of ctx.Lines) {
                    line.UnitPrice = 100;
                    // An unsaved line has no stored gross; the tax pricing resolved must still be charged.
                    line.LineTotalGross = null;
                    line.LineTax = 7.25;
                }
                return Promise.resolve({});
            });

            const res = await draft({ Country: 'us', StateProvince: 'us-il', PostalCode: '60601' });

            expect(res.Success).toBe(true);
            expect(res.Tax).toBe(7.25);
            expect(res.Subtotal).toBe(100);
            expect(res.TotalGross).toBe(107.25);
            const ctx = mocks.mockPricingPrice.mock.calls[0][0] as { ShipToAddressID: string | null; ShipToAddress: unknown };
            expect(ctx.ShipToAddressID).toBeNull();
            expect(ctx.ShipToAddress).toEqual({ Country: 'US', StateProvince: 'IL', City: null, PostalCode: '60601' });
            const snapshot = JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}') as { BillingAddress: unknown; TotalGross: number };
            expect(snapshot.BillingAddress).toEqual({ Country: 'US', StateProvince: 'IL', PostalCode: '60601' });
            expect(snapshot.TotalGross).toBe(107.25);
        });

        it('accepts a country with no subdivision list without a region', async () => {
            const res = await draft({ Country: 'GB', PostalCode: 'SW1A 1AA' });
            expect(res.Success).toBe(true);
        });

        it('refuses to open a payment intent for a session drafted without a location', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100 });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });

            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/billing country is required before payment/i);
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('opens the intent in USD when the widget names no currency, and passes a configured one through for refusal', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ TotalGross: 100, BillingAddress: BILLING });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1' });
            await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect((mocks.mockOpenPaymentIntent.mock.calls[0][0] as { CurrencyCode: string }).CurrencyCode).toBe('USD');

            mocks.mockOpenPaymentIntent.mockResolvedValueOnce({ Success: false, Reason: "Payments can only be taken in USD — 'GBP' is not supported" });
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', paymentProviderId: 'pp-1', currency: 'GBP' });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect((mocks.mockOpenPaymentIntent.mock.calls[1][0] as { CurrencyCode: string }).CurrencyCode).toBe('GBP');
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toMatch(/only be taken in USD/);
        });

        it('refuses completion for a session drafted without a location and reverts it to Open', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toMatch(/billing country is required/i);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockAddressSave).not.toHaveBeenCalled();
        });

        it('confirms the order with the location recorded as its bill-to and ship-to Address, linked to the buyer', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(true);
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalled();
            expect(mocks.mockAddressInstance.Country).toBe('US');
            expect(mocks.mockAddressInstance.StateProvince).toBe('IL');
            expect(mocks.mockAddressInstance.PostalCode).toBe('60601');
            expect(mocks.mockOrderInstance.BillToAddressID).toBe('addr-1');
            expect(mocks.mockOrderInstance.ShipToAddressID).toBe('addr-1');
            expect(mocks.mockAddressLinkInstance.AddressID).toBe('addr-1');
            expect(mocks.mockAddressLinkInstance.EntityID).toBe('entity-people-id');
            expect(mocks.mockAddressLinkInstance.RecordID).toBe('a0000000-0000-4000-8000-000000000101');
            expect(mocks.mockAddressLinkInstance.AddressTypeID).toBe('addrtype-billing');
            const ctx = mocks.mockPricingPrice.mock.calls[0][0] as { ShipToAddress: unknown };
            expect(ctx.ShipToAddress).toEqual({ Country: 'US', StateProvince: 'IL', City: null, PostalCode: '60601' });
        });

        it('reuses the buyer’s Billing address for the same location on a retry, adding no address or link (#817)', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.billingLinkRows = [{ AddressID: 'addr-existing' }];
            mocks.billingAddressRows = [{ ID: 'addr-existing' }];

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(true);
            expect(mocks.mockOrderInstance.BillToAddressID).toBe('addr-existing');
            expect(mocks.mockOrderInstance.ShipToAddressID).toBe('addr-existing');
            expect(mocks.mockAddressSave).not.toHaveBeenCalled();
            expect(mocks.mockAddressLinkSave).not.toHaveBeenCalled();
            const addressFilter = mocks.addressRunViewParams.find((p) => p.EntityName.includes('Addresses'))?.ExtraFilter ?? '';
            expect(addressFilter).toContain("ID IN ('addr-existing')");
            expect(addressFilter).toContain("Country = 'US'");
            expect(addressFilter).toContain("StateProvince = 'IL'");
            expect(addressFilter).toContain("PostalCode = '60601'");
            expect(addressFilter).toContain('Line1 IS NULL');
        });

        it('does not confirm the order when the Address cannot be saved', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockAddressSave.mockResolvedValueOnce(false);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toMatch(/Could not record the billing address/);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('still confirms the order when only the address-book link fails', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.mockAddressLinkSave.mockResolvedValueOnce(false);

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);

            expect(res.Success).toBe(true);
            expect(mocks.mockOrderInstance.BillToAddressID).toBe('addr-1');
        });
    });

    describe('checkout questions (#322)', () => {
        const SOURCE_QUESTION = {
            key: 'source',
            label: 'How did you hear about us?',
            type: 'select',
            options: ['Search', 'Other'],
            required: true,
            otherOptionKey: 'Other',
        };
        const withQuestions = (extra: Record<string, unknown> = {}) => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', questions: [SOURCE_QUESTION], ...extra });
        };
        const storedAnswers = (answers?: Record<string, { Value?: string; OtherText?: string }>) =>
            JSON.stringify({ Lines: [{ ProductID: 'prod-1', Quantity: 1 }], TotalGross: 100, BillingAddress: BILLING, Answers: answers });

        it('ships the questions to the client with the configuration', async () => {
            withQuestions();
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Configuration?.questions).toEqual([SOURCE_QUESTION]);
        });

        it('stores a draft before the required question is answered, so the checkout can be priced', async () => {
            withQuestions();
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, undefined, { Answers: {} });
            expect(res.Success).toBe(true);
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Answers).toEqual({});
        });

        it('stores the answers with the draft, trimmed', async () => {
            withQuestions();
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, undefined, {
                Answers: { source: { Value: 'Other', OtherText: ' A podcast ' } },
            });
            expect(res.Success).toBe(true);
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Answers).toEqual({
                source: { Value: 'Other', OtherText: 'A podcast' },
            });
        });

        it('refuses a draft carrying an answer to a question the widget does not ask', async () => {
            withQuestions();
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING, undefined, {
                Answers: { forged: { Value: 'x' } },
            });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('does not ask');
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('refuses a draft when the widget question list is malformed', async () => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', questions: [{ key: 'x' }] });
            const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', [{ ProductID: 'prod-1', Quantity: 1 }], BILLING);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('questions are invalid');
        });

        it('opens no payment intent until the required question is answered', async () => {
            withQuestions({ paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.MetadataJSON = storedAnswers({});
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('"How did you hear about us?" needs an answer.');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('opens no payment intent when Other is chosen without its text', async () => {
            withQuestions({ paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.MetadataJSON = storedAnswers({ source: { Value: 'Other' } });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('say more');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('opens the payment intent once the question is answered', async () => {
            withQuestions({ paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.MetadataJSON = storedAnswers({ source: { Value: 'Search' } });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockOpenPaymentIntent).toHaveBeenCalled();
        });

        it('refuses completion before creating the payer when a required answer is missing', async () => {
            withQuestions();
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = storedAnswers(undefined);
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toBe('"How did you hear about us?" needs an answer.');
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('records each answer on the order before it confirms', async () => {
            withQuestions();
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = storedAnswers({ source: { Value: 'Other', OtherText: 'A podcast' } });
            let answersAtConfirm: unknown[] = [];
            mocks.mockOrderInstance.Confirm.mockImplementationOnce(() => {
                answersAtConfirm = [...mocks.mockOrderInstance.CheckoutAnswers.Items];
                mocks.mockOrderInstance.Status = 'Confirmed';
                return Promise.resolve();
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(answersAtConfirm).toEqual([
                { QuestionKey: 'source', QuestionLabel: 'How did you hear about us?', Answer: 'Other', OtherText: 'A podcast' },
            ]);
        });
    });

    describe('checkout choice groups (#291)', () => {
        const DEPARTMENT_GROUP = {
            key: 'department',
            label: 'Choose your departments',
            options: [
                { value: 'marketing', label: 'Marketing' },
                { value: 'membership', label: 'Membership' },
                { value: 'finance', label: 'Finance' },
            ],
            min: 2,
            max: 2,
        };
        const withGroups = (extra: Record<string, unknown> = {}) => {
            mocks.mockWidgetInstance.Configuration = JSON.stringify({ productId: 'prod-1', choiceGroups: [DEPARTMENT_GROUP], ...extra });
        };
        const storedChoices = (choices?: Record<string, string[]>) =>
            JSON.stringify({ Lines: [{ ProductID: 'prod-1', Quantity: 1 }], TotalGross: 100, BillingAddress: BILLING, Choices: choices });
        const draft = (choices?: unknown, lines = [{ ProductID: 'prod-1', Quantity: 1 }]) =>
            CheckoutSessionService.UpdateDraft('sess-123', KEY, 'a@b.com', lines, BILLING, undefined, { Choices: choices as Record<string, string[]> });

        it('ships the choice groups to the client with the configuration', async () => {
            withGroups();
            const res = await CheckoutSessionService.InitializeSession('summit-2026', KEY);
            expect(res.Configuration?.choiceGroups).toEqual([DEPARTMENT_GROUP]);
        });

        it('stores a draft with fewer picks than the minimum, so the checkout can be priced first', async () => {
            withGroups();
            const res = await draft({ department: ['finance'] });
            expect(res.Success).toBe(true);
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Choices).toEqual({ department: ['finance'] });
        });

        it('stores the picks in option order, with a repeat counted once', async () => {
            withGroups();
            const res = await draft({ department: ['finance', 'marketing', 'finance'] });
            expect(res.Success).toBe(true);
            expect(JSON.parse(mocks.mockSessionInstance.MetadataJSON ?? '{}').Choices).toEqual({ department: ['marketing', 'finance'] });
        });

        it('refuses a draft with more picks than the maximum', async () => {
            withGroups();
            const res = await draft({ department: ['marketing', 'membership', 'finance'] });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('Please choose exactly 2 for "Choose your departments".');
            expect(mocks.mockSessionSave).not.toHaveBeenCalled();
        });

        it('refuses a draft picking an option the group does not offer', async () => {
            withGroups();
            const res = await draft({ department: ['marketing', 'legal'] });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('"legal" is not one of the options');
        });

        it('refuses a draft picking from a group the widget does not offer', async () => {
            withGroups();
            const res = await draft({ forged: ['x'] });
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('does not offer');
        });

        it('refuses a draft when the choice groups are malformed', async () => {
            withGroups({ choiceGroups: [{ ...DEPARTMENT_GROUP, max: 5 }] });
            const res = await draft({});
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toContain('choices are invalid');
        });

        it('refuses a draft of more than one line when the widget has choice groups', async () => {
            withGroups();
            const res = await draft({}, [
                { ProductID: 'prod-1', Quantity: 1 },
                { ProductID: 'prod-1', Quantity: 1 },
            ]);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('This checkout sells one item at a time.');
        });

        it('opens no payment intent until the group has its minimum', async () => {
            withGroups({ paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.MetadataJSON = storedChoices({ department: ['finance'] });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.ErrorMessage).toBe('Please choose exactly 2 for "Choose your departments".');
            expect(mocks.mockOpenPaymentIntent).not.toHaveBeenCalled();
        });

        it('opens the payment intent once the picks are complete', async () => {
            withGroups({ paymentProviderId: 'pp-1' });
            mocks.mockSessionInstance.MetadataJSON = storedChoices({ department: ['marketing', 'finance'] });
            const res = await CheckoutSessionService.OpenPaymentIntentForSession('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(mocks.mockOpenPaymentIntent).toHaveBeenCalled();
        });

        it('refuses completion before creating the payer when the picks are incomplete', async () => {
            withGroups();
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = storedChoices(undefined);
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(res.ErrorMessage).toBe('Please choose exactly 2 for "Choose your departments".');
            expect(mocks.mockPersonSave).not.toHaveBeenCalled();
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
        });

        it('records each pick on the line, with its labels, before the order confirms', async () => {
            withGroups();
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = storedChoices({ department: ['finance', 'marketing'] });
            let choicesAtConfirm: unknown[] = [];
            mocks.mockOrderInstance.Confirm.mockImplementationOnce(() => {
                choicesAtConfirm = mocks.mockOrderInstance.Lines.Items.map((l) => [...l.Choices.Items]);
                mocks.mockOrderInstance.Status = 'Confirmed';
                return Promise.resolve();
            });

            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
            expect(res.Success).toBe(true);
            expect(choicesAtConfirm).toEqual([
                [
                    { GroupKey: 'department', GroupLabel: 'Choose your departments', OptionValue: 'marketing', OptionLabel: 'Marketing' },
                    { GroupKey: 'department', GroupLabel: 'Choose your departments', OptionValue: 'finance', OptionLabel: 'Finance' },
                ],
            ]);
        });
    });

    describe('completion from the payment webhook (#724)', () => {
        const pricedAt100 = (ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
            for (const line of ctx.Lines) {
                line.UnitPrice = 100;
                line.LineTotalGross = 100 * line.Quantity;
            }
            return Promise.resolve({});
        };

        beforeEach(() => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.mockPaymentIntentInstance.Amount = 100;
            mocks.mockSettledNotBookedAlert.mockClear();
            mocks.mockSessionLoad.mockResolvedValue(true);
        });

        it('confirms the order and books the payment for an Open session the browser never completed', async () => {
            mocks.mockPricingPrice.mockImplementationOnce(pricedAt100);
            // Past its expiry: the buyer paid inside it, so the paid session is still booked.
            mocks.mockSessionInstance.ExpiresAt = new Date(Date.now() - 60_000);

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book).toEqual({ Attempted: true, Booked: true });
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalledTimes(1);
            expect(mocks.mockSessionInstance.Status).toBe('Confirmed');
            expect(mocks.mockSessionInstance.DraftOrderID).toBe('order-999');
            expect(mocks.mockCaptureExecute).toHaveBeenCalledTimes(1);
            // Both post-payment steps are recorded as the webhook's.
            const sources = stepMocks.Begin.mock.calls.map((call) => [call[1], (call as unknown[])[2]]);
            expect(sources).toEqual([['Confirm', 'Webhook'], ['Capture', 'Webhook']]);
            expect(mocks.mockSettledNotBookedAlert).not.toHaveBeenCalled();
        });

        it('returns the same order to a browser complete arriving after the webhook completed the session', async () => {
            mocks.mockPricingPrice.mockImplementationOnce(pricedAt100);

            await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(res.OrderID).toBe('order-999');
            expect(mocks.mockOrderInstance.Confirm).toHaveBeenCalledTimes(1);
        });

        it('makes a browser complete wait for the webhook holding the session and answer with its order', async () => {
            vi.useFakeTimers();
            try {
                mocks.mockSessionInstance.Status = 'Processing';
                let loads = 0;
                mocks.mockSessionLoad.mockImplementation(async () => {
                    loads++;
                    if (loads === 3) {
                        mocks.mockSessionInstance.Status = 'Confirmed';
                        mocks.mockSessionInstance.DraftOrderID = 'order-999';
                    }
                    return true;
                });

                const pending = CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
                await vi.advanceTimersByTimeAsync(5_000);
                const res = await pending;
                expect(res.Success).toBe(true);
                expect(res.OrderID).toBe('order-999');
                expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            } finally {
                vi.useRealTimers();
            }
        });

        it('raises the alert and books nothing when the re-priced order costs more than was paid', async () => {
            mocks.mockPricingPrice.mockImplementationOnce(pricedAt100);
            mocks.mockPaymentIntentInstance.Amount = 40;

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book.Attempted).toBe(true);
            expect(book.Booked).toBe(false);
            // A refusal will not pass on a Stripe retry: answer 200 and leave it to staff.
            expect(book.Retryable).toBe(false);
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockSessionInstance.Status).toBe('Open');
            // Raised once, by the completion's own price check.
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            expect(mocks.mockSettledNotBookedAlert.mock.calls[0][2]).toContain('does not cover');
        });

        it('raises the alert for any other refusal, since nobody is on the page to see it', async () => {
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book).toMatchObject({ Attempted: true, Booked: false, Retryable: false });
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            const [sessionArg, intentArg] = mocks.mockSettledNotBookedAlert.mock.calls[0];
            expect(sessionArg).toBe('sess-123');
            expect(intentArg).toBe('pi-row-1');
        });

        it('asks for a retry, without an alert, when the completion throws', async () => {
            mocks.mockPricingPrice.mockImplementationOnce(pricedAt100);
            mocks.mockOrderInstance.Confirm.mockRejectedValueOnce(new Error('deadlock'));

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book).toMatchObject({ Attempted: true, Booked: false, Retryable: true });
            expect(mocks.mockSettledNotBookedAlert).not.toHaveBeenCalled();
        });

        it('raises the alert for a session that expired before its payment was completed', async () => {
            mocks.mockSessionInstance.Status = 'Expired';

            const book = await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(book).toMatchObject({ Attempted: true, Booked: false, Retryable: false });
            expect(mocks.mockOrderInstance.Confirm).not.toHaveBeenCalled();
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
        });
    });

    describe('ReapExpiredOpenSessions', () => {
        it('raises the "settled with no order" alert for an expiring session whose payment settled (#724)', async () => {
            mocks.mockSettledNotBookedAlert.mockClear();
            mocks.mockSessionLoad.mockImplementation(async () => {
                mocks.mockSessionInstance.Status = 'Open';
                mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
                return true;
            });
            mocks.mockPaymentIntentInstance.Status = 'Succeeded';
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];

            const n = await CheckoutSessionService.ReapExpiredOpenSessions(testUser, 50);
            expect(n).toBe(1);
            expect(mocks.mockSessionInstance.Status).toBe('Expired');
            expect(mocks.mockSettledNotBookedAlert).toHaveBeenCalledTimes(1);
            expect(mocks.mockSettledNotBookedAlert.mock.calls[0][1]).toBe('pi-row-1');
        });

        it('expires an unpaid session without an alert', async () => {
            mocks.mockSettledNotBookedAlert.mockClear();
            mocks.mockSessionLoad.mockImplementation(async () => {
                mocks.mockSessionInstance.Status = 'Open';
                mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
                return true;
            });
            mocks.mockPaymentIntentInstance.Status = 'RequiresPaymentMethod';
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];

            await CheckoutSessionService.ReapExpiredOpenSessions(testUser, 50);
            expect(mocks.mockSettledNotBookedAlert).not.toHaveBeenCalled();
        });

        it('passes MaxRows so the bound is in the query, not after an unbounded fetch', async () => {
            mocks.mockSessionLoad.mockImplementation(async () => {
                mocks.mockSessionInstance.Status = 'Open';
                return true;
            });
            mocks.sessionRunViewResults = Array.from({ length: 3 }, (_, i) => ({ ID: `expired-${i}` }));
            const n = await CheckoutSessionService.ReapExpiredOpenSessions(testUser, 50);
            expect(mocks.lastRunViewParams?.MaxRows).toBe(50);
            expect(mocks.lastRunViewParams?.Fields).toEqual(['ID']);
            expect(mocks.lastRunViewParams?.ExtraFilter).toMatch(/Status = 'Open'/);
            expect(n).toBe(3);
        });

        it('honours a smaller limit both as MaxRows and as the process cap', async () => {
            mocks.mockSessionLoad.mockImplementation(async () => {
                mocks.mockSessionInstance.Status = 'Open';
                return true;
            });
            mocks.sessionRunViewResults = Array.from({ length: 10 }, (_, i) => ({ ID: `expired-${i}` }));
            const n = await CheckoutSessionService.ReapExpiredOpenSessions(testUser, 2);
            expect(mocks.lastRunViewParams?.MaxRows).toBe(2);
            expect(n).toBe(2);
        });
    });

    /**
     * bc-aidp-next-golive#168: `order.OrderDate = new Date()` at both call sites stamped an INSTANT,
     * which serialises in UTC — an order entered at 9 PM Eastern on the 27th was dated the 28th.
     * Unlike the source-text check in `order-header-default-date.test.ts` (Entities package), these
     * two tests drive the REAL, unmocked `CheckoutSessionService.UpdateDraft` / `CompleteCheckout`
     * code (only the entity/service CLASSES are mocked — see the `...actual` spread on the
     * `@mj-biz-apps/orders-entities` mock above) and assert on the VALUE the mock order instance
     * actually receives, so a regression back to `new Date()` fails them, not just the text check.
     */
    describe('post-payment step record (#326)', () => {
        const pricedAt100 = (ctx: { Lines: Array<{ UnitPrice: number; LineTotalGross: number; Quantity: number }> }) => {
            for (const line of ctx.Lines) {
                line.UnitPrice = 100;
                line.LineTotalGross = 100 * line.Quantity;
            }
            return Promise.resolve({});
        };
        const paidCheckout = () => {
            mocks.mockSessionInstance.Email = 'payer@example.com';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' }, Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });
            mocks.mockPricingPrice.mockImplementationOnce(pricedAt100);
        };
        const confirmedUnpaid = (billTo: string | null = 'a0000000-0000-4000-8000-000000000101') => {
            mocks.mockSessionInstance.Status = 'Confirmed';
            mocks.mockSessionInstance.DraftOrderID = 'order-999';
            mocks.mockSessionInstance.PaymentIntentID = 'pi-row-1';
            mocks.mockOrderInstance.TotalGross = 100;
            mocks.mockOrderInstance.AmountPaid = 0;
            mocks.mockOrderInstance.BillToPersonID = billTo;
        };
        const stepsBegun = () => stepMocks.Begin.mock.calls.map((c) => c[1]);

        it('records Confirm and Capture as succeeded on a paid checkout', async () => {
            paidCheckout();
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(stepMocks.Begin).toHaveBeenCalledWith('sess-123', 'Confirm', 'Checkout', testUser);
            expect(stepMocks.Begin).toHaveBeenCalledWith('sess-123', 'Capture', 'Checkout', testUser, undefined);
            expect(stepMocks.Succeed).toHaveBeenCalledTimes(2);
            expect(stepMocks.Fail).not.toHaveBeenCalled();
        });

        it('records nothing for a $0 checkout: no payment, so no post-payment step', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({ BillingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' }, Lines: [{ ProductID: 'prod-1', Quantity: 1 }] });
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            expect(stepMocks.Begin).not.toHaveBeenCalled();
        });

        it('records Confirm as failed when the booking rolls back after payment checked out', async () => {
            paidCheckout();
            mocks.mockOrderInstance.Confirm.mockRejectedValueOnce(new Error('booking failed'));
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(false);
            expect(res.Status).toBe('Open');
            expect(stepsBegun()).toEqual(['Confirm']);
            const [attempt, message] = stepMocks.Fail.mock.calls[0] as [{ Step: { StepName: string } }, string];
            expect(attempt.Step.StepName).toBe('Confirm');
            expect(message).toContain('booking failed');
        });

        it('records Capture as failed, with the reason and whether it is retryable, while the order still confirms', async () => {
            paidCheckout();
            mocks.mockCaptureExecute.mockResolvedValueOnce({
                Success: true,
                Output: { Success: false, Message: 'UnknownTender', Blockers: [{ Message: 'nope' }] },
            });
            const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(res.Success).toBe(true);
            const [attempt, message, retryable] = stepMocks.Fail.mock.calls[0] as [{ Step: { StepName: string } }, string, boolean];
            expect(attempt.Step.StepName).toBe('Capture');
            expect(message).toBe('UnknownTender');
            expect(typeof retryable).toBe('boolean');
        });

        it('marks the webhook as the source of a capture it drives', async () => {
            confirmedUnpaid();
            mocks.sessionRunViewResults = [{ ID: 'sess-123' }];
            await CheckoutSessionService.BookSettledCheckoutPaymentIfNeeded('pi-row-1', testUser);
            expect(stepMocks.Begin).toHaveBeenCalledWith('sess-123', 'Capture', 'Webhook', testUser, undefined);
        });

        it('raises the terminal-capture Task on the first terminal failure only', async () => {
            confirmedUnpaid(null);
            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(stepMocks.Alert).toHaveBeenCalledTimes(1);

            // The replay of the same terminal failure: the record already says Failed, not retryable.
            stepMocks.Begin.mockResolvedValueOnce({ Step: { StepName: 'Capture' }, PreviousStatus: 'Failed', PreviousRetryable: false });
            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(stepMocks.Alert).toHaveBeenCalledTimes(1);
            expect(stepMocks.Fail).toHaveBeenCalledTimes(2);
        });

        it('closes an open Capture record without counting an attempt when the order is already paid', async () => {
            confirmedUnpaid();
            mocks.mockOrderInstance.AmountPaid = 100;
            await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
            expect(stepMocks.CloseIfOpen).toHaveBeenCalledWith('sess-123', 'Capture', testUser);
            expect(stepMocks.Begin).not.toHaveBeenCalled();
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
        });

        it('ReplayCapture runs the same idempotent capture, recorded as a Replay by the operator', async () => {
            confirmedUnpaid();
            const result = await CheckoutSessionService.ReplayCapture('sess-123', testUser, 'operator-1');
            expect(result).toEqual({ Attempted: true, Booked: true });
            expect(stepMocks.Begin).toHaveBeenCalledWith('sess-123', 'Capture', 'Replay', testUser, 'operator-1');
            const captureInput = mocks.mockCaptureExecute.mock.calls[0][0] as { IdempotencyKey: string };
            expect(captureInput.IdempotencyKey).toBe('checkout-complete:sess-123');
        });

        it('ReplayCapture refuses a session with no confirmed order, and captures nothing', async () => {
            const result = await CheckoutSessionService.ReplayCapture('sess-123', testUser, 'operator-1');
            expect(typeof result).toBe('string');
            expect(mocks.mockCaptureExecute).not.toHaveBeenCalled();
            expect(stepMocks.Begin).not.toHaveBeenCalled();
        });
    });

    describe('OrderDate defaults come from the business day (bc-aidp-next-golive#168)', () => {
        const engine = BusinessTimeZoneEngine.Instance as unknown as { _configurations: InstanceConfigurationRow[]; _loaded: boolean };
        const originalEngine = { rows: engine._configurations, loaded: engine._loaded };

        const pinEastern = (): void => {
            engine._configurations = [
                {
                    FeatureKey: 'BizApps.BusinessTimeZone',
                    Value: '{"iana":"America/New_York","sql":"Eastern Standard Time"}',
                    DefaultValue: '{"iana":"UTC","sql":"UTC"}'
                }
            ];
            engine._loaded = true;
        };

        /**
         * 9 PM EDT on 2026-08-27 — the bug report's own scenario. UTC and Kolkata (+5:30) both
         * already read the 28th here, which is exactly why `new Date()` — an instant with no
         * business-zone awareness — got the day wrong: whatever reads it back later (a DATE column
         * via UTC parts) disagrees with the business day by one, regardless of the host's zone.
         */
        const BUG_INSTANT = '2026-08-28T01:00:00.000Z';

        afterEach(() => {
            engine._configurations = originalEngine.rows;
            engine._loaded = originalEngine.loaded;
            vi.useRealTimers();
        });

        it('UpdateDraft stamps a new draft order with the business day, not the instant new Date() would', async () => {
            pinEastern();
            const originalTZ = process.env.TZ;
            process.env.TZ = 'Asia/Kolkata'; // disagrees with Eastern; see BUG_INSTANT comment
            vi.useFakeTimers();
            vi.setSystemTime(new Date(BUG_INSTANT));
            try {
                const res = await CheckoutSessionService.UpdateDraft('sess-123', KEY, 'guest@example.com', [
                    { ProductID: 'prod-1', Quantity: 1 }
                ], BILLING);
                expect(res.Success).toBe(true);
                // The regression this guards: `order.OrderDate = new Date()` at BUG_INSTANT, read
                // back the way a DATE column is (UTC parts), would name 2026-08-28 — tomorrow, from
                // the guest's perspective at 9 PM the evening before.
                expect(ToISODate(mocks.mockOrderInstance.OrderDate)).toBe('2026-08-27');
            } finally {
                vi.useRealTimers();
                if (originalTZ === undefined) {
                    delete process.env.TZ;
                } else {
                    process.env.TZ = originalTZ;
                }
            }
        });

        it('CompleteCheckout stamps the booked order with the business day, not the instant new Date() would', async () => {
            pinEastern();
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            const originalTZ = process.env.TZ;
            process.env.TZ = 'Asia/Kolkata';
            vi.useFakeTimers();
            vi.setSystemTime(new Date(BUG_INSTANT));
            try {
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY);
                expect(res.Success).toBe(true);
                expect(ToISODate(mocks.mockOrderInstance.OrderDate)).toBe('2026-08-27');
            } finally {
                vi.useRealTimers();
                if (originalTZ === undefined) {
                    delete process.env.TZ;
                } else {
                    process.env.TZ = originalTZ;
                }
            }
        });
    });

    /**
     * bc-aidp-next-golive#168 whole-branch fix round: defence-in-depth against a module-evaluation-
     * ordering question that cannot be proven from this checkout (see the code comment at both call
     * sites). The server DOES pre-warm `BusinessTimeZoneEngine` via `@RegisterForStartup()` +
     * `StartupManager.Instance.Startup()` — that premise is settled, not what this guards. What these
     * two tests prove is narrower and still real: the PRODUCTION PATH ITSELF calls
     * `BusinessTimeZoneEngine.Instance.Config()` before it reads `TodayAsDateValue()`, so a cold or
     * not-yet-loaded engine still gets configured on this call rather than silently reading whatever
     * state (possibly UTC-fallback, possibly stale) the engine happened to be in already.
     *
     * This spies on `Config()` directly rather than reaching into `_configurations`/`_loaded` — the
     * two private fields the existing `OrderDate defaults` tests above poke by reflection to PIN the
     * zone. Doing the same here would assume the very call this test exists to prove happened. A
     * spy on the real, unmocked `BusinessTimeZoneEngine.Instance.Config` fails honestly if the
     * `await BusinessTimeZoneEngine.Instance.Config(...)` line at either call site is reverted: the
     * spy is simply never invoked.
     */
    describe('BusinessTimeZoneEngine defence-in-depth (bc-aidp-next-golive#168)', () => {
        it('UpdateDraft configures the engine, with the caller and the metadata provider, before deriving OrderDate from it', async () => {
            const provider = Metadata.Provider;
            const configSpy = vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
            try {
                const res = await CheckoutSessionService.UpdateDraft(
                    'sess-123',
                    KEY,
                    'guest@example.com',
                    [{ ProductID: 'prod-1', Quantity: 1 }],
                    BILLING,
                    testUser
                );
                expect(res.Success).toBe(true);
                expect(configSpy).toHaveBeenCalledWith(false, testUser, provider);
                // Config() must run before TodayAsDateValue() is read — the spy resolved to
                // `undefined` on purpose, so if the call order were reversed there would be
                // nothing to distinguish; what matters here is that it was called at all, which
                // a reverted production line makes impossible.
                expect(configSpy).toHaveBeenCalledTimes(1);
            } finally {
                configSpy.mockRestore();
            }
        });

        it('CompleteCheckout configures the engine, with the caller and the metadata provider, before deriving OrderDate from it', async () => {
            mocks.mockSessionInstance.Email = 'guest@example.com';
            mocks.mockSessionInstance.MetadataJSON = JSON.stringify({
                BillingAddress: BILLING,
                Lines: [{ ProductID: 'prod-1', Quantity: 1 }]
            });
            const provider = Metadata.Provider;
            const configSpy = vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
            try {
                const res = await CheckoutSessionService.CompleteCheckout('sess-123', KEY, testUser);
                expect(res.Success).toBe(true);
                expect(configSpy).toHaveBeenCalledWith(false, testUser, provider);
                expect(configSpy).toHaveBeenCalledTimes(1);
            } finally {
                configSpy.mockRestore();
            }
        });
    });
});

describe('NormalizeCheckoutPromotionCodes', () => {
    it('trims, drops empties and de-duplicates case-insensitively', () => {
        expect(NormalizeCheckoutPromotionCodes([' save10 ', '', 'SAVE10'])).toEqual({ Codes: ['save10'] });
    });

    it('treats a missing list as no codes', () => {
        expect(NormalizeCheckoutPromotionCodes(undefined)).toEqual({ Codes: [] });
    });

    it('refuses a non-list, a non-string, an over-long code and more than one code', () => {
        expect(NormalizeCheckoutPromotionCodes('SAVE10')).toHaveProperty('Error');
        expect(NormalizeCheckoutPromotionCodes([42])).toHaveProperty('Error');
        expect(NormalizeCheckoutPromotionCodes(['X'.repeat(61)])).toHaveProperty('Error');
        expect(NormalizeCheckoutPromotionCodes(['A', 'B'])).toHaveProperty('Error');
    });
});

describe('PlanCheckoutPromotionCodes', () => {
    it('makes one attempt when only one side has a code, or both name the same code', () => {
        expect(PlanCheckoutPromotionCodes(['SAVE10'], null, undefined)).toEqual([{ Buyer: ['SAVE10'], Member: null }]);
        expect(PlanCheckoutPromotionCodes([], 'MEMBER20', 'Yield')).toEqual([{ Buyer: [], Member: 'MEMBER20' }]);
        expect(PlanCheckoutPromotionCodes(['member20'], 'MEMBER20', undefined)).toEqual([{ Buyer: ['member20'], Member: 'MEMBER20' }]);
    });

    it('prices a contested pair in one attempt when the resolver stacks', () => {
        expect(PlanCheckoutPromotionCodes(['SAVE10'], 'MEMBER20', 'Stack')).toEqual([{ Buyer: ['SAVE10'], Member: 'MEMBER20' }]);
    });

    it('never stacks a contested pair: member first by default, typed first when the resolver yields', () => {
        expect(PlanCheckoutPromotionCodes(['SAVE10'], 'MEMBER20', undefined)).toEqual([
            { Buyer: [], Member: 'MEMBER20' },
            { Buyer: ['SAVE10'], Member: null },
        ]);
        expect(PlanCheckoutPromotionCodes(['SAVE10'], 'MEMBER20', 'Yield')).toEqual([
            { Buyer: ['SAVE10'], Member: null },
            { Buyer: [], Member: 'MEMBER20' },
        ]);
    });
});
