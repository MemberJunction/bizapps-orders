export * from './generated/entity_subclasses';

/**
 * The API surface: one typed `BaseRemotableOperation` base per `MJ: Remote
 * Operations` row, emitted by CodeGen from `metadata/remote-operations/`.
 *
 * Exported from THIS package because it is the app's only browser-safe one — a
 * client imports an operation and calls `.Execute()` without pulling the server
 * engine, which is the whole reason the engine is reached through operations
 * rather than bespoke resolvers.
 *
 * The file also contains unregistered type shells for MJ's own core operations:
 * operations carry no schema, so CodeGen has no core/non-core partition for them
 * and every configured target receives the full set. They are `Manual`, so they
 * emit no `@RegisterClass` and have no runtime effect.
 */
export * from './generated/remote_operations';

/**
 * `OrderStatusBehavior` — the order lifecycle as a table: the legal statuses, the legal MOVES
 * between them, and the predicates every surface asks (is it editable, is it booked, does it count
 * toward the receivable). Pure; no database, no provider. Lives here so the browser enforces the
 * same lifecycle the server does rather than a hand-copied approximation.
 */
export * from './OrderStatusBehavior';
export * from './PartyAffiliationBehavior';
export * from './booked-money';
export * from './order-address-snapshot';
export * from './field-dirty';
export * from './line-quantity';
export * from './line-description';
export * from './attendee-seats';
export * from './bundle-lines';
export * from './order-line-edit-veto';
export * from './order-confirm-veto';
export * from './order-origin';
export * from './order-review';

/**
 * `OrderHeaderEntity` — the shared (client + server) order subclass carrying every rule decidable
 * without the database. `OrderEntityServer` extends it and adds persistence, so a rule written once
 * runs in the browser before a round trip AND on the server for every other caller.
 */
export * from './OrderHeaderEntity';
export * from './OrderLineEntity';
export * from './SubscriptionTermEntity';
export * from './SubscriptionEntity';
export * from './provider-billed';
export * from './ProductPriceEntity';
export * from './ProductEntity';
export * from './OrderLineExtensionCompanion';
export * from './CustomerPaymentMethodEntity';
export * from './PaymentHeaderEntity';
export * from './save-populated-fields';
export * from './InitialPaymentIntentCompanion';
export * from './KeptPartyOrganizationsCompanion';

/**
 * Forces the generated entity subclasses to be loaded. Without an explicit
 * import + call, tree-shaking drops the generated entities because they are not
 * directly referenced. Import and call this from the app bootstrap so the
 * @RegisterClass decorators fire and MJ's class factory can resolve them.
 */
export function LoadGeneratedEntities(): void {
}

/**
 * `PromotionCodesCompanion` — the codes a customer presented, carried with the order.
 *
 * A companion rather than a related-record collection because a code has no child row: the RESULT of
 * applying one is an OrderAdjustment the engine derives, and the browser holds only a string.
 */
export * from './PromotionCodesCompanion';

/**
 * `ResolvePricingDriver` — whether a product prices from metadata alone, or needs a server-side
 * `BasePriceResolver` plugin. The decision a client makes before pricing locally; every uncertain
 * case escalates, because a wrong price on screen is worse than a round trip.
 */
export * from './PricingDriverResolver';

/**
 * The pricing engine — price resolution, promotions, charges and tax.
 *
 * Lives HERE, in the browser-safe package, rather than in the server one. It always could: the walk
 * uses `RunView`, `IMetadataProvider` and `MJGlobal` and nothing else, all of which are
 * network-transparent. It sat in `CoreEntitiesServer` by convention, and that convention was the only
 * thing making a price preview cost a server round trip.
 *
 * ONE implementation, both tiers. That is the whole point and the constraint everything else bends
 * to: the number the screen shows and the number the ledger books come from the same code, so they
 * cannot drift. A second client-side pricing implementation would have been faster to write and would
 * have been wrong within a month.
 */
export * from './pricing/PricingBehavior';
export * from './pricing/PriceResolver';
export * from './pricing/TaxResolver';
export * from './pricing/OrdersEngine';
export * from './pricing/ChargeBehavior';
export * from './pricing/PromotionBehavior';
export * from './pricing/ChargeEngine';
export * from './pricing/PromotionEngine';
export * from './sql-guards';
export * from './pricing/ConcessionBehavior';
export * from './pricing/lineConcessionValue';
export * from './pricing/concessionEscalation';
export * from './pricing/concessionPreview';
export * from './pricing/OrderPricingService';
export * from './pricing/applicability';
export * from './pricing/organizationRevenue';
export * from './pricing/revenueBands';
export * from './pricing/inheritPrices';
export * from './pricing/priceOverride';
export * from './pricing/linePriceContext';
// Access overrides (bizapps-orders#268) — the authorization names and who may request each type.
export * from './accessOverride';
// Running a band alongside existing coverage (bizapps-orders#511) — the authorization and the reason.
export * from './coverage-overlap';
// Reversing booked money (bc-aidp-next-golive#454) — cancel, refund, credit transfer and amount change are finance's.
export * from './order-reversal';
// Refund requests (bc-aidp-next-golive#355) — no one approves their own refund.
export * from './refundRequest';
export * from './permission-messages';
// A payment's date and correcting it (bc-aidp-next-golive#448) — the authorization and the initial payment's day.
export * from './payment-date';
export * from './pricing/linePricePick';

/**
 * `ToISODate` and friends — reading a date cell that may be a string or a `Date` and getting the
 * same calendar day back, on both sides of the wire.
 *
 * `String(cell).slice(0, 10)` yields `'Thu Jul 30'` for a `Date`, which prints on an invoice and
 * compares as less than nothing. Which shape a cell arrives in depends on how it was fetched, so
 * the answer is to stop asking callers to know.
 */
export * from './date-cell';
export * from './displaced-term-start';
// Term ends and stated lengths, shared by confirm and the order screen (golive #338).
export * from './subscription-term-length';
// Whether a subscription line's subscriber already holds its product — the extend-or-new question.
export * from './existing-holding';
// Instalments a moved term leaves behind, refused at confirm and warned on the line (golive #467).
export * from './moved-term-schedule';
export * from './subscription-type';

/**
 * `IsOverdue` / `DaysOverdue` / `OverdueSQL` / `OverdueFilter` — what "overdue" means, stated once.
 *
 * Three surfaces used to re-derive it and only one excluded a VOIDED order, so a voided order with a
 * stale balance appeared on collections lists as money owed. The rule now lives in one module, with
 * its TS and T-SQL halves side by side so drift shows up in a single diff.
 *
 * It reads days, it does not parse them — `ToISODate` above is the one place that interprets a cell.
 */
export * from './overdue';
export * from './configuration-types';
export * from './checkout-questions';
export * from './checkout-attribution';
export * from './checkout-tracking';
export * from './checkout-choices';
export * from './base-entity-augmentation';

/**
 * `CheckBillingLocation` and the ISO country/subdivision lists — the one definition of a valid
 * billing location, read by the checkout widget's pickers and by the server that refuses payment
 * without one.
 */
export * from './billing-location';
// Pure decisions for money arriving on an external rail (Bill.com) — read by Orders.PollExternalPayments.
export * from './ExternalPaymentBehavior.js';
// Setting an external-payment exception aside, and the shared entity that enforces it (golive#449).
export * from './external-payment-set-aside';
export * from './external-reference-links';
export * from './ExternalPaymentEntity';
// Whether the scheduled poll job lets the payment poll record cash — read by the operation, the webhook and the queue page (#583).
export * from './external-payment-poll-job.js';
// What a subscription renews at: the lapsed discount, the annual increase and the successor move (golive #304).
export * from './renewal-price.js';
export * from './renewal-worklist.js';
// Product options (Tier, Size): inheritance walk, pick checks and the Option price source (golive #399).
export * from './product-options.js';
// Writing a line's option picks into its Choices, and the checkout's option picks (golive #399).
export * from './line-option-picks.js';
export * from './checkout-options.js';
// The payment schedule as a person edits it, with the lines each instalment bills (golive #505, #507).
export * from './payment-schedule-draft.js';

// Exact Decimal.js financial math: money allocation, subscription proration, deal valuation, and deferred-revenue bridge.
export * from './financial/decimal-money.js';
export * from './financial/subscription-proration.js';
export * from './financial/deal-valuation-schedule.js';
export * from './financial/deferred-revenue-bridge.js';
