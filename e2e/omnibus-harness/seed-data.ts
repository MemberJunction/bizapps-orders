/**
 * Deterministic More Cheese (International Cheese Federation / ICF) & IT World seed dataset
 * and in-memory MemberJunction Metadata.Provider / OrdersEngine / Remote Operation runtime
 * for the Real Angular Omnibus Playwright UX Regression & Screenshot Harness.
 */
import { Metadata, RunView, BaseRemotableOperation } from '@memberjunction/core';
import { OrdersEngine } from '@mj-biz-apps/orders-entities';

// Deterministic UUIDs (valid RFC 4122 v4 format so RequireUUID() passes everywhere)
export const IDS = {
    companyICF: '10000000-0000-4000-8000-000000000001',
    orgWCI: '20000000-0000-4000-8000-000000000001',
    orgAlpine: '20000000-0000-4000-8000-000000000002',
    personClaire: '21000000-0000-4000-8000-000000000001',
    addrWarehouse: '30000000-0000-4000-8000-000000000001',
    addrCustomer: '30000000-0000-4000-8000-000000000002',
    credFedExProd: '40000000-0000-4000-8000-000000000001',
    credFedExBackup: '40000000-0000-4000-8000-000000000002',
    credUPSProd: '40000000-0000-4000-8000-000000000003',
    credEasyPostProd: '40000000-0000-4000-8000-000000000004',
    credTypeFedEx: '41000000-0000-4000-8000-000000000001',
    credTypeUPS: '41000000-0000-4000-8000-000000000002',
    credTypeUSPS: '41000000-0000-4000-8000-000000000003',
    credTypeDHL: '41000000-0000-4000-8000-000000000004',
    credTypeEasyPost: '41000000-0000-4000-8000-000000000005',
    provFedEx: '50000000-0000-4000-8000-000000000001',
    provUPS: '50000000-0000-4000-8000-000000000002',
    provUSPS: '50000000-0000-4000-8000-000000000003',
    provDHL: '50000000-0000-4000-8000-000000000004',
    provEasyPost: '50000000-0000-4000-8000-000000000005',
    provManual: '50000000-0000-4000-8000-000000000006',
    acctFedExPrimary: '51000000-0000-4000-8000-000000000001',
    acctFedExBackup: '51000000-0000-4000-8000-000000000002',
    acctFedExExpired: '51000000-0000-4000-8000-000000000003',
    acctFedExFuture: '51000000-0000-4000-8000-000000000004',
    acctUPSPrimary: '51000000-0000-4000-8000-000000000005',
    acctEasyPostIntl: '51000000-0000-4000-8000-000000000006',
    acctManualCourier: '51000000-0000-4000-8000-000000000007',
    prodManualEd1: '60000000-0000-4000-8000-000000000001',
    prodManualEd2: '60000000-0000-4000-8000-000000000002',
    prodManualEd3: '60000000-0000-4000-8000-000000000003',
    prodMicroEd2: '60000000-0000-4000-8000-000000000004',
    prodMicroEd3: '60000000-0000-4000-8000-000000000005',
    prodCaveEd1: '60000000-0000-4000-8000-000000000006',
    prodTastingWheel: '60000000-0000-4000-8000-000000000007',
    termsNet30: '70000000-0000-4000-8000-000000000001',
    termsNet60: '70000000-0000-4000-8000-000000000002',
    cpmVisa4242: '71000000-0000-4000-8000-000000000001',
    cpmVisa9012: '71000000-0000-4000-8000-000000000002',
    orderFreeDraft: '80000000-0000-4000-8000-000000000001',
    orderFreeConfirmed: '80000000-0000-4000-8000-000000000002',
    orderShip1051: '80000000-0000-4000-8000-000000000051',
    orderShip1052: '80000000-0000-4000-8000-000000000052',
    orderShip1055: '80000000-0000-4000-8000-000000000055',
    orderShip1050: '80000000-0000-4000-8000-000000000050',
    orderShip1042: '80000000-0000-4000-8000-000000000042',
    orderShip1048: '80000000-0000-4000-8000-000000000048',
    orderShip1049: '80000000-0000-4000-8000-000000000049',
    orderStandingDraft: '80000000-0000-4000-8000-000000000090',
    orderLine1051A: '81000000-0000-4000-8000-000000000001',
    orderLine1051B: '81000000-0000-4000-8000-000000000002',
    shipPending1: '82000000-0000-4000-8000-000000000001',
    shipPending2: '82000000-0000-4000-8000-000000000002',
    shipPending3: '82000000-0000-4000-8000-000000000003',
    shipLabelled1: '82000000-0000-4000-8000-000000000004',
    shipDelivered1: '82000000-0000-4000-8000-000000000005',
    shipFailedAddr: '82000000-0000-4000-8000-000000000006',
    shipAlreadyTendered: '82000000-0000-4000-8000-000000000007',
    shipManualReview: '82000000-0000-4000-8000-000000000008',
    standingOrder1: '90000000-0000-4000-8000-000000000001',
    soLine1: '91000000-0000-4000-8000-000000000001',
    soLine2: '91000000-0000-4000-8000-000000000002',
    soLine3: '91000000-0000-4000-8000-000000000003',
    sofOrdered1: '92000000-0000-4000-8000-000000000001',
    sofSkipped2: '92000000-0000-4000-8000-000000000002',
    sofOrdered3: '92000000-0000-4000-8000-000000000003',
    sofHeldPriceCap: '92000000-0000-4000-8000-000000000004',
    sofHeldDeclined: '92000000-0000-4000-8000-000000000005',
    taskShipEx: '95000000-0000-4000-8000-000000000001',
    taskSoReview: '95000000-0000-4000-8000-000000000002',
    userClaire: '99000000-0000-4000-8000-000000000001',
} as const;

export const LOOKUP_LABELS: Record<string, string> = {
    [IDS.companyICF]: 'International Cheese Federation (ICF)',
    [IDS.orgWCI]: 'Wisconsin Cheese Institute',
    [IDS.orgAlpine]: 'Alpine Heritage Creamery Co-op',
    [IDS.personClaire]: 'Claire Dubois (claire.dubois@morecheese.org)',
    [IDS.addrWarehouse]: '100 Dairy Way, Madison, WI 53703, US',
    [IDS.addrCustomer]: '450 Curd Ave, Suite 200, Milwaukee, WI 53202, US',
    [IDS.credFedExProd]: 'FedEx North America API (Production · MJ: Credentials)',
    [IDS.credFedExBackup]: 'FedEx Overflow API (Production · MJ: Credentials)',
    [IDS.credUPSProd]: 'UPS Ground OAuth2 (Production · MJ: Credentials)',
    [IDS.credEasyPostProd]: 'EasyPost Multi-Carrier BYO (Production · MJ: Credentials)',
    [IDS.cpmVisa4242]: 'Visa •••• 4242 (Active · Default)',
    [IDS.cpmVisa9012]: 'Visa •••• 9012 (Active · Replacement)',
    [IDS.termsNet30]: 'Net 30 (30 Days)',
    [IDS.termsNet60]: 'Net 60 (60 Days)',
};

export const OOTB_SHIPPING_PROVIDERS = [
    {
        ID: IDS.provFedEx,
        Code: 'FedEx',
        Name: 'FedEx',
        Description: 'OAuth2 Ship v1, Track v1, LookupByReference orphan-label adoption, and HMAC-SHA256 webhooks.',
        CredentialTypeID: IDS.credTypeFedEx,
        CredentialType: 'FedEx API',
        IsAggregator: false,
        SupportsLabels: true,
        SupportsVoid: true,
        SupportsWebhooks: true,
        SupportsAddressValidation: true,
        TrackingUrlTemplate: 'https://www.fedex.com/fedextrack/?trknbr={trackingNumber}',
        Sequence: 1,
        IsActive: true,
    },
    {
        ID: IDS.provUPS,
        Code: 'UPS',
        Name: 'UPS',
        Description: 'OAuth2 Shipping v2403, Track v1, US/PR address validation, and poll-verified Track Alert webhooks.',
        CredentialTypeID: IDS.credTypeUPS,
        CredentialType: 'UPS API',
        IsAggregator: false,
        SupportsLabels: true,
        SupportsVoid: true,
        SupportsWebhooks: true,
        SupportsAddressValidation: true,
        TrackingUrlTemplate: 'https://www.ups.com/track?tracknum={trackingNumber}',
        Sequence: 2,
        IsActive: true,
    },
    {
        ID: IDS.provUSPS,
        Code: 'USPS',
        Name: 'USPS',
        Description: 'OAuth2 + Payment Auth Token Labels v3, Tracking v3, async refund void, and DPV ZIP+4 validation.',
        CredentialTypeID: IDS.credTypeUSPS,
        CredentialType: 'USPS API',
        IsAggregator: false,
        SupportsLabels: true,
        SupportsVoid: true,
        SupportsWebhooks: false,
        SupportsAddressValidation: true,
        TrackingUrlTemplate: 'https://tools.usps.com/go/TrackConfirmAction?tLabels={trackingNumber}',
        Sequence: 3,
        IsActive: true,
    },
    {
        ID: IDS.provDHL,
        Code: 'DHLExpress',
        Name: 'DHL Express',
        Description: 'MyDHL Express international shipping, Unified Tracking API, and global serviceability checks.',
        CredentialTypeID: IDS.credTypeDHL,
        CredentialType: 'DHL Express API',
        IsAggregator: false,
        SupportsLabels: true,
        SupportsVoid: true,
        SupportsWebhooks: false,
        SupportsAddressValidation: true,
        TrackingUrlTemplate: 'https://www.dhl.com/en/express/tracking.html?AWB={trackingNumber}',
        Sequence: 4,
        IsActive: true,
    },
    {
        ID: IDS.provEasyPost,
        Code: 'EasyPost',
        Name: 'EasyPost',
        Description: '100+ BYO carriers (Canada Post, Purolator, regional), LookupByReference, and HMAC-SHA256 webhooks.',
        CredentialTypeID: IDS.credTypeEasyPost,
        CredentialType: 'EasyPost API',
        IsAggregator: true,
        SupportsLabels: true,
        SupportsVoid: true,
        SupportsWebhooks: true,
        SupportsAddressValidation: true,
        TrackingUrlTemplate: 'https://track.easypost.com/{trackingNumber}',
        Sequence: 5,
        IsActive: true,
    },
    {
        ID: IDS.provManual,
        Code: 'Manual',
        Name: 'Manual / Local Courier',
        Description: 'No external credentials required — hand-entered tracking numbers, local void, and manual milestones.',
        CredentialTypeID: null,
        CredentialType: null,
        IsAggregator: false,
        SupportsLabels: false,
        SupportsVoid: true,
        SupportsWebhooks: false,
        SupportsAddressValidation: false,
        TrackingUrlTemplate: null,
        Sequence: 6,
        IsActive: true,
    },
];

export const SHIPPING_PROVIDER_ACCOUNTS = [
    {
        ID: IDS.acctFedExPrimary,
        ShippingProviderID: IDS.provFedEx,
        ShippingProvider: 'FedEx',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'FedEx North America — Production',
        CredentialID: IDS.credFedExProd,
        Credential: LOOKUP_LABELS[IDS.credFedExProd],
        ShipFromAddressID: IDS.addrWarehouse,
        ShipFromAddress: LOOKUP_LABELS[IDS.addrWarehouse],
        CarrierAccountNumber: '740561073',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 10,
        StartsAt: new Date('2026-01-01T00:00:00Z'),
        EndsAt: null,
        IsDefault: true,
        WeeklyLabelLimit: 250,
        DefaultServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF' as const,
        ConfigJSON: JSON.stringify(
            {
                shipFrom: {
                    Line1: '100 Dairy Way',
                    City: 'Madison',
                    StateProvince: 'WI',
                    PostalCode: '53703',
                    Country: 'US',
                },
                signatureOption: 'INDIRECT',
                webhookEndpoint: `/webhooks/orders/shipping/${IDS.acctFedExPrimary}`,
            },
            null,
            2,
        ),
        Comments: 'Primary US fulfillment account for ICF publications and sensory kits. Weekly cap 250 labels/ISO week.',
    },
    {
        ID: IDS.acctFedExBackup,
        ShippingProviderID: IDS.provFedEx,
        ShippingProvider: 'FedEx',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'FedEx Overflow Warehouse — Backup',
        CredentialID: IDS.credFedExBackup,
        Credential: LOOKUP_LABELS[IDS.credFedExBackup],
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: '740998210',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 20,
        StartsAt: new Date('2026-01-01T00:00:00Z'),
        EndsAt: null,
        IsDefault: false,
        WeeklyLabelLimit: 150,
        DefaultServiceLevel: 'FEDEX_2_DAY',
        LabelFormat: 'ZPL' as const,
        ConfigJSON: '{}',
        Comments: 'Secondary overflow FedEx contract (Priority 20).',
    },
    {
        ID: IDS.acctFedExExpired,
        ShippingProviderID: IDS.provFedEx,
        ShippingProvider: 'FedEx',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'FedEx 2025 Legacy Contract',
        CredentialID: IDS.credFedExProd,
        Credential: LOOKUP_LABELS[IDS.credFedExProd],
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: '740110044',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 5,
        StartsAt: new Date('2025-01-01T00:00:00Z'),
        EndsAt: new Date('2025-12-31T23:59:59Z'),
        IsDefault: true,
        WeeklyLabelLimit: 100,
        DefaultServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF' as const,
        ConfigJSON: '{}',
        Comments: 'Expired 2025 contract window — skipped by ShippingAccountSelector.',
    },
    {
        ID: IDS.acctFedExFuture,
        ShippingProviderID: IDS.provFedEx,
        ShippingProvider: 'FedEx',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'FedEx 2027 World Congress Contract',
        CredentialID: IDS.credFedExProd,
        Credential: LOOKUP_LABELS[IDS.credFedExProd],
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: '740881200',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 5,
        StartsAt: new Date('2027-01-01T00:00:00Z'),
        EndsAt: new Date('2027-12-31T23:59:59Z'),
        IsDefault: true,
        WeeklyLabelLimit: 500,
        DefaultServiceLevel: 'FEDEX_EXPRESS_SAVER',
        LabelFormat: 'PDF' as const,
        ConfigJSON: '{}',
        Comments: 'Pre-scheduled 2027 Congress rate card — activates automatically on 2027-01-01.',
    },
    {
        ID: IDS.acctUPSPrimary,
        ShippingProviderID: IDS.provUPS,
        ShippingProvider: 'UPS',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'UPS Midwest Regional Ground',
        CredentialID: IDS.credUPSProd,
        Credential: LOOKUP_LABELS[IDS.credUPSProd],
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: '1Z99882',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 10,
        StartsAt: new Date('2026-01-01T00:00:00Z'),
        EndsAt: null,
        IsDefault: true,
        WeeklyLabelLimit: 200,
        DefaultServiceLevel: '03',
        LabelFormat: 'PNG' as const,
        ConfigJSON: '{}',
        Comments: 'Midwest regional parcels.',
    },
    {
        ID: IDS.acctEasyPostIntl,
        ShippingProviderID: IDS.provEasyPost,
        ShippingProvider: 'EasyPost',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'EasyPost Cross-Border BYO (Canada Post / DHL)',
        CredentialID: IDS.credEasyPostProd,
        Credential: LOOKUP_LABELS[IDS.credEasyPostProd],
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: 'ca_icf_easypost',
        IsLiveMode: true,
        Status: 'Active' as const,
        Priority: 15,
        StartsAt: new Date('2026-01-01T00:00:00Z'),
        EndsAt: null,
        IsDefault: true,
        WeeklyLabelLimit: 120,
        DefaultServiceLevel: 'ExpeditedParcel',
        LabelFormat: 'PDF' as const,
        ConfigJSON: '{}',
        Comments: 'Cross-border Canada & EU shipments.',
    },
    {
        ID: IDS.acctManualCourier,
        ShippingProviderID: IDS.provManual,
        ShippingProvider: 'Manual / Local Courier',
        CompanyID: IDS.companyICF,
        Company: 'International Cheese Federation (ICF)',
        Name: 'Madison Local Hand-Courier',
        CredentialID: null,
        Credential: null,
        ShipFromAddressID: IDS.addrWarehouse,
        CarrierAccountNumber: null,
        IsLiveMode: false,
        Status: 'Active' as const,
        Priority: 50,
        StartsAt: new Date('2026-01-01T00:00:00Z'),
        EndsAt: null,
        IsDefault: false,
        WeeklyLabelLimit: null,
        DefaultServiceLevel: 'SAME_DAY',
        LabelFormat: 'PDF' as const,
        ConfigJSON: '{}',
        Comments: 'Local courier drop-offs around Madison.',
    },
];

export const EDITION_PRODUCTS = [
    {
        ID: IDS.prodManualEd1,
        Name: 'Artisan Cheese Standards Manual — 1st Ed.',
        SKU: 'ICF-STD-ED1',
        EditionNumber: 1,
        Status: 'Active',
        AvailableFrom: new Date('2024-01-15T00:00:00Z'),
        AvailableTo: new Date('2025-06-30T00:00:00Z'),
        SuccessorProductID: IDS.prodManualEd2,
    },
    {
        ID: IDS.prodManualEd2,
        Name: 'Artisan Cheese Standards Manual — 2nd Ed.',
        SKU: 'ICF-STD-ED2',
        EditionNumber: 2,
        Status: 'Active',
        AvailableFrom: new Date('2025-07-01T00:00:00Z'),
        AvailableTo: new Date('2026-05-31T00:00:00Z'),
        SuccessorProductID: IDS.prodManualEd3,
    },
    {
        ID: IDS.prodManualEd3,
        Name: 'Artisan Cheese Standards Manual — 3rd Ed.',
        SKU: 'ICF-STD-ED3',
        EditionNumber: 3,
        Status: 'Active',
        AvailableFrom: new Date('2026-06-01T00:00:00Z'),
        AvailableTo: null,
        SuccessorProductID: null,
    },
    {
        ID: IDS.prodMicroEd2,
        Name: 'Dairy Microbiology Compendium — 2nd Ed.',
        SKU: 'ICF-MICRO-ED2',
        EditionNumber: 2,
        Status: 'Active',
        AvailableFrom: new Date('2025-03-01T00:00:00Z'),
        AvailableTo: null,
        SuccessorProductID: IDS.prodMicroEd3,
    },
    {
        ID: IDS.prodMicroEd3,
        Name: 'Dairy Microbiology Compendium — 3rd Ed.',
        SKU: 'ICF-MICRO-ED3',
        EditionNumber: 3,
        Status: 'Active',
        AvailableFrom: new Date('2026-06-01T00:00:00Z'),
        AvailableTo: null,
        SuccessorProductID: null,
    },
    {
        ID: IDS.prodCaveEd1,
        Name: 'Cave Aging Field Handbook — 1st Ed.',
        SKU: 'ICF-CAVE-ED1',
        EditionNumber: 1,
        Status: 'Active',
        AvailableFrom: new Date('2025-01-01T00:00:00Z'),
        AvailableTo: null,
        SuccessorProductID: null,
    },
    {
        ID: IDS.prodTastingWheel,
        Name: 'Tasting Wheel Laminated Guide',
        SKU: 'ICF-WHEEL-01',
        EditionNumber: null,
        Status: 'Active',
        AvailableFrom: new Date('2025-01-01T00:00:00Z'),
        AvailableTo: null,
        SuccessorProductID: null,
    },
];

export const EDITION_PRICES = [
    { ID: '61000000-0000-4000-8000-000000000001', ProductID: IDS.prodManualEd1, Amount: 65, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000002', ProductID: IDS.prodManualEd2, Amount: 75, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000003', ProductID: IDS.prodManualEd3, Amount: 90, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000004', ProductID: IDS.prodMicroEd2, Amount: 80, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000005', ProductID: IDS.prodMicroEd3, Amount: 135, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000006', ProductID: IDS.prodCaveEd1, Amount: 55, Status: 'Active' },
    { ID: '61000000-0000-4000-8000-000000000007', ProductID: IDS.prodTastingWheel, Amount: 30, Status: 'Active' },
];

export const PAYMENT_TERMS_TYPES = [
    { ID: IDS.termsNet30, Code: 'NET30', Name: 'Net 30 (30 Days)', NetDays: 30, IsActive: true },
    { ID: IDS.termsNet60, Code: 'NET60', Name: 'Net 60 (60 Days)', NetDays: 60, IsActive: true },
];

export function makeEntityRecord<T extends Record<string, unknown>>(
    entityName: string,
    values: T,
    opts: { isSaved?: boolean } = {},
): T & {
    IsSaved: boolean;
    Dirty: boolean;
    EntityInfo: { Name: string; DisplayName: string };
    Get: (k: string) => unknown;
    Set: (k: string, v: unknown) => void;
    GetFieldByName: (k: string) => { Dirty: boolean; Name: string; Value: unknown };
    Save: () => Promise<boolean>;
    Revert: () => void;
    RegisterEventHandler: () => { unsubscribe: () => void };
    LatestResult: { CompleteMessage: string };
} {
    const snapshot = { ...values };
    const rec = {
        ...values,
        IsSaved: opts.isSaved ?? true,
        Dirty: false,
        EntityInfo: { Name: entityName, DisplayName: entityName, Fields: [], RelatedEntities: [], ChildEntities: [] },
        PrimaryKey: {
            KeyValuePairs: [{ FieldName: 'ID', Value: (values as { ID?: string }).ID ?? '' }],
            ToConcatenatedString: () => String((values as { ID?: string }).ID ?? ''),
        },
        CheckPermissions: () => true,
        Get(k: string) {
            return (this as Record<string, unknown>)[k];
        },
        Set(k: string, v: unknown) {
            (this as Record<string, unknown>)[k] = v;
            this.Dirty = true;
        },
        GetFieldByName(k: string) {
            return { Dirty: false, Name: k, Value: (this as Record<string, unknown>)[k] };
        },
        async Save() {
            this.IsSaved = true;
            this.Dirty = false;
            return true;
        },
        Revert() {
            Object.assign(this, snapshot);
            this.Dirty = false;
        },
        RegisterEventHandler() {
            return { unsubscribe: () => undefined };
        },
        LatestResult: { CompleteMessage: 'Saved' },
    };
    return rec;
}

export function buildFreeOrderRecord(confirmed: boolean) {
    const lines = [
        makeEntityRecord('MJ_BizApps_Orders: Order Lines', {
            ID: '81100000-0000-4000-8000-000000000001',
            LineNumber: 1,
            ProductID: IDS.prodManualEd3,
            Product: 'Artisan Cheese Standards Manual — 3rd Ed.',
            Quantity: 2,
            UnitPrice: 90,
            DiscountPct: 1,
            DiscountAmount: 0,
            ExtendedAmount: 180,
            LineTotalNet: 0,
            LineTotalGross: 0,
            IsRollupParent: false,
            ReversesOrderLineID: null,
            ProductPriceID: '61000000-0000-4000-8000-000000000003',
            JournalEntryID: confirmed ? '89000000-0000-4000-8000-000000000001' : null,
        }),
        makeEntityRecord('MJ_BizApps_Orders: Order Lines', {
            ID: '81100000-0000-4000-8000-000000000002',
            LineNumber: 2,
            ProductID: IDS.prodTastingWheel,
            Product: 'Tasting Wheel Laminated Guide',
            Quantity: 2,
            UnitPrice: 30,
            DiscountPct: 1,
            DiscountAmount: 0,
            ExtendedAmount: 60,
            LineTotalNet: 0,
            LineTotalGross: 0,
            IsRollupParent: false,
            ReversesOrderLineID: null,
            ProductPriceID: '61000000-0000-4000-8000-000000000007',
            JournalEntryID: confirmed ? '89000000-0000-4000-8000-000000000001' : null,
        }),
    ];

    return makeEntityRecord(
        'MJ_BizApps_Orders: Order Headers',
        {
            ID: confirmed ? IDS.orderFreeConfirmed : IDS.orderFreeDraft,
            OrderNumber: confirmed ? 'ORD-2026-1089' : 'ORD-2026-1091',
            Status: confirmed ? 'Confirmed' : 'Draft',
            OrderType: 'Sale',
            CompanyID: IDS.companyICF,
            Company: 'International Cheese Federation (ICF)',
            OrderDate: new Date('2026-06-15T00:00:00Z'),
            BillToOrganizationID: IDS.orgAlpine,
            BillToOrganization: 'Alpine Heritage Creamery Co-op',
            BillToPersonID: IDS.personClaire,
            BillToPerson: 'Claire Dubois',
            ShipToOrganizationID: IDS.orgAlpine,
            ShipToOrganization: 'Alpine Heritage Creamery Co-op',
            ShipToPersonID: IDS.personClaire,
            ShipToPerson: 'Claire Dubois',
            IsFreeOrder: true,
            FreeOrderReason: 'Complimentary judge & press review kit — World Cheese Championship 2026',
            TotalGross: 0,
            AmountPaid: 0,
            Balance: 0,
            MoneyLocked: confirmed,
            IsBookedOrder: confirmed,
            Lines: {
                IsLoaded: true,
                Items: lines,
                Load: async () => true,
            },
            ConfirmEligibility: () => ({ Allowed: true, Reason: null }),
            StatedTermLengthNotes: () => [],
        },
        { isSaved: true },
    );
}

export function buildStandingOrderLines() {
    return [
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Lines', {
            ID: IDS.soLine1,
            StandingOrderID: IDS.standingOrder1,
            LineNumber: 1,
            TrackedProductID: IDS.prodManualEd1,
            TrackedProduct: 'Artisan Cheese Standards Manual (Ed. 1 → 3)',
            Quantity: 2,
            MinQuantity: 1,
            MaxQuantity: 5,
            MaxUnitPrice: 120,
            Status: null,
            PauseReason: null,
            StartDate: null,
            EndDate: null,
            MaxEditions: null,
            IncludeCurrentEdition: false,
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Lines', {
            ID: IDS.soLine2,
            StandingOrderID: IDS.standingOrder1,
            LineNumber: 2,
            TrackedProductID: IDS.prodMicroEd2,
            TrackedProduct: 'Dairy Microbiology Compendium (Ed. 2 → 3)',
            Quantity: 1,
            MinQuantity: 1,
            MaxQuantity: 3,
            MaxUnitPrice: 100,
            Status: 'Paused',
            PauseReason: 'Seasonal dairy lab closure — resume Q4',
            StartDate: new Date('2026-01-01T00:00:00Z'),
            EndDate: new Date('2028-12-31T00:00:00Z'),
            MaxEditions: 3,
            IncludeCurrentEdition: true,
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Lines', {
            ID: IDS.soLine3,
            StandingOrderID: IDS.standingOrder1,
            LineNumber: 3,
            TrackedProductID: IDS.prodCaveEd1,
            TrackedProduct: 'Cave Aging Field Handbook (Ed. 1)',
            Quantity: 5,
            MinQuantity: 2,
            MaxQuantity: 10,
            MaxUnitPrice: null,
            Status: null,
            PauseReason: null,
            StartDate: null,
            EndDate: null,
            MaxEditions: 4,
            IncludeCurrentEdition: false,
        }),
    ];
}

export function buildStandingOrderFulfillments() {
    return [
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Fulfillments', {
            ID: IDS.sofHeldDeclined,
            StandingOrderLineID: IDS.soLine1,
            FulfilledProductID: IDS.prodManualEd3,
            FulfilledProduct: 'Artisan Cheese Standards Manual — 3rd Ed.',
            EditionNumber: 3,
            Quantity: 2,
            UnitPrice: 90,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            SkipReason: null,
            OrderHeaderID: IDS.orderStandingDraft,
            OrderHeader: 'ORD-2026-1104 (Draft · Blocked from Fulfillment Queue)',
            ProcessedAt: new Date('2026-06-15T14:12:00Z'),
            RunAsOfDate: new Date('2026-06-15T00:00:00Z'),
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Fulfillments', {
            ID: IDS.sofHeldPriceCap,
            StandingOrderLineID: IDS.soLine2,
            FulfilledProductID: IDS.prodMicroEd3,
            FulfilledProduct: 'Dairy Microbiology Compendium — 3rd Ed.',
            EditionNumber: 3,
            Quantity: 1,
            UnitPrice: 135,
            Status: 'Held',
            HoldReason: 'PriceCapExceeded',
            SkipReason: null,
            OrderHeaderID: null,
            OrderHeader: null,
            ProcessedAt: new Date('2026-06-15T14:12:00Z'),
            RunAsOfDate: new Date('2026-06-15T00:00:00Z'),
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Fulfillments', {
            ID: IDS.sofOrdered3,
            StandingOrderLineID: IDS.soLine3,
            FulfilledProductID: IDS.prodCaveEd1,
            FulfilledProduct: 'Cave Aging Field Handbook — 1st Ed.',
            EditionNumber: 1,
            Quantity: 5,
            UnitPrice: 55,
            Status: 'Ordered',
            HoldReason: null,
            SkipReason: null,
            OrderHeaderID: IDS.orderShip1050,
            OrderHeader: 'ORD-2026-1050 (Confirmed)',
            ProcessedAt: new Date('2026-06-01T09:00:00Z'),
            RunAsOfDate: new Date('2026-06-01T00:00:00Z'),
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Fulfillments', {
            ID: IDS.sofSkipped2,
            StandingOrderLineID: IDS.soLine1,
            FulfilledProductID: IDS.prodManualEd2,
            FulfilledProduct: 'Artisan Cheese Standards Manual — 2nd Ed.',
            EditionNumber: 2,
            Quantity: 2,
            UnitPrice: 75,
            Status: 'Skipped',
            HoldReason: null,
            SkipReason: 'SupersededByNewerEdition',
            OrderHeaderID: null,
            OrderHeader: null,
            ProcessedAt: new Date('2026-06-01T09:00:00Z'),
            RunAsOfDate: new Date('2026-06-01T00:00:00Z'),
        }),
        makeEntityRecord('MJ_BizApps_Orders: Standing Order Fulfillments', {
            ID: IDS.sofOrdered1,
            StandingOrderLineID: IDS.soLine1,
            FulfilledProductID: IDS.prodManualEd1,
            FulfilledProduct: 'Artisan Cheese Standards Manual — 1st Ed.',
            EditionNumber: 1,
            Quantity: 2,
            UnitPrice: 65,
            Status: 'Ordered',
            HoldReason: null,
            SkipReason: null,
            OrderHeaderID: IDS.orderShip1042,
            OrderHeader: 'ORD-2025-0812 (Fulfilled)',
            ProcessedAt: new Date('2025-02-01T09:00:00Z'),
            RunAsOfDate: new Date('2025-02-01T00:00:00Z'),
        }),
    ];
}

export const SHIPPING_QUEUE_ROWS_NORMAL = [
    {
        ID: IDS.shipPending1,
        OrderHeaderID: IDS.orderShip1051,
        OrderHeader: 'ORD-2026-1051 · Alpine Heritage Creamery',
        ShippingProviderAccountID: IDS.acctFedExPrimary,
        CarrierCode: 'FedEx',
        PackageSequence: 1,
        Status: 'Pending' as const,
        TrackingNumber: null,
        ServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF' as const,
        LastErrorCode: null,
        LastError: null,
        LeaseUntil: null,
    },
    {
        ID: IDS.shipPending2,
        OrderHeaderID: IDS.orderShip1052,
        OrderHeader: 'ORD-2026-1052 · Montreal Affineurs Guild',
        ShippingProviderAccountID: IDS.acctEasyPostIntl,
        CarrierCode: 'EasyPost',
        PackageSequence: 1,
        Status: 'Pending' as const,
        TrackingNumber: null,
        ServiceLevel: 'ExpeditedParcel',
        LabelFormat: 'PDF' as const,
        LastErrorCode: null,
        LastError: null,
        LeaseUntil: null,
    },
    {
        ID: IDS.shipPending3,
        OrderHeaderID: IDS.orderShip1055,
        OrderHeader: 'ORD-2026-1055 · Vermont Creamery Collective',
        ShippingProviderAccountID: IDS.acctUPSPrimary,
        CarrierCode: 'UPS',
        PackageSequence: 1,
        Status: 'Pending' as const,
        TrackingNumber: null,
        ServiceLevel: '03',
        LabelFormat: 'PNG' as const,
        LastErrorCode: null,
        LastError: null,
        LeaseUntil: null,
    },
    {
        ID: IDS.shipLabelled1,
        OrderHeaderID: IDS.orderShip1050,
        OrderHeader: 'ORD-2026-1050 · Wisconsin Cheese Institute',
        ShippingProviderAccountID: IDS.acctFedExPrimary,
        CarrierCode: 'FedEx',
        PackageSequence: 1,
        Status: 'LabelCreated' as const,
        TrackingNumber: '794644790138',
        ServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF' as const,
        LastErrorCode: null,
        LastError: null,
        LeaseUntil: null,
    },
    {
        ID: IDS.shipDelivered1,
        OrderHeaderID: IDS.orderShip1049,
        OrderHeader: 'ORD-2026-1049 · Tillamook Artisans',
        ShippingProviderAccountID: IDS.acctFedExPrimary,
        CarrierCode: 'FedEx',
        PackageSequence: 1,
        Status: 'InTransit' as const,
        TrackingNumber: '794644790204',
        ServiceLevel: 'FEDEX_2_DAY',
        LabelFormat: 'PDF' as const,
        LastErrorCode: null,
        LastError: null,
        LeaseUntil: null,
    },
];

export const SHIPPING_QUEUE_ROWS_EXCEPTIONS = [
    {
        ID: IDS.shipFailedAddr,
        OrderHeaderID: IDS.orderShip1042,
        OrderHeader: 'ORD-2026-1042 · Green Valley Dairy',
        ShippingProviderAccountID: IDS.acctFedExPrimary,
        CarrierCode: 'FedEx',
        PackageSequence: 1,
        Status: 'LabelFailed' as const,
        TrackingNumber: null,
        ServiceLevel: 'FEDEX_GROUND',
        LabelFormat: 'PDF' as const,
        LastErrorCode: 'AddressInvalid',
        LastError: 'Postal code 53799 does not match Madison, WI — fix address or click Retry failed',
        LeaseUntil: null,
        ExceptionTaskID: IDS.taskShipEx,
        ExceptionTaskName: 'TSK-2026-0412 · Verify ship-to postal code for ORD-2026-1042',
        ExceptionTaskStatus: 'Open',
    },
    {
        ID: IDS.shipAlreadyTendered,
        OrderHeaderID: IDS.orderShip1048,
        OrderHeader: 'ORD-2026-1048 · Jura Mountain Cheese Co.',
        ShippingProviderAccountID: IDS.acctUPSPrimary,
        CarrierCode: 'UPS',
        PackageSequence: 2,
        Status: 'CancelRequested' as const,
        TrackingNumber: '1Z999AA10123456784',
        ServiceLevel: '03',
        LabelFormat: 'PNG' as const,
        LastErrorCode: 'AlreadyTendered',
        LastError: 'Carrier refused void (AlreadyTendered — package already scanned by UPS driver). Verify portal before closing.',
        LeaseUntil: new Date('2026-06-15T10:00:00Z'),
        ExceptionTaskID: IDS.taskShipEx,
        ExceptionTaskName: 'TSK-2026-0415 · AlreadyTendered intercept / return for ORD-2026-1048 Box #2',
        ExceptionTaskStatus: 'In Progress',
    },
    {
        ID: IDS.shipManualReview,
        OrderHeaderID: IDS.orderShip1049,
        OrderHeader: 'ORD-2026-1049 · Tillamook Artisans',
        ShippingProviderAccountID: IDS.acctUPSPrimary,
        CarrierCode: 'UPS',
        PackageSequence: 1,
        Status: 'LabelFailed' as const,
        TrackingNumber: null,
        ServiceLevel: '03',
        LabelFormat: 'PNG' as const,
        LastErrorCode: 'ManualReviewRequired',
        LastError: 'Carrier timeout after lease claim — verify UPS portal has no orphan label before retrying',
        LeaseUntil: null,
        ExceptionTaskID: IDS.taskShipEx,
        ExceptionTaskName: 'TSK-2026-0416 · Confirm no orphan UPS label for ORD-2026-1049',
        ExceptionTaskStatus: 'Open',
    },
    ...SHIPPING_QUEUE_ROWS_NORMAL.slice(0, 2),
];

export const TRACKING_TIMELINE_DATA = {
    Shipment: {
        ID: IDS.shipDelivered1,
        OrderHeaderID: IDS.orderShip1050,
        OrderHeader: 'ORD-2026-1050 · Wisconsin Cheese Institute',
        CarrierCode: 'FedEx',
        ServiceLevel: 'FEDEX_GROUND',
        PackageSequence: 1,
        Status: 'Delivered' as const,
        TrackingNumber: '794644790138',
        CarrierChargeAmount: 18.45,
        CarrierAcceptedAt: new Date('2026-06-15T18:14:00Z'),
        DeliveredAt: new Date('2026-06-18T14:22:00Z'),
    },
    Lines: [
        {
            ID: '83000000-0000-4000-8000-000000000001',
            ProductName: 'Artisan Cheese Standards Manual — 3rd Ed.',
            Quantity: 3,
            OrderLineQuantity: 5,
            FulfillmentStatus: 'Fulfilled (Box 1 + Box 2 picked up)',
        },
        {
            ID: '83000000-0000-4000-8000-000000000002',
            ProductName: 'Tasting Wheel Laminated Guide',
            Quantity: 2,
            OrderLineQuantity: 2,
            FulfillmentStatus: 'Fulfilled (CarrierAcceptedAt stamped)',
        },
    ],
    Events: [
        {
            ID: '84000000-0000-4000-8000-000000000001',
            EventCode: 'LabelCreated',
            EventLabel: 'LabelCreated',
            OccurredAt: '2026-06-15T14:05:00Z',
            Location: 'Madison, WI, US',
            Description: 'FedEx Ship v1 label PDF stored in MJ: Files + packing slip generated',
            CarrierEventKey: 'fx:794644790138:OC:202606151405',
        },
        {
            ID: '84000000-0000-4000-8000-000000000002',
            EventCode: 'DroppedOff',
            EventLabel: 'DroppedOff',
            OccurredAt: '2026-06-15T18:14:00Z',
            Location: 'Madison, WI, US',
            Description: 'Picked up by FedEx driver — CarrierAcceptedAt stamped -> Orders.FulfillOrderLines invoked',
            CarrierEventKey: 'fx:794644790138:PU:202606151814',
        },
        {
            ID: '84000000-0000-4000-8000-000000000003',
            EventCode: 'InTransit',
            EventLabel: 'InTransit',
            OccurredAt: '2026-06-16T22:40:00Z',
            Location: 'Chicago Hub, IL, US',
            Description: 'Departed FedEx sortation facility (HMAC-SHA256 verified webhook)',
            CarrierEventKey: 'fx:794644790138:IT:202606162240',
        },
        {
            ID: '84000000-0000-4000-8000-000000000004',
            EventCode: 'OutForDelivery',
            EventLabel: 'OutForDelivery',
            OccurredAt: '2026-06-18T08:15:00Z',
            Location: 'Milwaukee, WI, US',
            Description: 'On FedEx vehicle for delivery',
            CarrierEventKey: 'fx:794644790138:OD:202606180815',
        },
        {
            ID: '84000000-0000-4000-8000-000000000005',
            EventCode: 'Delivered',
            EventLabel: 'Delivered',
            OccurredAt: '2026-06-18T14:22:00Z',
            Location: 'Milwaukee, WI, US',
            Description: 'Delivered — signed by M. Keller (Reception) · OutboundEvent ShipmentStatusChanged emitted',
            CarrierEventKey: 'fx:794644790138:DL:202606181422',
        },
    ],
    OutboundEventsCount: 5,
};

/**
 * Installs a deterministic in-memory MJ provider + OrdersEngine state + Remote Operation handlers
 * so ALL real compiled Angular components execute live without a backend server.
 */
export function installOmnibusRuntime(scenario: string): void {
    const queueRows =
        scenario === 'shipping-exceptions-label-failed'
            ? SHIPPING_QUEUE_ROWS_EXCEPTIONS
            : SHIPPING_QUEUE_ROWS_NORMAL;
    const soLines = buildStandingOrderLines();
    const soFulfillments = buildStandingOrderFulfillments();

    const currentUser = {
        ID: IDS.userClaire,
        Name: 'Claire Dubois',
        Email: 'claire.dubois@morecheese.org',
        Type: 'Owner',
        UserRoles: [{ RoleID: 'role-admin', Role: 'Administrator' }],
    };

    const allowAllPerm = {
        CanRead: true,
        CanCreate: true,
        CanUpdate: true,
        CanDelete: true,
    };

    const mockEntities = [
        'MJ_BizApps_Orders: Order Headers',
        'MJ_BizApps_Orders: Order Lines',
        'MJ_BizApps_Orders: Order Shipments',
        'MJ_BizApps_Orders: Order Shipment Lines',
        'MJ_BizApps_Orders: Order Shipment Events',
        'MJ_BizApps_Orders: Shipping Providers',
        'MJ_BizApps_Orders: Shipping Provider Accounts',
        'MJ_BizApps_Orders: Standing Orders',
        'MJ_BizApps_Orders: Standing Order Lines',
        'MJ_BizApps_Orders: Standing Order Fulfillments',
        'MJ_BizApps_Orders: Customer Payment Methods',
        'MJ_BizApps_Orders: Products',
        'MJ_BizApps_Orders: Product Prices',
        'MJ_BizApps_Orders: Payment Terms Types',
        'MJ_BizApps_Orders: Order Concessions',
        'MJ_BizApps_Orders: Order Header Payment Schedules',
        'MJ_BizApps_Orders: Payment Types',
        'MJ_BizApps_Orders: Outbound Events',
    ].map((Name) => ({
        ID: `ent-${Name}`,
        Name,
        GetUserPermisions: () => allowAllPerm,
    }));

    const handleSingleQuery = (q: { EntityName: string; ExtraFilter?: string }) => {
        const name = q.EntityName;
        if (name === 'MJ_BizApps_Orders: Order Shipments') {
            return { Success: true, Results: queueRows, TotalRowCount: queueRows.length };
        }
        if (name === 'MJ_BizApps_Orders: Order Shipment Lines') {
            return {
                Success: true,
                Results: [
                    { ID: '81500000-0000-4000-8000-000000000001', OrderShipmentID: IDS.shipPending1, OrderLineID: IDS.orderLine1051A, Quantity: 5 },
                    { ID: '81500000-0000-4000-8000-000000000002', OrderShipmentID: IDS.shipPending1, OrderLineID: IDS.orderLine1051B, Quantity: 4 },
                ],
                TotalRowCount: 2,
            };
        }
        if (name === 'MJ_BizApps_Orders: Order Lines') {
            return {
                Success: true,
                Results: [
                    {
                        ID: IDS.orderLine1051A,
                        LineNumber: 1,
                        ProductID: IDS.prodManualEd3,
                        Product: 'Artisan Cheese Standards Manual — 3rd Ed.',
                        Quantity: 5,
                    },
                    {
                        ID: IDS.orderLine1051B,
                        LineNumber: 2,
                        ProductID: IDS.prodTastingWheel,
                        Product: 'Tasting Wheel Laminated Guide',
                        Quantity: 4,
                    },
                ],
                TotalRowCount: 2,
            };
        }
        if (name === 'MJ_BizApps_Orders: Standing Order Lines') {
            return { Success: true, Results: soLines, TotalRowCount: soLines.length };
        }
        if (name === 'MJ_BizApps_Orders: Standing Order Fulfillments') {
            return { Success: true, Results: soFulfillments, TotalRowCount: soFulfillments.length };
        }
        if (name === 'MJ_BizApps_Orders: Customer Payment Methods') {
            return {
                Success: true,
                Results: [
                    { ID: IDS.cpmVisa4242, DisplayLabel: 'Visa •••• 4242 (Active · Current)' },
                    { ID: IDS.cpmVisa9012, DisplayLabel: 'Visa •••• 9012 (Active · Replacement)' },
                ],
                TotalRowCount: 2,
            };
        }
        if (name === 'MJ_BizApps_Orders: Payment Types') {
            return { Success: true, Results: [], TotalRowCount: 0 };
        }
        return { Success: true, Results: [], TotalRowCount: 0 };
    };

    const provider = {
        CurrentUser: currentUser,
        Entities: mockEntities,
        Authorizations: [
            {
                ID: 'auth-free-order',
                Name: 'MJ.BizApps.Orders.Order.FreeOrder',
                ParentID: null,
                IsActive: true,
                UserCanRun: () => true,
                UserCanExecute: () => true,
            },
        ],
        CheckUserAuthorization: () => true,
        GetRecordFavoriteStatus: async () => false,
        SetRecordFavoriteStatus: async () => true,
        EntityByName: (name: string) => mockEntities.find((e) => e.Name === name) ?? null,
        GetEntityObject: async (entityName: string) =>
            makeEntityRecord(entityName, { ID: crypto.randomUUID() }, { isSaved: false }),
        RunView: async (q: { EntityName: string; ExtraFilter?: string }) => handleSingleQuery(q),
        RunViews: async (queries: Array<{ EntityName: string; ExtraFilter?: string }>) =>
            queries.map((q) => handleSingleQuery(q)),
    };

    // Wire Metadata.Provider & RunView.Provider
    (Metadata as unknown as { Provider: unknown }).Provider = provider;
    (RunView as unknown as { Provider: unknown }).Provider = provider;

    // Seed OrdersEngine.Instance directly (Rule 1 — synchronous in-memory metadata)
    const engine = OrdersEngine.Instance as unknown as Record<string, unknown>;
    engine['_loaded'] = true;
    engine['_activeProvider'] = provider;
    engine['_loadedForUserId'] = currentUser.ID;
    engine['Config'] = async () => true;
    Object.defineProperties(OrdersEngine.Instance, {
        ShippingProviders: { get: () => OOTB_SHIPPING_PROVIDERS, configurable: true },
        ShippingProviderAccounts: { get: () => SHIPPING_PROVIDER_ACCOUNTS, configurable: true },
        Products: { get: () => EDITION_PRODUCTS, configurable: true },
        ProductPrices: { get: () => EDITION_PRICES, configurable: true },
        PaymentTermsTypes: { get: () => PAYMENT_TERMS_TYPES, configurable: true },
        PaymentTypes: { get: () => [], configurable: true },
    });

    // Deterministic Remote Operation execution for interactive UX regression flows
    (BaseRemotableOperation.prototype as unknown as { Execute: (input: Record<string, unknown>) => Promise<unknown> }).Execute =
        async function (this: { constructor: { name: string } }, input: Record<string, unknown>) {
            const opName = this.constructor?.name ?? '';
            if (opName === 'OrdersRunStandingOrdersOperation') {
                return {
                    Success: true,
                    Output: {
                        Success: true,
                        Message: 'Dry-run evaluated 1 standing order (0 rows written).',
                        ProposedOrders: [
                            {
                                GroupKey: `${IDS.companyICF}|${IDS.orgWCI}|${IDS.addrCustomer}|InvoiceTerms`,
                                CompanyID: IDS.companyICF,
                                BillToOrganizationID: IDS.orgWCI,
                                ShipToAddressID: IDS.addrCustomer,
                                PaymentMode: 'InvoiceTerms',
                                IsFreeOrder: false,
                                Lines: [
                                    {
                                        StandingOrderID: IDS.standingOrder1,
                                        StandingOrderLineID: IDS.soLine1,
                                        ProductID: IDS.prodManualEd3,
                                        EditionNumber: 3,
                                        Quantity: 2,
                                        UnitPrice: 90,
                                        CapExceeded: false,
                                    },
                                    {
                                        StandingOrderID: IDS.standingOrder1,
                                        StandingOrderLineID: IDS.soLine3,
                                        ProductID: IDS.prodCaveEd1,
                                        EditionNumber: 1,
                                        Quantity: 2,
                                        UnitPrice: 45,
                                        CapExceeded: false,
                                    },
                                ],
                                Skipped: [
                                    {
                                        StandingOrderLineID: IDS.soLine1,
                                        ProductID: IDS.prodManualEd2,
                                        Reason: 'SupersededByNewerEdition',
                                    },
                                ],
                                EstimatedTotal: 270,
                            },
                        ],
                        Placed: [],
                        Held: [
                            {
                                StandingOrderID: IDS.standingOrder1,
                                StandingOrderLineID: IDS.soLine2,
                                Reason: 'PriceCapExceeded',
                                TaskID: IDS.taskSoReview,
                            },
                        ],
                        Failures: [],
                    },
                };
            }
            if (opName === 'OrdersCreateShipmentLabelsOperation') {
                const ids = (input.OrderShipmentIDs as string[] | undefined) ?? [];
                return {
                    Success: true,
                    Output: {
                        Success: true,
                        Preview: Boolean(input.Preview),
                        Created: ids.map((id, i) => ({
                            OrderShipmentID: id,
                            Status: 'LabelCreated',
                            TrackingNumber: `79464479${1000 + i}`,
                            LabelFileID: `file-lbl-${i}`,
                            LabelURL: null,
                        })),
                        Failed: [],
                        Throttled: [],
                        RemainingWeeklyQuota: Math.max(0, 88 - ids.length),
                    },
                };
            }
            if (opName === 'OrdersGetShipmentDocumentsOperation') {
                const ids = (input.OrderShipmentIDs as string[] | undefined) ?? [];
                return {
                    Success: true,
                    Output: {
                        Success: true,
                        MergedFileID: 'file-merged-pdf',
                        Documents: ids.map((id) => ({
                            OrderShipmentID: id,
                            Format: 'PDF',
                            LabelFileID: 'file-lbl-1',
                            LabelURL: null,
                            LabelContentBase64: btoa('%PDF-1.4 ICF Label'),
                            LabelContentType: 'application/pdf',
                            PackingSlipFileID: 'file-slip-1',
                            PackingSlipHTML: '<html><body>Packing Slip</body></html>',
                            RawZPL: null,
                        })),
                    },
                };
            }
            if (opName === 'OrdersPlanShipmentsOperation') {
                return {
                    Success: true,
                    Output: { Success: true, Shipments: [{ OrderShipmentID: IDS.shipPending1 }, { OrderShipmentID: 'box-2' }] },
                };
            }
            if (opName === 'OrdersRetryShipmentLabelsOperation') {
                const ids = (input.OrderShipmentIDs as string[] | undefined) ?? [];
                return {
                    Success: true,
                    Output: { Success: true, Preview: false, Attempted: ids.length, Succeeded: ids.length, Adopted: 0, Failed: 0, Throttled: 0 },
                };
            }
            if (opName === 'OrdersCancelShipmentOperation') {
                return {
                    Success: true,
                    Output: { Success: true, Outcome: 'Voided', Message: 'Shipment closed cleanly.' },
                };
            }
            if (opName === 'OrdersResolveStandingOrderHoldOperation') {
                return {
                    Success: true,
                    Output: { Success: true, Resolved: input.StandingOrderFulfillmentIDs ?? [], Failures: [] },
                };
            }
            if (opName === 'OrdersConfirmReadinessOperation') {
                return { Success: true, Output: { ConcessionProblems: [], ConcessionNotes: [] } };
            }
            return { Success: true, Output: { Success: true } };
        };
}
