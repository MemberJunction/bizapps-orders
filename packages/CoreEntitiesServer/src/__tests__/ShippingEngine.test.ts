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
import {
    BuildTrackingUrl,
    ComputeHmacSha256Base64,
    ComputeHmacSha256Hex,
    ComputeWeeklyRemaining,
    EnvironmentMismatchReason,
    FindSecretKeyInConfigJSON,
    LinesNowFulfilled,
    NextShipmentStatus,
    SanitizeShippingError,
    ShippingAccountSelector,
    StartOfISOWeekUTC,
    SummarizeLineShipmentQuantities,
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

        const label = await driver.CreateLabel(makeLabelReq({ ServiceLevel: '03' }));
        expect(label).toMatchObject({ Success: true, TrackingNumber: '1Z999AA10123456784', CarrierCode: 'UPS', CarrierChargeAmount: 16.5 });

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
