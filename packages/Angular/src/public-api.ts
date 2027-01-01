/**
 * BizApps Orders Angular Bootstrap
 *
 * Client-side bootstrap package for the BizApps Orders Open App. Imports the
 * entity classes, the generated form components and this app's Explorer sections
 * so @RegisterClass decorators fire and the components are available to MJ's
 * class factory.
 */

// Import entity package to trigger @RegisterClass decorators for entity subclasses
import '@mj-biz-apps/orders-entities';

// Import generated form components (triggers @RegisterClass for form components)
import './lib/generated/generated-forms.module';

// Import custom form components (loaded AFTER generated to override via @RegisterClass priority)
import './lib/custom/custom-forms.module';
import { LoadCustomForms } from './lib/custom/custom-forms.module';
import './lib/form-panels/party-headers.module';
// Staff section contributor (Common's Organization form): importing fires @RegisterClass.
import './lib/form-panels/organization-staff-orders.contributor';
import './lib/form-panels/document-forms.module';

// Import generated class registrations manifest
import { CLASS_REGISTRATIONS } from './lib/generated/class-registrations-manifest';

/**
 * The five Explorer sections. Importing them here is what makes the app's
 * navigation work: the Orders Application's `DefaultNavItems` name a `DriverClass`
 * per tab, Explorer asks the class factory for it, and the factory only knows a
 * class whose `@RegisterClass` decorator has actually run — which means the module
 * has to be in the bundle. A tree-shaken section is a blank tab.
 */
import {
    CatalogSectionResource,
    OrdersSectionResource,
    PaymentsSectionResource,
    ReceivablesSectionResource,
    SubscriptionsSectionResource,
} from './lib/sections/orders-sections.component';
import {
    LoadOrdersExternalInvoicingQueueWidget,
    LoadOrdersFulfillmentExceptionsWidget,
    LoadOrdersPaymentsSummaryWidget,
    LoadOrdersRecentOrdersWidget,
    LoadOrdersRevenuePipelineWidget,
    LoadOrdersReviewQueueWidget,
    LoadOrdersShippingQueueWidget,
} from './lib/widgets';
// The MJ Pages / Web Studio Page Composer config driver for the `mj-orders-checkout` Page Widget Type.
import { LoadOrdersCheckoutPageWidgetConfig } from './lib/page-widgets';
// Unified Inbox approval card detail plugin (Wave 4): Order Concessions, Refund Requests, Access Overrides.
import { LoadOrdersApprovalDetailPlugin } from './lib/notifications/orders-approval-detail.plugin';

// Re-export for consumers
export { CLASS_REGISTRATIONS } from './lib/generated/class-registrations-manifest';
export { GeneratedFormsModule } from './lib/generated/generated-forms.module';
export { CustomFormsModule } from './lib/custom/custom-forms.module';
export {
    BizAppsProductSaveGuardFormComponent,
    ShouldConfirmEventRevRec,
    EVENT_REV_REC_CONFIRM_MESSAGE,
    EVENT_PRODUCT_EXTENSION_ENTITY,
} from './lib/custom/Product/product-save-guard-form.component';
export { BizAppsProductPricingWidgetComponent } from './lib/custom/Product/widgets/product-pricing-widget.component';
export { MJOCurrencyInputDirective, ParseCurrencyInput } from './lib/custom/currency-input.directive';
// The payment schedule editor, with the lines each installment bills; the sales app's deal form embeds it (golive #505, #507).
export { MJOPaymentScheduleEditorComponent } from './lib/custom/OrderHeader/payment-schedule-editor.component';
export { BizAppsProductPromotionsWidgetComponent } from './lib/custom/Product/widgets/product-promotions-widget.component';
export { BizAppsProductAccountingWidgetComponent } from './lib/custom/Product/widgets/product-accounting-widget.component';
export { BizAppsProductFulfillmentWidgetComponent } from './lib/custom/Product/widgets/product-fulfillment-widget.component';
export { BizAppsProductSubscriptionWidgetComponent } from './lib/custom/Product/widgets/product-subscription-widget.component';
export { BizAppsOrderHeaderFormComponent } from './lib/custom/OrderHeader/order-header-form.component';
export {
    MJOConcessionRequestDialogComponent,
    type ConcessionDialogTarget,
} from './lib/custom/OrderHeader/concession-request-dialog.component';
export { MJOOrderConcessionsPanelComponent } from './lib/custom/OrderHeader/order-concessions-panel.component';
export { BizAppsOrderConcessionFormComponent } from './lib/custom/OrderConcession/order-concession-form.component';
/**
 * The order lines editor, for other apps that edit an order's lines inside their own form (golive #331:
 * the sales deal form). Standalone: bind `Order`, `EditMode` and optionally `Provider`; it prices the
 * order itself and emits `PricingChanged` and `Navigate`. The host saves the order.
 */
export {
    MJOOrderLinesEditorComponent,
    type MJODiscountDraft,
    type MJODiscountMode,
} from './lib/custom/OrderHeader/order-lines-editor.component';
export { BizAppsPaymentHeaderFormComponent } from './lib/custom/PaymentHeader/payment-header-form.component';
export { BizAppsOrderShipmentFormComponent } from './lib/custom/OrderShipment/order-shipment-form.component';
export { BizAppsShippingProviderAccountFormComponent } from './lib/custom/ShippingProviderAccount/shipping-provider-account-form.component';
export {
    BizAppsStandingOrderFormComponent,
    HumanizeStandingOrderHoldReason,
    HumanizeStandingOrderPauseSource,
    HumanizeStandingOrderPaymentMode,
    HumanizeStandingOrderSkipReason,
    type StandingOrderFormPaymentMode,
    type StandingOrderFormTab,
} from './lib/custom/StandingOrder/standing-order-form.component';
export { MJOStandingOrdersPageComponent } from './lib/pages/subscriptions/standing-orders.page';

export { OrdersPartyHeadersModule } from './lib/form-panels/party-headers.module';
export { OrdersStaffContributor, BuildStaffOrderContribution, QuotedStaffIDs, type StaffOrderRow, type StaffSubscriptionRow } from './lib/form-panels/organization-staff-orders.contributor';
export { PersonOrdersOverviewPanel } from './lib/form-panels/person-orders-overview.panel';
export { OrganizationOrdersOverviewPanel } from './lib/form-panels/organization-orders-overview.panel';
export { PartyOrdersOverviewComponent } from './lib/panels/party-orders-overview.component';
export { ProductCategoryHierarchyPanel } from './lib/form-panels/product-category-hierarchy.panel';
export {
    MJCheckoutWidgetComponent,
    type CheckoutWidgetConfig,
    type CheckoutWidgetTheme,
    type CheckoutThemeStyles,
    type CheckoutAttendee,
    type CheckoutSubmissionEvent,
} from './lib/checkout-widget/checkout-widget.component';
export {
    CheckoutPublicHostComponent,
} from './lib/checkout-widget/checkout-public-host.component';
export { buildCheckoutDraftLine, type CheckoutAlreadySubscribedDetail } from './lib/checkout-widget/checkout-draft-line';

/** Explorer sections — the five top-level tabs of the Orders application. */
export {
    MJOSectionBaseComponent,
    OrdersSectionResource,
    PaymentsSectionResource,
    ReceivablesSectionResource,
    SubscriptionsSectionResource,
    CatalogSectionResource,
} from './lib/sections/orders-sections.component';

/** The section frame, reusable by any surface that wants a rail over sub-pages. */
export { MJOSectionShellComponent } from './lib/sections/section-shell.component';

/** The panel library — the shared vocabulary every screen is assembled from. */
export * from './lib/panels';
export * from './lib/panels/worklist-table.component';
export * from './lib/panels/multi-select.component';
export * from './lib/panels/worklist-bar.component';
export * from './lib/panels/side-panel.component';
export * from './lib/panels/stat-tile.component';
export * from './lib/panels/summary-strip.component';
export * from './lib/panels/day-bars.component';
export * from './lib/panels/allocation-grid.component';
export * from './lib/panels/allocation-math';

/** The seam between a draft and the engine. */
export * from './lib/services/pricing-scheduler.service';
export * from './lib/data/entity-names';
export * from './lib/data/orders-queries';

/** Screens. */
export * from './lib/pages/workspace-requests';
export * from './lib/pages/orders/orders-list.page';
export * from './lib/pages/orders/orders-dashboard.page';
export * from './lib/pages/orders/fulfillment.page';
export * from './lib/pages/orders/order-document.page';
export * from './lib/pages/payments/payments-list.page';
export * from './lib/pages/payments/payments-dashboard.page';
export * from './lib/pages/payments/refund.page';
export * from './lib/pages/payments/account-credit.page';
export * from './lib/pages/receivables/overdue.page';
export * from './lib/pages/receivables/billing.page';
export * from './lib/pages/receivables/external-invoicing-queue.page';
export * from './lib/form-panels/external-invoices.panel';
export * from './lib/panels/external-invoice-view';
export * from './lib/pages/receivables/progress.page';
export * from './lib/pages/receivables/customer-ar.page';
export * from './lib/pages/subscriptions/subscriptions.page';
export * from './lib/pages/subscriptions/renewals.page';
export * from './lib/pages/subscriptions/renewals-page.model';
export * from './lib/pages/catalog/products.page';
export * from './lib/pages/catalog/pricing.page';
export * from './lib/pages/orders/return.page';

/** Pluggable compiled Angular dashboard widgets. */
export * from './lib/widgets';

/** MJ Pages / Web Studio Page Widget config drivers. */
export * from './lib/page-widgets';

/** Unified Inbox approval card detail plugin for Order Concessions, Refund Requests, and Access Overrides. */
export * from './lib/notifications/orders-approval-detail.plugin';

/** The information architecture, as data — testable, and injectable for badges. */
export {
    BuildLeftNavSections,
    ORDERS_SUB_PAGES,
    PAYMENTS_SUB_PAGES,
    RECEIVABLES_SUB_PAGES,
    SUBSCRIPTIONS_SUB_PAGES,
    CATALOG_SUB_PAGES,
} from './lib/sections/section-nav.model';
export type { OrdersSubPage, OrdersNavBadges } from './lib/sections/section-nav.model';

/**
 * Bootstrap function called during MJExplorer initialization. The static imports
 * above handle registration; this is the startupExport entry point.
 *
 * The section classes are referenced rather than merely imported: a bundler that
 * sees an unused import is entitled to drop the module, and dropping it would
 * silently un-register the tabs.
 */
export function LoadBizAppsOrdersClient(): void {
    void [OrdersSectionResource, PaymentsSectionResource, ReceivablesSectionResource, SubscriptionsSectionResource, CatalogSectionResource];
    void CLASS_REGISTRATIONS;
    LoadCustomForms();
    LoadOrdersRevenuePipelineWidget();
    LoadOrdersFulfillmentExceptionsWidget();
    LoadOrdersReviewQueueWidget();
    LoadOrdersPaymentsSummaryWidget();
    LoadOrdersExternalInvoicingQueueWidget();
    LoadOrdersRecentOrdersWidget();
    LoadOrdersShippingQueueWidget();
    LoadOrdersCheckoutPageWidgetConfig();
    LoadOrdersApprovalDetailPlugin();
}
