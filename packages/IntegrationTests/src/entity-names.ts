/**
 * MJ entity names, in one place.
 *
 * WHY A MODULE AND NOT A LITERAL AT EACH CALL SITE. These strings are resolved at RUNTIME by
 * `Metadata.GetEntityObject`, so a typo compiles, type-checks, and fails only when that code path
 * executes — and `RunView` against an unknown entity returns an empty result rather than throwing,
 * which is indistinguishable from "the table is genuinely empty". The UX agent lost a full live run
 * to exactly this: a dashboard queried `Orders` and `Payments`, the real names being `Order Headers`
 * and `Payment Headers`, and every tile rendered a healthy-looking 0 and $0.00. Naming each entity
 * once means a typo is wrong in one place instead of silently wrong in fifteen.
 *
 * THE SEPARATOR IS UNIFORM: every app uses UNDERSCORES — `MJ_BizApps_Orders:`,
 * `MJ_BizApps_Accounting:`, `MJ_BizApps_Common:`. The prefix is not folklore; each app DECLARES it
 * in its own committed `metadata/schema-info/.schema-info.json`, and bizapps-common declares
 * `EntityNamePrefix: 'MJ_BizApps_Common: '`. That declaration is what CodeGen registers, so it is
 * the authority.
 *
 * This file previously said Common used DOTS and registry-parity asserted it. That was wrong, and
 * it cost a real bug: `OrderEntityServer` resolved `MJ.BizApps.Common: Relationships`, which does
 * not exist, so the D64 organization inference threw `Entity ... not found in metadata` and took
 * ORDER CONFIRM down with it whenever an order named a person. Two things hid it — the assertion
 * pinned the mistake as intentional, and registry-parity itself fails to COLLECT in CI (it cannot
 * resolve `@mj-biz-apps/orders-core-entities-server`), so the suite never ran. Corrected 2026-08-03.
 */

// ── Orders: catalog ──────────────────────────────────────────────────────────────────────────────
export const PRODUCT_TYPE_ENTITY = 'MJ_BizApps_Orders: Product Types';
export const PRODUCT_CATEGORY_ENTITY = 'MJ_BizApps_Orders: Product Categories';
export const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
export const SUBSCRIPTION_FAMILY_ENTITY = 'MJ_BizApps_Orders: Subscription Families';
export const PRODUCT_ENTITLEMENT_ENTITY = 'MJ_BizApps_Orders: Product Entitlements';
export const EVENT_PRODUCT_ENTITY = 'MJ_BizApps_Orders: Event Products';
export const PRODUCT_PRICE_ENTITY = 'MJ_BizApps_Orders: Product Prices';
export const PRODUCT_BUNDLE_ITEM_ENTITY = 'MJ_BizApps_Orders: Product Bundle Items';
export const PROMOTION_ENTITY = 'MJ_BizApps_Orders: Promotions';
export const PROMOTION_CODE_ENTITY = 'MJ_BizApps_Orders: Promotion Codes';
export const PROMOTION_TARGET_ENTITY = 'MJ_BizApps_Orders: Promotion Targets';

// ── Orders ───────────────────────────────────────────────────────────────────────────────────────
export const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
export const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
export const SUBSCRIPTION_ENTITY = 'MJ_BizApps_Orders: Subscriptions';
export const SUBSCRIPTION_TYPE_ENTITY = 'MJ_BizApps_Orders: Subscription Types';
export const SUBSCRIPTION_TERM_ENTITY = 'MJ_BizApps_Orders: Subscription Terms';
export const ENTITLEMENT_GRANT_ENTITY = 'MJ_BizApps_Orders: Entitlement Grants';
export const ORDER_COMPANY_POLICY_ENTITY = 'MJ_BizApps_Orders: Order Company Policies';
export const EVENT_ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Event Order Lines';

export const PRICE_TIER_ENTITY = 'MJ_BizApps_Orders: Price Tiers';
export const PRICE_LIST_ENTITY = 'MJ_BizApps_Orders: Price Lists';
export const PRICE_LIST_ASSIGNMENT_ENTITY = 'MJ_BizApps_Orders: Price List Assignments';

export const SALES_AUTHORITY_ENTITY = 'MJ_BizApps_Orders: Sales Authorities';
export const SALES_AUTHORITY_MIX_TIER_ENTITY = 'MJ_BizApps_Orders: Sales Authority Mix Tiers';
export const SALES_RULE_ENTITY = 'MJ_BizApps_Orders: Sales Rules';
export const REFERRAL_PROGRAM_ENTITY = 'MJ_BizApps_Orders: Referral Programs';
export const ORDER_CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';

export const CUSTOMER_TAX_EXEMPTION_ENTITY = 'MJ_BizApps_Orders: Customer Tax Exemptions';
export const CUSTOMER_PAYMENT_TERMS_ENTITY = 'MJ_BizApps_Orders: Customer Payment Terms';
export const PAYMENT_TERMS_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Terms Types';

export const CUSTOMER_PAYMENT_METHOD_ENTITY = 'MJ_BizApps_Orders: Customer Payment Methods';
export const PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';
export const PAYMENT_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Types';
export const PAYMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Payment Lines';
export const ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY = 'MJ_BizApps_Orders: Order Header Payment Schedules';
export const ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY = 'MJ_BizApps_Orders: Order Line Progress Measurements';
export const PAYMENT_DETAIL_ENTITY = 'MJ_BizApps_Orders: Payment Details';
export const PAYMENT_PROVIDER_ENTITY = 'MJ_BizApps_Orders: Payment Providers';
export const PAYMENT_PROVIDER_PRICE_ENTITY = 'MJ_BizApps_Orders: Payment Provider Prices';
export const PAYMENT_PROVIDER_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Provider Types';
export const PAYMENT_INTENT_ENTITY = 'MJ_BizApps_Orders: Payment Intents';
export const ORDER_LINE_DIMENSION_ENTITY = 'MJ_BizApps_Orders: Order Line Dimensions';
export const CHECKOUT_WIDGET_ENTITY = 'MJ_BizApps_Orders: Checkout Widgets';
export const CHECKOUT_WIDGET_DISTRIBUTION_ENTITY = 'MJ_BizApps_Orders: Checkout Widget Distributions';

// ── Orders: external invoice rails (Bill.com) & event/webhook tables ──────────────────────────────
export const EXTERNAL_INVOICE_ENTITY = 'MJ_BizApps_Orders: External Invoices';
export const EXTERNAL_CUSTOMER_ENTITY = 'MJ_BizApps_Orders: External Customers';
export const EXTERNAL_PAYMENT_ENTITY = 'MJ_BizApps_Orders: External Payments';
export const PAYMENT_PROVIDER_SYNC_STATE_ENTITY = 'MJ_BizApps_Orders: Payment Provider Sync States';
export const OUTBOUND_EVENT_ENTITY = 'MJ_BizApps_Orders: Outbound Events';
export const OUTBOUND_DELIVERY_ENTITY = 'MJ_BizApps_Orders: Outbound Deliveries';
export const PAYMENT_WEBHOOK_DELIVERY_ENTITY = 'MJ_BizApps_Orders: Payment Webhook Deliveries';
export const SUBSCRIPTION_EVENT_ENTITY = 'MJ_BizApps_Orders: Subscription Events';

// ── Orders: Shipping Engine & Standing Orders ────────────────────────────────────────────────────
export const SHIPPING_PROVIDER_ENTITY = 'MJ_BizApps_Orders: Shipping Providers';
export const SHIPPING_PROVIDER_ACCOUNT_ENTITY = 'MJ_BizApps_Orders: Shipping Provider Accounts';
export const ORDER_SHIPMENT_ENTITY = 'MJ_BizApps_Orders: Order Shipments';
export const ORDER_SHIPMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Order Shipment Lines';
export const SHIPMENT_EVENT_TYPE_ENTITY = 'MJ_BizApps_Orders: Shipment Event Types';
export const ORDER_SHIPMENT_EVENT_ENTITY = 'MJ_BizApps_Orders: Order Shipment Events';
export const STANDING_ORDER_ENTITY = 'MJ_BizApps_Orders: Standing Orders';
export const STANDING_ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Standing Order Lines';
export const STANDING_ORDER_FULFILLMENT_ENTITY = 'MJ_BizApps_Orders: Standing Order Fulfillments';

// ── Tasks (peer app; a Pending concession or exception is routed to its approvers as a task) ───────
export const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
export const TASK_DECISION_ENTITY = 'MJ_BizApps_Tasks: Task Decisions';
export const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';

// ── Accounting (peer app; we resolve THROUGH these, so we build them properly) ────────────────────
export const GL_ACCOUNT_ENTITY = 'MJ_BizApps_Accounting: GL Accounts';
export const GL_ACCOUNT_ROLE_ENTITY = 'MJ_BizApps_Accounting: GL Account Roles';
export const GL_ACCOUNT_LINK_ENTITY = 'MJ_BizApps_Accounting: GL Account Links';
export const FINANCE_EXCEPTION_TYPE_ENTITY = 'MJ_BizApps_Accounting: Finance Exception Types';
export const INTERCOMPANY_ACCOUNT_MATCH_ENTITY = 'MJ_BizApps_Accounting: Intercompany Account Matches';
export const INTERCOMPANY_ACCOUNT_MATCH_DIMENSION_ENTITY =
    'MJ_BizApps_Accounting: Intercompany Account Match Dimensions';
export const COMPANY_TAX_NEXUS_ENTITY = 'MJ_BizApps_Accounting: Company Tax Nexus';
export const COMPANY_PROFILE_ENTITY = 'MJ_BizApps_Accounting: Accounting Company Profiles';
export const TAX_AUTHORITY_ENTITY = 'MJ_BizApps_Accounting: Tax Authorities';
export const TAX_JURISDICTION_ENTITY = 'MJ_BizApps_Accounting: Tax Jurisdictions';
export const TAX_RATE_ENTITY = 'MJ_BizApps_Accounting: Tax Rates';
export const DIMENSION_ENTITY = 'MJ_BizApps_Accounting: Dimensions';
export const DIMENSION_VALUE_ENTITY = 'MJ_BizApps_Accounting: Dimension Values';

// ── Common ───────────────────────────────────────────────────────────────────────────────────────
export const PERSON_ENTITY = 'MJ_BizApps_Common: People';
export const ORGANIZATION_ENTITY = 'MJ_BizApps_Common: Organizations';
export const ORGANIZATION_TYPE_ENTITY = 'MJ_BizApps_Common: Organization Types';
export const RELATIONSHIP_ENTITY = 'MJ_BizApps_Common: Relationships';
export const RELATIONSHIP_TYPE_ENTITY = 'MJ_BizApps_Common: Relationship Types';
export const ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';

export const COMPANY_ENTITY = 'MJ: Companies';

// ── MJ core: the connector configuration a Bill.com provider row points at ───────────────────────
export const INTEGRATION_ENTITY = 'MJ: Integrations';
export const INTEGRATION_OBJECT_ENTITY = 'MJ: Integration Objects';
export const INTEGRATION_OBJECT_FIELD_ENTITY = 'MJ: Integration Object Fields';
export const COMPANY_INTEGRATION_ENTITY = 'MJ: Company Integrations';
export const SCHEDULED_JOB_ENTITY = 'MJ: Scheduled Jobs';
export const CREDENTIAL_ENTITY = 'MJ: Credentials';
export const CREDENTIAL_TYPE_ENTITY = 'MJ: Credential Types';

/**
 * Every name above, for the parity check that asserts each one resolves against live metadata.
 * A name that no longer exists is a silent empty-result bug in waiting, so the suite proves the
 * whole set rather than only the ones a given run happens to touch.
 */
export const ALL_ENTITY_NAMES: readonly string[] = [
    PRODUCT_TYPE_ENTITY,
    PRODUCT_CATEGORY_ENTITY,
    PRODUCT_ENTITY,
    SUBSCRIPTION_FAMILY_ENTITY,
    PRODUCT_ENTITLEMENT_ENTITY,
    EVENT_PRODUCT_ENTITY,
    PRODUCT_PRICE_ENTITY,
    PRODUCT_BUNDLE_ITEM_ENTITY,
    PROMOTION_ENTITY,
    PROMOTION_CODE_ENTITY,
    PROMOTION_TARGET_ENTITY,
    ORDER_HEADER_ENTITY,
    ORDER_LINE_ENTITY,
    SUBSCRIPTION_ENTITY,
    SUBSCRIPTION_TYPE_ENTITY,
    SUBSCRIPTION_TERM_ENTITY,
    ENTITLEMENT_GRANT_ENTITY,
    ORDER_COMPANY_POLICY_ENTITY,
    EVENT_ORDER_LINE_ENTITY,
    PRICE_TIER_ENTITY,
    PRICE_LIST_ENTITY,
    PRICE_LIST_ASSIGNMENT_ENTITY,
    SALES_AUTHORITY_ENTITY,
    SALES_AUTHORITY_MIX_TIER_ENTITY,
    SALES_RULE_ENTITY,
    REFERRAL_PROGRAM_ENTITY,
    ORDER_CONCESSION_ENTITY,
    CUSTOMER_TAX_EXEMPTION_ENTITY,
    CUSTOMER_PAYMENT_TERMS_ENTITY,
    PAYMENT_TERMS_TYPE_ENTITY,
    CUSTOMER_PAYMENT_METHOD_ENTITY,
    PAYMENT_HEADER_ENTITY,
    PAYMENT_TYPE_ENTITY,
    PAYMENT_LINE_ENTITY,
    ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
    ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY,
    PAYMENT_DETAIL_ENTITY,
    PAYMENT_PROVIDER_ENTITY,
    PAYMENT_PROVIDER_PRICE_ENTITY,
    PAYMENT_PROVIDER_TYPE_ENTITY,
    PAYMENT_INTENT_ENTITY,
    ORDER_LINE_DIMENSION_ENTITY,
    EXTERNAL_INVOICE_ENTITY,
    EXTERNAL_CUSTOMER_ENTITY,
    EXTERNAL_PAYMENT_ENTITY,
    PAYMENT_PROVIDER_SYNC_STATE_ENTITY,
    OUTBOUND_EVENT_ENTITY,
    OUTBOUND_DELIVERY_ENTITY,
    PAYMENT_WEBHOOK_DELIVERY_ENTITY,
    SUBSCRIPTION_EVENT_ENTITY,
    SHIPPING_PROVIDER_ENTITY,
    SHIPPING_PROVIDER_ACCOUNT_ENTITY,
    ORDER_SHIPMENT_ENTITY,
    ORDER_SHIPMENT_LINE_ENTITY,
    SHIPMENT_EVENT_TYPE_ENTITY,
    ORDER_SHIPMENT_EVENT_ENTITY,
    STANDING_ORDER_ENTITY,
    STANDING_ORDER_LINE_ENTITY,
    STANDING_ORDER_FULFILLMENT_ENTITY,
    CHECKOUT_WIDGET_ENTITY,
    CHECKOUT_WIDGET_DISTRIBUTION_ENTITY,
    GL_ACCOUNT_ENTITY,
    GL_ACCOUNT_ROLE_ENTITY,
    GL_ACCOUNT_LINK_ENTITY,
    FINANCE_EXCEPTION_TYPE_ENTITY,
    INTERCOMPANY_ACCOUNT_MATCH_ENTITY,
    INTERCOMPANY_ACCOUNT_MATCH_DIMENSION_ENTITY,
    COMPANY_TAX_NEXUS_ENTITY,
    COMPANY_PROFILE_ENTITY,
    TAX_AUTHORITY_ENTITY,
    TAX_JURISDICTION_ENTITY,
    TAX_RATE_ENTITY,
    DIMENSION_ENTITY,
    DIMENSION_VALUE_ENTITY,
    PERSON_ENTITY,
    ORGANIZATION_ENTITY,
    ORGANIZATION_TYPE_ENTITY,
    RELATIONSHIP_ENTITY,
    RELATIONSHIP_TYPE_ENTITY,
    ADDRESS_ENTITY,
    COMPANY_ENTITY,
    INTEGRATION_ENTITY,
    INTEGRATION_OBJECT_ENTITY,
    INTEGRATION_OBJECT_FIELD_ENTITY,
    COMPANY_INTEGRATION_ENTITY,
    SCHEDULED_JOB_ENTITY,
    CREDENTIAL_ENTITY,
    CREDENTIAL_TYPE_ENTITY,
    TASK_ENTITY,
    TASK_DECISION_ENTITY,
    TASK_LINK_ENTITY,
];
