#!/usr/bin/env node
/**
 * Opt-in live carrier sandbox harness (NEVER run in CI).
 *
 * Exercises FedEx, UPS, USPS v3, DHL Express, and EasyPost sandbox credentials directly through
 * the real `BaseShippingProvider` drivers: CreateLabel -> GetTracking -> CancelLabel (void) ->
 * ValidateAddress.
 *
 * Usage:
 *   SHIPPING_LIVE_DRIVER=EasyPost EASYPOST_TEST_API_KEY=EZTK_... node test-harnesses/shipping-live.mjs
 *   SHIPPING_LIVE_DRIVER=FedEx FEDEX_CLIENT_ID=... FEDEX_CLIENT_SECRET=... FEDEX_ACCOUNT=... node test-harnesses/shipping-live.mjs
 */
import {
    DHLExpressShippingProvider,
    EasyPostShippingProvider,
    FedExShippingProvider,
    UPSShippingProvider,
    USPSShippingProvider,
} from '@mj-biz-apps/orders-core-entities-server';

const driverName = (process.env.SHIPPING_LIVE_DRIVER ?? '').trim();
if (!driverName) {
    console.error('Set SHIPPING_LIVE_DRIVER to one of: FedEx, UPS, USPS, DHLExpress, EasyPost');
    process.exit(2);
}

const sampleAddress = {
    AddressID: '00000000-0000-4000-8000-000000000001',
    Line1: '100 Main St',
    Line2: null,
    Line3: null,
    City: 'Austin',
    StateProvince: 'TX',
    PostalCode: '78701',
    Country: 'US',
    RecipientName: 'Sandbox Test',
    Phone: '512-555-0100',
};

const req = {
    OrderShipmentID: '00000000-0000-4000-8000-000000000002',
    IdempotencyKey: `LIVE-SANDBOX-${Date.now()}`,
    ShipFrom: sampleAddress,
    ShipTo: { ...sampleAddress, Line1: '42 State St', City: 'Madison', StateProvince: 'WI', PostalCode: '53703' },
    Package: { WeightValue: 1.0, WeightUnit: 'LB' },
    LabelFormat: 'PDF',
    Reference: { OrderNumber: 'ORD-SANDBOX', PackageSequence: 1 },
};

let driver;
switch (driverName) {
    case 'FedEx':
        driver = new FedExShippingProvider();
        driver.Configure(
            { AccountID: 'sbx', ShippingProviderID: 'sbx', ProviderCode: 'FedEx', CompanyID: 'sbx', Name: 'FedEx Sandbox', CredentialID: null, CarrierAccountNumber: process.env.FEDEX_ACCOUNT ?? '', IsLiveMode: false, DefaultServiceLevel: 'FEDEX_GROUND', LabelFormat: 'PDF', TrackingUrlTemplate: null, ShipFrom: sampleAddress, Config: {} },
            { clientId: process.env.FEDEX_CLIENT_ID ?? '', clientSecret: process.env.FEDEX_CLIENT_SECRET ?? '', environment: 'sandbox' },
        );
        break;
    case 'UPS':
        driver = new UPSShippingProvider();
        driver.Configure(
            { AccountID: 'sbx', ShippingProviderID: 'sbx', ProviderCode: 'UPS', CompanyID: 'sbx', Name: 'UPS Sandbox', CredentialID: null, CarrierAccountNumber: process.env.UPS_ACCOUNT ?? '', IsLiveMode: false, DefaultServiceLevel: '03', LabelFormat: 'PDF', TrackingUrlTemplate: null, ShipFrom: sampleAddress, Config: {} },
            { clientId: process.env.UPS_CLIENT_ID ?? '', clientSecret: process.env.UPS_CLIENT_SECRET ?? '', environment: 'sandbox' },
        );
        break;
    case 'USPS':
        driver = new USPSShippingProvider();
        driver.Configure(
            { AccountID: 'sbx', ShippingProviderID: 'sbx', ProviderCode: 'USPS', CompanyID: 'sbx', Name: 'USPS Sandbox', CredentialID: null, CarrierAccountNumber: process.env.USPS_ACCOUNT ?? '', IsLiveMode: false, DefaultServiceLevel: 'USPS_GROUND_ADVANTAGE', LabelFormat: 'PDF', TrackingUrlTemplate: null, ShipFrom: sampleAddress, Config: {} },
            { consumerKey: process.env.USPS_CONSUMER_KEY ?? '', consumerSecret: process.env.USPS_CONSUMER_SECRET ?? '', crid: process.env.USPS_CRID ?? '', mid: process.env.USPS_MID ?? '', manifestMid: process.env.USPS_MANIFEST_MID ?? '', accountType: 'EPS', accountNumber: process.env.USPS_ACCOUNT ?? '', environment: 'sandbox' },
        );
        break;
    case 'DHLExpress':
        driver = new DHLExpressShippingProvider();
        driver.Configure(
            { AccountID: 'sbx', ShippingProviderID: 'sbx', ProviderCode: 'DHLExpress', CompanyID: 'sbx', Name: 'DHL Sandbox', CredentialID: null, CarrierAccountNumber: process.env.DHL_ACCOUNT ?? '', IsLiveMode: false, DefaultServiceLevel: 'P', LabelFormat: 'PDF', TrackingUrlTemplate: null, ShipFrom: sampleAddress, Config: {} },
            { apiKey: process.env.DHL_API_KEY ?? '', apiSecret: process.env.DHL_API_SECRET ?? '', trackingApiKey: process.env.DHL_TRACKING_KEY ?? '', environment: 'sandbox' },
        );
        break;
    case 'EasyPost':
        driver = new EasyPostShippingProvider();
        driver.Configure(
            { AccountID: 'sbx', ShippingProviderID: 'sbx', ProviderCode: 'EasyPost', CompanyID: 'sbx', Name: 'EasyPost Sandbox', CredentialID: null, CarrierAccountNumber: null, IsLiveMode: false, DefaultServiceLevel: null, LabelFormat: 'PDF', TrackingUrlTemplate: null, ShipFrom: sampleAddress, Config: {} },
            { apiKey: process.env.EASYPOST_TEST_API_KEY ?? '', environment: 'sandbox' },
        );
        break;
    default:
        console.error(`Unknown driver: ${driverName}`);
        process.exit(2);
}

console.log(`Testing ${driverName} sandbox driver...`);
const addr = await driver.ValidateAddress(req.ShipTo);
console.log('ValidateAddress:', addr);
const created = await driver.CreateLabel(req);
console.log('CreateLabel:', { ...created, Label: created.Label ? { Format: created.Label.Format, hasBase64: Boolean(created.Label.Base64), Url: created.Label.Url } : undefined });
if (created.Success && created.TrackingNumber) {
    const trk = await driver.GetTracking(created.TrackingNumber);
    console.log('GetTracking:', { Success: trk.Success, EventCount: trk.Events.length });
    const voided = await driver.CancelLabel({ TrackingNumber: created.TrackingNumber, CarrierShipmentRef: created.CarrierShipmentRef, IdempotencyKey: `VOID-${Date.now()}` });
    console.log('CancelLabel:', voided);
}
