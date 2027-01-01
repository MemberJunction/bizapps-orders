/**
 * @fileoverview Comprehensive unit tests for the Shipping Engine (no DB required):
 *   - Pure domain rules (`ShippingAccountSelector`, `NextShipmentStatus`, `LinesNowFulfilled`,
 *     `EnvironmentMismatchReason`, `ComputeWeeklyRemaining`, `FindSecretKeyInConfigJSON`, `SanitizeShippingError`)
 *   - `ResolveShippingDriver` (credential expiry, env mismatch, unregistered driver, Manual no-credential)
 *   - All 6 `BaseShippingProvider` drivers (`FedEx`, `UPS`, `USPS` v3, `DHL Express`, `EasyPost`, `Manual`)
 *     exercised against recorded HTTP fixtures via `UseShippingHttpFetch`
 *   - Webhook HMAC-SHA256 & UPS Track Alert IP/shared-secret verification + `HandleShippingWebhook` 401 guard
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { CredentialExpiredError } from '@memberjunction/credentials';
import { OrdersEngine, type OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';
import {
    ClearCarrierTokenCache,
    UseShippingHttpFetch,
    type CreateLabelRequest,
    type ShippingProviderAccountConfig,
} from '../BaseShippingProvider.js';
import { FileStorageEngine } from '@memberjunction/storage';
import {
    BuildClaimLabelLeaseSQL,
    BuildTrackingUrl,
    ComputeHmacSha256Base64,
    ComputeHmacSha256Hex,
    ComputeWeeklyRemaining,
    DefaultLabelFormatForCarrier,
    EnvironmentMismatchReason,
    FindSecretKeyInConfigJSON,
    LinesNowFulfilled,
    NextShipmentStatus,
    SanitizeShippingError,
    ShippingAccountSelector,
    StartOfISOWeekUTC,
    SummarizeLineShipmentQuantities,
    SupportedLabelFormatsForCarrier,
    VerifyHmacSha256,
} from '../ShippingBehavior.js';
import {
    ResolveShippingDriver,
    ShippingProviderNotConfiguredError,
    UseShippingCredentialLoader,
} from '../ShippingProviderResolver.js';
import { FedExShippingProvider } from '../FedExShippingProvider.js';
import { UPSShippingProvider } from '../UPSShippingProvider.js';
import { USPSShippingProvider } from '../USPSShippingProvider.js';
import { DHLExpressShippingProvider } from '../DHLExpressShippingProvider.js';
import { EasyPostShippingProvider } from '../EasyPostShippingProvider.js';
import { ManualShippingProvider } from '../ManualShippingProvider.js';
import {
    CancelShipment,
    CreateShipmentLabels,
    GetShipmentDocuments,
    IngestCarrierEvents,
    PlanShipments,
    RenderPackingSlipTemplate,
    RetryShipmentLabels,
    UseShippingFileStorage,
} from '../ShipmentService.js';
import { HandleShippingWebhook } from '../ShippingWebhookHandler.js';

function jsonResponse(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), {
        status,
        headers: { 'Content-Type': 'application/json' },
    });
}

const SHIP_FROM: OrderAddressSnapshot & { RecipientName: string; Phone: string } = {
    AddressID: '11111111-1111-4111-8111-111111111111',
    Line1: '100 Warehouse Way',
    Line2: 'Suite 200',
    Line3: null,
    City: 'Austin',
    StateProvince: 'TX',
    PostalCode: '78701',
    Country: 'US',
    RecipientName: 'Acme Fulfillment',
    Phone: '512-555-0100',
};

const SHIP_TO: OrderAddressSnapshot & { RecipientName: string; Phone: string } = {
    AddressID: '22222222-2222-4222-8222-222222222222',
    Line1: '42 Cheese Ave',
    Line2: null,
    Line3: null,
    City: 'Madison',
    StateProvince: 'WI',
    PostalCode: '53703',
    Country: 'US',
    RecipientName: 'Ada Lovelace',
    Phone: '608-555-0199',
};

function makeLabelReq(overrides: Partial<CreateLabelRequest> = {}): CreateLabelRequest {
    return {
        OrderShipmentID: '33333333-3333-4333-8333-333333333333',
        IdempotencyKey: 'SHIP-IDEMP-001',
        ShipFrom: SHIP_FROM,
        ShipTo: SHIP_TO,
        Package: { WeightValue: 2.5, WeightUnit: 'LB', Dimensions: { L: 10, W: 8, H: 4, Unit: 'IN' } },
        LabelFormat: 'PDF',
        Reference: { OrderNumber: 'ORD-2026-0001', PackageSequence: 1 },
        ...overrides,
    };
}

function makeAccountConfig(overrides: Partial<ShippingProviderAccountConfig> = {}): ShippingProviderAccountConfig {
    return {
        AccountID: '44444444-4444-4444-8444-444444444444',
        ShippingProviderID: '55555555-5555-4555-8555-555555555555',
        ProviderCode: 'FedEx',
        CompanyID: '66666666-6666-4666-8666-666666666666',
        Name: 'Primary Sandbox',
        CredentialID: '77777777-7777-4777-8777-777777777777',
        CarrierAccountNumber: '740561073',
        IsLiveMode: false,
        DefaultServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF',
        TrackingUrlTemplate: 'https://www.fedex.com/fedextrack/?trknbr={TrackingNumber}',
        ShipFrom: SHIP_FROM,
        Config: {},
        ...overrides,
    };
}

afterEach(() => {
    UseShippingHttpFetch(null);
    UseShippingCredentialLoader(null);
    UseShippingFileStorage(null);
    ClearCarrierTokenCache();
    vi.restoreAllMocks();
});

describe('ShippingBehavior pure rules', () => {
    it('ShippingAccountSelector filters by company, Active status, StartsAt <= asOf < EndsAt, carrier, and orders IsDefault DESC, Priority ASC, Name ASC', () => {
        const companyA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
        const companyB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
        const providers = new Map([
            ['p-fedex', { ID: 'p-fedex', Code: 'FedEx', IsActive: true }],
            ['p-ups', { ID: 'p-ups', Code: 'UPS', IsActive: true }],
            ['p-dead', { ID: 'p-dead', Code: 'Dead', IsActive: false }],
        ]);
        const asOf = new Date('2026-06-15T12:00:00Z');
        const accounts = [
            { ID: '1', ShippingProviderID: 'p-fedex', CompanyID: companyA, Name: 'Inactive', Status: 'Inactive', Priority: 1, StartsAt: null, EndsAt: null, IsDefault: true },
            { ID: '2', ShippingProviderID: 'p-fedex', CompanyID: companyA, Name: 'Future', Status: 'Active', Priority: 1, StartsAt: '2026-07-01T00:00:00Z', EndsAt: null, IsDefault: true },
            { ID: '3', ShippingProviderID: 'p-fedex', CompanyID: companyA, Name: 'ExpiredBoundary', Status: 'Active', Priority: 1, StartsAt: null, EndsAt: '2026-06-15T12:00:00Z', IsDefault: true },
            { ID: '4', ShippingProviderID: 'p-fedex', CompanyID: companyB, Name: 'OtherCompany', Status: 'Active', Priority: 1, StartsAt: null, EndsAt: null, IsDefault: true },
            { ID: '5', ShippingProviderID: 'p-dead', CompanyID: companyA, Name: 'InactiveCarrier', Status: 'Active', Priority: 1, StartsAt: null, EndsAt: null, IsDefault: true },
            { ID: '6', ShippingProviderID: 'p-ups', CompanyID: companyA, Name: 'Beta UPS', Status: 'Active', Priority: 10, StartsAt: '2026-01-01T00:00:00Z', EndsAt: '2026-12-31T00:00:00Z', IsDefault: false },
            { ID: '7', ShippingProviderID: 'p-fedex', CompanyID: companyA, Name: 'Alpha FedEx', Status: 'Active', Priority: 10, StartsAt: null, EndsAt: null, IsDefault: false },
            { ID: '8', ShippingProviderID: 'p-ups', CompanyID: companyA, Name: 'Default UPS', Status: 'Active', Priority: 50, StartsAt: null, EndsAt: null, IsDefault: true },
        ];

        const winner = ShippingAccountSelector.Select(accounts, companyA, asOf, null, providers);
        expect(winner?.ID).toBe('8'); // IsDefault=true beats lower Priority

        const fedexOnly = ShippingAccountSelector.Select(accounts, companyA, asOf, 'fedex', providers);
        expect(fedexOnly?.ID).toBe('7');

        const ranked = ShippingAccountSelector.RankEligible(accounts, companyA, asOf, null, providers);
        expect(ranked.map((r) => r.ID)).toEqual(['8', '7', '6']); // Default -> Priority 10 Alpha -> Priority 10 Beta
    });

    it('NextShipmentStatus enforces monotonicity, Exception recovery, and terminal locks', () => {
        const inTransit = { Code: 'InTransit', Sequence: 30, ResultingStatus: 'InTransit' as const, IsTerminal: false, IsException: false };
        const outForDelivery = { Code: 'OutForDelivery', Sequence: 40, ResultingStatus: 'OutForDelivery' as const, IsTerminal: false, IsException: false };
        const delivered = { Code: 'Delivered', Sequence: 50, ResultingStatus: 'Delivered' as const, IsTerminal: true, IsException: false };
        const exception = { Code: 'Exception', Sequence: 60, ResultingStatus: 'Exception' as const, IsTerminal: false, IsException: true };
        const cancelled = { Code: 'Cancelled', Sequence: 70, ResultingStatus: 'Cancelled' as const, IsTerminal: true, IsException: false };

        expect(NextShipmentStatus('LabelCreated', inTransit)).toBe('InTransit');
        // Out-of-order older scan does NOT regress OutForDelivery -> InTransit
        expect(NextShipmentStatus('OutForDelivery', inTransit)).toBe('OutForDelivery');
        // Exception allowed from InTransit, and recovers back to OutForDelivery / Delivered
        expect(NextShipmentStatus('InTransit', exception)).toBe('Exception');
        expect(NextShipmentStatus('Exception', outForDelivery)).toBe('OutForDelivery');
        expect(NextShipmentStatus('Exception', delivered)).toBe('Delivered');
        // Terminal statuses are permanently locked
        expect(NextShipmentStatus('Delivered', exception)).toBe('Delivered');
        expect(NextShipmentStatus('Delivered', inTransit)).toBe('Delivered');
        expect(NextShipmentStatus('Cancelled', inTransit)).toBe('Cancelled');
        expect(NextShipmentStatus('Returned', delivered)).toBe('Returned');
        // Cannot cancel once InTransit
        expect(NextShipmentStatus('InTransit', cancelled)).toBe('InTransit');
        expect(NextShipmentStatus('LabelCreated', cancelled)).toBe('Cancelled');
    });

    it('LinesNowFulfilled accumulates partial multi-box shipments across 3 boxes and ignores cancelled or unaccepted boxes', () => {
        const orderLines = [
            { ID: 'line-1', Quantity: 10, FulfillmentStatus: 'Pending' },
            { ID: 'line-2', Quantity: 5, FulfillmentStatus: 'Pending' },
            { ID: 'line-3', Quantity: 2, FulfillmentStatus: 'Fulfilled' }, // already fulfilled
        ];
        const shipmentLines = [
            { OrderShipmentID: 'box-1', OrderLineID: 'line-1', Quantity: 4 },
            { OrderShipmentID: 'box-2', OrderLineID: 'line-1', Quantity: 6 },
            { OrderShipmentID: 'box-3', OrderLineID: 'line-2', Quantity: 5 },
            { OrderShipmentID: 'box-void', OrderLineID: 'line-2', Quantity: 5 },
        ];

        // Only box-1 accepted so far -> line-1 has 4/10 (still pending), box-3 not yet accepted, box-void cancelled
        const step1 = LinesNowFulfilled(orderLines, shipmentLines, [
            { ID: 'box-1', Status: 'InTransit', CarrierAcceptedAt: '2026-06-15T10:00:00Z' },
            { ID: 'box-2', Status: 'LabelCreated', CarrierAcceptedAt: null },
            { ID: 'box-3', Status: 'LabelCreated', CarrierAcceptedAt: null },
            { ID: 'box-void', Status: 'Cancelled', CarrierAcceptedAt: '2026-06-15T09:00:00Z' },
        ]);
        expect(step1).toEqual([]);

        // Box-2 picked up -> line-1 reaches 4 + 6 = 10 -> fulfilled!
        const step2 = LinesNowFulfilled(orderLines, shipmentLines, [
            { ID: 'box-1', Status: 'InTransit', CarrierAcceptedAt: '2026-06-15T10:00:00Z' },
            { ID: 'box-2', Status: 'InTransit', CarrierAcceptedAt: '2026-06-15T11:00:00Z' },
            { ID: 'box-3', Status: 'LabelCreated', CarrierAcceptedAt: null },
            { ID: 'box-void', Status: 'Cancelled', CarrierAcceptedAt: '2026-06-15T09:00:00Z' },
        ]);
        expect(step2).toEqual(['line-1']);

        const summary = SummarizeLineShipmentQuantities('line-2', shipmentLines, [
            { ID: 'box-3', Status: 'LabelCreated', CarrierAcceptedAt: null },
            { ID: 'box-void', Status: 'Cancelled', CarrierAcceptedAt: '2026-06-15T09:00:00Z' },
        ]);
        expect(summary).toEqual({ PlannedQuantity: 5, ShippedQuantity: 0 });
    });

    it('EnvironmentMismatchReason enforces strict live/sandbox parity', () => {
        expect(EnvironmentMismatchReason(true, 'production')).toBeNull();
        expect(EnvironmentMismatchReason(false, 'sandbox')).toBeNull();
        expect(EnvironmentMismatchReason(true, 'sandbox')).toMatch(/mix live and sandbox/i);
        expect(EnvironmentMismatchReason(false, 'production')).toMatch(/production from a test account/i);
        expect(EnvironmentMismatchReason(true, '')).toMatch(/must be 'sandbox' or 'production'/i);
        expect(EnvironmentMismatchReason(false, 'staging')).toMatch(/must be 'sandbox' or 'production'/i);
    });

    it('ComputeWeeklyRemaining, StartOfISOWeekUTC, BuildTrackingUrl, FindSecretKeyInConfigJSON, SanitizeShippingError', () => {
        expect(ComputeWeeklyRemaining(null, 50)).toBeNull();
        expect(ComputeWeeklyRemaining(100, 35)).toBe(65);
        expect(ComputeWeeklyRemaining(100, 120)).toBe(0);

        // Sunday 2026-06-14 -> Monday 2026-06-08 00:00:00Z
        expect(StartOfISOWeekUTC(new Date('2026-06-14T15:30:00Z')).toISOString()).toBe('2026-06-08T00:00:00.000Z');
        expect(BuildTrackingUrl('https://track.example/{TrackingNumber}', '1Z 999')).toBe('https://track.example/1Z%20999');

        expect(FindSecretKeyInConfigJSON({ defaultService: 'GROUND', shipFrom: { city: 'Austin' } })).toBeNull();
        expect(FindSecretKeyInConfigJSON({ nested: { client_secret: 'nope' } })).toBe('nested.client_secret');
        expect(FindSecretKeyInConfigJSON({ apiKey: 'leak' })).toBe('apiKey');

        const sanitized = SanitizeShippingError(new Error('HTTP 401 Bearer eyJhbGciOi.secret.token client_secret=abc123'));
        expect(sanitized).toContain('Bearer [REDACTED]');
        expect(sanitized).toContain('client_secret=[REDACTED]');
        expect(sanitized).not.toContain('eyJhbGciOi');
        expect(sanitized).not.toContain('abc123');
    });

    it('VerifyHmacSha256 validates hex, prefixed hex, and base64 signatures in constant time', async () => {
        const secret = 'whsec_test_12345';
        const body = '{"trackingNumber":"794644790138","eventType":"DL"}';
        const hex = await ComputeHmacSha256Hex(secret, body);
        const b64 = await ComputeHmacSha256Base64(secret, body);

        expect(await VerifyHmacSha256(secret, body, hex)).toBe(true);
        expect(await VerifyHmacSha256(secret, body, `hmac-sha256-hex=${hex}`)).toBe(true);
        expect(await VerifyHmacSha256(secret, body, `sha256=${hex}`)).toBe(true);
        expect(await VerifyHmacSha256(secret, body, b64)).toBe(true);
        expect(await VerifyHmacSha256(secret, body, 'deadbeef')).toBe(false);
        expect(await VerifyHmacSha256(secret, body + ' ', hex)).toBe(false);
    });
});

describe('ShippingProviderResolver security & lifecycle', () => {
    const mockProvider = { CurrentUser: { ID: 'u1', Email: 'ops@example.com' } } as unknown as IMetadataProvider;
    const mockUser = { ID: 'u1', Email: 'ops@example.com' } as unknown as UserInfo;

    beforeEach(() => {
        vi.spyOn(OrdersEngine.Instance, 'Config').mockResolvedValue(true);
        vi.spyOn(OrdersEngine.Instance, 'IsConfiguredForUser').mockReturnValue(true);
    });

    it('throws CredentialExpired when MJ Credential is expired', async () => {
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: 'acc-1',
            ShippingProviderID: 'prov-fedex',
            CompanyID: 'comp-1',
            Name: 'FedEx Sandbox',
            CredentialID: 'cred-exp',
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: 'prov-fedex',
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => {
                throw new CredentialExpiredError('cred-exp', new Date('2026-01-01T00:00:00Z'));
            },
        });

        await expect(ResolveShippingDriver('acc-1', mockProvider, mockUser)).rejects.toMatchObject({
            name: 'ShippingProviderNotConfiguredError',
            ErrorCode: 'CredentialExpired',
        });
    });

    it('throws EnvironmentMismatch when live account uses sandbox credential', async () => {
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: 'acc-live',
            ShippingProviderID: 'prov-fedex',
            CompanyID: 'comp-1',
            Name: 'FedEx Live',
            CredentialID: 'cred-sbx',
            Status: 'Active',
            IsLiveMode: true,
            LabelFormat: 'PDF',
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: 'prov-fedex',
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({
                values: { clientId: 'id', clientSecret: 'sec', environment: 'sandbox' },
                isExpired: false,
            }),
        });

        await expect(ResolveShippingDriver('acc-live', mockProvider, mockUser)).rejects.toMatchObject({
            ErrorCode: 'EnvironmentMismatch',
        });
    });

    it('resolves ManualShippingProvider without touching MJ Credentials', async () => {
        const loaderSpy = vi.fn();
        UseShippingCredentialLoader({ load: loaderSpy });
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: 'acc-manual',
            ShippingProviderID: 'prov-manual',
            CompanyID: 'comp-1',
            Name: 'Manual Desk',
            CredentialID: null,
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: 'prov-manual',
            Code: 'Manual',
            Name: 'Manual',
            CredentialTypeID: null,
            IsActive: true,
        } as never);

        const resolved = await ResolveShippingDriver('acc-manual', mockProvider, mockUser);
        expect(resolved.Driver).toBeInstanceOf(ManualShippingProvider);
        expect(loaderSpy).not.toHaveBeenCalled();
    });

    it('refuses unregistered carrier driver codes', async () => {
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: 'acc-bad',
            ShippingProviderID: 'prov-bad',
            CompanyID: 'comp-1',
            Name: 'Ghost Carrier',
            CredentialID: null,
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: 'prov-bad',
            Code: 'NonExistentCarrier999',
            Name: 'Ghost',
            CredentialTypeID: null,
            IsActive: true,
        } as never);

        await expect(ResolveShippingDriver('acc-bad', mockProvider, mockUser)).rejects.toBeInstanceOf(
            ShippingProviderNotConfiguredError,
        );
    });
});

describe('All 6 BaseShippingProvider drivers against recorded HTTP fixtures', () => {
    it('1. FedExShippingProvider: OAuth, CreateLabel, CancelLabel (Voided/AlreadyTendered), GetTracking, LookupByReference, ValidateAddress, HMAC webhook', async () => {
        const driver = new FedExShippingProvider();
        driver.Configure(makeAccountConfig({ ProviderCode: 'FedEx' }), {
            clientId: 'fx-id',
            clientSecret: 'fx-sec',
            environment: 'sandbox',
            webhookSecurityToken: 'fedex-wh-secret',
        });

        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) {
                return jsonResponse({ access_token: 'fx-tok', expires_in: 3600 });
            }
            if (url.endsWith('/ship/v1/shipments')) {
                return jsonResponse({
                    output: {
                        transactionShipments: [
                            {
                                masterTrackingNumber: '794644790138',
                                pieceResponses: [
                                    {
                                        trackingNumber: '794644790138',
                                        packageDocuments: [{ encodedLabel: 'JVBERi0xLjQ=' }],
                                    },
                                ],
                                shipmentRating: { shipmentRateDetails: [{ totalNetCharge: 14.25 }] },
                            },
                        ],
                    },
                });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            if (url.endsWith('/track/v1/trackingnumbers')) {
                return jsonResponse({
                    output: {
                        completeTrackResults: [
                            {
                                trackResults: [
                                    {
                                        deliveryDetails: { receivedByName: 'A. LOVELACE' },
                                        estimatedDeliveryTimeWindow: { window: { ends: '2026-06-18T17:00:00Z' } },
                                        scanEvents: [
                                            { date: '2026-06-16T09:00:00Z', eventType: 'PU', eventDescription: 'Picked up', scanLocation: { city: 'Austin', stateOrProvinceCode: 'TX', postalCode: '78701', countryCode: 'US' } },
                                            { date: '2026-06-18T14:00:00Z', eventType: 'DL', eventDescription: 'Delivered', scanLocation: { city: 'Madison', stateOrProvinceCode: 'WI', postalCode: '53703', countryCode: 'US' } },
                                        ],
                                    },
                                ],
                            },
                        ],
                    },
                });
            }
            if (url.endsWith('/track/v1/referencenumbers')) {
                return jsonResponse({
                    output: { cstrackResults: [{ trackingNumberInfo: { trackingNumber: '794644790138' } }] },
                });
            }
            if (url.endsWith('/address/v1/addresses/resolve')) {
                return jsonResponse({
                    output: {
                        resolvedAddresses: [
                            {
                                classification: 'RESIDENTIAL',
                                streetLinesToken: ['42 CHEESE AVE'],
                                city: 'MADISON',
                                stateOrProvinceCode: 'WI',
                                postalCode: '53703-1234',
                                countryCode: 'US',
                                attributes: { Resolved: 'true' },
                            },
                        ],
                    },
                });
            }
            return jsonResponse({}, 404);
        });

        const label = await driver.CreateLabel(makeLabelReq());
        expect(label.Success).toBe(true);
        expect(label.TrackingNumber).toBe('794644790138');
        expect(label.CarrierChargeAmount).toBe(14.25);
        expect(label.Label?.Base64).toBe('JVBERi0xLjQ=');

        const cancel = await driver.CancelLabel({ TrackingNumber: '794644790138', IdempotencyKey: 'k1' });
        expect(cancel).toMatchObject({ Success: true, Outcome: 'Voided' });

        const track = await driver.GetTracking('794644790138');
        expect(track.Success).toBe(true);
        expect(track.Events).toHaveLength(2);
        expect(driver.MapCarrierEventToStandardType(track.Events[0])).toBe('DroppedOff');
        expect(driver.MapCarrierEventToStandardType(track.Events[1])).toBe('Delivered');
        expect(track.Events[1].SignedBy).toBe('A. LOVELACE');

        const ref = await driver.LookupByReference('SHIP-IDEMP-001');
        expect(ref).toMatchObject({ Found: true, TrackingNumber: '794644790138' });

        const addr = await driver.ValidateAddress(SHIP_TO);
        expect(addr.IsValid).toBe(true);
        expect(addr.IsResidential).toBe(true);
        expect(addr.Suggested?.PostalCode).toBe('53703-1234');

        // HMAC webhook accept & reject
        const whPayload = JSON.stringify({ eventId: 'ev-1', trackingNumber: '794644790138', eventType: 'DL', eventTimestamp: '2026-06-18T14:00:00Z' });
        const validSig = await ComputeHmacSha256Hex('fedex-wh-secret', whPayload);
        const parsed = await driver.VerifyAndParseWebhook(whPayload, { 'x-fedex-signature': validSig });
        expect(parsed?.TrackingNumber).toBe('794644790138');
        expect(parsed?.Events[0].CarrierEventCode).toBe('DL');

        await expect(driver.VerifyAndParseWebhook(whPayload, { 'x-fedex-signature': 'bad-sig' })).rejects.toThrow(/HMAC-SHA256/i);
    });

    it('2. UPSShippingProvider: OAuth, CreateLabel, Void (AlreadyTendered), GetTracking, ValidateAddress, Track Alert credential + IP allow-list + RequiresPollConfirmation', async () => {
        const driver = new UPSShippingProvider();
        driver.Configure(
            makeAccountConfig({
                ProviderCode: 'UPS',
                DefaultServiceLevel: '03',
                Config: { WebhookAllowedIPs: ['153.2.224.50'] },
            }),
            {
                clientId: 'ups-id',
                clientSecret: 'ups-sec',
                environment: 'sandbox',
                trackAlertCredential: 'ups-shared-cred',
            },
        );

        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/security/v1/oauth/token')) {
                return jsonResponse({ access_token: 'ups-tok', expires_in: '3600' });
            }
            if (url.includes('/api/shipments/v2403/ship')) {
                return jsonResponse({
                    ShipmentResponse: {
                        ShipmentResults: {
                            ShipmentIdentificationNumber: '1Z999AA10123456784',
                            ShipmentCharges: { TotalCharges: { MonetaryValue: '16.50' } },
                            PackageResults: {
                                TrackingNumber: '1Z999AA10123456784',
                                ShippingLabel: { GraphicImage: 'R0lGODlh' },
                            },
                        },
                    },
                });
            }
            if (url.includes('/api/shipments/v2403/void/cancel/')) {
                return jsonResponse({ response: { errors: [{ code: '190117', message: 'Shipment cannot be voided, already picked up' }] } }, 400);
            }
            if (url.includes('/api/track/v1/details/')) {
                return jsonResponse({
                    trackResponse: {
                        shipment: [
                            {
                                package: [
                                    {
                                        deliveryDate: [{ date: '20260619' }],
                                        activity: [
                                            { date: '20260617', time: '083000', status: { type: 'I', description: 'In Transit' }, location: { address: { city: 'Chicago', stateProvince: 'IL', postalCode: '60601', countryCode: 'US' } } },
                                        ],
                                    },
                                ],
                            },
                        ],
                    },
                });
            }
            if (url.includes('/api/addressvalidation/v2/3')) {
                return jsonResponse({
                    XAVResponse: {
                        ValidAddressIndicator: '',
                        AddressClassification: { Code: '2' },
                        Candidate: [{ AddressKeyFormat: { AddressLine: ['42 CHEESE AVE'], PoliticalDivision2: 'MADISON', PoliticalDivision1: 'WI', PostcodePrimaryLow: '53703', CountryCode: 'US' } }],
                    },
                });
            }
            return jsonResponse({}, 404);
        });

        const label = await driver.CreateLabel(makeLabelReq({ ServiceLevel: '03', LabelFormat: 'PNG' }));
        expect(label).toMatchObject({ Success: true, TrackingNumber: '1Z999AA10123456784', CarrierCode: 'UPS', CarrierChargeAmount: 16.5 });
        // F-30: UPS refuses unsupported PDF label format honestly
        const badPdf = await driver.CreateLabel(makeLabelReq({ ServiceLevel: '03', LabelFormat: 'PDF' }));
        expect(badPdf).toMatchObject({ Success: false, ErrorCode: 'UnsupportedLabelFormat' });

        const cancel = await driver.CancelLabel({ TrackingNumber: '1Z999AA10123456784', IdempotencyKey: 'u1' });
        expect(cancel).toMatchObject({ Success: false, Outcome: 'AlreadyTendered' });

        const track = await driver.GetTracking('1Z999AA10123456784');
        expect(track.Events).toHaveLength(1);
        expect(driver.MapCarrierEventToStandardType(track.Events[0])).toBe('InTransit');

        const addr = await driver.ValidateAddress(SHIP_TO);
        expect(addr.IsValid).toBe(true);
        expect(addr.IsResidential).toBe(true);

        const alertBody = JSON.stringify({ trackingNumber: '1Z999AA10123456784', alertId: 'al-1', activityStatus: { type: 'D', description: 'Delivered' }, gmtDate: '20260619', gmtTime: '150000' });
        const parsed = await driver.VerifyAndParseWebhook(alertBody, { 'x-ups-track-alert-credential': 'ups-shared-cred' }, '153.2.224.50');
        expect(parsed?.RequiresPollConfirmation).toBe(true);
        expect(parsed?.Events[0].CarrierEventCode).toBe('D');

        await expect(driver.VerifyAndParseWebhook(alertBody, { 'x-ups-track-alert-credential': 'wrong' }, '153.2.224.50')).rejects.toThrow(/credential/i);
        await expect(driver.VerifyAndParseWebhook(alertBody, { 'x-ups-track-alert-credential': 'ups-shared-cred' }, '10.0.0.1')).rejects.toThrow(/WebhookAllowedIPs/i);
    });

    it('3. USPSShippingProvider: OAuth + Payment Auth token, Labels v3, Refund DELETE, Tracking v3, Addresses v3 ZIP+4', async () => {
        const driver = new USPSShippingProvider();
        driver.Configure(makeAccountConfig({ ProviderCode: 'USPS', DefaultServiceLevel: 'USPS_GROUND_ADVANTAGE' }), {
            consumerKey: 'usps-k',
            consumerSecret: 'usps-s',
            crid: '123456',
            mid: '901234567',
            manifestMid: '901234567',
            accountType: 'EPS',
            accountNumber: '1000001234',
            environment: 'sandbox',
        });

        let sawPayAuthHeader = false;
        UseShippingHttpFetch(async (url, init) => {
            if (url.endsWith('/oauth2/v3/token')) {
                return jsonResponse({ access_token: 'usps-oauth', expires_in: 3600 });
            }
            if (url.endsWith('/payments/v3/payment-authorization')) {
                return jsonResponse({ paymentAuthorizationToken: 'usps-payauth-tok' });
            }
            if (url.endsWith('/labels/v3/label')) {
                const headers = init?.headers as Record<string, string>;
                sawPayAuthHeader = headers['X-Payment-Authorization-Token'] === 'usps-payauth-tok';
                return jsonResponse({ labelMetadata: { trackingNumber: '9400111899223197428490', postage: 7.45 }, labelImage: 'JVBERi0xLjU=' });
            }
            if (url.includes('/labels/v3/label/9400111899223197428490')) {
                return jsonResponse({ status: 'REFUND_REQUESTED' });
            }
            if (url.includes('/tracking/v3/tracking/')) {
                return jsonResponse({
                    expectedDeliveryDate: '2026-06-20',
                    trackingEvents: [{ eventCode: '01', eventType: 'Delivered', eventTimestamp: '2026-06-20T13:15:00Z', eventCity: 'MADISON', eventState: 'WI', eventZIP: '53703' }],
                });
            }
            if (url.includes('/addresses/v3/address')) {
                return jsonResponse({
                    address: { streetAddress: '42 CHEESE AVE', city: 'MADISON', state: 'WI', ZIPCode: '53703', ZIPPlus4: '4321' },
                    additionalInfo: { DPVConfirmation: 'Y', business: 'N' },
                });
            }
            return jsonResponse({}, 404);
        });

        const label = await driver.CreateLabel(makeLabelReq());
        expect(sawPayAuthHeader).toBe(true);
        expect(label).toMatchObject({ Success: true, TrackingNumber: '9400111899223197428490', CarrierCode: 'USPS', CarrierChargeAmount: 7.45 });
        // F-30: USPS Labels v3 refuses unsupported PNG label format honestly
        const badPng = await driver.CreateLabel(makeLabelReq({ LabelFormat: 'PNG' }));
        expect(badPng).toMatchObject({ Success: false, ErrorCode: 'UnsupportedLabelFormat' });

        const cancel = await driver.CancelLabel({ TrackingNumber: '9400111899223197428490', IdempotencyKey: 'c1' });
        expect(cancel).toMatchObject({ Success: true, Outcome: 'Voided' });

        const track = await driver.GetTracking('9400111899223197428490');
        expect(driver.MapCarrierEventToStandardType(track.Events[0])).toBe('Delivered');

        const addr = await driver.ValidateAddress(SHIP_TO);
        expect(addr.IsValid).toBe(true);
        expect(addr.Suggested?.PostalCode).toBe('53703-4321');

        await expect(driver.VerifyAndParseWebhook()).rejects.toThrow(/disabled/i);
    });

    it('4. DHLExpressShippingProvider: Basic Auth CreateLabel, local void / pickup cancel, DHL-API-Key Unified Tracking, serviceability check', async () => {
        const driver = new DHLExpressShippingProvider();
        driver.Configure(makeAccountConfig({ ProviderCode: 'DHLExpress', DefaultServiceLevel: 'P' }), {
            apiKey: 'dhl-key',
            apiSecret: 'dhl-sec',
            trackingApiKey: 'dhl-track-key',
            environment: 'sandbox',
        });

        let sawTrackKey = false;
        UseShippingHttpFetch(async (url, init) => {
            if (url.endsWith('/shipments')) {
                return jsonResponse({
                    shipmentTrackingNumber: '1234567890',
                    documents: [{ typeCode: 'label', content: 'JVBERi0xLjY=' }],
                    shipmentCharges: [{ price: 48.0 }],
                });
            }
            if (url.includes('api-eu.dhl.com/track/shipments')) {
                const headers = init?.headers as Record<string, string>;
                sawTrackKey = headers['DHL-API-Key'] === 'dhl-track-key';
                return jsonResponse({
                    shipments: [
                        {
                            details: { proofOfDelivery: { signed: { name: 'ADA' } } },
                            events: [{ timestamp: '2026-06-21T10:00:00Z', statusCode: 'delivered', description: 'Delivered' }],
                        },
                    ],
                });
            }
            if (url.includes('/address-validate')) {
                return jsonResponse({ address: [{ cityName: 'LONDON', postalCode: 'SW1A 1AA', countryCode: 'GB' }] });
            }
            return jsonResponse({}, 404);
        });

        const label = await driver.CreateLabel(makeLabelReq({ ServiceLevel: 'P' }));
        expect(label).toMatchObject({ Success: true, TrackingNumber: '1234567890', CarrierCode: 'DHLExpress', CarrierChargeAmount: 48 });

        // Untendered DHL label voids locally with no HTTP call needed
        const cancel = await driver.CancelLabel({ TrackingNumber: '1234567890', CarrierShipmentRef: '1234567890', IdempotencyKey: 'd1' });
        expect(cancel).toMatchObject({ Success: true, Outcome: 'Voided' });

        const track = await driver.GetTracking('1234567890');
        expect(sawTrackKey).toBe(true);
        expect(driver.MapCarrierEventToStandardType(track.Events[0])).toBe('Delivered');
        expect(track.Events[0].SignedBy).toBe('ADA');

        const addr = await driver.ValidateAddress({ ...SHIP_TO, City: 'London', PostalCode: 'SW1A 1AA', Country: 'GB' });
        expect(addr.IsValid).toBe(true);
    });

    it('5. EasyPostShippingProvider: Create + Buy rate returning actual carrier (CanadaPost), Refund, Trackers, LookupByReference, HMAC webhook, Address Verify', async () => {
        const driver = new EasyPostShippingProvider();
        driver.Configure(makeAccountConfig({ ProviderCode: 'EasyPost', DefaultServiceLevel: 'ExpeditedParcel' }), {
            apiKey: 'EZTK_test_12345',
            environment: 'sandbox',
            webhookSecret: 'ep-wh-secret',
        });

        UseShippingHttpFetch(async (url, init) => {
            if (url === 'https://api.easypost.com/v2/shipments' && init?.method === 'POST') {
                return jsonResponse({
                    id: 'shp_123',
                    rates: [
                        { id: 'rate_fast', carrier: 'CanadaPost', service: 'Xpresspost', rate: '24.00' },
                        { id: 'rate_exp', carrier: 'CanadaPost', service: 'ExpeditedParcel', rate: '12.50' },
                    ],
                });
            }
            if (url === 'https://api.easypost.com/v2/shipments/shp_123/buy') {
                return jsonResponse({
                    id: 'shp_123',
                    tracking_code: 'EP123456789CA',
                    selected_rate: { carrier: 'CanadaPost', rate: '12.50' },
                    postage_label: { label_pdf_url: 'https://easypost.example/label.pdf' },
                });
            }
            if (url === 'https://api.easypost.com/v2/shipments/shp_123/refund') {
                return jsonResponse({ refund_status: 'submitted' });
            }
            if (url.startsWith('https://api.easypost.com/v2/trackers?tracking_code=')) {
                return jsonResponse({
                    trackers: [
                        {
                            carrier: 'CanadaPost',
                            signed_by: 'ADA',
                            tracking_details: [
                                { datetime: '2026-06-18T12:00:00Z', status: 'in_transit', message: 'Arrived at facility' },
                                { datetime: '2026-06-19T14:00:00Z', status: 'delivered', message: 'Delivered' },
                            ],
                        },
                    ],
                });
            }
            if (url.startsWith('https://api.easypost.com/v2/shipments?page_size=')) {
                return jsonResponse({
                    shipments: [{ id: 'shp_123', reference: 'SHIP-IDEMP-001', tracking_code: 'EP123456789CA', selected_rate: { carrier: 'CanadaPost' } }],
                });
            }
            if (url === 'https://api.easypost.com/v2/addresses') {
                return jsonResponse({
                    street1: '42 CHEESE AVE',
                    city: 'MADISON',
                    state: 'WI',
                    zip: '53703',
                    country: 'US',
                    residential: false,
                    verifications: { delivery: { success: true, errors: [] } },
                });
            }
            return jsonResponse({}, 404);
        });

        expect(driver.Capabilities.IsAggregator).toBe(true);
        const label = await driver.CreateLabel(makeLabelReq({ ServiceLevel: 'ExpeditedParcel' }));
        expect(label).toMatchObject({
            Success: true,
            TrackingNumber: 'EP123456789CA',
            CarrierShipmentRef: 'shp_123',
            CarrierCode: 'CanadaPost',
            CarrierChargeAmount: 12.5,
        });
        // F-6: EasyPost refuses RateNotFound when requested service does not match any returned rate
        const unmatched = await driver.CreateLabel(makeLabelReq({ ServiceLevel: 'OvernightPriority' }));
        expect(unmatched).toMatchObject({ Success: false, ErrorCode: 'RateNotFound' });

        const cancel = await driver.CancelLabel({ TrackingNumber: 'EP123456789CA', CarrierShipmentRef: 'shp_123', IdempotencyKey: 'e1' });
        expect(cancel).toMatchObject({ Success: true, Outcome: 'Voided' });

        const track = await driver.GetTracking('EP123456789CA');
        expect(track.CarrierCode).toBe('CanadaPost');
        expect(driver.MapCarrierEventToStandardType(track.Events[1])).toBe('Delivered');

        const ref = await driver.LookupByReference('SHIP-IDEMP-001');
        expect(ref).toMatchObject({ Found: true, TrackingNumber: 'EP123456789CA', CarrierCode: 'CanadaPost' });

        const addr = await driver.ValidateAddress(SHIP_TO);
        expect(addr.IsValid).toBe(true);

        const epWh = JSON.stringify({
            id: 'evt_1',
            description: 'tracker.updated',
            result: { tracking_code: 'EP123456789CA', carrier: 'CanadaPost', tracking_details: [{ datetime: '2026-06-19T14:00:00Z', status: 'delivered', message: 'Delivered' }] },
        });
        const epSig = `hmac-sha256-hex=${await ComputeHmacSha256Hex('ep-wh-secret', epWh)}`;
        const parsed = await driver.VerifyAndParseWebhook(epWh, { 'x-hmac-signature': epSig });
        expect(parsed?.TrackingNumber).toBe('EP123456789CA');
        expect(parsed?.CarrierCode).toBe('CanadaPost');
        await expect(driver.VerifyAndParseWebhook(epWh, { 'x-hmac-signature': 'hmac-sha256-hex=0000' })).rejects.toThrow(/HMAC-SHA256/i);
    });

    it('6. ManualShippingProvider: requires ManualTrackingNumber, voids locally, maps canonical events', async () => {
        const driver = new ManualShippingProvider();
        driver.Configure(makeAccountConfig({ ProviderCode: 'Manual', CredentialID: null }), {});

        const missing = await driver.CreateLabel(makeLabelReq());
        expect(missing).toMatchObject({ Success: false, ErrorCode: 'MissingTrackingNumber' });

        const ok = await driver.CreateLabel(makeLabelReq({ ManualTrackingNumber: 'MAN-9988', CarrierCode: 'LocalCourier' }));
        expect(ok).toMatchObject({ Success: true, TrackingNumber: 'MAN-9988', CarrierCode: 'LocalCourier' });

        const cancel = await driver.CancelLabel({ TrackingNumber: 'MAN-9988', IdempotencyKey: 'm1' });
        expect(cancel).toMatchObject({ Success: true, Outcome: 'Voided' });

        expect(driver.MapCarrierEventToStandardType({ CarrierEventKey: 'k', CarrierEventCode: 'Delivered', EventAt: new Date() })).toBe('Delivered');
        expect(driver.MapCarrierEventToStandardType({ CarrierEventKey: 'k', CarrierEventCode: 'UnknownCode', EventAt: new Date() })).toBeNull();
    });
});

describe('HandleShippingWebhook HTTP contract & 401 guard', () => {
    const mockProvider = { CurrentUser: { ID: 'u1' } } as unknown as IMetadataProvider;
    const mockUser = { ID: 'u1' } as unknown as UserInfo;

    it('returns 400 for non-UUID shippingProviderAccountId or empty body', async () => {
        const badId = await HandleShippingWebhook(
            { body: '{}', headers: {}, params: { shippingProviderAccountId: 'not-a-uuid' } },
            mockProvider,
            mockUser,
        );
        expect(badId.StatusCode).toBe(400);

        const emptyBody = await HandleShippingWebhook(
            { body: '   ', headers: {}, params: { shippingProviderAccountId: '44444444-4444-4444-8444-444444444444' } },
            mockProvider,
            mockUser,
        );
        expect(emptyBody.StatusCode).toBe(400);
    });

    it('returns 401 on invalid HMAC signature BEFORE reading any OrderShipment rows', async () => {
        vi.spyOn(OrdersEngine.Instance, 'Config').mockResolvedValue(true);
        vi.spyOn(OrdersEngine.Instance, 'IsConfiguredForUser').mockReturnValue(true);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: '44444444-4444-4444-8444-444444444444',
            ShippingProviderID: 'prov-fedex',
            CompanyID: 'comp-1',
            Name: 'FedEx Sandbox',
            CredentialID: 'cred-1',
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: 'prov-fedex',
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({
                values: { clientId: 'id', clientSecret: 'sec', environment: 'sandbox', webhookSecurityToken: 'real-secret' },
                isExpired: false,
            }),
        });

        const res = await HandleShippingWebhook(
            {
                body: JSON.stringify({ trackingNumber: '794644790138', eventType: 'DL' }),
                headers: { 'x-fedex-signature': 'forged-signature' },
                params: { shippingProviderAccountId: '44444444-4444-4444-8444-444444444444' },
            },
            mockProvider,
            mockUser,
        );
        expect(res.StatusCode).toBe(401);
        expect(res.Body.received).toBe(false);
    });
});

describe('ShipmentService orchestration (F-1, F-2, F-3, F-4, F-5, F-20, F-21, F-34)', () => {
    const SHIP_ID = '33333333-3333-4333-8333-333333333333';
    const ORDER_ID = '11111111-1111-4111-8111-111111111111';
    const ACCT_ID = '44444444-4444-4444-8444-444444444444';
    const PROV_ID = '55555555-5555-4555-8555-555555555555';
    const CRED_ID = '77777777-7777-4777-8777-777777777777';
    const LINE_ID = '88888888-8888-4888-8888-888888888888';
    const PROD_ID = '99999999-9999-4999-8999-999999999999';
    const mockUser = { ID: 'u-ops', Email: 'ops@example.com' } as unknown as UserInfo;

    function makeShipmentEntity(overrides: Record<string, unknown> = {}) {
        const state: Record<string, unknown> = {
            ID: SHIP_ID,
            OrderHeaderID: ORDER_ID,
            ShippingProviderAccountID: ACCT_ID,
            PackageSequence: 1,
            Status: 'Pending',
            IdempotencyKey: `shp:${SHIP_ID}:0`,
            LabelAttempt: 0,
            Attempts: 0,
            LeaseUntil: null,
            NextAttemptAt: null,
            LastErrorCode: null,
            LastError: null,
            TrackingNumber: null,
            MasterTrackingNumber: null,
            CarrierShipmentRef: null,
            CarrierCode: null,
            LabelFormat: 'PDF',
            LabelFileID: null,
            PackingSlipFileID: null,
            LabelURL: null,
            CarrierChargeAmount: null,
            EstimatedDeliveryAt: null,
            LabelCreatedAt: null,
            CarrierAcceptedAt: null,
            ShippedAt: null,
            DeliveredAt: null,
            SignedBy: null,
            LastTrackedAt: null,
            ShipToAddressSnapshot: JSON.stringify(SHIP_TO),
            WeightValue: 2,
            WeightUnit: 'LB',
            DimensionsJSON: null,
            LatestResult: { CompleteMessage: '' },
            Save: vi.fn().mockResolvedValue(true),
            Load: vi.fn().mockResolvedValue(true),
            NewRecord: vi.fn(),
            ...overrides,
        };
        return state;
    }

    function makeOrchestrationProvider(shipment: Record<string, unknown>, opts: { claimSucceeds?: boolean; orderStatus?: string } = {}) {
        const claimSucceeds = opts.claimSucceeds !== false;
        const orderStatus = opts.orderStatus ?? 'Confirmed';
        const runView = vi.fn().mockImplementation(async (params: { EntityName: string; ResultType?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Orders: Order Shipments') {
                if (params.ResultType === 'count_only') return { Success: true, TotalRowCount: 0, Results: [] };
                return { Success: true, Results: [shipment] };
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                if (params.ExtraFilter?.includes("OrderType = 'Cancellation'")) return { Success: true, Results: [] };
                return { Success: true, Results: [{ ID: ORDER_ID, OrderNumber: 'ORD-2026-0042', Status: orderStatus }] };
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Order Shipment Lines') {
                return { Success: true, Results: [{ OrderShipmentID: SHIP_ID, OrderLineID: LINE_ID, Quantity: 2 }] };
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Order Lines') {
                return { Success: true, Results: [{ ID: LINE_ID, OrderHeaderID: ORDER_ID, LineNumber: 1, ProductID: PROD_ID, Quantity: 2, FulfillmentStatus: 'Pending' }] };
            }
            return { Success: true, Results: [] };
        });

        const provider = {
            CurrentUser: mockUser,
            EntityByName: vi.fn().mockReturnValue(undefined),
            RunView: runView,
            RunViews: vi.fn().mockImplementation(async (arr: Array<{ EntityName: string; ResultType?: string; ExtraFilter?: string }>) =>
                Promise.all(arr.map((p) => runView(p))),
            ),
            ExecuteSQL: vi.fn().mockImplementation(async () => {
                if (!claimSucceeds) return [];
                shipment.Status = 'LabelRequested';
                shipment.Attempts = Number(shipment.Attempts ?? 0) + 1;
                return [{ ID: SHIP_ID }];
            }),
            GetEntityObject: vi.fn().mockImplementation(async () => ({
                ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                NewRecord: vi.fn(),
                Save: vi.fn().mockResolvedValue(true),
                LatestResult: { CompleteMessage: '' },
            })),
        };
        return provider as unknown as IMetadataProvider;
    }

    beforeEach(() => {
        vi.spyOn(OrdersEngine.Instance, 'Config').mockResolvedValue(true);
        vi.spyOn(OrdersEngine.Instance, 'IsConfiguredForUser').mockReturnValue(true);
        vi.spyOn(OrdersEngine.Instance, 'ShipmentEventTypeByCode').mockImplementation((code) => ({
            ID: `et-${code}`,
            Code: code,
            Sequence: code === 'Delivered' ? 50 : code === 'InTransit' ? 30 : 10,
            ResultingStatus: code === 'DroppedOff' ? 'InTransit' : code,
            IsTerminal: code === 'Delivered' || code === 'Cancelled' || code === 'Returned',
            IsException: code === 'Exception',
            IsCarrierPossession: code === 'DroppedOff' || code === 'InTransit' || code === 'Delivered',
            RaisesOutboundEvent: true,
        }) as never);
        vi.spyOn(OrdersEngine.Instance, 'ProductByID').mockReturnValue({
            ID: PROD_ID,
            SKU: 'CHEESE-BOOK-4E',
            Name: 'Artisan Cheese Handbook <4e>',
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'comp-1',
            Name: 'FedEx Sandbox',
            CredentialID: CRED_ID,
            CarrierAccountNumber: '740561073',
            Status: 'Active',
            IsLiveMode: false,
            DefaultServiceLevel: 'FEDEX_GROUND',
            LabelFormat: 'PDF',
            WeeklyLabelLimit: null,
            ShipFromAddressID: null,
            ConfigJSON: JSON.stringify({ shipFrom: SHIP_FROM }),
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({ values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox' }, isExpired: false }),
        });
    });

    it('F-1: persists Base64-only FedEx label to MJ: Files and sets OrderShipment.LabelFileID in same save', async () => {
        const storedFiles = new Map<string, { b64: string; contentType: string }>();
        UseShippingFileStorage({
            storeBase64: async ({ Base64Content, ContentType }) => {
                const fileID = 'f1111111-1111-4111-8111-111111111111';
                storedFiles.set(fileID, { b64: Base64Content, contentType: ContentType });
                return { FileID: fileID, ContentType, ProviderKey: `orders/shipping/${fileID}` };
            },
            readBase64: async (id) => storedFiles.get(id)?.b64 ?? null,
        });
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'comp-1',
            Name: 'FedEx Sandbox',
            CredentialID: CRED_ID,
            CarrierAccountNumber: '740561073',
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: JSON.stringify({ shipFrom: SHIP_FROM }),
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({ values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox' }, isExpired: false }),
        });
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({
                output: {
                    transactionShipments: [
                        {
                            masterTrackingNumber: '794644790138',
                            pieceResponses: [{ trackingNumber: '794644790138', packageDocuments: [{ encodedLabel: 'JVBERi0xLjQ=' }] }],
                        },
                    ],
                },
            });
        });

        const shipment = makeShipmentEntity();
        const provider = makeOrchestrationProvider(shipment);
        const out = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);

        expect(out.Created).toHaveLength(1);
        expect(out.Created[0].LabelFileID).toBe('f1111111-1111-4111-8111-111111111111');
        expect(shipment.LabelFileID).toBe('f1111111-1111-4111-8111-111111111111');
        expect(storedFiles.get('f1111111-1111-4111-8111-111111111111')).toEqual({
            b64: 'JVBERi0xLjQ=',
            contentType: 'application/pdf',
        });
    });

    it('F-3: refuses ShipFromMissing before any carrier call when account has no ShipFrom address', async () => {
        const fetchSpy = vi.fn();
        UseShippingHttpFetch(fetchSpy);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'comp-1',
            Name: 'No ShipFrom Account',
            CredentialID: CRED_ID,
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ShipFromAddressID: null,
            ConfigJSON: null,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({ values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox' }, isExpired: false }),
        });

        const shipment = makeShipmentEntity();
        const provider = makeOrchestrationProvider(shipment);
        const out = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);

        expect(out.Failed[0]).toMatchObject({ ErrorCode: 'ShipFromMissing' });
        expect(fetchSpy).not.toHaveBeenCalled();
    });

    it('F-5: concurrent lease contention skips shipment without calling carrier', async () => {
        const fetchSpy = vi.fn();
        UseShippingHttpFetch(fetchSpy);
        const shipment = makeShipmentEntity();
        const provider = makeOrchestrationProvider(shipment, { claimSucceeds: false });
        const out = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);

        expect(out.Created).toHaveLength(0);
        expect(out.Failed[0]).toMatchObject({ ErrorCode: 'LeaseNotAcquired' });
        expect(fetchSpy).not.toHaveBeenCalled();
    });

    it('F-4: timeout sets CarrierOutcomeUnknown; Retry adopts orphan via LookupByReference on FedEx, holds ManualReviewRequired on UPS', async () => {
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'comp-1',
            Name: 'FedEx Sandbox',
            CredentialID: CRED_ID,
            CarrierAccountNumber: '740561073',
            Status: 'Active',
            IsLiveMode: false,
            LabelFormat: 'PDF',
            ConfigJSON: JSON.stringify({ shipFrom: SHIP_FROM }),
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'FedEx',
            Name: 'FedEx',
            CredentialTypeID: 'ct-fedex',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({ values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox' }, isExpired: false }),
        });

        // 1. Simulate HTTP 503 during FedEx CreateLabel -> CarrierOutcomeUnknown
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({}, 503);
        });
        const shipment = makeShipmentEntity();
        const provider = makeOrchestrationProvider(shipment);
        const failed = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);
        expect(failed.Failed[0]).toMatchObject({ ErrorCode: 'CarrierOutcomeUnknown' });

        // 2. RetryShipmentLabels on FedEx runs LookupByReference and ADOPTS the orphaned label (no 2nd purchase!)
        let shipCalledOnRetry = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/track/v1/referencenumbers')) {
                return jsonResponse({ output: { cstrackResults: [{ trackingNumberInfo: { trackingNumber: '7946-ORPHAN' } }] } });
            }
            if (url.endsWith('/ship/v1/shipments')) shipCalledOnRetry = true;
            return jsonResponse({}, 404);
        });
        const retried = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);
        expect(retried.Adopted).toBe(1);
        expect(retried.Succeeded).toBe(0);
        expect(shipCalledOnRetry).toBe(false);
        expect(shipment.TrackingNumber).toBe('7946-ORPHAN');

        // 3. On UPS (no LookupByReference API), unknown outcome holds for ManualReviewRequired without repurchasing!
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'UPS',
            Name: 'UPS',
            CredentialTypeID: 'ct-ups',
            IsActive: true,
        } as never);
        const upsShipment = makeShipmentEntity({ Status: 'LabelFailed', LastErrorCode: 'CarrierOutcomeUnknown', NextAttemptAt: null });
        const upsProvider = makeOrchestrationProvider(upsShipment);
        const upsRetry = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, upsProvider, mockUser);
        expect(upsRetry.Failed).toBe(1);
        expect(upsShipment.LastErrorCode).toBe('ManualReviewRequired');
    });

    it('F-2: GetShipmentDocuments returns real stored ZPL and HTML-escaped packing slip with actual line items', async () => {
        const realZpl = '^XA^FO20,20^A0N,30,30^FDREAL-CARRIER-ZPL^FS^XZ';
        const store = new Map<string, string>([
            ['f2222222-2222-4222-8222-222222222222', btoa(realZpl)],
        ]);
        UseShippingFileStorage({
            storeBase64: async ({ Base64Content, ContentType }) => {
                const id = `f3333333-3333-4333-8333-${String(store.size).padStart(12, '0')}`;
                store.set(id, Base64Content);
                return { FileID: id, ContentType, ProviderKey: `orders/shipping/${id}` };
            },
            readBase64: async (id) => store.get(id) ?? null,
        });

        const shipment = makeShipmentEntity({
            Status: 'LabelCreated',
            LabelFormat: 'ZPL',
            LabelFileID: 'f2222222-2222-4222-8222-222222222222',
            TrackingNumber: '794644790138',
            CarrierCode: 'FedEx',
            ShipToAddressSnapshot: JSON.stringify({ ...SHIP_TO, RecipientName: '<script>alert(1)</script>' }),
        });
        const provider = makeOrchestrationProvider(shipment);
        const docs = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID], IncludePackingSlips: true }, provider, mockUser);

        expect(docs.Success).toBe(true);
        expect(docs.Documents[0].RawZPL).toBe(realZpl);
        expect(docs.Documents[0].PackingSlipHTML).toContain('CHEESE-BOOK-4E');
        expect(docs.Documents[0].PackingSlipHTML).toContain('Artisan Cheese Handbook &lt;4e&gt;');
        expect(docs.Documents[0].PackingSlipHTML).toContain('&lt;script&gt;alert(1)&lt;/script&gt;');
        expect(docs.Documents[0].PackingSlipHTML).not.toContain('<script>alert(1)</script>');
        expect(docs.MergedFileID).not.toBe(docs.Documents[0].LabelFileID);
        expect(docs.MergedFileID).toBeTruthy();

        // Also test RenderPackingSlipTemplate directly
        const rendered = RenderPackingSlipTemplate('{{ ShipToName }}', {
            OrderNumber: 'ORD-1',
            PackageSequence: 1,
            PackageCount: 1,
            CarrierName: 'FedEx',
            TrackingNumber: '123',
            ShipToName: 'A & B <Co>',
            ShipToAddressText: '1 Main',
            Lines: [],
        });
        expect(rendered).toBe('A &amp; B &lt;Co&gt;');
    });

    it('F-21: IngestCarrierEvents fails closed on unconfirmed UPS terminal webhook when poll fails', async () => {
        const shipment = makeShipmentEntity({ Status: 'InTransit', TrackingNumber: '1Z999' });
        const provider = makeOrchestrationProvider(shipment);
        const fakeDriver = {
            MapCarrierEventToStandardType: () => 'Delivered' as const,
            GetTracking: vi.fn().mockRejectedValue(new Error('UPS 503')),
        };
        const res = await IngestCarrierEvents(
            shipment as never,
            [{ CarrierEventKey: 'k-del', CarrierEventCode: 'D', EventAt: new Date('2026-06-20T12:00:00Z') }],
            'Webhook',
            fakeDriver as never,
            provider,
            mockUser,
            { RequiresPollConfirmation: true },
        );
        expect(res.EventsRecorded).toBe(0);
        expect(shipment.Status).toBe('InTransit'); // NOT prematurely marked Delivered!
    });

    it('F-1: BuildClaimLabelLeaseSQL emits trigger-safe SQL Server OUTPUT INTO @claimed and PostgreSQL COALESCE RETURNING', () => {
        const mssql = BuildClaimLabelLeaseSQL({
            PlatformKey: 'sqlserver',
            SchemaName: '__mj_BizAppsOrders',
            TableName: 'OrderShipment',
        });
        expect(mssql.Sql).toContain('DECLARE @claimed TABLE (ID UNIQUEIDENTIFIER)');
        expect(mssql.Sql).toContain('OUTPUT INSERTED.ID INTO @claimed');
        expect(mssql.Sql).toContain('SELECT ID FROM @claimed');
        expect(mssql.Sql).not.toMatch(/OUTPUT\s+INSERTED\.ID\s+WHERE/i);

        const pg = BuildClaimLabelLeaseSQL({
            PlatformKey: 'postgresql',
            SchemaName: '__mj_BizAppsOrders',
            TableName: 'OrderShipment',
        });
        expect(pg.Sql).toContain('COALESCE("Attempts", 0) + 1');
        expect(pg.Sql).toContain('RETURNING "ID"');
        expect(pg.Sql).not.toContain('ISNULL');
        expect(pg.Sql).not.toContain('OUTPUT');
    });

    it('F-1: claimLabelLease passes { isMutation: true } and context user, and per-shipment SQL error does not abort batch', async () => {
        const s1 = makeShipmentEntity({ ID: SHIP_ID });
        const provider = makeOrchestrationProvider(s1);
        const execMock = (provider as unknown as { ExecuteSQL: ReturnType<typeof vi.fn> }).ExecuteSQL;
        execMock.mockRejectedValueOnce(new Error('SQL deadlock on box 1'));

        const out = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provider, mockUser);
        expect(out.Failed).toHaveLength(1);
        expect(out.Failed[0].ErrorCode).toBe('LeaseClaimFailed');
        expect(execMock).toHaveBeenCalledWith(
            expect.stringContaining('OUTPUT INSERTED.ID INTO @claimed'),
            expect.any(Array),
            { isMutation: true },
            mockUser,
        );
    });

    it('F-2: default MJ FileStorageEngine adapter uploads real bytes and GetShipmentDocuments returns PDF Base64', async () => {
        UseShippingFileStorage(null);
        const pdfBytes = Buffer.from('%PDF-1.4 fake-label-bytes');
        const configSpy = vi.spyOn(FileStorageEngine.Instance, 'Config').mockResolvedValue(undefined);
        const uploadSpy = vi.spyOn(FileStorageEngine.Instance, 'UploadFile').mockResolvedValue({
            FileID: 'f9999999-9999-4999-8999-999999999999',
            StoragePath: 'orders/shipping/label.pdf',
        } as never);
        const resolveSpy = vi.spyOn(FileStorageEngine.Instance, 'ResolveFileObject').mockResolvedValue({
            ObjectKey: 'orders/shipping/label.pdf',
            Driver: { GetObject: vi.fn().mockResolvedValue(pdfBytes) },
        } as never);

        const shipment = makeShipmentEntity({
            Status: 'Pending',
            LabelFormat: 'PDF',
        });
        const baseProvider = makeOrchestrationProvider(shipment);
        const origRunView = (baseProvider as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (baseProvider as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ: Files') {
                return {
                    Success: true,
                    Results: [{ ProviderID: 'fsp-1', ProviderKey: 'orders/shipping/label.pdf', Name: 'label.pdf', Status: 'Uploaded' }],
                };
            }
            return origRunView(p);
        });

        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({
                output: {
                    transactionShipments: [
                        {
                            masterTrackingNumber: '7946PDF1',
                            pieceResponses: [
                                {
                                    trackingNumber: '7946PDF1',
                                    packageDocuments: [{ contentType: 'LABEL', docType: 'PDF', encodedLabel: pdfBytes.toString('base64') }],
                                },
                            ],
                        },
                    ],
                },
            });
        });

        const created = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, baseProvider, mockUser);
        expect(created.Created).toHaveLength(1);
        expect(uploadSpy).toHaveBeenCalledTimes(1);
        expect(shipment.LabelFileID).toBe('f9999999-9999-4999-8999-999999999999');

        const docs = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID], IncludePackingSlips: false }, baseProvider, mockUser);
        expect(docs.Success).toBe(true);
        expect(docs.Documents[0].LabelContentBase64).toBe(pdfBytes.toString('base64'));
        expect(docs.Documents[0].LabelContentType).toBe('application/pdf');
        expect(configSpy).toHaveBeenCalled();
        expect(resolveSpy).toHaveBeenCalled();
    });

    it('F-3: LookupByReference throws on HTTP 500, EasyPost paginates, CreateShipmentLabels reconciles first, explicit retry skips live lease', async () => {
        // 1. FedEx LookupByReference throws on HTTP 500 (never returns Found: false!)
        const fedex = new FedExShippingProvider();
        fedex.Configure(makeAccountConfig({ ProviderCode: 'FedEx' }), {
            clientId: 'fx',
            clientSecret: 'fx',
            environment: 'sandbox',
        });
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({ error: '503' }, 503);
        });
        await expect(fedex.LookupByReference('shp:1:0')).rejects.toThrow(/HTTP 503/);

        // 2. EasyPost LookupByReference paginates across pages via before_id
        const easypost = new EasyPostShippingProvider();
        easypost.Configure(makeAccountConfig({ ProviderCode: 'EasyPost' }), {
            apiKey: 'EZTEST',
            environment: 'sandbox',
        });
        let epPages = 0;
        UseShippingHttpFetch(async (url) => {
            epPages++;
            if (!url.includes('before_id=')) {
                return jsonResponse({ has_more: true, shipments: [{ id: 'shp_page1', reference: 'other', tracking_code: 'T1' }] });
            }
            return jsonResponse({ has_more: false, shipments: [{ id: 'shp_page2', reference: 'shp:target:0', tracking_code: 'EP-FOUND' }] });
        });
        const epRes = await easypost.LookupByReference('shp:target:0');
        expect(epPages).toBe(2);
        expect(epRes.Found).toBe(true);
        expect(epRes.TrackingNumber).toBe('EP-FOUND');

        // 3. CreateShipmentLabels enforces reconcile-first on CarrierOutcomeUnknown (adopts instead of repurchasing)
        const sUnknown = makeShipmentEntity({ Status: 'LabelFailed', LastErrorCode: 'CarrierOutcomeUnknown' });
        const prov = makeOrchestrationProvider(sUnknown);
        let shipPurchased = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/track/v1/referencenumbers')) {
                return jsonResponse({ output: { cstrackResults: [{ trackingNumberInfo: { trackingNumber: '7946-ADOPTED-IN-CREATE' } }] } });
            }
            if (url.endsWith('/ship/v1/shipments')) shipPurchased = true;
            return jsonResponse({}, 404);
        });
        const createRes = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(shipPurchased).toBe(false);
        expect(createRes.Created[0]?.TrackingNumber).toBe('7946-ADOPTED-IN-CREATE');

        // 4. RetryShipmentLabels with explicit ID skips LabelRequested row whose LeaseUntil is still in the future
        const liveLease = makeShipmentEntity({
            Status: 'LabelRequested',
            LeaseUntil: new Date(Date.now() + 60_000),
        });
        const liveProv = makeOrchestrationProvider(liveLease);
        const retryLive = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, liveProv, mockUser);
        expect(retryLive.Attempted).toBe(0);
    });

    it('F-4: partial cancellation does NOT cancel unaffected box, read failure leaves status unchanged, Preview never mutates', async () => {
        const OTHER_LINE = '77777777-7777-4777-8777-777777777771';
        const CANCEL_ORD = '66666666-6666-4666-8666-666666666661';

        // 1. Partial cancellation: CANCEL_ORD reverses OTHER_LINE, NOT LINE_ID -> this box MUST still purchase its label!
        const s1 = makeShipmentEntity({ Status: 'Pending' });
        const provPartial = makeOrchestrationProvider(s1);
        const origRV = (provPartial as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provPartial as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Headers' && p.ExtraFilter?.includes("OrderType = 'Cancellation'")) {
                return { Success: true, Results: [{ ID: CANCEL_ORD }] };
            }
            if (p.EntityName === 'MJ_BizApps_Orders: Order Lines' && p.ExtraFilter?.includes('ReversesOrderLineID')) {
                return { Success: true, Results: [{ ReversesOrderLineID: OTHER_LINE, Quantity: -1 }] };
            }
            return origRV(p);
        });
        (provPartial as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockImplementation(async (arr: Array<{ EntityName: string; ExtraFilter?: string }>) =>
            Promise.all(arr.map((p) => (provPartial as unknown as { RunView: (x: unknown) => Promise<unknown> }).RunView(p))),
        );
        UseShippingFileStorage({
            storeBase64: async ({ ContentType }) => ({ FileID: 'f1111111-1111-4111-8111-111111111111', ContentType, ProviderKey: 'k' }),
            readBase64: async () => null,
        });
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({
                output: {
                    transactionShipments: [{ masterTrackingNumber: '7946OK', pieceResponses: [{ trackingNumber: '7946OK', packageDocuments: [] }] }],
                },
            });
        });
        const partialRes = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provPartial, mockUser);
        expect(partialRes.Created).toHaveLength(1);
        expect(s1.Status).toBe('LabelCreated');

        // 2. Read failure leaves shipment status unchanged (Pending)
        const s2 = makeShipmentEntity({ Status: 'Pending' });
        const provErr = makeOrchestrationProvider(s2);
        (provErr as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockResolvedValue([
            { Success: false, ErrorMessage: 'Transient DB timeout' },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
        ]);
        const errRes = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provErr, mockUser);
        expect(errRes.Failed[0]?.ErrorCode).toBe('CancellationCheckFailed');
        expect(s2.Status).toBe('Pending');
        expect(s2.Save).not.toHaveBeenCalled();

        // 3. Preview NEVER mutates even when order is cancelled
        const s3 = makeShipmentEntity({ Status: 'Pending' });
        const provPreview = makeOrchestrationProvider(s3, { orderStatus: 'Cancelled' });
        const prevRes = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: true }, provPreview, mockUser);
        expect(prevRes.Failed[0]?.ErrorCode).toBe('OrderCancelled');
        expect(s3.Status).toBe('Pending');
        expect(s3.Save).not.toHaveBeenCalled();
    });

    it('F-9: RetryShipmentLabels sweep reconciles expired CancelRequested rows by looking up, voiding, and marking Cancelled', async () => {
        const sCancel = makeShipmentEntity({
            Status: 'CancelRequested',
            LeaseUntil: new Date(Date.now() - 60_000),
        });
        const prov = makeOrchestrationProvider(sCancel);
        let voidCalled = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/track/v1/referencenumbers')) {
                return jsonResponse({ output: { cstrackResults: [{ trackingNumberInfo: { trackingNumber: '7946-VOID-ME' } }] } });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                voidCalled = true;
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            return jsonResponse({}, 404);
        });
        const sweep = await RetryShipmentLabels({ Preview: false }, prov, mockUser);
        expect(voidCalled).toBe(true);
        expect(sweep.Succeeded).toBe(1);
        expect(sCancel.Status).toBe('Cancelled');
    });

    it('F-10: GetShipmentDocuments counts Package X of Y across all order boxes and reports missing label file', async () => {
        UseShippingFileStorage({
            storeBase64: async ({ ContentType }) => ({ FileID: 'f8888888-8888-4888-8888-888888888888', ContentType, ProviderKey: 'k' }),
            readBase64: async () => null,
        });
        const sBox1 = makeShipmentEntity({
            Status: 'LabelCreated',
            PackageSequence: 1,
            LabelFileID: null,
            LabelURL: null,
            TrackingNumber: '7946-NO-FILE',
        });
        const prov = makeOrchestrationProvider(sBox1);
        const origRV = (prov as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (prov as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Shipments' && p.ExtraFilter?.includes("Status <> 'Cancelled'")) {
                return {
                    Success: true,
                    Results: [
                        { ID: SHIP_ID, OrderHeaderID: ORDER_ID, PackageSequence: 1 },
                        { ID: '22222222-2222-4222-8222-222222222222', OrderHeaderID: ORDER_ID, PackageSequence: 2 },
                        { ID: '33333333-3333-4333-8333-333333333333', OrderHeaderID: ORDER_ID, PackageSequence: 3 },
                    ],
                };
            }
            return origRV(p);
        });
        (prov as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockImplementation(async (arr: Array<{ EntityName: string; ExtraFilter?: string }>) =>
            Promise.all(arr.map((p) => (prov as unknown as { RunView: (x: unknown) => Promise<unknown> }).RunView(p))),
        );

        const res = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID], IncludePackingSlips: true }, prov, mockUser);
        expect(res.Success).toBe(false);
        expect(res.Failures?.length).toBeGreaterThan(0);
        expect(res.Documents[0].PackingSlipHTML).toContain('1 of 3');
    });

    it('F-11: UPS rejects PDF, account format repair to PNG allows retry of LabelFailed shipment to succeed', async () => {
        expect(SupportedLabelFormatsForCarrier('UPS')).toEqual(['PNG', 'ZPL']);
        expect(DefaultLabelFormatForCarrier('UPS')).toBe('PNG');
        expect(SupportedLabelFormatsForCarrier('USPS')).toEqual(['PDF', 'ZPL']);

        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'UPS',
            Name: 'UPS',
            CredentialTypeID: 'ct-ups',
            IsActive: true,
        } as never);
        UseShippingCredentialLoader({
            load: async () => ({ values: { clientId: 'u', clientSecret: 's', environment: 'sandbox' }, isExpired: false }),
        });
        UseShippingFileStorage({
            storeBase64: async ({ ContentType }) => ({ FileID: 'f7777777-7777-4777-8777-777777777777', ContentType, ProviderKey: 'k' }),
            readBase64: async () => btoa('png-bytes'),
        });

        // 1. Account misconfigured as PDF -> UPS refuses with UnsupportedLabelFormat
        const shipment = makeShipmentEntity({ Status: 'Pending', LabelFormat: 'PDF' });
        const prov = makeOrchestrationProvider(shipment);
        const fail1 = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(fail1.Failed[0]?.ErrorCode).toBe('UnsupportedLabelFormat');
        expect(shipment.Status).toBe('LabelFailed');

        // 2. Fix account LabelFormat to PNG -> retry adopts PNG even though shipment still holds PDF!
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'c-1',
            Name: 'UPS Sandbox',
            CredentialID: CRED_ID,
            CarrierAccountNumber: '123456',
            IsLiveMode: false,
            Status: 'Active',
            DefaultServiceLevel: '03',
            LabelFormat: 'PNG',
            WeeklyLabelLimit: null,
            ShipFromAddressID: null,
            ConfigJSON: JSON.stringify({ shipFrom: SHIP_FROM }),
        } as never);
        UseShippingHttpFetch(async (url) => {
            if (url.includes('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            return jsonResponse({
                ShipmentResponse: {
                    ShipmentResults: {
                        ShipmentIdentificationNumber: '1Z999UPSPNG',
                        PackageResults: [{ TrackingNumber: '1Z999UPSPNG', ShippingLabel: { GraphicImage: btoa('png-bytes') } }],
                    },
                },
            });
        });

        const ok = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(ok.Succeeded).toBe(1);
        expect(shipment.Status).toBe('LabelCreated');
        expect(shipment.LabelFormat).toBe('PNG');
    });

    it('F-1: UPS second retry after ManualReviewRequired buys 0 labels, PlanShipments refuses unknown-outcome re-plan, EasyPost throws when 5 pages exhausted', async () => {
        // 1. EasyPost LookupByReference throws when 5 pages exhaust with has_more=true (never treats as Found: false!)
        const ep = new EasyPostShippingProvider();
        ep.Configure(makeAccountConfig({ ProviderCode: 'EasyPost' }), { apiKey: 'EZTEST', environment: 'sandbox' });
        let pageCalls = 0;
        UseShippingHttpFetch(async () => {
            pageCalls++;
            return jsonResponse({
                has_more: true,
                shipments: [{ id: `shp_p${pageCalls}`, reference: `other-${pageCalls}`, tracking_code: `T${pageCalls}` }],
            });
        });
        await expect(ep.LookupByReference('shp:on-page-6:0')).rejects.toThrow(/exhausted 5 pages/i);
        expect(pageCalls).toBe(5);

        // 2. UPS: first retry sets ManualReviewRequired (0 purchases), second retry ALSO buys 0 labels!
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockReturnValue({
            ID: PROV_ID,
            Code: 'UPS',
            Name: 'UPS',
            CredentialTypeID: 'ct-ups',
            IsActive: true,
        } as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockReturnValue({
            ID: ACCT_ID,
            ShippingProviderID: PROV_ID,
            CompanyID: 'comp-1',
            Name: 'UPS Sandbox',
            CredentialID: CRED_ID,
            CarrierAccountNumber: '123456',
            Status: 'Active',
            IsLiveMode: false,
            DefaultServiceLevel: '03',
            LabelFormat: 'PNG',
            WeeklyLabelLimit: null,
            ShipFromAddressID: null,
            ConfigJSON: JSON.stringify({ shipFrom: SHIP_FROM }),
        } as never);
        UseShippingFileStorage({
            storeBase64: async ({ ContentType }) => ({ FileID: 'f7777777-7777-4777-8777-777777777771', ContentType, ProviderKey: 'k' }),
            readBase64: async () => btoa('png'),
        });
        let upsPurchaseCalls = 0;
        UseShippingHttpFetch(async (url) => {
            if (url.includes('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            upsPurchaseCalls++;
            return jsonResponse({
                ShipmentResponse: {
                    ShipmentResults: {
                        ShipmentIdentificationNumber: '1ZNEW',
                        PackageResults: [{ TrackingNumber: '1ZNEW', ShippingLabel: { GraphicImage: btoa('png') } }],
                    },
                },
            });
        });

        const upsShip = makeShipmentEntity({ Status: 'LabelFailed', LastErrorCode: 'CarrierOutcomeUnknown', LabelFormat: 'PNG' });
        const prov = makeOrchestrationProvider(upsShip);

        const retry1 = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(retry1.Failed).toBe(1);
        expect(upsShip.LastErrorCode).toBe('ManualReviewRequired');
        expect(upsPurchaseCalls).toBe(0);

        // Second retry WITHOUT ConfirmNoExistingLabel -> STILL 0 purchases!
        const retry2 = await RetryShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(retry2.Failed).toBe(1);
        expect(upsPurchaseCalls).toBe(0);

        // Direct CreateShipmentLabels WITHOUT ConfirmNoExistingLabel -> STILL 0 purchases!
        const createBlocked = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, prov, mockUser);
        expect(createBlocked.Failed[0]?.ErrorCode).toBe('ManualReviewRequired');
        expect(upsPurchaseCalls).toBe(0);

        // PlanShipments refuses re-planning a LabelFailed row with ManualReviewRequired!
        const origRV = (prov as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (prov as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                return { Success: true, Results: [{ ID: ORDER_ID, OrderNumber: 'ORD-1', CompanyID: 'comp-1', Status: 'Confirmed' }] };
            }
            return origRV(p);
        });
        (prov as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockImplementation(async (arr: Array<{ EntityName: string }>) =>
            Promise.all(arr.map((p) => (prov as unknown as { RunView: (x: unknown) => Promise<unknown> }).RunView(p))),
        );
        const replanRefused = await PlanShipments(
            {
                OrderHeaderID: ORDER_ID,
                Boxes: [{ OrderShipmentID: SHIP_ID, ShippingProviderAccountID: ACCT_ID, Lines: [{ OrderLineID: LINE_ID, Quantity: 2 }] }],
            },
            prov,
            mockUser,
        );
        expect(replanRefused.Success).toBe(false);
        expect(replanRefused.Message).toMatch(/ManualReviewRequired/);

        // Retry WITH explicit ConfirmNoExistingLabel=true records attestation and purchases!
        const retryConfirmed = await RetryShipmentLabels(
            { OrderShipmentIDs: [SHIP_ID], Preview: false, ConfirmNoExistingLabel: true, OperatorConfirmationNote: 'Verified absent in UPS portal' },
            prov,
            mockUser,
        );
        expect(retryConfirmed.Succeeded).toBe(1);
        expect(upsPurchaseCalls).toBe(1);
        expect(String(upsShip.Notes ?? '')).toContain('OperatorConfirmedNoLabel');
    });

    it('F-3: GetShipmentDocuments succeeds for Manual shipments without label file, and mixed batches return valid docs plus per-shipment Failures', async () => {
        const SHIP2_ID = '22222222-2222-4222-8222-222222222222';
        UseShippingFileStorage({
            storeBase64: async ({ ContentType }) => ({ FileID: 'f3333333-3333-4333-8333-333333333331', ContentType, ProviderKey: 'k' }),
            readBase64: async (id) => (id === 'f1111111-1111-4111-8111-111111111111' ? btoa('%PDF-1.4 ok') : null),
        });

        // 1. Manual shipment with no LabelFileID succeeds cleanly
        const manualShip = makeShipmentEntity({
            Status: 'LabelCreated',
            CarrierCode: 'Manual',
            TrackingNumber: 'MAN-001',
            LabelFileID: null,
            LabelURL: null,
        });
        const provManual = makeOrchestrationProvider(manualShip);
        const manualDocs = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID], IncludePackingSlips: true }, provManual, mockUser);
        expect(manualDocs.Success).toBe(true);
        expect(manualDocs.Documents).toHaveLength(1);
        expect(manualDocs.Documents[0].PackingSlipHTML).toContain('MAN-001');

        // 2. Mixed batch: FedEx s1 (good PDF) + FedEx s2 (missing label) -> returns BOTH docs AND Failures[0] for s2!
        const goodShip = makeShipmentEntity({
            ID: SHIP_ID,
            Status: 'LabelCreated',
            CarrierCode: 'FedEx',
            LabelFormat: 'PDF',
            LabelFileID: 'f1111111-1111-4111-8111-111111111111',
            TrackingNumber: '7946GOOD',
        });
        const missingShip = makeShipmentEntity({
            ID: SHIP2_ID,
            PackageSequence: 2,
            Status: 'LabelCreated',
            CarrierCode: 'FedEx',
            LabelFormat: 'PDF',
            LabelFileID: null,
            LabelURL: null,
            TrackingNumber: '7946MISSING',
        });
        const provMixed = makeOrchestrationProvider(goodShip);
        const origRV = (provMixed as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provMixed as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Shipments' && !p.ExtraFilter?.includes("Status <> 'Cancelled'")) {
                return { Success: true, Results: [goodShip, missingShip] };
            }
            return origRV(p);
        });
        const mixed = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID, SHIP2_ID], IncludePackingSlips: false }, provMixed, mockUser);
        expect(mixed.Success).toBe(false);
        expect(mixed.Documents).toHaveLength(2);
        expect(mixed.Documents[0].LabelContentBase64).toBe(btoa('%PDF-1.4 ok'));
        expect(mixed.Failures).toHaveLength(1);
        expect(mixed.Failures?.[0]?.OrderShipmentID).toBe(SHIP2_ID);
    });

    it('F-4 & F-9: CancelShipment reconciles CarrierOutcomeUnknown and sets lease; sweep voids known TrackingNumber directly; partial reversal returns BoxNeedsReplan', async () => {
        // 1. CancelShipment on LabelFailed + CarrierOutcomeUnknown reconciles via LookupByReference and voids!
        const sUnknown = makeShipmentEntity({ Status: 'LabelFailed', LastErrorCode: 'CarrierOutcomeUnknown' });
        let leaseSetDuringVoid = false;
        let voidCalledForAdopted = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/track/v1/referencenumbers')) {
                return jsonResponse({ output: { cstrackResults: [{ trackingNumberInfo: { trackingNumber: '7946-LIVE' } }] } });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                leaseSetDuringVoid = sUnknown.LeaseUntil != null;
                voidCalledForAdopted = true;
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            return jsonResponse({}, 404);
        });
        const provCancel = makeOrchestrationProvider(sUnknown);
        (provCancel as unknown as { GetEntityObject: ReturnType<typeof vi.fn> }).GetEntityObject = vi.fn().mockImplementation(async (name: string) =>
            name.includes('Order Shipments') ? sUnknown : { ID: 'ev-1', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true) },
        );
        const cancelRes = await CancelShipment(SHIP_ID, 'Customer cancelled', provCancel, mockUser);
        expect(voidCalledForAdopted).toBe(true);
        expect(leaseSetDuringVoid).toBe(true);
        expect(cancelRes.Success).toBe(true);
        expect(sUnknown.Status).toBe('Cancelled');
        expect(sUnknown.LeaseUntil).toBeNull();

        // 2. Sweep on CancelRequested with ALREADY-KNOWN TrackingNumber voids directly without LookupByReference!
        const sKnownTrack = makeShipmentEntity({
            Status: 'CancelRequested',
            TrackingNumber: '7946-KNOWN-TRACK',
            LeaseUntil: new Date(Date.now() - 60_000),
        });
        let lookupCalled = false;
        let directVoidCalled = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/track/v1/referencenumbers')) {
                lookupCalled = true;
                return jsonResponse({ output: { cstrackResults: [] } });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                directVoidCalled = true;
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            return jsonResponse({}, 404);
        });
        const provKnown = makeOrchestrationProvider(sKnownTrack);
        const sweepKnown = await RetryShipmentLabels({ Preview: false }, provKnown, mockUser);
        expect(lookupCalled).toBe(false);
        expect(directVoidCalled).toBe(true);
        expect(sweepKnown.Succeeded).toBe(1);
        expect(sKnownTrack.Status).toBe('Cancelled');

        // 3. F-9: Partial reversal of 1 of 2 units in a box returns BoxNeedsReplan and leaves shipment Pending!
        const sPartial = makeShipmentEntity({ Status: 'Pending' });
        const provPart = makeOrchestrationProvider(sPartial);
        const origRV = (provPart as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provPart as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Headers' && p.ExtraFilter?.includes("OrderType = 'Cancellation'")) {
                return { Success: true, Results: [{ ID: '66666666-6666-4666-8666-666666666669' }] };
            }
            if (p.EntityName === 'MJ_BizApps_Orders: Order Lines' && p.ExtraFilter?.includes('ReversesOrderLineID')) {
                // Only 1 of the 2 units on LINE_ID was cancelled -> 1 unit still active!
                return { Success: true, Results: [{ ReversesOrderLineID: LINE_ID, Quantity: -1 }] };
            }
            return origRV(p);
        });
        (provPart as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockImplementation(async (arr: Array<{ EntityName: string; ExtraFilter?: string }>) =>
            Promise.all(arr.map((p) => (provPart as unknown as { RunView: (x: unknown) => Promise<unknown> }).RunView(p))),
        );
        const partOut = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provPart, mockUser);
        expect(partOut.Failed[0]?.ErrorCode).toBe('BoxNeedsReplan');
        expect(sPartial.Status).toBe('Pending');
    });

    it('F-4 & F-5 (Cycle 4): PlanShipments stamps CarrierCode=Manual for Manual accounts, and CancelShipment closes CancelRequested/ManualReviewRequired only with ConfirmNoExistingLabel', async () => {
        // 1. F-4: PlanShipments for a Manual account stamps CarrierCode = 'Manual' automatically when box.CarrierCode is omitted
        const MANUAL_ACCT = '22222222-2222-4222-8222-222222222299';
        const MANUAL_PROV = '11111111-1111-4111-8111-111111111199';
        const manualAcctObj = {
            ID: MANUAL_ACCT,
            Name: 'Local Manual',
            CompanyID: 'c-1',
            ShippingProviderID: MANUAL_PROV,
            Status: 'Active',
            IsDefault: true,
            Priority: 10,
            StartsAt: null,
            EndsAt: null,
            LabelFormat: 'PDF',
            DefaultServiceLevel: 'Manual',
        };
        const manualProvObj = { ID: MANUAL_PROV, Code: 'Manual', Name: 'Manual', IsActive: true };
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccounts', 'get').mockReturnValue([manualAcctObj] as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviders', 'get').mockReturnValue([manualProvObj] as never);
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockImplementation((id?: string | null) =>
            id === MANUAL_ACCT ? (manualAcctObj as never) : undefined,
        );
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockImplementation((id?: string | null) =>
            id === MANUAL_PROV ? (manualProvObj as never) : undefined,
        );

        const createdShipments: Array<Record<string, unknown>> = [];
        const runViewManual = vi.fn().mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: ORDER_ID,
                            CompanyID: 'c-1',
                            OrderNumber: 'ORD-MAN',
                            Status: 'Confirmed',
                            ShipToAddressID: null,
                            ShipToAddressSnapshot: '{"City":"Madison"}',
                            ShipToPersonID: null,
                            ShipToOrganizationID: null,
                        },
                    ],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Orders: Order Lines') {
                return {
                    Success: true,
                    Results: [{ ID: LINE_ID, OrderHeaderID: ORDER_ID, Quantity: 2, IsRollupParent: false, ReversesOrderLineID: null }],
                };
            }
            return { Success: true, Results: [] };
        });
        const provManualPlan = {
            BeginTransaction: vi.fn().mockResolvedValue(undefined),
            CommitTransaction: vi.fn().mockResolvedValue(undefined),
            RollbackTransaction: vi.fn().mockResolvedValue(undefined),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Order Headers')) {
                    return {
                        ID: ORDER_ID,
                        CompanyID: 'c-1',
                        OrderNumber: 'ORD-MAN',
                        Status: 'Confirmed',
                        ShipToAddressSnapshot: '{"City":"Madison"}',
                        Load: vi.fn().mockResolvedValue(true),
                    };
                }
                if (name.includes('Order Shipments')) {
                    const sh: Record<string, unknown> = {
                        ID: SHIP_ID,
                        NewRecord: vi.fn(),
                        Save: vi.fn().mockResolvedValue(true),
                    };
                    createdShipments.push(sh);
                    return sh;
                }
                return { ID: 'osl-1', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true) };
            }),
            RunView: runViewManual,
            RunViews: vi.fn().mockImplementation(async (arr: Array<{ EntityName: string }>) =>
                Promise.all(arr.map((p) => runViewManual(p))),
            ),
        } as unknown as IMetadataProvider;

        const planRes = await PlanShipments(
            { OrderHeaderID: ORDER_ID, Boxes: [{ Lines: [{ OrderLineID: LINE_ID, Quantity: 2 }] }] },
            provManualPlan,
            mockUser,
        );
        expect(planRes.Success).toBe(true);
        expect(createdShipments[0]?.CarrierCode).toBe('Manual');

        // 2. F-5: CancelShipment on CancelRequested without tracking number refuses without ConfirmNoExistingLabel,
        // and closes to Cancelled with audit note when ConfirmNoExistingLabel: true!
        const sCancelReq = makeShipmentEntity({
            Status: 'CancelRequested',
            TrackingNumber: null,
            LastErrorCode: 'ManualReviewRequired',
            Notes: 'UPS timeout on cancel',
        });
        const provClose = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                name.includes('Order Shipments') ? sCancelReq : { ID: 'ev-close', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true) },
            ),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [] }),
        } as unknown as IMetadataProvider;

        const refusedClose = await CancelShipment(SHIP_ID, 'Close cancel', provClose, mockUser);
        expect(refusedClose.Success).toBe(false);
        expect(refusedClose.Message).toMatch(/ConfirmNoExistingLabel/);
        expect(sCancelReq.Status).toBe('CancelRequested');

        const confirmedClose = await CancelShipment(SHIP_ID, 'Verified no UPS label', provClose, mockUser, {
            ConfirmNoExistingLabel: true,
            OperatorConfirmationNote: 'Checked UPS portal 14:40',
        });
        expect(confirmedClose.Success).toBe(true);
        expect(sCancelReq.Status).toBe('Cancelled');
        expect(String(sCancelReq.Notes)).toContain('Checked UPS portal 14:40');

        // 3. F-4 (Cycle 5): CancelShipment with ConfirmNoExistingLabel MUST refuse while LeaseUntil is in the future!
        const sActiveLease = makeShipmentEntity({
            Status: 'CancelRequested',
            TrackingNumber: null,
            LeaseUntil: new Date(Date.now() + 180_000),
        });
        const provActiveLease = {
            GetEntityObject: vi.fn().mockResolvedValue(sActiveLease),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [] }),
        } as unknown as IMetadataProvider;
        const refusedActiveLease = await CancelShipment(SHIP_ID, 'Close while in flight', provActiveLease, mockUser, {
            ConfirmNoExistingLabel: true,
            OperatorConfirmationNote: 'Too early',
        });
        expect(refusedActiveLease.Success).toBe(false);
        expect(refusedActiveLease.Message).toMatch(/lease/i);
        expect(sActiveLease.Status).toBe('CancelRequested');
    });

    it('F-4 (Cycle 5): CreateShipmentLabels voids returned carrier label if shipment became Cancelled while call was in flight', async () => {
        const sRace = makeShipmentEntity({ Status: 'Pending', TrackingNumber: null });
        let raceVoidCalled = false;
        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/ship/v1/shipments')) {
                return jsonResponse({
                    output: {
                        transactionShipments: [
                            {
                                masterTrackingNumber: '7946-RACE-VOID',
                                pieceResponses: [
                                    {
                                        trackingNumber: '7946-RACE-VOID',
                                        packageDocuments: [{ encodedLabel: btoa('%PDF-1.4 race') }],
                                    },
                                ],
                            },
                        ],
                    },
                });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                raceVoidCalled = true;
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            return jsonResponse({}, 404);
        });
        const provRace = makeOrchestrationProvider(sRace);
        const origRaceRV = (provRace as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provRace as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(
            async (p: { EntityName: string; Fields?: string[]; ExtraFilter?: string }) => {
                // Concurrent cancel check reads just ['Status'] -> simulate shipment already flipped to 'Cancelled'
                if (p.EntityName === 'MJ_BizApps_Orders: Order Shipments' && p.Fields?.length === 1 && p.Fields[0] === 'Status') {
                    return { Success: true, Results: [{ Status: 'Cancelled' }] };
                }
                return origRaceRV(p);
            },
        );
        const raceOut = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provRace, mockUser);
        expect(raceVoidCalled).toBe(true);
        expect(sRace.Status).toBe('Cancelled');
        expect(raceOut.Created).toHaveLength(0);
        expect(raceOut.Failed[0]?.ErrorCode).toBe('OrderCancelled');
    });

    it('F-2 (Cycle 6): CreateShipmentLabels voids label if CancelRequested arrives during storeBase64 upload', async () => {
        const sUploadRace = makeShipmentEntity({ Status: 'Pending', TrackingNumber: null });
        let cancelArrivedDuringUpload = false;
        let voidCalledAfterUpload = false;

        UseShippingHttpFetch(async (url) => {
            if (url.endsWith('/oauth/token')) return jsonResponse({ access_token: 'tok', expires_in: 3600 });
            if (url.endsWith('/ship/v1/shipments')) {
                return jsonResponse({
                    output: {
                        transactionShipments: [
                            {
                                masterTrackingNumber: '7946-UPLOAD-RACE',
                                pieceResponses: [
                                    {
                                        trackingNumber: '7946-UPLOAD-RACE',
                                        packageDocuments: [{ encodedLabel: btoa('%PDF-1.4 upload-race') }],
                                    },
                                ],
                            },
                        ],
                    },
                });
            }
            if (url.endsWith('/ship/v1/shipments/cancel')) {
                voidCalledAfterUpload = true;
                return jsonResponse({ output: { cancelledShipment: true } });
            }
            return jsonResponse({}, 404);
        });

        UseShippingFileStorage({
            storeBase64: async () => {
                // CancelShipment runs WHILE storeBase64 is uploading!
                cancelArrivedDuringUpload = true;
                return { FileID: 'file-upload-race' };
            },
            readBase64: async () => null,
        });

        const provUploadRace = makeOrchestrationProvider(sUploadRace);
        const origRV = (provUploadRace as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provUploadRace as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(
            async (p: { EntityName: string; Fields?: string[]; ExtraFilter?: string }) => {
                if (p.EntityName === 'MJ_BizApps_Orders: Order Shipments' && p.Fields?.length === 1 && p.Fields[0] === 'Status') {
                    return {
                        Success: true,
                        Results: [{ Status: cancelArrivedDuringUpload ? 'CancelRequested' : 'LabelRequested' }],
                    };
                }
                return origRV(p);
            },
        );

        const out = await CreateShipmentLabels({ OrderShipmentIDs: [SHIP_ID], Preview: false }, provUploadRace, mockUser);
        expect(cancelArrivedDuringUpload).toBe(true);
        expect(voidCalledAfterUpload).toBe(true);
        expect(sUploadRace.Status).toBe('Cancelled');
        expect(out.Created).toHaveLength(0);
        expect(out.Failed[0]?.ErrorCode).toBe('OrderCancelled');
    });

    it('renders order-level and per-line gift messages & signatures into packing slips with HTML escaping and single-pass SSTI defense', async () => {
        const fs = await import('node:fs');
        const path = await import('node:path');
        const standardTpl = fs.readFileSync(
            path.resolve(import.meta.dirname, '../../../../metadata/templates/packing-slip-standard.html'),
            'utf8',
        );

        // 1. Order with no gift note omits gift-card and line-gift blocks completely
        const noGiftHtml = RenderPackingSlipTemplate(standardTpl, {
            OrderNumber: 'ORD-GIFT-0',
            PackageSequence: 1,
            PackageCount: 1,
            CarrierName: 'FedEx',
            TrackingNumber: '794600000001',
            ShipToName: 'Alex Rivera',
            ShipToAddressText: '100 Main St, Madison, WI 53703',
            Lines: [{ LineNumber: 1, SKU: 'BK-1', ProductName: 'Handbook', Quantity: 1 }],
        });
        expect(noGiftHtml).not.toContain('class="gift-card"');
        expect(noGiftHtml).not.toContain('class="line-gift"');

        // 2. Order with header default + per-line override + HTML/SSTI/$-replacement payloads
        const giftHtml = RenderPackingSlipTemplate(standardTpl, {
            OrderNumber: 'ORD-GIFT-1',
            PackageSequence: 1,
            PackageCount: 1,
            CarrierName: 'FedEx',
            TrackingNumber: '794600000002',
            ShipToName: 'Alex Rivera',
            ShipToAddressText: '100 Main St, Madison, WI 53703',
            GiftMessage: 'Welcome aboard! <script>alert(1)</script> {{ TrackingNumber }} $& \u0000PACKING_SLIP_LOOP_0\u0000',
            GiftCardSignature: '— The Board & Staff',
            Lines: [
                {
                    LineNumber: 1,
                    SKU: 'BK-1',
                    ProductName: 'Welcome Handbook',
                    Quantity: 1,
                    GiftMessage: 'Welcome aboard! <script>alert(1)</script> {{ TrackingNumber }} $& \u0000PACKING_SLIP_LOOP_0\u0000',
                    GiftCardSignature: '— The Board & Staff',
                    HasGiftNote: true,
                    HasLineGiftOverride: false,
                },
                {
                    LineNumber: 2,
                    SKU: 'BK-2',
                    ProductName: 'Reference Guide',
                    Quantity: 1,
                    GiftMessage: 'Special note for line 2 {% if HasGiftNote %} {{ OrderNumber }}',
                    GiftCardSignature: '— Editorial <Team>',
                    HasGiftNote: true,
                    HasLineGiftOverride: true,
                },
            ],
        });
        expect(giftHtml).toContain('class="gift-card"');
        expect(giftHtml).toContain('Welcome aboard! &lt;script&gt;alert(1)&lt;/script&gt; {{ TrackingNumber }} $&amp; PACKING_SLIP_LOOP_0');
        expect(giftHtml).not.toContain('<script>alert(1)</script>');
        expect(giftHtml.match(/Welcome Handbook/g)).toHaveLength(1);
        expect(giftHtml).toContain('— The Board &amp; Staff');
        // Line 1 inherits header without duplicating line-gift block; Line 2 renders its override with escaping & zero SSTI
        expect(giftHtml.match(/class="line-gift"/g)).toHaveLength(1);
        expect(giftHtml).toContain('Special note for line 2 {% if HasGiftNote %} {{ OrderNumber }}');
        expect(giftHtml).toContain('— Editorial &lt;Team&gt;');

        // 3. GetShipmentDocuments resolves OrderHeader + OrderLine gift fields via ResolveEffectiveGiftNote
        const LINE2_ID = '55555555-5555-4555-8555-555555555556';
        const sGift = makeShipmentEntity({ Status: 'LabelCreated', LabelFileID: 'file-lbl', PackingSlipFileID: null });
        UseShippingFileStorage({
            storeBase64: async () => ({ FileID: 'file-slip-gift' }),
            readBase64: async () => btoa('%PDF-1.4 gift'),
        });
        const provGift = makeOrchestrationProvider(sGift);
        const origRV = (provGift as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView;
        (provGift as unknown as { RunView: ReturnType<typeof vi.fn> }).RunView = vi.fn().mockImplementation(
            async (p: { EntityName: string; ExtraFilter?: string }) => {
                if (p.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: ORDER_ID,
                                OrderNumber: 'ORD-GIFT-DOC',
                                GiftMessage: 'Congratulations on your new leadership role!',
                                GiftCardSignature: '— Member Services',
                            },
                        ],
                    };
                }
                if (p.EntityName === 'MJ_BizApps_Orders: Order Shipment Lines') {
                    return {
                        Success: true,
                        Results: [
                            { OrderShipmentID: SHIP_ID, OrderLineID: LINE_ID, Quantity: 1 },
                            { OrderShipmentID: SHIP_ID, OrderLineID: LINE2_ID, Quantity: 1 },
                        ],
                    };
                }
                if (p.EntityName === 'MJ_BizApps_Orders: Order Lines') {
                    return {
                        Success: true,
                        Results: [
                            { ID: LINE_ID, OrderHeaderID: ORDER_ID, LineNumber: 1, ProductID: PROD_ID, GiftMessage: null, GiftCardSignature: null },
                            {
                                ID: LINE2_ID,
                                OrderHeaderID: ORDER_ID,
                                LineNumber: 2,
                                ProductID: PROD_ID,
                                GiftMessage: 'Enjoy this desk reference!',
                                GiftCardSignature: null,
                            },
                        ],
                    };
                }
                if (p.EntityName === 'MJ: Templates') {
                    return { Success: true, Results: [{ ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' }] };
                }
                if (p.EntityName === 'MJ: Template Contents') {
                    return { Success: true, Results: [{ TemplateText: standardTpl }] };
                }
                return origRV(p);
            },
        );
        (provGift as unknown as { RunViews: ReturnType<typeof vi.fn> }).RunViews = vi.fn().mockImplementation(
            async (arr: Array<{ EntityName: string; ExtraFilter?: string }>) =>
                Promise.all(arr.map((q) => (provGift as unknown as { RunView: (x: unknown) => Promise<unknown> }).RunView(q))),
        );

        const docRes = await GetShipmentDocuments({ OrderShipmentIDs: [SHIP_ID], IncludePackingSlips: true }, provGift, mockUser);
        expect(docRes.Success).toBe(true);
        const slip = docRes.Documents[0]?.PackingSlipHTML ?? '';
        expect(slip).toContain('Congratulations on your new leadership role!');
        expect(slip).toContain('— Member Services');
        expect(slip).toContain('Enjoy this desk reference!');
        // Line 2 overrode GiftMessage while inheriting header signature
        expect(slip.match(/class="line-gift"/g)).toHaveLength(1);
    });
});
