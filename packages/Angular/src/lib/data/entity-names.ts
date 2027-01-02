/**
 * @fileoverview MJ entity names, in one place so a rename is one edit.
 *
 * WHY THIS IS ITS OWN FILE. These are looked up by STRING at runtime. A wrong name does not fail to
 * compile and does not throw where it is written — `RunView` rejects it deep in the provider with
 * "Entity ... not found in metadata", which surfaces as an empty list. Every screen then renders its
 * empty state, which is indistinguishable from a database that genuinely has no rows.
 *
 * `Order Headers` and `Payment Headers` were `Orders` and `Payments` here until a run against a live
 * database showed every dashboard tile reading zero. The names are verified against MJ's entity list
 * by `entity-names.test.ts`.
 *
 * @module @mj-biz-apps/orders-ng
 */

/** Entities this app owns. */
export const MJO_ENTITIES = {
    OrderHeader: 'MJ_BizApps_Orders: Order Headers',
    OrderLine: 'MJ_BizApps_Orders: Order Lines',
    OrderCharge: 'MJ_BizApps_Orders: Order Charges',
    OrderAdjustment: 'MJ_BizApps_Orders: Order Adjustments',
    PaymentHeader: 'MJ_BizApps_Orders: Payment Headers',
    PaymentDetail: 'MJ_BizApps_Orders: Payment Details',
    PaymentLine: 'MJ_BizApps_Orders: Payment Lines',
    OrderHeaderPaymentSchedule: 'MJ_BizApps_Orders: Order Header Payment Schedules',
    Product: 'MJ_BizApps_Orders: Products',
    ProductType: 'MJ_BizApps_Orders: Product Types',
    ProductCategory: 'MJ_BizApps_Orders: Product Categories',
    ProductBundleItem: 'MJ_BizApps_Orders: Product Bundle Items',
    Subscription: 'MJ_BizApps_Orders: Subscriptions',
    PriceList: 'MJ_BizApps_Orders: Price Lists',
    ProductPrice: 'MJ_BizApps_Orders: Product Prices',
    Promotion: 'MJ_BizApps_Orders: Promotions',
    PriceTier: 'MJ_BizApps_Orders: Price Tiers',
    OrderLineDimension: 'MJ_BizApps_Orders: Order Line Dimensions',
    DimensionDefault: 'MJ_BizApps_Orders: Dimension Defaults',
    PaymentType: 'MJ_BizApps_Orders: Payment Types',
    SubscriptionTerm: 'MJ_BizApps_Orders: Subscription Terms',
    SubscriptionEvent: 'MJ_BizApps_Orders: Subscription Events',
    ChargeType: 'MJ_BizApps_Orders: Charge Types',
    TaxExemption: 'MJ_BizApps_Orders: Customer Tax Exemptions',
    SubscriptionType: 'MJ_BizApps_Orders: Subscription Types',
    RevenueRecognitionType: 'MJ_BizApps_Orders: Revenue Recognition Types',
    SalesAuthority: 'MJ_BizApps_Orders: Sales Authorities',
    StoredValueAccount: 'MJ_BizApps_Orders: Stored Value Accounts',
    StoredValueTransaction: 'MJ_BizApps_Orders: Stored Value Transactions',
    PaymentProvider: 'MJ_BizApps_Orders: Payment Providers',
    ProductEntitlement: 'MJ_BizApps_Orders: Product Entitlements',
    EventProduct: 'MJ_BizApps_Orders: Event Products',
    PriceListAssignment: 'MJ_BizApps_Orders: Price List Assignments',
    PromotionCode: 'MJ_BizApps_Orders: Promotion Codes',
    PromotionTarget: 'MJ_BizApps_Orders: Promotion Targets',
    PaymentIntent: 'MJ_BizApps_Orders: Payment Intents',
    EntitlementGrant: 'MJ_BizApps_Orders: Entitlement Grants',
    CheckoutWidget: 'MJ_BizApps_Orders: Checkout Widgets',
    CheckoutWidgetDistribution: 'MJ_BizApps_Orders: Checkout Widget Distributions',
    ExternalInvoice: 'MJ_BizApps_Orders: External Invoices',
    ExternalPayment: 'MJ_BizApps_Orders: External Payments',
    ShippingProvider: 'MJ_BizApps_Orders: Shipping Providers',
    ShippingProviderAccount: 'MJ_BizApps_Orders: Shipping Provider Accounts',
    OrderShipment: 'MJ_BizApps_Orders: Order Shipments',
    OrderShipmentLine: 'MJ_BizApps_Orders: Order Shipment Lines',
    ShipmentEventType: 'MJ_BizApps_Orders: Shipment Event Types',
    OrderShipmentEvent: 'MJ_BizApps_Orders: Order Shipment Events',
    OutboundEvent: 'MJ_BizApps_Orders: Outbound Events',
    StandingOrder: 'MJ_BizApps_Orders: Standing Orders',
    StandingOrderLine: 'MJ_BizApps_Orders: Standing Order Lines',
    StandingOrderFulfillment: 'MJ_BizApps_Orders: Standing Order Fulfillments',
    CustomerPaymentMethod: 'MJ_BizApps_Orders: Customer Payment Methods',
} as const;

/**
 * Entities read from the COMMON app — the shared party model.
 *
 * Note the separator: Common uses DOTS where Orders and Accounting use underscores. It reads like a
 * typo every time and is not one.
 */
export const MJO_COMMON_ENTITIES = {
    Organization: 'MJ_BizApps_Common: Organizations',
    Person: 'MJ_BizApps_Common: People',
    Address: 'MJ_BizApps_Common: Addresses',
    AddressLink: 'MJ_BizApps_Common: Address Links',
    AddressType: 'MJ_BizApps_Common: Address Types',
} as const;

/**
 * Entities this app READS from the accounting app.
 *
 * Kept apart so the boundary is visible at the call site: these are somebody else's records, and a
 * change to them is a change in another repository. The dependency points UP the graph (D44) —
 * Orders knows about Accounting, never the reverse.
 */
export const MJO_ACCOUNTING_ENTITIES = {
    TaxJurisdiction: 'MJ_BizApps_Accounting: Tax Jurisdictions',
    TaxRate: 'MJ_BizApps_Accounting: Tax Rates',
    // SINGULAR — CodeGen leaves 'Nexus' alone rather than forming 'Nexuses'.
    CompanyTaxNexus: 'MJ_BizApps_Accounting: Company Tax Nexus',
    /**
     * The ledger an order books into. READ-ONLY here, always: orders creates Pending entries and
     * owns nothing in the ledger, and the UI role's permissions say the same (CanRead, and neither
     * CanCreate nor CanUpdate).
     */
    JournalEntry: 'MJ_BizApps_Accounting: Journal Entries',
    /** The GL batch a journal entry rides into Business Central on — carries the posting date and status. */
    JournalEntryBatch: 'MJ_BizApps_Accounting: Journal Entry Batches',
    JournalEntryLine: 'MJ_BizApps_Accounting: Journal Entry Lines',
    JournalEntryLineDimension: 'MJ_BizApps_Accounting: Journal Entry Line Dimensions',
    GLAccount: 'MJ_BizApps_Accounting: GL Accounts',
    /**
     * The analysis axes a journal entry line can be filed under — Venture, Product, ARR-Type and
     * the rest. READ-ONLY here: the rows arrive from Business Central through accounting's ERP sync,
     * and an order line only ever points at one.
     */
    Dimension: 'MJ_BizApps_Accounting: Dimensions',
    /** The permitted values of a Dimension. Effective-dated, and read-only here for the same reason. */
    DimensionValue: 'MJ_BizApps_Accounting: Dimension Values',
} as const;
