/**
 * BizApps Orders Server Bootstrap
 *
 * Server-side bootstrap package for the BizApps Orders Open App. Ensures the
 * entity subclasses, action subclasses, and GraphQL resolvers are registered
 * with the MJ class factory.
 */

// Import entity and action packages to trigger @RegisterClass decorators
import '@mj-biz-apps/orders-entities';
import '@mj-biz-apps/orders-actions';

// Hand-authored, SERVER-ONLY actions. These live here rather than in @mj-biz-apps/orders-actions
// because they import @mj-biz-apps/orders-core-entities-server — and orders-actions is a `shared`
// package that also ships to MJExplorer, where a server dependency drags Node's `stream` into the
// browser bundle and breaks the build. See packages/Actions/src/index.ts.
import { LoadGenerateInvoiceAction } from './custom/generate-invoice.action.js';
import { LoadOpenPaymentIntentAction } from './custom/open-payment-intent.action.js';
import { LoadSendDocumentAction } from './custom/send-document.action.js';
import { LoadSpawnRenewalsAction } from './custom/spawn-renewals.action.js';
import { LoadEnforcePaymentGatedAccessAction } from './custom/enforce-payment-gated-access.action.js';
import { LoadChargeRenewalsAction } from './custom/charge-renewals.action.js';
import { LoadDispatchOutboundEventsAction } from './custom/dispatch-outbound-events.action.js';
import { LoadSendExternalInvoicesAction } from './custom/send-external-invoices.action.js';
import { LoadPollExternalPaymentsAction } from './custom/poll-external-payments.action.js';
import { LoadApplyAccessOverrideDecisionAction } from './custom/apply-access-override-decision.action.js';
import { LoadApplyRefundRequestDecisionAction } from './custom/apply-refund-request-decision.action.js';
import { LoadDetectOverlappingSubscriptionsAction } from './custom/detect-overlapping-subscriptions.action.js';
import { LoadDetectUnattestedProgressAction } from './custom/detect-unattested-progress.action.js';
import { LoadReconcilePaymentProviderChargesAction } from './custom/reconcile-payment-provider-charges.action.js';
import { LoadCheckPaymentWebhookEndpointsAction } from './custom/check-payment-webhook-endpoints.action.js';
import { LoadCreateProviderSubscriptionsAction } from './custom/create-provider-subscriptions.action.js';
import { LoadSyncProviderSubscriptionsAction } from './custom/sync-provider-subscriptions.action.js';
import { LoadLinkProviderSubscriptionAction } from './custom/link-provider-subscription.action.js';

// Server-side entity subclasses — MUST come after orders-entities so @RegisterClass
// auto-increment gives these higher priority than the generated classes.
import '@mj-biz-apps/orders-core-entities-server';
import {
    LoadCancelSubscriptionOperation,
    LoadAmendArrangementOperation,
    LoadSubscriptionTermEntityServer,
    LoadSubscriptionEntityServer,
    LoadProductPriceEntityServer,
    LoadEnvironmentSecretResolver,
    LoadManualPaymentProvider,
    LoadOrderEntityServer,
    LoadEntitlementGrantEntityServer,
    LoadOrderLineEntityServer,
    LoadPaymentHeaderEntityServer,
    LoadPaymentLineEntityServer,
    LoadRefundPaymentOperation,
    LoadRefundRequestEntityServer,
    LoadRefundRequestOperations,
    LoadApplyAccountCreditOperation,
    LoadPreviewPriceOperation,
    LoadPriceOrderOperation,
    LoadGetOverdueWorklistOperation,
    LoadGetBillingWorklistOperation,
    LoadIssueInstalmentInvoiceOperation,
    LoadReplacePaymentScheduleOperation,
    LoadRecordProgressOperation,
    LoadGetProgressWorklistOperation,
    LoadReplayCheckoutStepOperation,
    LoadDetectUnattestedProgressOperation,
    LoadOrderHeaderPaymentScheduleEntityServer,
    LoadOrderLineProgressMeasurementEntityServer,
    LoadOrderConcessionEntityServer,
    LoadOrderAdjustmentEntityServer,
    InitConcessionApprovalListener,
    LoadGetFulfillmentQueueOperation,
    LoadGetPriorReturnsOperation,
    LoadCheckCoverageOverlapOperation,
    LoadConfirmReadinessOperation,
    LoadExplainProductGLAccountsOperation,
    LoadSubscriptionFamilyRules,
    LoadFulfillOrderLinesOperation,
    LoadCapturePaymentOperation,
    LoadAdvanceOrderStateOperation,
    LoadDefaultPriceResolver,
    LoadPromotionEngine,
    LoadTaxResolver,
    LoadRevenueRecognitionDrivers,
    LoadSpawnRenewalsOperation,
    LoadGetRenewalWorklistOperation,
    LoadSetRenewalSettingsOperation,
    LoadChangeSubscriptionProductOperation,
    LoadDetectOverlappingSubscriptionsOperation,
    LoadReconcilePaymentProviderChargesOperation,
    LoadCreateOrderFromProviderPaymentOperation,
    LoadResolveChargeExceptionOperation,
    LoadEmailDeliveryChannel,
    LoadStoredValuePaymentProvider,
    LoadBillComPaymentProvider,
    LoadBillComInvoiceRail,
    LoadHubSpotPaymentsProvider,
    LoadHubSpotPaymentsRail,
    LoadIssueExternalInvoiceOperation,
    LoadAdoptExternalInvoiceOperation,
    LoadCancelExternalInvoiceOperation,
    LoadGetExternalInvoicingWorklistOperation,
    LoadSendExternalInvoicesOperation,
    LoadPollExternalPaymentsOperation,
    LoadStripeACHPaymentProvider,
    LoadStripePaymentProvider,
    LoadSubscriptionBehavior,
    LoadEntitlementGrantClaimDriver,
    LoadGuestOrderClaimDriver,
    LoadCheckEntitlementOperation,
    LoadListEntitlementsOperation,
    LoadAccessOverrideOperations,
    LoadEntitlementAccessOverrideEntityServer,
    ConfigureRenewalPaymentLinks,
    LoadFedExShippingProvider,
    LoadUPSShippingProvider,
    LoadUSPSShippingProvider,
    LoadDHLExpressShippingProvider,
    LoadEasyPostShippingProvider,
    LoadManualShippingProvider,
    LoadShippingEntityServers,
    LoadShippingOperations,
    LoadStandingOrderEntityServers,
    LoadStandingOrderOperations,
} from '@mj-biz-apps/orders-core-entities-server';
import { RENEWAL_LINK_SECRET_ENV_VAR } from './services/renewal-payment-link.js';
import { LoadShippingAndStandingOrderActions } from './custom/shipping-and-standing-orders.actions.js';

// The unauthenticated webhook route. Registered as a server EXTENSION rather than mounted here,
// because it must be installed before MJServer's auth middleware — see the file for why.
import { LoadPaymentWebhookExtension } from './PaymentWebhookExtension.js';
// The anonymous checkout edge — same pre-auth extension mechanism as the webhook.
import { LoadCheckoutServerExtension } from './CheckoutServerExtension.js';
import { LoadBillComWebhookExtension } from './BillComWebhookExtension.js';
import { LoadShippingWebhookExtension } from './ShippingWebhookExtension.js';

// Import generated GraphQL resolvers
import './generated/generated.js';

// Import generated class registrations manifest
import { CLASS_REGISTRATIONS } from './generated/class-registrations-manifest.js';

// Re-export the manifest for consumers
export { CLASS_REGISTRATIONS } from './generated/class-registrations-manifest.js';
export { PaymentWebhookExtension, LoadPaymentWebhookExtension } from './PaymentWebhookExtension.js';
export { CheckoutServerExtension, LoadCheckoutServerExtension } from './CheckoutServerExtension.js';
export { renderCheckoutPageIslandScript, type CheckoutPageIslandScriptOptions } from './checkout-page-island.js';
export { BillComWebhookExtension, LoadBillComWebhookExtension, HandleBillComWebhook } from './BillComWebhookExtension.js';
export { ShippingWebhookExtension, LoadShippingWebhookExtension } from './ShippingWebhookExtension.js';
export {
    OrdersRetryShipmentLabelsAction,
    OrdersPollShipmentTrackingAction,
    OrdersRunStandingOrdersAction,
    OrdersPauseStandingOrdersForSignalAction,
    LoadShippingAndStandingOrderActions,
} from './custom/shipping-and-standing-orders.actions.js';
export { MJ_SERVER_EXTENSIONS } from './server-extensions-manifest.js';

import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const __dirname = fileURLToPath(new URL('.', import.meta.url));

/**
 * Absolute paths to the resolver files (generated + custom), for use with createMJServer().
 * NOTE the `*Resolver.{js,ts}` suffix for custom resolvers (not `*.{js,ts}`): brace-expansion
 * of `*.{js,ts}` would also match emitted `*.d.ts` files, which ts-node then fails to require.
 */
export const RESOLVER_PATHS = [
    resolve(__dirname, 'generated/generated.{js,ts}'),
    resolve(__dirname, 'resolvers/*Resolver.{js,ts}'),
];

/**
 * Bootstrap function called by DynamicPackageLoader during MJAPI startup.
 * The static imports above handle all registration; this function is the
 * startupExport entry point.
 */
export function LoadBizAppsOrdersServer(): void {
    // The update-card link's signing secret (#289), from the environment and never from the
    // database or the repo. Unset or shorter than 32 characters, no link is signed or accepted.
    ConfigureRenewalPaymentLinks({ Secret: process.env[RENEWAL_LINK_SECRET_ENV_VAR] });
    // Static imports above ensure all classes are registered; these anchor the server-only
    // subclasses against tree-shaking (booking lives in OrderEntityServer.Save).
    LoadOrderEntityServer();
    LoadEntitlementGrantEntityServer(); // records a GrantStatusChanged outbound event with each grant change (#293)
    LoadOrderLineEntityServer();
    LoadPaymentHeaderEntityServer();  // books the cash leg on capture/refund (D18)
    LoadPaymentLineEntityServer();    // the over-application guard
    LoadRefundPaymentOperation();     // the 'Orders.RefundPayment' remote operation (D17)
    LoadRefundRequestOperations();    // 'Orders.RequestRefund' / 'Orders.RecordRefundRequestDecision' / 'Orders.WithdrawRefundRequest' (golive #355)
    LoadRefundRequestEntityServer();  // a refund request is decided only through its approval task
    LoadApplyAccountCreditOperation(); // the 'Orders.ApplyAccountCredit' remote operation (D68)
    LoadPreviewPriceOperation();       // the 'Orders.PreviewPrice' dry run (D69)
    LoadPriceOrderOperation();         // 'Orders.PriceOrder' — what a whole order comes to, persisting nothing
    LoadGetOverdueWorklistOperation(); // 'Orders.GetOverdueWorklist' — overdue is computed, not stored
    LoadGetBillingWorklistOperation(); // 'Orders.GetBillingWorklist' — instalments due with no invoice behind them (AIDP-24)
    LoadIssueInstalmentInvoiceOperation(); // 'Orders.IssueInstalmentInvoice' — freeze the number, stamp InvoicedAt, advance the row
    LoadReplacePaymentScheduleOperation(); // 'Orders.ReplacePaymentSchedule' — set the schedule from a list; invoiced rows kept, tie enforced (golive #290)
    LoadRecordProgressOperation(); // 'Orders.RecordProgress' — one attested POC observation and its catch-up entry (AIDP-26)
    LoadGetProgressWorklistOperation(); // 'Orders.GetProgressWorklist' — open POC lines with their last observation
    LoadReplayCheckoutStepOperation(); // 'Orders.ReplayCheckoutStep' — an operator re-drives one failed post-payment checkout step (#326)
    LoadDetectUnattestedProgressOperation(); // 'Orders.DetectUnattestedProgress' — POC lines left unattested, onto finance's review list (golive #279)
    LoadOrderHeaderPaymentScheduleEntityServer(); // stamps CompanyID; keeps the rollups the database's
    LoadOrderLineProgressMeasurementEntityServer(); // refuses a Posted observation the operation did not write
    LoadOrderConcessionEntityServer();     // values a concession; only a rule-role holder decides one
    LoadOrderAdjustmentEntityServer();     // a recorded discount is neither re-authorized nor deleted by hand (golive #328)
    LoadSubscriptionTermEntityServer();    // a booked term's dates change only through an approved extension
    LoadSubscriptionEntityServer();        // a gateway-billed subscription changes only where the gateway is told
    LoadProductPriceEntityServer();        // refuses a price rule that ties an existing one at write time (D69)
    InitConcessionApprovalListener();      // a decision on a concession's approval task decides that concession (#274)
    LoadGetFulfillmentQueueOperation(); // 'Orders.GetFulfillmentQueue' — so is the shipping backlog
    LoadGetPriorReturnsOperation();   // 'Orders.GetPriorReturns' — the return cap, from the rule the server refuses with
    LoadCheckCoverageOverlapOperation(); // 'Orders.CheckCoverageOverlap' — the band-overlap notice, from the rule confirm refuses with
    LoadConfirmReadinessOperation();     // 'Orders.ConfirmReadiness' — the order form's concession blockers, from the gate confirm refuses with
    LoadExplainProductGLAccountsOperation(); // 'Orders.ExplainProductGLAccounts' — a product's GL accounts per role, from the walk confirm books through (golive#439)
    LoadSubscriptionFamilyRules();       // a product's subscription family must be in the product's company
    LoadFulfillOrderLinesOperation(); // 'Orders.FulfillOrderLines' — flip lines AND close the order, one act
    LoadCapturePaymentOperation(); // 'Orders.CapturePayment' — header + allocations in ONE transaction
    LoadAdvanceOrderStateOperation(); // 'Orders.AdvanceOrderState' — climbs the ladder above Confirmed (D17)
    LoadDefaultPriceResolver();        // the data-driven price resolver the walk falls back to (D69)
    LoadPromotionEngine();             // the promotion qualifier plugin seam (D70)
    LoadTaxResolver();                 // the address -> jurisdiction seam (D72)
    LoadRevenueRecognitionDrivers();   // the three shipped rev-rec drivers (D43)
    LoadSubscriptionBehavior();        // the base subscription rules engine (D45)
    LoadCancelSubscriptionOperation(); // the 'Orders.CancelSubscription' remote operation
    LoadAmendArrangementOperation();   // 'Orders.AmendArrangement' — extend a booked term, previewed and approved
    LoadSpawnRenewalsOperation();      // the 'Orders.SpawnRenewals' remote operation (D55)
    LoadGetRenewalWorklistOperation(); // 'Orders.GetRenewalWorklist' — the Renewals page: what ends in the window, what renewed, what would renew at what
    LoadSetRenewalSettingsOperation(); // 'Orders.SetRenewalSettings' — the Renewals page's bulk auto-renew / increase update: writes subscriptions only, never orders
    LoadChangeSubscriptionProductOperation(); // 'Orders.ChangeSubscriptionProduct' — the Renewals page's "Change product": corrects the subscription, never the booked order or deal
    LoadIssueExternalInvoiceOperation();        // 'Orders.IssueExternalInvoice' — one billing unit → one Bill.com invoice, once (golive #146)
    LoadCancelExternalInvoiceOperation();       // 'Orders.CancelExternalInvoice' — archive an unpaid rail invoice, no ledger event (golive #147)
    LoadAdoptExternalInvoiceOperation();        // 'Orders.AdoptExternalInvoice' — resolve a claimed unit by recording the invoice the rail already holds
    LoadGetExternalInvoicingWorklistOperation(); // 'Orders.GetExternalInvoicingWorklist' — invoiceable and unsent, computed per request
    LoadSendExternalInvoicesOperation();        // 'Orders.SendExternalInvoices' — the sweep the scheduler calls
    LoadPollExternalPaymentsOperation();        // 'Orders.PollExternalPayments' — cleared Bill.com payments, captured once (golive #148)
    LoadDetectOverlappingSubscriptionsOperation(); // 'Orders.DetectOverlappingSubscriptions' — finance exception type 5 (golive #279)
    LoadReconcilePaymentProviderChargesOperation(); // 'Orders.ReconcilePaymentProviderCharges' — gateway charges vs payments (#477)
    LoadCreateOrderFromProviderPaymentOperation(); // 'Orders.CreateOrderFromProviderPayment' — order from an unmatched provider payment (#481)
    LoadResolveChargeExceptionOperation(); // 'Orders.ResolveChargeException' — book a charge-without-payment exception as an order and clear it (#567)
    LoadCheckEntitlementOperation();   // 'Orders.CheckEntitlement' — LXP ask/answer (read contract)
    LoadListEntitlementsOperation();   // 'Orders.ListEntitlements' — the person's library, same evaluator
    LoadAccessOverrideOperations();    // 'Orders.RequestAccessOverride' / 'Orders.RecordAccessOverrideDecision' (#268)
    LoadEntitlementAccessOverrideEntityServer(); // an override is decided only through its approval task

    // Payment drivers (D19/D37). Each is keyed by its PaymentProviderType.Code, and WITHOUT these
    // anchors the @RegisterClass decorators are tree-shaken away — the ClassFactory then falls back to
    // the base driver, which declines every operation. `PaymentProviderResolver` refuses that fallback
    // explicitly rather than letting "nobody registered a driver" read as "the gateway said no".
    LoadStripePaymentProvider();       // cards; stub when the provider row is not live
    LoadStripeACHPaymentProvider();    // US bank debits — settles LATE, so the webhook books the cash
    LoadManualPaymentProvider();       // cheque, wire, cash — no gateway to call
    LoadStoredValuePaymentProvider();  // gift cards and account credit, one driver (D38/D68)
    LoadBillComPaymentProvider();      // Bill.com — the AR rail; refuses every checkout verb (golive #146/#148)
    LoadHubSpotPaymentsProvider();     // HubSpot Payments — read, never charged; refuses every checkout verb (#482)
    LoadEnvironmentSecretResolver();   // the default CredentialsRef -> env lookup; replaceable

    // Actions. Same tree-shaking hazard as the operations above: without the anchor the action row
    // exists in metadata and `ActionEngine` finds nothing registered under its DriverClass.
    LoadGenerateInvoiceAction();       // 'Orders.GenerateInvoice' — an order, rendered (D-INV)
    LoadSendDocumentAction();          // 'Orders.SendDocument' — an order, rendered AND sent (§4.4)
    LoadOpenPaymentIntentAction();     // 'Orders.OpenPaymentIntent' — the FIRST half of a gateway capture (D80)
    LoadSpawnRenewalsAction();         // 'Orders.SpawnRenewals' — the scheduler's way in to the renewal operation
    LoadEnforcePaymentGatedAccessAction(); // 'Orders.EnforcePaymentGatedAccess' — nightly renewal cutoff and restore (#223)
    LoadChargeRenewalsAction();        // 'Orders.ChargeRenewals' — daily charge of renewal cards, with retries (#289)
    LoadDispatchOutboundEventsAction(); // 'Orders.DispatchOutboundEvents' — sends recorded outbound events (#293)
    LoadSendExternalInvoicesAction();  // 'Orders.SendExternalInvoices' — the scheduler's way in to the Bill.com sweep
    LoadPollExternalPaymentsAction();  // 'Orders.PollExternalPayments' — the scheduler's way in to the Bill.com payment poll
    LoadApplyAccessOverrideDecisionAction(); // 'Orders.ApplyAccessOverrideDecision' — the Tasks inbox hook for overrides (#268)
    LoadApplyRefundRequestDecisionAction(); // 'Orders.ApplyRefundRequestDecision' — the Tasks inbox hook for refund requests (golive #355)
    LoadDetectOverlappingSubscriptionsAction(); // 'Orders.DetectOverlappingSubscriptions' — nightly overlap check for finance review (golive #279)
    LoadDetectUnattestedProgressAction(); // 'Orders.DetectUnattestedProgress' — nightly unattested-progress exceptions (golive #279)
    LoadReconcilePaymentProviderChargesAction(); // 'Orders.ReconcilePaymentProviderCharges' — nightly charge reconciliation (#477)
    LoadCheckPaymentWebhookEndpointsAction(); // 'Orders.CheckPaymentWebhookEndpoints' — webhook endpoint drift check (#477)
    LoadCreateProviderSubscriptionsAction(); // 'Orders.CreateProviderSubscriptions' — retry/backfill of gateway-billed subscriptions (option E)
    LoadSyncProviderSubscriptionsAction(); // 'Orders.SyncProviderSubscriptions' — nightly sync of gateway-billed subscriptions (E3/E4/E6)
    LoadLinkProviderSubscriptionAction(); // 'Orders.LinkProviderSubscription' — the checked link of an existing subscription (E3)

    // Delivery channels (§4.4). Same tree-shaking hazard as the payment drivers, and the same
    // deliberately unhelpful failure without the anchor: `DeliveryResolver` refuses the base-class
    // fallback rather than letting "nobody registered a channel" read as "the channel refused to send".
    LoadEmailDeliveryChannel();        // 'Email' — over MJ's communication framework
    LoadBillComInvoiceRail();          // 'BillCom' — the outbound invoice rail over the published connector (golive #146)
    LoadHubSpotPaymentsRail();         // 'HubSpotPayments' — payments a HubSpot portal collected, read by the poll (#482)

    // Identity-claim drivers (guest checkout → account linking). Without these anchors the
    // @RegisterClass decorators are tree-shaken and MJ core's IdentityClaimEngine finds no
    // driver for the DriverClass named in the claim-type metadata — silently.
    LoadGuestOrderClaimDriver();       // 'GuestOrderClaimDriver' — re-parents the order + activates grants on redemption
    LoadEntitlementGrantClaimDriver(); // 'EntitlementGrantClaimDriver' — activates a single grant on redemption

    // Server extensions. Same tree-shaking hazard again: without the anchor the class is absent from
    // the ClassFactory and MJServer's extension loader silently finds nothing for the DriverClass named
    // in mj.config.cjs — so the webhook route is never mounted and no bank debit ever captures.
    LoadPaymentWebhookExtension();     // POST /webhooks/payments/:providerId, mounted before auth
    LoadCheckoutServerExtension();     // GET /checkout/:slug + POST /checkout/{initialize,draft,payment-intent,complete}, mounted before auth
    LoadBillComWebhookExtension();     // POST /webhooks/billcom/:providerId — a verified Bill.com invoice event nudges the payment poll
    LoadShippingWebhookExtension();    // POST /webhooks/shipping/:shippingProviderAccountId — carrier tracking push webhooks

    // Shipping Engine drivers, entity servers, remote operations & actions
    LoadFedExShippingProvider();
    LoadUPSShippingProvider();
    LoadUSPSShippingProvider();
    LoadDHLExpressShippingProvider();
    LoadEasyPostShippingProvider();
    LoadManualShippingProvider();
    LoadShippingEntityServers();
    LoadShippingOperations();

    // Standing Orders entity servers, remote operations & actions
    LoadStandingOrderEntityServers();
    LoadStandingOrderOperations();
    LoadShippingAndStandingOrderActions();
}
