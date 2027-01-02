# @mj-biz-apps/orders-core-entities-server

## 7.3.0

### Minor Changes

- 2b131ae: Adopt MemberJunction 6.2.1 declarative lifecycle policies (`EntityLifecyclePolicyEngine`), document numbering (`DocumentNumberingEngine`), cross-entity edit policies (`CrossEntityPolicyEngine`), and server operation scope tracking (`ServerOperationScopeManager`) for orders and payment headers, and raise the `@memberjunction/*` floor to `^6.2.1`.
- ed11ef2: Omnibus release adding Free Orders (100% giveaway discount GL booking), Shipping Engine (6 tables, MJ: Credentials integration, 6 carrier drivers including FedEx/UPS/USPS v3/DHL Express/EasyPost/Manual, OutboundEvent ShipmentStatusChanged, webhook extension, shipping queue UI), and Standing Orders (Product.EditionNumber, 3 tables with line overrides and 3 mutually exclusive payment modes, linked review Tasks, CRM signal hook, standing order UI). Note: Inventory & COGS accounting is intentionally out of scope and will be added once inventory exists.
- cc858c0: Add nullable `GiftMessage` (`NVARCHAR(1000)`) and `GiftCardSignature` (`NVARCHAR(250)`) columns across `OrderHeader`, `OrderLine`, `StandingOrder`, and `StandingOrderLine` (SQL Server + PostgreSQL parity):

  - Shared L0 `ResolveEffectiveGiftNote(line, header)` and `PropagateStandingOrderGiftNotes(items)` helpers for clean order-level default + per-line override semantics without cross-standing-order leakage on combined runs.
  - Automatic propagation in `Orders.RunStandingOrders` from `StandingOrder` → `OrderHeader` and `StandingOrderLine` → `OrderLine`.
  - HTML-escaped, single-pass `RenderPackingSlipTemplate` and `'Orders: Standard Packing Slip'` template support for order-level gift notes and per-line gift note overrides.
  - Angular UI controls on Order Header (Details tab), Order Line Details panel, Standing Order (Overview tab), and Standing Order Line inline override drawer.

- 594904f: Scrub internal host, company, personal, and tracking references from comments, documentation, tests, mockups, changelogs, and metadata descriptions (`minor` required by the metadata changeset guard for scrubbed `metadata/` descriptions).
- 03ca5d4: Restrict Party Customer Roster and Overlapping Subscriptions to Developer and Integration so users with company-filtered access cannot read other companies' orders or subscriptions. The overlap review now reads entity views on SQL Server and PostgreSQL under database row-level security.
- f3ac363: Wave 4 Unified Inbox notifications integration for BizApps Orders:
  - Enriched `Payment Needs Review` metadata (`DefaultPriority: "High"`, `DefaultNeedsAction: true`, `WrapInBrandKit: true`) and updated `PaymentReviewNotification` to pass forward-compatible Edge 10 fields (`priority`, `needsAction`, `sourceApplicationId`, `resourceEntityName`).
  - Added `Orders: Approval Outcome` notification type metadata and wired requester-only delivery when an Order Concession, Refund Request, or Entitlement Access Override approval is approved or rejected (zero approver duplication; self-decisions skipped).
  - Registered `OrdersApprovalDetailPlugin` in `@mj-biz-apps/orders-ng` against the `BaseTaskApprovalDetailPlugin` `StampClassName` anchor for Order Concessions, Refund Requests, and Entitlement Access Overrides with synchronous `BuildSummary` and `RunView`-backed `LoadEnrichedSummary`.

### Patch Changes

- ea7f8ac: Align `OrdersNotificationPriority` with `MJUserNotificationEntity['Priority']` (`'Low' | 'Normal' | 'High'`) so `ExtendedSendNotificationParams` compiles cleanly against MJ `next`.
- f56d2a2: Consolidated security hardening from reviews #770, #955, and #998:

  - `Orders.CapturePayment` now requires the `orders:payments:write` API scope (previously `orders:write`), matching `Orders.ApplyAccountCredit`.
  - `CapturePaymentOperation` rejects `IdempotencyKey` values longer than 200 characters (`IdempotencyKeyTooLong`) before querying or writing so database truncation cannot cause cross-caller collisions.
  - `MJCheckoutWidgetComponent` now generates fallback checkout session keys exclusively from `crypto.randomUUID()` / `crypto.getRandomValues()` (failing closed rather than falling back to `Math.random`), and `CheckoutSessionService.InitializeSession` refuses keys shorter than 20 characters.
  - `EscapeText` now delegates to `EscapeSQLString` (stripping null bytes at all server call sites); `OrderEntityServer` validates `ChargeTypeID` and `FromPersonID` with `RequireUUIDs`/`RequireUUID`; LIKE metacharacters (`[`, `%`, `_`) are escaped in `PaymentWebhookHandler`, `ProviderRenewalBooking`, and Angular's `orders-queries` `likeText`; remaining inline `.replace(/'/g, "''")` sites in Angular (`order-lines-editor`, `party-order-stats`, `orders-queries`) now use `EscapeSQLString`.
  - `decomposition-ladder` renders `row.Why` as plain text (`{{ row.Why }}`) instead of `[innerHTML]`.

- Updated dependencies [2b131ae]
- Updated dependencies [ed11ef2]
- Updated dependencies [cc858c0]
- Updated dependencies [594904f]
- Updated dependencies [f56d2a2]
  - @mj-biz-apps/orders-entities@7.3.0

## 7.2.0

### Minor Changes

- 83ce1eb: Event registration checkout widget improvements:

  - Allow 100% comp promotion codes (where `totalGross <= 0`) to complete checkout without requiring Stripe card entry while keeping the Stripe Element mounted.
  - Add configurable `unitLabel` (defaulting to `Attendee` for Event Order Lines) and `allowDifferentBuyer` so a billing contact can register on behalf of attendees with separate payer and attendee `Person` records.
  - Wire `ProductTypeConfiguration.fieldOverrides` (`hidden`, `label`, `placeholder`, `required`, `options`, `order`) into checkout auto-discovery and write allowlisting, and preserve auto-discovered `company`/`title` values onto `EventOrderLine.BadgeCompany`/`BadgeTitle`.

- 6bdad5b: Adds additive schema columns and server behavior supporting subscription cancel-at-period-end, renewal payment schedule retention, and expected payment dates on orders and installments:
  - Adds `Subscription.CancelAtPeriodEnd`, `CancelNoticeDate`, and `CancelNoticeReason`, and excludes subscriptions marked `CancelAtPeriodEnd` from automated and manual renewal spawning.
  - Adds `Subscription.RetainPaymentScheduleOnRenewal` and `OrderCompanyPolicy.DefaultRetainPaymentScheduleOnRenewal`, defaulting new subscriptions from company policy.
  - Adds `ExpectedPaymentDate`, `ExpectedPaymentSource`, and `ExpectedPaymentNote` on `OrderHeader` and `OrderHeaderPaymentSchedule`, clearing them automatically on payment capture when the remaining balance reaches zero.
  - Repairs PostgreSQL migration `V202612271200__v7.3.x__FPNA_Phase1_Renewal_And_Expected_Payment_Fields.pg.sql` (`spCreate*` `RETURNING "ID" INTO` syntax, lowercase `__mj_bizappsorders` view-recreation schema lookups, and nested `DO $$` view grant blocks).
- 33a9148: Send and print one invoice row per allocated order line when an installment has `InstalmentLineAllocation` rows. Rows are ordered by `OrderLine.LineNumber` ascending at quantity 1 and each allocation's gross amount, tying to the installment total. Adds optional `InstalmentLineAllocation.InvoiceText` (editable in the payment schedule editor and carried through `Orders.ReplacePaymentSchedule`) with fallback chain `allocation.InvoiceText` → `orderLine.InvoiceText` → product name (with service period); the installment's own `InvoiceText` is sent as the invoice-level `Memo` when itemized. Unallocated installments keep their existing single-row behavior.

### Patch Changes

- 9b76ddc: Deleting an order line on its own now deletes the rows that point at it first, in one transaction, so it no longer fails on `FK_OrderLineDimension_OrderLine`. Every delete of a draft line (on its own, removed from its order, or with its order) also takes the buyer's choices (`FK_OrderLineChoice_OrderLine`), which checkout and renewal drafts write, and a bundle line deleted on its own takes its component lines first (`FK_OrderLine_ParentOrderLine`). Deleting an order from the Orders form now sends one delete for the order: the server deletes its lines, adjustments, charges and checkout answers with it, all or none, instead of the browser deleting each child separately. A line on a booked order is refused before anything is touched. The order-line and order-confirm edit checks now receive the provider the edit runs on (`Provider`), so a check registered by another app can read inside the caller's transaction instead of blocking on it.
- b5b7302: Request and decide concessions directly from the order form without selecting line GUIDs:

  - Adds a "Request concession" action beside each line-level concession blocker under "Before this can be confirmed", opening a pre-filled dialog that shows the line summary, delivery form, computed value, and whether the user's authority covers it, who must approve it, or that nobody else could, before saving.
  - Shows a compact Concessions list directly on the order form with status, approver details, Approve / Decline buttons for the people who decide each one (the escalated approver when `ConcessionSelfApprovalEscalation` applies), and Withdraw for the requester, an approved one included while the order is a draft or quote, after a confirmation. Says so when the list cannot be read.
  - Replaces the raw GUID `OrderLineID` field on the Order Concessions form with a human-readable line dropdown limited to the chosen order's lines.
  - Withdraws a Pending or Approved Price or Scope concession (and closes its open tasks) when an edit to an unconfirmed order line or a new manual discount leaves the line giving away more or less than the concession's value, in a different form, or nothing at all. The concession and the closed task say why. Confirming an order never withdraws one, and a read that fails refuses the save instead.

- b51885b: Add exact `Decimal.js` financial calculation engines and the Order → Deferred-Revenue schedule bridge:

  - **`decimal-money.ts`**: `MoneyDecimal` (40-digit fixed precision), `allocateExactMoney` / `allocateExactMoneyDecimal` (largest-remainder penny-conserving allocation for positive and negative totals), exact rounding/sum/subtraction helpers, and UTC leap-year-aware calendar day counting (`countUtcDaysInclusive`, `countUtcDaysHalfOpen`, `addUtcDays`, `addUtcMonths`, `countUtcMonthSpan`).
  - **`subscription-proration.ts`**: `calculateSubscriptionProration` supporting `'daily-actual'` (leap-year Feb 29 aware), `'daily-365'`, and `'monthly-equal'` conventions across mid-term upgrades, downgrades, cancellations (with optional minimum-retained days/amount and cancellation fees), seat/quantity changes, and penny-conserving multi-line bundle allocation.
  - **`deal-valuation-schedule.ts`**: `buildExactInstallmentSchedule` (supporting `'Monthly' | 'Quarterly' | 'SemiAnnual' | 'Annual' | 'Custom'` cadences, custom weights, upfront deposits, and `ScheduleRowDraft` compatibility), exact ACT/365F `calculateDealXnpv` and hybrid Newton-Raphson + Brent `calculateDealXirr`, and `compareUpfrontVsInstallments` (including exact break-even upfront discount %, implied financing APR, and effective discount yield).
  - **`deferred-revenue-bridge.ts` & `DeferredRevenueBridge.ts`**: `buildOrderDeferredRevenueBridge` producing penny-balanced Accounting ASC 606 Deferred Revenue release JE drafts, FP&A cash-flow forecast lines, and deferred-revenue roll-forwards, plus server-side `VerifyRevRecScheduleExact`, `BuildBridgeFromRevRecSchedule`, and `BuildOrderBridgeFromLines` adapters aligned with `RevenueRecognition.ts` and `PaymentScheduleBehavior.ts`.

- d443769: External-rail gateways (`DefaultBillComGateway`, `DefaultHubSpotPaymentsGateway`, and `ConnectorForCompanyIntegration`) now elevate to the server's system user (`UserCache.Instance.GetSystemUser()`) when reading `MJ: Company Integrations`, `MJ: Integrations`, and `MJ: Credentials` and when invoking external connectors. Non-admin Finance users who intentionally lack Read permission on `MJ: Credentials` can now run "Check for payments" (`Orders.PollExternalPayments`) and external invoicing operations (`Orders.IssueExternalInvoice`, `Orders.SendExternalInvoices`, `Orders.CancelExternalInvoice`, `Orders.AdoptExternalInvoice`) from the UI without exposing integration secrets. Before touching the rail (including in preview mode), each operation verifies that the signed-in caller holds the Orders entity write permissions it will exercise (`External Invoices` Update for Cancel/Adopt, `External Invoices` Create/Update + `External Customers` Create for Issue/Send, `External Payments` Create/Update for Poll), failing closed so read-only callers can never trigger external connector calls. All Orders domain reads and writes continue to run as the signed-in caller.
- 304d4d5: Allow combining a picked revenue band with a negotiated price override when the bill-to organization has no revenue on record. The band stays on `ProductPriceID` as the list-price baseline so confirm can evaluate the override through the normal concession and review checks, and lines already saved with a typed price and no band prompt for a band on the order screen. Switching to another band keeps the negotiated price and its reason, and the picker's first row puts the line back on the band's price. A subscription sold at a price typed against a picked band renews, with the band's price as its prior list price. The picker always shows what the line is charged, including after the buyer's revenue becomes known or the band is repriced, and its band prompt says whether picking a band keeps or replaces the price.
- Updated dependencies [c811856]
- Updated dependencies [83ce1eb]
- Updated dependencies [361312d]
- Updated dependencies [6bdad5b]
- Updated dependencies [33a9148]
- Updated dependencies [9b76ddc]
- Updated dependencies [b5b7302]
- Updated dependencies [b51885b]
- Updated dependencies [a8c2e55]
- Updated dependencies [0f5d54b]
- Updated dependencies [304d4d5]
  - @mj-biz-apps/orders-entities@7.2.0

## 7.1.0

### Patch Changes

- Updated dependencies [ea4d3a3]
- Updated dependencies [ab99352]
  - @mj-biz-apps/orders-entities@7.1.0

## 7.0.0

### Major Changes

- 27e892b: Release BizApps Orders `v7.0.0` on the MemberJunction `6.3` release line (`>=6.3.0-edge.4 <6.4.0`) with `@mj-biz-apps/common-*`, `@mj-biz-apps/tasks-*`, and `@mj-biz-apps/accounting-*` `>=7.0.0 <8.0.0`, full PostgreSQL 17 migration parity, Refund Requests, Record Access / RLS policies, pluggable dashboard widgets, and Chief of Staff skill metadata.

### Minor Changes

- 0ac8322: No one approves their own refund. While the RefundApprovalThreshold setting is set, a refund is requested on its payment with an amount and a reason, approved through a Tasks approval by someone other than the requester, then issued by the requester for exactly the approved amount. New RefundRequest table, the Orders.RequestRefund, Orders.RecordRefundRequestDecision and Orders.WithdrawRefundRequest operations, the ORDERS_REFUND_APPROVAL task type with its hook action, and a Refund Requests panel on the payment form. Orders.RefundPayment now refuses without an approved request instead of letting the person issuing a refund approve it.
- f5c3a07: The confirm gate judges an order as a whole on price. A line priced below its engine price is no longer a concession when the order's lines priced above a positive engine price make up for it, as when an upgrade is split into the existing plan and an upsell line. A product sold at a negotiated price lists at 0 and makes up for nothing. `Orders.ConfirmReadiness` returns the new `ConcessionNotes`, and the order form lists them under "When this is confirmed". Discounts, held manual discounts and products given away are still counted, a line whose Price or Scope concession was rejected is not netted, a netted line counts at its stated price in the concession share's catalog total, and booking raises no price-below-engine exception for a netted line.
- 588b413: A new sale's payment timing needs approval before confirm: a delayed service start, an instalment due after the service starts, or payment terms other than due on receipt. The rep records a `Timing` concession, decided by the active `PaymentTiming` sales rule's role; with no such rule the check is off. New Orders setting `DelayedStartToleranceDays`; migration adds `OrderConcession.TimingFacts`, the `Timing` delivery form and the `PaymentTiming` rule type.
- fbea264: One person may no longer both record and replace progress on the same order. `Orders.RecordProgress` refuses a supersede from a user who signed an ordinary posted observation on any line of the order, and an ordinary observation from a user who signed a replacement there. `Orders.GetProgressWorklist` returns the reason per row (`RecordBlockedReason`, `SupersedeBlockedReason`), and the progress page hides Replace and disables posting with that reason shown. The worklist output type is a metadata change, so this is a minor.
- 0467baa: A booked order's invoice is marked revised when a free extension, a moved or shortened term, or new payment terms is approved: it keeps its number, gains a "Revised" date and a section listing each change, and says the amount due has not changed. The `invoice-standard` template shows it (metadata). Accounting's acknowledgment task for such an approval says to send the revised invoice when the original already went out through the invoicing rail, naming what was sent.

### Patch Changes

- 89aabea: Upgrade `OrdersEngine` with impersonation-safe `ProviderToUse` routing, client-side user-change cache eviction, explicit `CacheLocal: true` reference metadata flags, and O(1) indexed caches for `Payment Providers`, `Price Lists`, `Price Tiers`, `Promotion Types`, `Order Company Policies`, `Subscription Families`, `Product Bundle Items`, and `Dimension Defaults`. Collapse unbatched `RunView` waterfalls across Angular form panels, pages, data queries, pricing resolvers, and server worklist operations into `OrdersEngine` reads and single-request `rv.RunViews([...])` batches.
- Updated dependencies [9f1c1de]
- Updated dependencies [89aabea]
- Updated dependencies [3ea2a82]
- Updated dependencies [0ac8322]
- Updated dependencies [f5c3a07]
- Updated dependencies [5399272]
- Updated dependencies [27e892b]
- Updated dependencies [588b413]
- Updated dependencies [fbea264]
- Updated dependencies [8d9092d]
  - @mj-biz-apps/orders-entities@7.0.0

## 5.57.0

### Minor Changes

- 3b3dd56: A payment provider's invoice reference on an order now links to the invoice in the provider's own site, in a new tab. The address comes from an Orders application setting per provider type, named from the type's code: `BillComInvoiceUrlPattern` ships as `https://app02.us.bill.com/neo/invoice/{ref}`. A provider type with no setting, or an empty one, shows the reference as plain text, and so does a provider row that is not in live mode. The invoice-ready task and webhook carry the same address (`ExternalInvoiceUrl`). `BillComPaymentUrlPattern` (`https://app02.us.bill.com/neo/advanced-payments-in/{ref}`) does the same for a payment's reference in the external invoicing queue. The order form's External invoicing section also shows the bill-to party's customer in the provider, and a payment's side panel its customer reference, both linked through `BillComCustomerUrlPattern` (`https://app02.us.bill.com/neo/frame/customers/{ref}`).

### Patch Changes

- 4c78687: An invoice sent through a rail is dated the business day its unit was issued on. The date was read from the issue time's UTC day, so a unit issued in the business evening went out dated the next day, a day after its billing entry.
- Updated dependencies [3b3dd56]
- Updated dependencies [832d8e3]
- Updated dependencies [ffdb489]
- Updated dependencies [dda9b23]
  - @mj-biz-apps/orders-entities@5.57.0

## 5.56.0

### Minor Changes

- d01b471: Payment schedule editor: fix it failing to open, and rework it after first use in a host.

  - **Fix:** the editor could not open for any order ("Invalid ExtraFilter: subquery must use an entity base view"). Its read sent the API two filters whose subqueries named tables; it now reads the installments and lines first and the rows that hang off them by ID.
  - **Fix:** an order billed by installment showed no Accounts Receivable on its Accounting tab. The tab now includes the billing entries posted on the order's installments.
  - **Fix:** a new order's Payment tab stayed on "Loading payment schedule…" until the page was reloaded, and the schedule editor kept the old line totals after the order was saved.
  - **Fix:** Confirm, Void and Reopen stay on the order toolbar when a read fails while the form loads; before, a failed read of the lines removed all three with no message. The form now says the order did not load completely, offers "Try again", and holds Confirm until it has.
  - **Editor:** redesigned as a grid with a per-installment panel for the line split, internal note and invoice text; one "Fix before saving" list with the fix offered beside each item; percent of line always restated from the amount; amounts update as they are typed.
  - **Order form:** a payment schedule that does not add up to the order is listed under "Before this can be confirmed" and disables Confirm, as does a line that needs a revenue band (one sentence naming the line, in place of two differently worded messages).
  - **Behavior change:** an order line's `Description` is an internal note and is no longer printed on the invoice document or sent on the invoicing rail line. `InvoiceText` is the wording the customer reads. The line's Invoice text box is locked when the order has more than one installment, where each installment carries its own.
  - **Accounting tab:** a Net column; an Entries view whose rows expand to show each entry's lines and whose columns sort; plainer labels.
  - **Money and dates on the order form:** money boxes show and accept `$12,500.00`; read-only dates print mm/dd/yyyy.
  - **Wording:** user-facing messages spell "installment" with two l's. Names in code, entity names and operation keys are unchanged.

### Patch Changes

- Updated dependencies [d01b471]
  - @mj-biz-apps/orders-entities@5.56.0

## 5.55.0

### Minor Changes

- d392585: An instalment can be tied to specific order lines. `Orders.ReplacePaymentSchedule` takes line allocations on each row (a dollar amount, or a percent of the line), and an allocated instalment bills exactly those lines; the others share what is left, as before. The split between product companies, the billing entry and how a payment on an instalment is applied all follow the allocation, where they used to assume every instalment bills every line pro rata. Adds the `InstalmentLineAllocation` table and a payment schedule editor on the order form. On a draft or quoted order a schedule that does not yet add up to the lines is saved with a warning and refused at confirm. A partial return or amount change is refused while an uninvoiced instalment is allocated; clear the allocations, record the change, and re-enter them. Adds `InvoiceText` to an instalment: when filled, the instalment's invoice prints it exactly, in place of "Installment 2 of 4", on our document and on the line sent to the external invoicing rail; when empty the standard wording prints. `Description` stays an internal note. Adds `InvoiceText` to an order line as well, for an order billed as a whole: when filled, the line's invoice row prints it exactly, in place of the product name, SKU, description and service period, on our document (`invoice-standard` template) and on the line sent to the rail.

### Patch Changes

- Updated dependencies [d392585]
- Updated dependencies [49364e2]
  - @mj-biz-apps/orders-entities@5.55.0

## 5.54.0

### Minor Changes

- 7e0be9a: Delegate `OrderLine` extension provisioning (`CheckoutSessionService`, `OrderHeaderEntity.SplitLineIntoSeats`, `OrderLineExtensionCompanion`, and `order-lines-editor.component`) to declarative zero-argument `EnsureISAChild()` rather than duplicating `ProductType.OrderLineExtensionEntity` lookups across tiers, avoid creating empty `EventOrderLine` rows on general-admission checkout lines with no unit payload, and clear `BaseEntity.ClearSubtypeLookupCache()` when `Product.ProductTypeID` or `ProductType` extension mappings change.

### Patch Changes

- Updated dependencies [7e0be9a]
- Updated dependencies [49f81db]
- Updated dependencies [a02554a]
- Updated dependencies [7bb746d]
  - @mj-biz-apps/orders-entities@5.54.0

## 5.53.0

### Patch Changes

- 5935635: The share-of-order concession limit (`MaxConcessionPctOfContract`) measures an order's concessions against the order at its catalog prices, before any discount, instead of against its total after discounts. A 10% discount on every line now reads as 10%, not 11.1%, so a rep with 10% authority can approve it. Recording a concession, deciding it and the confirm gate all use the new `OrderCatalogTotal`; `OrderConcession.OrderNetTotal` still stores the net total.
- 5fb6170: Receivables screens: the billing worklist lists only confirmed orders' instalments and disables Issue invoice otherwise; Account credits re-reads its credits when shown again or when a selected row is missing from them; the external payment poll holds a payment that would pay more than an order or instalment still owes, instead of capturing it twice.
- 71b84b9: Every renewal order is due the day before its new term starts, the last day of the expiring term. That holds for a draft placed from the Renewals page, for a renewal placed confirmed from the page and for one the nightly pass places, on the order and on a confirmed renewal's schedule row; the payment terms are recorded but no longer move the date. A subscription with a renewal card is still due on the term start, when the card is charged: on its confirmed renewal's schedule row, and on its draft's order. A renewal draft also arrives with payment terms and a bill-to person. The terms are the customer's own, else the terms of the order being renewed, else the selling company's default. The bill-to person is the subscription's beneficiary, else the person the order being renewed was billed to. Where the prior order names no person or terms, none are invented. A renewal placed confirmed is invoiced in that confirm whatever its due date, so one a person confirms from the Renewals page months before its lead window opens is not left confirmed with no invoice.
- Updated dependencies [5935635]
- Updated dependencies [301e0d3]
- Updated dependencies [6e3da0f]
  - @mj-biz-apps/orders-entities@5.53.0

## 5.52.0

### Patch Changes

- f1ba3a8: Accounting ranges accept 1.x (`>=0.24.0 <2.0.0`), here and in `mj-app.json`. Accounting's first release from the `lts/6.2` line is 1.0.0, so a `<1.0.0` bound would keep a host on that line from installing it with orders.
- 3791a27: Peer ranges on other BizApps packages now have an upper bound at the next major (accounting `<1.0.0`, tasks `<2.0.0`, common `<6.0.0`), matching `mj-app.json`. An open `>=` range would let a host pair this release with another app's next major, which belongs to a different release line.
  - @mj-biz-apps/orders-entities@5.52.0

## 5.51.0

### Minor Changes

- 3caa683: Confirm no longer moves a subscription line to the next term without anyone deciding it. A direct order is refused while a line for a product its subscriber already holds has not chosen between renewing that subscription and "Create new subscription" (checkout and provider-payment orders keep the subscription type's rule). When a line's stated start does move to the next term, confirm refuses the order if its payment schedule still falls due before that term starts, naming the line, both periods and the instalments, instead of invoicing them early. The order line card warns about those instalments as soon as the renew choice is made, testing every moved line against the gross of the lines on screen. `orders-entities` exports `FindInstalmentsBeforeMovedTerms`, `DescribeInstalmentsBeforeMovedTerm`, `ExplainInstalmentsBeforeMovedTerms` and `ExplainUnansweredHeldLines`.
- aacb117: Renewals: a prior line longer than the renewal term renews at the term's share of its price, typed or engine-priced, and a shorter one renews unscaled with a review note; Spawn Renewals reports both. Revenue bands: an unpicked band on one line no longer unprices the rest of the order on screen, Confirm accepts a band picked on the line, and bands are listed by lower edge.
- dab3dc1: Go-live fixes: a Confirmed order header, and a company's last schedule row on one, refuse DELETE (51019, 51020); the confirmation stamp is server-owned and put back if booking rolls back; a $0 line on a booked order keeps its money; Bill.com finds an existing customer by account number, creates one only when allowed, and tells finance when an invoice is ready; per-order "Check for payments now"; the payment webhook writes on its own provider; a settled checkout intent is not moved back; approval roles, permissions and the Senior Finance (AR) override grant; and smaller concession, review-task, renewal and pricing fixes.
- c5d9e02: A rep's share limit can rise with the order's product mix. The new `SalesAuthorityMixTier` table holds tiers on a Sales Authority: on an order whose lines span at least `MinProductTypes` distinct product types, the authority's `MaxConcessionPctOfContract` is raised to the tier's value, for example 10% with two product types and 15% with three. A product type is the product family. Bundle components and reversals are not counted. The limit is applied when a concession is recorded and again at confirm, so removing a product type after an approval on the rep's own authority holds the confirm until that concession is withdrawn and recorded again. Authorities with no tiers behave as before. New migration `V202611170400__v5.51.x__SalesAuthority_MixTiers.sql`.

### Patch Changes

- 35d4f3c: Applying an account credit no longer posts through the Cash account. A credit spent on another order moves a receivable and no money, so its entries now sit on Accounts Receivable: within one company's books nothing is posted, and across companies only the receivable and intercompany lines are. Entries that remain are described as "Credit applied" and "Credit spent" instead of "Payment" and "Refund". Cash, gift card and every other tender post as before.
- 645dfa3: Checkout element: `capture-cookies` attribute, the embedding page URL and its referrer host, kept on the checkout session as `MetadataJSON.Tracking` for outbound consumers. The page URL keeps only its origin, path and tracking parameters (`utm_*` and ad click ids).
- f93cf40: Issuing an instalment invoice no longer fails on an order whose lines another app has frozen. When an order's deal is closed, Sales refuses edits to the order's lines. Issuing an instalment advances `BilledToDate` on each line it bills, and that write was treated as an edit, so the order could not be confirmed while an instalment was already due ("This deal is closed. Set the status back to Open before changing what was sold.") and a later instalment could not be invoiced either. The write is now marked as Orders' own bookkeeping, like the journal entry stamp and the fulfilment writes. The same applies to the two other writes of a line's running totals: recording progress (`RecognizedToDate`) and an amount change's credit memo (`BilledToDate`).
- 546f9be: An order save that deleted removed lines now clears them from the order's line collection once it commits. Before, the removal stayed pending: every later save of the same object took the full line walk, and confirming an order whose lines were built in code rather than loaded failed with "cannot load over unsaved changes" (#1045).
- 9a4efdd: Permission refusals no longer show authorization names, setting keys or rule types. Each one says what the person cannot do and who can; when an authorization is not installed, its name and the fix go to the server log. Messages that send a person to Finance or an administrator now ask politely ("Please request this from Finance.", "Please contact your administrator.").
- Updated dependencies [05d15e9]
- Updated dependencies [645dfa3]
- Updated dependencies [3caa683]
- Updated dependencies [aacb117]
- Updated dependencies [dab3dc1]
- Updated dependencies [b416a08]
- Updated dependencies [5162834]
- Updated dependencies [9a4efdd]
- Updated dependencies [c5d9e02]
  - @mj-biz-apps/orders-entities@5.51.0

## 5.50.2

### Patch Changes

- Updated dependencies [543e594]
  - @mj-biz-apps/orders-entities@5.50.2

## 5.50.1

### Patch Changes

- c8eedb2: A renewal takes its annual increase when the expiring term is not the first term its order line bought. The anniversary test now measures from the start of the earliest term that line bought, where its price began, instead of from the expiring term's start. A 13-month line booked as a year and a remainder, or an annual line with a one-day last term, used to renew flat because the last term already started on the anniversary. A line that bought one term renews as before: annual on every renewal, quarterly and monthly once a year.
- Updated dependencies [c8eedb2]
  - @mj-biz-apps/orders-entities@5.50.1

## 5.50.0

### Minor Changes

- f950cc2: A concession is withdrawn by setting its Status to `Withdrawn`, and stays on the order as a record. `OrderConcession` gains `WithdrawnByUserID` and `WithdrawnAt`, set exactly when it is Withdrawn; a concession withdrawn after approval keeps its approver and decision date. A Pending concession can be withdrawn, and so can an Approved one while its order is not confirmed and it names no booked term. Its requester may withdraw it without Update permission on Order Concessions, so a role with Create and Read only can replace one; anyone else needs Update. Withdrawing closes the concession's open tasks. A Withdrawn concession counts toward nothing: not the order's concession share, not the confirm gate, not the order's totals. Withdrawn is final. Deleting a concession works as before.

### Patch Changes

- Updated dependencies [f950cc2]
  - @mj-biz-apps/orders-entities@5.50.0

## 5.49.0

### Minor Changes

- d5579c3: A Subscriptions tab with a Renewals page. Every subscription whose coverage ends inside a chosen window (30 days to 12 months ahead, plus terms that ended in the last 30 days without renewing), soonest first, with the customer, account, company, product, start and end dates, status, the auto-renew switch, the order that bought the current term and its price, and the renewal: the renewal order where one exists (number, date, status, price, booked or still a draft), otherwise the price a renewal would be placed at and the day the nightly pass will place it. Tick rows and create their renewal orders: the page previews through the renewal pass, shows what will be placed and skipped, and asks whether to leave the orders as drafts (the default) or confirmed and invoiced at once. It warns when a sibling from the same original order was left out.

  "Change product" corrects the product on the ticked subscriptions through the new `Orders.ChangeSubscriptionProduct` (the subscription is what the customer has now; booked orders and deals keep what was sold; a different subscription type is refused unless the dialog's "also move" is ticked). The next renewal carries the corrected product at the current price plus increase. A subscription with a renewal order pending is refused, naming the order, since confirming that order would move the subscription back onto its line's product; the dialog says so before the save.

  `Orders.SpawnRenewals` now places ONE renewal order per customer per renewal date: subscriptions with the same selling company, holder and beneficiary, expiring term end, placement and renewal card go on one order with a line each (`RenewalGroupKey`), inside one transaction; a group whose order fails is retried one member at a time, so one subscription that cannot be booked holds back only itself. A product added mid-term joins only when co-terminated; a line carrying promotion codes renews alone. `MaxCount` and `Placed` count orders; each candidate reports its `OrderGroup`. The scheduled pass produces fewer, combined orders for customers who bought several products together. Company and Product dropdowns (`mjo-multi-select`, new) narrow the list to what is in the window, with counts; the increase sits under every renewal price (projected, or actual against the current price once placed); and Export downloads the rows shown as Excel or CSV in one click through MJ's export service. Every row can be ticked: "Create renewal orders" acts on the ticked rows that can renew, "Auto-renew" turns the switch on or off for all of them, and "Update increase %" sets `RenewalIncreasePercent`, both through the new `Orders.SetRenewalSettings`, which writes subscriptions only and never an order (the dialog warns when a chosen subscription has a renewal draft pending, which keeps its price). A term with auto-renew off that has already ended shows as "Ended" (new `RenewalWorklistState`), not "Will end". The side panel shows each subscription's own rate or what it inherits, with the same dialog for one. Dates on the page are MM/DD/YYYY (`FormatDate` gains a `Numeric` option).

  A new subscription with no rate of its own takes the negotiated annual increase from the contract behind its birth order (`SubscriptionEntityServer` on create, through order line → order → deal → contract; `ContractIncrease.ts`). The lookup is optional: nothing happens on a host without the Sales and Contracts apps, and a failed lookup is logged and never blocks a confirm.

  New read-only operation `Orders.GetRenewalWorklist`. `Orders.SpawnRenewals` takes `SubscriptionIDs` (place renewals for the subscriptions a person chose, whatever the lead window or the switch say, with every ineligible choice reported) and `PlaceAs` (`Confirmed` or `Draft`); its pricing moved to a shared `RenewalPricer` so the page's projection and the pass's order are one figure. The scheduled pass itself is unchanged. The subscription register moved from the Receivables rail to the new tab, and `mjo-worklist-table` gained row ticking (`Selectable`, `SelectedKeys`, `SelectionChanged`).

  The Orders application's `DefaultNavItems` gain the Subscriptions tab (`metadata/applications/.orders-application.json`); like every metadata change this reaches a host through the release's metadata sync migration, not through this package alone.

### Patch Changes

- Updated dependencies [b3089be]
- Updated dependencies [d5579c3]
  - @mj-biz-apps/orders-entities@5.49.0

## 5.48.0

### Patch Changes

- Updated dependencies [c2060b4]
- Updated dependencies [f6c0da6]
  - @mj-biz-apps/orders-entities@5.48.0

## 5.47.1

### Patch Changes

- Updated dependencies [d790722]
  - @mj-biz-apps/orders-entities@5.47.1

## 5.47.0

### Patch Changes

- c0ea095: Revenue-band pricing can be set up and maintained from the product's Pricing panel, and two bands with
  disjoint revenue ranges no longer collide (#1004).

  - **Band editor.** The Pricing panel gains a "Revenue bands" view: one row per band of the bill-to
    organization's annual revenue, with the edges in $M, the price, and the band's status. Edit an edge or
    a price in place; add a band; start a whole ladder from a list of edges (ten bands from "Under $2M" to
    "$250M+" proposed). The editor writes the band's `Applicability` and proposes its name, and reports
    gaps and overlaps in the ladder. A banded product opens on this view. A proposed name carries the
    price list's name on a list tab and a "(2)" suffix when the product already has a price of that name,
    so the same ladder can exist on Standard and a list and a band can be re-added beside a deactivated
    one (`UX_ProductPrice_Product_Name` is unique per product whatever the list or status). Emptying a
    price field and clicking away keeps the old amount; it no longer saves $0.00.
  - **Deactivate instead of delete.** Every price shows whether it is active, expires on a date, or has
    expired; inactive prices are hidden until asked for. Deactivate sets the price inactive, so lines
    already priced keep their price and new lines no longer get it; Activate undoes it. Status and
    expiration date are editable on the card, and the card links to the full record.
  - **Conditions.** The When builder is labelled "Conditions" and lists the handful of fields a price rule
    tests (status, type, region, revenue) instead of every column of five entities; "Show all fields" shows
    them all. A revenue band's conditions read as "Customer annual revenue $2M – $5M".
  - **Currency fields.** Every price input shows and accepts money (`$12,500.00`), not a bare number
    (`mjoCurrency`, exported from orders-ng). The parser reads a currency sign, thousands commas, one
    decimal point, a minus sign or accounting parentheses, and refuses anything else (`12k`, `1.250,00`)
    rather than guessing.
  - **Simulate price** takes the sample customer's annual revenue, applies the resolver's own status, date
    and quantity checks, reports a priority tie as the conflict it would be, and says why each price was
    not applied; blank revenue shows what any price that tests revenue does when no figure is on file. On
    a price-list tab it prices the way the resolver prices a customer on that list: the list's rows at one
    priority higher, then the Standard rows, so a list that does not price the line shows the Standard
    price it would fall back to.
  - **Price lists.** The base tab is "Standard" (prices every customer can receive); a price list's tab
    appears only when it prices this product, or in Edit. The grid shows the selected tab's rows, like the
    other two views, and prices at one priority list lowest revenue band first.
  - **One order everywhere.** The cards, the grid, the simulation and the product's Overview list prices
    highest priority first, revenue bands lowest band first within a priority, then by name: one
    comparator, `ComparePriceRows` in orders-entities. The Overview shows "Active prices" (name, who it
    applies to, amount) from every price row of the product, not the first page of them, and counts the
    inactive ones; its cards use plain labels (Sales summary, Entitlements, Event details).
  - **Accounting tab.** Three cards with one look: Accounting setup (the product's own columns),
    Accounts used when an order is confirmed (a Role / GL account / Assigned on table from the server's walk, with a
    one-line warning naming only the roles confirm requires: Accounts Receivable and Sales, plus Deferred
    Revenue for a deferred recognition type, re-read when the type or company changes on the form) and
    Accounts assigned directly to this product (role, account, effective window, status, with Add
    assignment, Edit, End and Delete as labelled forms rather than icon rows). Assignment statuses read
    Active / Scheduled / Superseded.
  - **Product form layout.** The header strip carries list price, type, category, availability, revenue
    recognition and tax, with the selling company as a chip beside the status. A Details panel directly
    under the header holds Company, Status, Sellable to new customers and the availability dates; it
    replaces the Lifecycle panel and the empty generated Details section. The Overview's Active prices
    table is full width with a right-aligned Amount column.
  - **Server.** `ProductPriceEntityServer` reads both rows' Applicability through `ParseRevenueBand` and
    lets two revenue bands with disjoint ranges share a priority; two bands that overlap are refused with a
    message naming the other band. `pricing/revenueBands.ts` holds the band contract (parse, build, name,
    overlap, ladder gaps) for both tiers.

- Updated dependencies [c0ea095]
  - @mj-biz-apps/orders-entities@5.47.0

## 5.46.0

### Patch Changes

- 6426e7b: Removing a line from a draft order, or deleting a draft order, no longer needs Delete permission on order lines and the rows their saves write (price components, dimensions, concessions, adjustments, allocations). The signed-in user's right is checked once at the order (Update on the order and its lines to remove a line, Delete on the order to delete it), and the cleanup then reads and deletes as the system user. A user without that right is refused before anything is changed.
- Updated dependencies [bde9dcc]
  - @mj-biz-apps/orders-entities@5.46.0

## 5.45.0

### Minor Changes

- 90b45a9: Add the Orders setting `NoDealConfirmRoles`: comma-separated role names whose holders may confirm an order that no deal created. Anyone else's confirm of such an order is refused with a message naming the roles. Checkout, provider-payment, reversal and renewal-only orders are exempt. Empty (the default) switches the check off, and so does a host with no order-to-deal link registered, which logs one warning.

### Patch Changes

- Updated dependencies [38ecc01]
  - @mj-biz-apps/orders-entities@5.45.0

## 5.44.0

### Minor Changes

- a4dba56: A payment can be dated the day its money arrived. The order's initial payment has an optional "Received on" day (new column `OrderHeader.InitialPaymentReceivedDate`); the payment created at confirm takes it, and the order's date when it is blank. Finance can change a captured payment's date from the payment form or the order's Payment tab: the save moves the payment's journal entries to the same day through accounting's `Accounting.RedatePendingJournalEntries`, and refuses with accounting's message once any of them is batched. Trigger 51005 no longer freezes `PaymentDate`; the new check 51033 refuses a date change once any of the payment's entries is batched or posted. Needs a bizapps-accounting release that has the operation.
- d2a22a0: The external payment poll no longer reports a failed run while payments wait for a person. A run that leaves unmatched, refused, re-applied or reversal-needed payments now succeeds with `ATTENTION`, and each payment the run moved into one of those states (or from one to another) gets one "Payment Needs Review" notification, in-app and email by default, sent to the poll job's notify user, else its owner, else the user running the poll. Payments already waiting from earlier runs are not announced again, so the hourly job stops sending the same failure notice every hour. A notice that cannot be sent is logged and does not fail the run. Adds the notification type, its email template and a template category in `metadata/`; the release's Metadata_Sync migration carries them.
- 7b693a7: `Orders.PreviewPrice` takes `IgnoreSellability`, which prices a product whatever its Status and availability window. The product header's Activate check uses it, so a priced Draft product no longer reads as "could not be checked". Entering edit mode closes the readiness warning, and Activate refuses to save once the form is in edit mode.
- cc62ad9: A product's Accounting tab now shows an "Effective accounts" block: for Sales, Deferred Revenue, Sales Discounts, Sales Returns and Allowances and Accounts Receivable, the account an order line books to and whether it comes from the product, its category or a parent category, its product type, or the company default, with roles that resolve nowhere flagged. It reads a new read-only remote operation, `Orders.ExplainProductGLAccounts`, which runs the same walk confirm books through.
- de11edd: Progress attestation follows finance's books-closed-through date instead of posted batches. `Orders.RecordProgress` reads the line's company's `AccountingCompanyProfile.BooksClosedThroughDate` once per call and refuses a measurement date on or before it, on preview and post and on a supersede, with the message "This month has already been closed by finance. Please contact them to proceed." If that date cannot be read, the attestation is refused; a line with no company, no profile or no date has nothing closed. A supersede's reversal is dated on the replaced observation's own date, or on the first open day when finance has closed that month, and the message says why it moved. The replacement's catch-up always posts on the date entered, so `CatchUpDate` equals `MeasurementDate` whenever there is a catch-up. The supersede no longer reads journal entry batches. The attestation screen's supersede text matches. It needs accounting 0.24.0, the first release with `BooksClosedThroughDate` and the shared closed-books rule, so the accounting peer ranges and the `mj-app.json` dependency now start at 0.24.0.

### Patch Changes

- 4480151: The payment poll now re-checks open Unmatched Bill.com payments from their stored record on every pass, and captures one once every invoice it settles has been loaded, however long ago Bill.com last changed it.

  A re-checked payment whose capture is refused gets the same Payment Needs Review notice as one the fetch refuses.

- 5c9cdd5: Journal entries Orders writes for a payment allocation, an order booking or a revenue recognition now name the customer (billing organization, else billing person) in their description, so accounting's batch views show whose payment or order each entry is for.
- Updated dependencies [3f9d524]
- Updated dependencies [a4dba56]
- Updated dependencies [a48a6e2]
- Updated dependencies [a17a7bf]
- Updated dependencies [fbf3ad4]
- Updated dependencies [d2a22a0]
- Updated dependencies [7b693a7]
- Updated dependencies [cc62ad9]
- Updated dependencies [de11edd]
  - @mj-biz-apps/orders-entities@5.44.0

## 5.43.0

### Patch Changes

- Updated dependencies [d45e6ae]
- Updated dependencies [534b368]
  - @mj-biz-apps/orders-entities@5.43.0

## 5.42.0

### Minor Changes

- 5529725: Bug sweep across checkout, payments, order entry, accounting, the Bill.com rail, access overrides and tooling. Adds four migrations (one open checkout session per widget and client key, a foreign key from OrderHeader.ApprovalTaskID to Tasks, an immutability guard on InstalmentLineBilling, and DiscountAmount/ChargeAmount in the confirmed-line freeze) and metadata changes (webhook delivery view filter, entity-permission pull filter, progress observation field descriptions, a revenue recognition type description).

### Patch Changes

- Updated dependencies [5529725]
- Updated dependencies [72787da]
  - @mj-biz-apps/orders-entities@5.42.0

## 5.41.0

### Minor Changes

- 0045f58: Spawn Renewals prices the renewal of a line that bought several terms at a typed price (`PriceOverridden`) at one term's share of that price, so a 24-month line typed at 20,000 on a 12-month type renews at 10,000 rather than 20,000. An engine-priced line already carries one term's price whatever period it states, and renews at it unchanged. A line no longer than the type's term renews at its own price as before. Each renewal candidate, preview included, now reports the renewal term's start and end (`RenewalTermStart`, `RenewalTermEnd`).

### Patch Changes

- Updated dependencies [0caaeb0]
- Updated dependencies [0045f58]
  - @mj-biz-apps/orders-entities@5.41.0

## 5.40.0

### Minor Changes

- 78b298a: The order form now lists, under "Before this can be confirmed", each concession that still needs approval before confirm will go through: a concession awaiting a decision, or a line priced or discounted below catalog with no approved concession behind it. Confirm stays off until the list is empty. Before, Confirm looked available and the server then refused it. The list comes from a new read-only remote operation, `Orders.ConfirmReadiness`, which runs the same check confirm runs.
- ce26b74: Orders now hears what a gateway that bills a subscription did, and books it (option E, E3 + E4 + E6).

  - **The sync.** `SyncProviderSubscription` reads the gateway subscription and its invoices since the latest term
    began, plans with the pure `PlanProviderSubscriptionSync`, and brings Orders in line, reporting every difference.
    Events only trigger a re-read; the gateway's records are the truth.
  - **Renewals booked (E4).** A renewal the gateway charged becomes a confirmed renewal order on the subscription's own
    product at what was charged, its payment captured keyed by the gateway charge (only for a period Orders has not
    booked: an imported subscriber's current year is never booked again; a taxed renewal goes to a person), `PaymentSucceeded` and
    `RenewalOrderSpawned` events, and the next term; any refund the gateway already made is booked after the capture.
    Only this order may renew a gateway-billed subscription (`SanctionGatewayRenewal`); a cancelled one is reactivated,
    keeping its gateway id, with a Task for support. A $0 renewal is booked at the last price, 100% off.
  - **A gateway refund of a renewal (D20)** is a money-only credit order applied to the renewal (`Orders.ApplyAccountCredit`),
    so the renewal owes nothing, full refund or partial; access is unchanged; a Task per credit. The refund door and a
    cancel decide under one subscription lock and never credit one refund twice. **A cancel follows the same per-term
    figure for every renewal the gateway charged and has refunded any of** (what it refunded less what Orders already
    credited, applied to the renewal), on every path: a recorded gateway end, the term D19 skips, an `Immediate` cancel
    and a backdated request alike; the type's refund rule no longer credits such a renewal on top of the gateway's refund.
    A renewal the gateway refunded nothing of, and every term Orders billed, follow the type's rule as before. A $0
    renewal (100% off) is never read as refunded in full.
  - **Spending a return's credit.** An order's applied total may go below zero by the credit the order itself carries
    (a return or cancellation), never by cash; `Orders.ApplyAccountCredit` now settles only the credit's own customer's
    orders, only between CONFIRMED orders (a Draft, Quoted or Voided order holds no credit and owes nothing), and locks
    both orders, so one credit is spent once. The Account Credit page lists the same (orders-ng: Credits Held and the
    targets leave out Draft, Quoted and Voided orders).
  - **End of term on a subscription the gateway still bills (D19)** ends with the latest booked term the gateway had
    charged by the request day and has not refunded in full: a cancel on the renewal day keeps the paid year; a
    request dated before the renewal (recorded later) and a fully refunded renewal keep the term covering the request,
    the refunded term reversing what the gateway refunded. Terms ridden past are stamped Completed at their own end.
  - **Failures and the end state.** Each failed attempt is a `PaymentFailed` event; no order until paid; access is kept
    to the end of the gateway's next retry day (capped at 45 days past coverage). A portal cancel turns automatic renewal
    off (and back on when withdrawn); a subscription the gateway ended is cancelled in Orders.
  - **The webhook endpoint check** (at every server start, and the hourly job) now judges the subscription event kinds
    too, so an endpoint that predates this release reports `Drift` with the ten kinds it does not send.
  - **The webhook** routes the driver's subscription event kinds to the sync (500 on failure so the gateway redelivers);
    a gateway subscription no Orders subscription records is classified (`not_ours`, `unknown_subscription` with one
    Task); the third failed delivery for one subscription raises an urgent `GatewaySyncFailed` Task. The account's
    `BillsSubscriptions` switch gates new hand-overs only; subscriptions the gateway already bills are always followed.
  - **New actions:** `Orders.SyncProviderSubscriptions` (nightly job, ships Disabled and in Preview) and
    `Orders.LinkProviderSubscription` (checked link of an existing subscription, then a sync: the account must be the
    subscription's company's, the gateway subscription must not name another Orders subscription, an existing
    provider is never overwritten, a customer e-mail that differs refuses and one that cannot be compared needs a person's `CustomerConfirmed`,
    and an older price is linked with `AllowPriceOfAnotherProduct`).
  - **Entity (orders-entities):** `Linking` now covers a NEW subscription created already carrying a gateway id (the
    same write and the same guess as a saved one gaining it), so that too is refused from any form or API unless a
    server door sanctioned it.
  - **Driver:** `HandledSubscriptionEventKinds`, `ListProviderSubscriptionInvoices` and a richer
    `DescribeProviderSubscription` (price, quantity, customer, e-mail, metadata, `EndedAt`); Stripe implements them.

  No migration. Integration checks SR75–SR98-OT (subscription-renewal) and AC-OT1 (account-credit).

### Patch Changes

- fb48fbb: A product that names no subscription type of its own but inherits one from its product type is now a subscription everywhere confirm treats it as one. `FindUnansweredHeldLines` asks the extend-or-new question for it, the order line screen shows its term start (and a bundle containing it shows one too), `OrdersEngine.ServicePeriodSource` takes its service period from the term, a bundle component of it inherits the start and subscription answer, and a checkout selling it saves the instrument for renewals. `orders-entities` exports `ResolveSubscriptionTypeID` (the product's own type, else its product type's default) and `OrdersEngine.ResolveSubscriptionTypeID(productID)`; `orders-core-entities-server` re-exports the function from there.
- 8bc53d1: The gateway subscription sync no longer reports a false difference for an imported subscriber in its first year. Their current gateway invoice is the creation invoice (`subscription_create`), and the importer's term-1 payment already records its charge, yet the planner reported "charged … at creation" for each one (372 of 509 in a full-size import rehearsal), so a nightly preview could never show 0 differences. `PlanProviderSubscriptionSync` now checks whether the invoice's charge is booked before classifying any paid invoice that is not a renewal: a booked creation charge is in line, and an unbooked one (the gateway charging on top of checkout) is still reported. A booked charge now means one recorded on a payment that did not fail and sits on THIS subscription's orders (`BookedChargeFilter`, also used for renewals); before, any payment anywhere recording the charge counted. A one-off invoice whose charge someone booked by hand no longer raises `GatewayChargeNotBooked`; a proration still raises `GatewayPlanChanged`, worded "the charge is booked, but the plan changed: <old> → <new>" when it is booked.
- Updated dependencies [fb48fbb]
- Updated dependencies [78b298a]
- Updated dependencies [135f01f]
- Updated dependencies [1f58444]
- Updated dependencies [ce26b74]
- Updated dependencies [367a402]
  - @mj-biz-apps/orders-entities@5.40.0

## 5.39.0

### Minor Changes

- fcc3ad9: A term-following entitlement grant now covers its term's days in full in the business time zone: from 00:00 business time on the first day to 00:00 business time on the day after the last (`TermGrantWindow`). It used to end at 00:00 UTC on the last day, which cut that day short by the zone's offset (6 pm the evening before in Chicago) and, with a gateway that charges the renewal at 00:00 business time on the last day, locked a renewing customer out for hours. Booking, term extensions and term shifts write the new window. `EvaluateGrantAccess` reads a term's end and a cancelled subscription's end the same way; its new `zone` parameter is REQUIRED. A term's start is read as the earlier of 00:00 business time and 00:00 UTC, so a grant written before this release opens when it always did. Existing grants keep their stored end until next written.

  A cancel now decides access against that same instant. An end-of-term cancel made on the term's last day keeps the grants until 00:00 business time after it (it used to revoke them at once from 00:00 UTC on that day); an `Immediate` cancel with no grace, made for today or before the term starts, still revokes at once (`SubscriptionBehavior.EndsAccessOnCancel`). When access ends later, the cancel moves its standing term grants' `ValidTo` to that end instead of leaving the old one, and revokes a later term's grant that would start at or after it (a renewal already confirmed, which can never come into force); grants with their own window are left alone. **Breaking for direct callers:** `RevokeGrantsForCanceledSubscription`'s second parameter is now a `CancelAccessEnd` (`{ AccessThroughDate, EndsNow }`), not a date, and `ShouldRevokeGrantsOnCancel` compares an instant (the end of the access-through day), not the day.

  `GrantStatusChanged` now also fires when a save changes a grant's `ValidFrom` or `ValidTo`, with `ChangedFields`, `FromValidFrom` and `FromValidTo` in the payload, so a downstream copy of access hears extensions, shifts and moved ends.

  A dead-lettered outbound delivery raises an alert Task, written through the dispatch pass's provider. Every Orders alert Task is assigned to the active holders of the role named by the new `AlertTaskRole` setting (unset, alerts stay unassigned as before), and the scheduled dispatch pass assigns, every 15 minutes, up to 25 open alert Tasks that nobody holds yet (`AssignUnassignedAlertTasks`), so a first assignment that failed, or a role set later, is caught up; a re-raised alert that was already closed is left alone. A consumer's thrown error text is shown in that Task: it must not carry secrets (`docs/outbound-events.md`). The new `AlertTaskRole` setting row ships in `metadata/`, so it needs the release's Metadata_Sync.

- 65ddeb2: Create the gateway subscription after checkout (option E, E2). On a payment account whose type supports subscription billing (`PaymentProviderType.SupportsSubscriptionBilling`) and whose switch is on (`PaymentProvider.BillsSubscriptions`), both now read into `PaymentProviderConfig`, a checkout hands each new auto-renewing subscription to the gateway once its payment is booked and its card kept: a gateway subscription on the price flagged `UseForNewSubscriptions`, charging nothing now and first charging at 00:00 business time on the term's last day, whose id is then recorded on the subscription so Orders' renewal jobs skip it. A subscription whose latest term is still unpaid (a renewal Charge Renewals has not collected) stays with Orders until it is paid. New driver methods `CreateProviderSubscription`, `FindProviderSubscriptions`, `DescribeProviderPrice` and `LatestFirstChargeAt` refuse by default; Stripe implements them (`POST /v1/subscriptions` with `billing_cycle_anchor` and `proration_behavior=none`, with a 15-second timeout; its stub refuses), and a price whose billing period is not the term's is refused visibly. The id is recorded on a provider of its own. It never fails the sale, and every problem raises one open alert Task. The new `Orders.CreateProviderSubscriptions` action and its daily job (shipped Disabled, set to Preview and capped at 25 creations a pass) retry failures, create subscriptions whose first charge was too far out and backfill earlier buyers, searching the gateway first so none is created twice; the run fails only for a new problem. A host that turns `BillsSubscriptions` on must set that job Active and, after reading a preview, turn Preview off: until then a subscription the checkout could not hand over stays renewing in Orders.
- 117cd8a: Once a payment gateway bills a subscription, no Orders door changes it unseen (option E, E2b). `Orders.CancelSubscription` now reads a gateway-billed subscription at the gateway first (new driver method `DescribeProviderSubscription`, refusing by default; Stripe reads `GET /v1/subscriptions/:id`): a cancel after the gateway started a billing period Orders has not booked (its renewal at 00:00 on the term's last day) is refused with nothing changed, so the renewal it charged is refunded at the gateway rather than kept, and a cancel the gateway already completed is recorded, after the term too. Otherwise it cancels at the gateway first, before its transaction, and locks the subscription row so two simultaneous cancels cannot book two credit memos: the gateway must charge nothing after coverage ends (now, at its period end, or at that instant), and if it does not confirm nothing is written. New driver method `CancelProviderSubscription` refuses by default; Stripe implements it (reads the subscription, then `DELETE` or `cancel_at_period_end` / `cancel_at` with `proration_behavior=none`, verifying the answer; its stub refuses). The cancel output gains `Gateway`, the cancel panel says the gateway bills the subscription and previews what it will do, and the `Canceled` event records what the gateway did. A cancel is refused while an E2 alert says a gateway subscription may be billing unrecorded, when those alerts cannot be read for a gateway-billed subscription, and when no open term covers the request day. The new shared `SubscriptionEntity` refuses any other change to a gateway-billed subscription's billing columns on every tier (`PROVIDER_BILLED_FIELDS`), and refuses a gateway id typed onto an existing subscription (creating one with its id stays open, for importers), sanctioned server-side for the writes that told the gateway. An order can no longer extend, renew or reactivate a gateway-billed subscription; a cancelled one bought again starts fresh with a new gateway subscription, found by the checkout through its new term and created under a new idempotency key. A return of its sale and a Duration, Shift, Seats or amount-change concession on its term are refused. The hand-over stops a gateway subscription made for one cancelled meanwhile, never records one the subscription already cancelled, and searches again after every create (two live raise an urgent `AmbiguousAtGateway`). The checkout's returning-buyer refusal includes Paused subscriptions, and the daily job's preview now searches the gateway read-only.
- adb8e61: Orders UI/UX fixes.

  - Order lines: subscription lines show their Term end, read-only; the "Before this can be confirmed" list notes a line whose stated length differs from its type's term; held-product choices and the after-confirm notice name the end that is kept. Bundle lines whose bundle contains a subscription take a Term start.
  - A rep can enter a manual discount above their Sales Authority cap: it is saved held and marked "Needs approval", and confirm waits for an approved concession. A line charged nothing once its concession is taken off is a Scope concession. A deferred line books its discount as revenue is earned: booking credits Deferred Revenue with the net, and each revenue release (or progress catch-up) debits its share to Sales Discounts and credits Sales with the gross, so nothing is left in Deferred. A fully discounted deferred line books nothing. A price typed as 0 suggests a 100% discount instead. A saved order adjustment's authority, approver, amount, line and promotion cannot be changed, and the row can only be deleted by the order's own save, so a held discount cannot be hidden from confirm.
  - A refused booking says in plain words which line to change; accounting's codes go to the server log.
  - Send to Bill.com shows on every order using the Bill.com rail and is enabled only on a saved, confirmed order; otherwise it is greyed out with the reason as its tooltip. The reason is recomputed after a save or refresh.
  - A captured payment shows what it was applied to instead of the allocation workbench; By Journal Entry renders; overdue days count business days; the open-orders Date column shows the order date.
  - The fulfilment queue, the external invoicing worklist and the invoice rail report a failed read as an error instead of an empty list; an invoice unit whose history cannot be read is not sent.
  - The subscription Overview lists read newest first, and a stale reload no longer overwrites newer cards; Cancel subscription is disabled while the form is in edit mode.
  - The Override Explanation box shows only on an overridden line price.
  - The checkout element stops sending events, polling and redirecting once its host removes it; payment and completion calls already started still finish.
  - Styles read only `--mj-*` tokens MemberJunction 6.1.5 defines, checked by a unit test. The kit's print rules, filter chip, select and timeline rules no longer restyle MemberJunction pages outside Orders; loaders and empty states use MemberJunction's components; app chips take the `mjo-` prefix.
  - A migration puts the Event Order Line Attendance Status values in CodeGen's order on databases built from migrations. The Referral Programs list shows Company and Is Active by default.

  The order form's notes on subscription lengths other than the type's term, which do not block confirm, show under their own "When this is confirmed" heading instead of "Before this can be confirmed".

- d6a280d: Subscriptions a payment gateway bills itself (option E, E1). A subscription whose `ProviderSubscriptionID` is set (Stripe's `sub_...`) is billed by the gateway named in its `PaymentProviderID`, so Spawn Renewals no longer places a renewal order for it and Charge Renewals no longer charges or captures one. Both jobs share one rule, `NotProviderBilledSql`, keyed on that marker alone. Orders itself has never written a gateway id, so on a host that hasn't imported any nothing renews differently today; the migration header has a two-line pre-flight for hosts that have.

  The migration adds the columns the next change reads to create gateway subscriptions: `PaymentProviderType.SupportsSubscriptionBilling` (the gateway can bill subscriptions; set for Stripe), `PaymentProvider.BillsSubscriptions` (this account does; off everywhere), and `PaymentProviderPrice.UseForNewSubscriptions` (the one price a new gateway subscription to a product uses). It also adds `UQ_Subscription_ProviderSubscriptionID` (one Orders subscription per provider and gateway id), `CK_Subscription_ProviderSubscriptionHasProvider` (an id needs its provider and may not be empty) and `UQ_PaymentProviderPrice_NewSubscriptionProduct` (one flagged active price per provider and product).

- f129713: Self-serve checkout refuses another subscription purchase from a buyer who already holds a subscription their payment gateway bills (option E). When the draft sells a subscription product and the Person the e-mail resolves to holds an Active or Trialing subscription in the widget's company with `ProviderSubscriptionID` set, the draft and the payment-intent step refuse the purchase, whatever the plan, with the new refusal code `ProviderBilledSubscription`: Orders would extend or add a term the gateway knows nothing about while the gateway still charged at its own renewal. A purchase with no subscription product is not refused. The message is the new widget setting `providerBilledSubscriptionMessage` (a neutral default otherwise), with `{renewalDate}` replaced by the day the gateway next charges.
- 756afe7: New remote operation `Orders.ReplacePaymentSchedule` sets an order's payment schedule from a supplied list of rows (due date, amount, description). Instalments already invoiced, paid or written off must appear in the list with the same due date and amount and are kept unchanged; a list that changes or drops one is refused, naming the instalment. The other rows replace the order's Scheduled rows in place, numbered by due date, and must tie to the order's lines by the same check confirm and invoicing use. An order confirmed without a schedule (billed in full) cannot be given one, and a confirmed order billed by its schedule cannot have it removed. An instalment not yet invoiced that a payment names cannot be removed, re-dated or lowered below what is paid on it (`PAID_ROW_CHANGED`). The order's status is re-read under a lock inside the transaction, so a confirm that lands between the read and the write is honoured. All or none, and the same list sent twice writes nothing. Sales calls it to put a deal's schedule on its order at Close Won and when a won deal's schedule changes.

### Patch Changes

- e99a31e: `Orders.CapturePayment` no longer reports a read it could not complete as a record that does not
  exist (#967). It read the orders it allocates to without checking whether the read succeeded, so a
  read that timed out waiting on another transaction's lock, or lost its connection, refused the
  capture with `OrderNotFound` ("Order … does not exist."). The checkout classes `OrderNotFound` as
  terminal, so the webhook stopped asking Stripe to retry and a charged buyer was left with no payment
  booked.

  - A failed read of the orders is now `OrderReadFailed`, carrying the read's error. Before refusing
    with `OrderNotFound`, the capture re-reads the ids its first read did not return, once and past the
    cache, so an order another transaction committed in between is found.
  - A tender the orders engine does not hold is checked against the `Payment Types` table before
    `UnknownTender`; a failed read there is `TenderReadFailed`.
  - A failed read-back of the payment just written is `PaymentReadFailed`, and a capture that cannot
    read its payment back now rolls it back rather than committing a payment it reports as failed.

  None of the three new codes is in `TERMINAL_CAPTURE_BLOCKER_CODES`, so the checkout page, the
  webhook (which returns 500 so Stripe retries) and operator replay treat them as transient. A read that
  succeeds and finds nothing keeps its terminal code. A new check, `capture-payment.CP13-OT`, holds the
  order under another connection's open transaction while a capture runs, and asserts the capture is
  retryable and that the retry books once the transaction ends.

- 5342f5b: The integration checks that complete a checkout (SR46, SR52 and SR53) pass again (#947). Since the
  checkout capture moved onto its own provider (#928), it wrote on another connection, outside the
  transaction each check holds and rolls back, and waited on that transaction's locks until the 60 s
  request timeout. `JoinCallerTransactionForTests` is a new test seam: inside it, `WithIsolatedProvider` runs its
  work on the caller's provider, and `InRolledBackTransaction` runs each check inside it. The seam is
  scoped to one async call chain, and production never enters it, so outside it `WithIsolatedProvider`
  behaves as before.

  The seam is exported only from a new `./testing` subpath
  (`@mj-biz-apps/orders-core-entities-server/testing`), not from the package root. The package now has
  an `exports` map (`.`, `./testing`, `./package.json`): the root exports what it did before, minus the
  seam, and a deep import into `dist/` is no longer resolvable.

  A new check, `subscription-renewal.SR46-OT`, runs SR46's payment outside the harness transaction, so the
  capture runs on its own provider as in production; a capture that waits on its own request's transaction
  fails it. It deletes what it committed with `PurgeCheckoutRun`. The order-tree delete it shares with
  `PurgeReviewRun` now also removes outbound deliveries and instalment billings, and lifts the Invoiced
  instalment guard, which it needed for a paid renewal.

- 4104f24: A hand-entered order with a line at a unit price of 0 can no longer be confirmed. The order form's "Before this can be confirmed" list names the line once and asks for the negotiated price, or the price with a 100% discount to give it away; the confirm save refuses with the same message before anything books. Checkout and payment-created orders, bundle components and return lines are exempt. So is a renewal line the renewal job priced at zero (a product now listed at zero) while its price is unchanged, so a $0 renewal books instead of failing the job on every run; the same line edited to zero by hand is refused. When accounting refuses an order's booking, the message now gives each distinct error once, naming the order lines it applies to, instead of once per draft.
- Updated dependencies [1e2a5c6]
- Updated dependencies [117cd8a]
- Updated dependencies [29af2af]
- Updated dependencies [06897c1]
- Updated dependencies [adb8e61]
- Updated dependencies [d6a280d]
- Updated dependencies [f129713]
- Updated dependencies [756afe7]
- Updated dependencies [4104f24]
  - @mj-biz-apps/orders-entities@5.39.0

## 5.38.0

### Patch Changes

- a9f4bfa: The webhook's own records are much less likely to be lost when the page finishes the same purchase
  (#939). When the `payment_intent.succeeded` webhook and the page's completion ran in the same second,
  the page could put the webhook's `ProviderEventID` stamp on the intent back to null, and the
  `PaymentWebhookDelivery` row could be rolled back with another request's work, so a redelivery of the
  event would not have been recognised as a duplicate. The page now re-reads the intent after each
  gateway call before it writes (and leaves it alone when the webhook already recorded the same status),
  which narrows the window to milliseconds without closing it (#943). The delivery row is written on its
  own provider (`WithIsolatedProvider`, #927), and a row that cannot be written now logs why, including
  the retry's reason.
- Updated dependencies [5fe872a]
- Updated dependencies [0baf0fd]
- Updated dependencies [68f8cc1]
  - @mj-biz-apps/orders-entities@5.38.0

## 5.37.0

### Minor Changes

- 065481c: Add the `ConcessionSelfApprovalEscalation` Orders setting: when set, a concession requested by a holder of its ConcessionLimit rule's role is no longer approved by that requester. It is Pending for the next approver up the setting names — `CompanyCFO` (the order company's `ApprovalCFOUserID`) or an MJ role name, tried in order — the approval task is assigned to them, and only they can decide it. The requester is never assigned, and when no target names anyone else the concession is refused. Empty (the default) keeps the previous behavior.
- 3982e30: Confirm honors a subscription line's stated service period end. It used to build one term of the type's default length whatever end the line stated, then overwrite the line's end to match, so a 13-, 18- or 24-month sale became 12 months and its revenue spread over 12. Now a shorter period is one short term; a longer one is one term per type term length with a final partial term (13 months on an annual type: 12 + 1; 24 months: 12 + 12), all on one subscription, each with its share of the line amount by months and its own recognition schedule, so every stated month recognizes the same amount. A stated period is not prorated. A line extending a held subscription keeps its stated length from the continuation date. Entitlement grants that follow the term are written per term. `SubscriptionBehavior.Decide` takes `RequestedEndDate` and returns every planned term in `Terms`, with `EndOverrideIgnored` when a stated end could not be used.

  Recognition schedules count months in UTC. Service periods are calendar days stored as UTC midnight, and the EvenOverTime driver's local-time month arithmetic put them on the previous evening on a server west of Greenwich, so a July-to-December window produced seven monthly entries and a one-month term two.

- dfc43ea: A subscription line whose stated period gives it a length other than its type's term is raised for finance review at confirm, as finance exception `SUBSCRIPTION_TERM_LENGTH`: one per line, deduplicated on the line. The summary says whether the line carries the one-term list price ("priced at 11000.00, the list price for 12 months, so 1 month is not charged for") or a different price, and the amount is the difference between the length at the list rate and what the line charges. Nothing is refused or repriced, and nothing is raised until accounting has an active type with that code. `SubscriptionBehavior.Decide` reports the stated length and the type's term length in `StatedLength`.

### Patch Changes

- 3ec257f: Bill.com invoice lines carry the service period in their text, in the format the Orders invoice prints; an instalment line carries the span of the order's rows (#742).
- d429e9e: Checkout captures the payment on an isolated provider (#927). The page's completion and the
  `payment_intent.succeeded` webhook capture the same session within a second of each other; on the
  shared `Metadata.Provider` their transactions nested, and a rollback on one side undid the other's
  payment, so a charged buyer ended up with no payment booked and no access. New `WithIsolatedProvider`
  helper (MJ `CreateIndependentInstance`, the same pattern as MJ #5059).
- Updated dependencies [1cf9fa1]
- Updated dependencies [336603c]
  - @mj-biz-apps/orders-entities@5.37.0

## 5.36.1

### Patch Changes

- 0e3b9fd: A blank service period can be filled in on the order of a closed deal.

  The deal lock refuses order-line edits while the deal is closed, and its message says what it protects: "before changing what was sold". It covered every field, including the service period — which is the coverage window, not the thing sold.

  That blocked an ordinary close. `ConfirmEligibility` will not confirm a line whose product requires a service period until it has both a start and an end; Sales can state a term start on a deal line and nothing more, because `DealLine` carries no date columns. So the end could only be set on the order, the lock refused it, and the only route to a confirmable order ran through reopening the deal, setting the dates and closing it again.

  An update now skips the lock only when it is FILLING those columns in: every field it changes is `ServicePeriodStart` or `ServicePeriodEnd`, and every one of them was empty beforehand. A date that is already set still meets the lock, so correcting one continues to go through reopening the deal — a date that was never set has nowhere else it could have come from, while one that is already there had a source, and moving it changes the window agreed at the close.

  A save that also moves the quantity or the price still meets the lock, a create is untouched, and a line on a booked order still meets it: after confirm the stored period is the settled term that recognition is derived from.

- 7756bb0: A checkout whose payment succeeded but whose browser never sent the final complete call (the tab closed, the page dropped) is now completed by the signed `payment_intent.succeeded` webhook, through the same path the browser uses. A refusal on that path, or a paid session that expires uncompleted, raises the "Checkout payment settled with no order" Task. A complete call that finds the webhook completing the session waits for it and returns the same order.
  - @mj-biz-apps/orders-entities@5.36.1

## 5.36.0

### Minor Changes

- 4aa6783: Checkout: the Stripe publishable key the browser gets can come from the server environment. When a widget names a `paymentProviderId` and that provider's `CredentialsRef` resolves to a publishable key (the default secret resolver reads `<CredentialsRef>_PUBLISHABLE_KEY`, beside `<CredentialsRef>_API_KEY`), `/checkout/initialize` hands that key to the browser in place of the widget's `stripePublishableKey`, on both the ordinary and the renewal-payment session, so the host page and the Angular widget load Stripe.js with the same account's key as the server. Without the variable the widget's value is used as before. A key whose test/live mode disagrees with the account's (its API key's mode, else `IsLiveMode`) is logged as a warning by prefix only, and a provider that cannot be read is logged and falls back to the widget's key rather than failing the checkout. New exports: `ResolveCheckoutPublishableKey`, `ChooseCheckoutPublishableKey`, `StripeKeyModeOf`, `ResolvePaymentCredentials`; `PaymentCredentials` gains `PublishableKey`.
- db3aef7: Order review by trigger. A Direct order that hits a switched-on trigger (`NoDeal`, `PriceVariance`, `ChangedAfterDealOrReview`, `OverThreshold`, `ServicePeriod`) cannot confirm until the reviewer role approves its `ORDERS_ORDER_REVIEW` task; an order a reviewer created goes to the escalation role. Routing is to the role holders' linked Persons, never the order's creator. Configured by the new `OrderReview*` settings, all off by default, so hosts that set nothing are unaffected. Adds the `RegisterOrderDealLink` seam for the sales app to say which deal created an order; the `ORDERS_ORDER_REVIEW` task type and the settings rows ship in metadata. An approval counts only when the user who wrote the decision (from `MJ: Record Changes`) holds the routed role and is not the creator, the task was linked to this order alone before it was decided, and nothing reviewed on the order was written since. `OrderHeader.Origin` can now be written only by the process that creates the order (checkout, provider payment); any other write of it is refused on save.
- 5a490c4: Add an optional refund authority check to `Orders.RefundPayment`. With the new `RefundApprovalThreshold` setting set, a refund that brings the payment's refunds to at most the threshold may be issued by a holder of the role named by the new `RefundApproverRole` setting, and anything above it only by the receiving company's `AccountingCompanyProfile.ApprovalCFOUserID`, who may always refund. A deactivated approver counts as none, so the refusal asks for a new one. The amount is counted per payment, not per order. The check runs before Preview and before any write, and refuses with a message. A gateway refund booked by the system user (a webhook) is exempt. Empty, the default, leaves refunds as before; an unreadable value is read as 0, and if the Orders application row cannot be found the refund fails loudly rather than running unchecked. This is an interim shape: the performer is the approver until a request-then-approve flow lands.

### Patch Changes

- Updated dependencies [db3aef7]
- Updated dependencies [4a7fbb0]
- Updated dependencies [eeb9cd5]
  - @mj-biz-apps/orders-entities@5.36.0

## 5.35.1

### Patch Changes

- 82fa9ea: A send Bill.com refused before creating an invoice is resent as an ordinary send (#739). A `Failed` external invoice with no rail reference (for example, the customer had no email) no longer needs `AllowReissue`, keeps the order's document number, and the order form no longer warns about billing the customer twice. The rail gets `CheckCustomer`, which a preview now runs: `Orders.IssueExternalInvoice` with `Preview` answers `NO_CUSTOMER_EMAIL` for a bill-to party Bill.com cannot take, and the order form disables Send and names the missing email.
  - @mj-biz-apps/orders-entities@5.35.1

## 5.35.0

### Minor Changes

- 8a9d2f9: `Orders.CancelSubscription` takes an optional `Timing` (#702). `Immediate` ends coverage and access on the request day; `EndOfTerm` ends them on the term's last day. A chosen timing drops the type's grace period, so access ends on the day chosen. Without it the type's `CancellationMode` decides, as before. The refund mode always comes from the type. The policy is `SubscriptionBehavior.RulesForTiming` and can be overridden; an unknown timing is refused before anything is written, and the lifecycle event records the timing chosen.
- 303849b: Checkout account step: a host can set or remove the verification wording. `CheckoutAccountResult` takes `VerificationNote` (text, or `null` for none) and `PasswordSetMessage` on a `Created` answer; the widget shows them in place of its default verification text, and keeps the default when a host gives none. The contract now lets a host allow sign-in before verification as its own choice, while still not linking the login to the matched Person until the e-mail is verified.

### Patch Changes

- Updated dependencies [8a9d2f9]
- Updated dependencies [48ea049]
  - @mj-biz-apps/orders-entities@5.35.0

## 5.34.1

### Patch Changes

- @mj-biz-apps/orders-entities@5.34.1

## 5.34.0

### Patch Changes

- Updated dependencies [59236a8]
  - @mj-biz-apps/orders-entities@5.34.0

## 5.33.0

### Minor Changes

- 2cc0d55: The **Access Override Approval** task type (`ORDERS_ACCESS_OVERRIDE`) is flagged `IsApproval`, so the Tasks approvals inbox lists access override approvals, and its `OnAssignActionID` is the tasks app's **Post Task Assignment to Teams** action (bizapps-orders#360). Each assignment is posted to the Teams channel whose webhook is held in a `Teams Channel Webhook` credential named `ORDERS_ACCESS_OVERRIDE`; point it at the same channel as `ORDERS_CONCESSION_APPROVAL` to post both kinds together. Until that credential exists in an environment, the tasks app posts to whichever `Teams Channel Webhook` credential is marked default, so the card (order number, amount, assignee) can reach the wrong channel; with no default either, the post fails and is logged. Create the `ORDERS_ACCESS_OVERRIDE` credential before this metadata is pushed. The assignment itself is unaffected. Requires the same bizapps-tasks release as the Concession Approval type.
- e384e15: An amount change that needs a credit memo is no longer refused (#662). The approved change is the credit memo: it carries the memo's amount and number (`<order number>-CM<n>`), posts its entry dated the effective day (deferred revenue and tax debited, the receivable credited), credits the invoice named in `AppliesToInvoiceID` up to its open amount, and lowers the line's `BilledToDate` by the memo's net. What no invoice takes stays on the order's balance as the customer's credit. `RefundRequested` against a paid invoice records the credit on that invoice; the acknowledgment task asks finance to pay it with `Orders.RefundPayment`. Payments landing on a credited invoice settle only what it still owes. Integration bundle `amount-change` gains AC8 and AC9, and AC7 now applies a credit on an invoice already sent.
- 9a78b8e: `Orders.AmendArrangement` previews a lower amount on a booked term (#506). With `NewAmount` and `Preview`, it returns the reduction and its tax, the catch-up on revenue already earned, the staged recognition entries it would offset and the new schedule, the uninvoiced instalments it would reduce or cancel, and the credit memo with where it is applied (`AppliesToInvoiceID`, `RefundRequested`). It writes nothing. Recording a change of amount is still refused until its application exists. New integration bundle `amount-change` (AC1 to AC4).
- 67e1dbd: `Orders.AmendArrangement` records a lower amount on a booked term (#506). Without `Preview`, it records a Price concession carrying `NewAmount`, routed through the ConcessionLimit rule like any other. When approved, in the same transaction: the catch-up and the re-cut recognition entries are posted, the term's amount and the instalments not yet invoiced are lowered, an `AmountChanged` subscription event is logged, and accounting's acknowledgment task is raised. Later instalment invoices bill the lowered line, and the schedule check subtracts approved reductions. A change that needs a credit memo (a credit on an invoice already sent, an order billed as a whole, or a refund) is still refused. `ReasonCategory` accepts `Dispute`. Integration bundle `amount-change` gains AC5 to AC7.
- 7d0ccf6: Accounting is told of every approved concession. A Price, Scope, Seats or Terms concession reaching Approved, on the requester's authority or by decision, raises an acknowledgment task in the same transaction, assigned to the `AmendmentAcknowledgmentRole` holders other than the requester and linked to the concession and its order. With the setting empty no task is raised; with it set, a task that cannot be raised refuses the approval. Withdrawing a concession cancels its task. Term extensions keep their own task. New export: `RaiseConcessionAcknowledgment`.
- 3f6fd86: Concession approval tasks now use their own task type, **Concession Approval** (`ORDERS_CONCESSION_APPROVAL`), shipped in `metadata/task-types/`, instead of the tasks app's generic Approval Request.

  - The type is flagged `IsApproval`, so the Tasks approvals inbox lists its tasks.
  - Its `OnAssignActionID` is the tasks app's **Post Task Assignment to Teams** action. Each concession approval assignment is posted to the Teams channel whose webhook is held in a `Teams Channel Webhook` credential named `ORDERS_CONCESSION_APPROVAL`. Until that credential exists in an environment, the tasks app posts to whichever `Teams Channel Webhook` credential is marked default, so the card (order number, amount, assignee) can reach the wrong channel; with no default either, the post fails and is logged. Create the `ORDERS_CONCESSION_APPROVAL` credential before this metadata is pushed. The assignment itself is unaffected.
  - Requires a bizapps-tasks release with `TaskType.IsApproval` and the Teams action. Existing approval tasks raised under Approval Request keep that type.

- 3c16360: Schema for concession follow-ups. `RequiresSaleApproval` (nullable bit) on Product Types, Product Categories and Products, for products that always need an approver's sign-off; NULL inherits Product -> category chain -> type. `OrderConcession.SignedAmendmentReference` records where a concession's signed contract amendment is kept. Schema only; the behaviour ships separately.
- d3ba6b5: Concession approval tiers (#308). Several active ConcessionLimit rules are approval tiers: a concession goes to the highest-ranked one (`ConcessionTier`, NULL as 0) whose thresholds it meets (`MinConcessionValue`, `MinConcessionPctOfContract`, `MinTermExtensionDays`; any one set threshold, at or above), and only that tier's role decides it; `OrderConcession.SalesRuleID` names the tier. A rule with no thresholds takes every concession, so a single untiered rule behaves as before. A tier with `RequiresDecisionWithinAuthority` holds a concession routed to it Pending even when the requester's SalesAuthority covers it (recording that authority too), and the requester cannot decide it even holding the role. Two met tiers of one rank refuse the concession with a message naming them. `orders-entities` exports `PickConcessionTier` and `ConcessionTierMet`; `orders-core-entities-server` replaces `FindConcessionLimitRule` with `LoadConcessionTiers` and `FindConcessionTier`.
- cd5b92e: Enforce `EventProduct.RequiresAttendeeInfo`: an order refuses to book an event line of such a product unless it is quantity 1 with an attendee, and checkout refuses to open a payment intent until each ticket has an attendee with an e-mail. The Event product type now defaults the checkout widget to one attendee per ticket.
- 77050bc: The payment poll reads HubSpot Payments (#482). A `HubSpotPayments` provider row per company, pointing at that company's HubSpot portal, makes `Orders.PollExternalPayments` record every payment the portal collects in `ExternalPayment` when it is made, ahead of the payout.

  - Payments collected through the company's own Stripe account, or only recorded in HubSpot, are set aside (`Ignored`) so they are not booked twice.
  - A succeeded HubSpot-collected payment is `Unmatched`, with its gross, fee, net and buyer, until order matching by deal is possible; processing ones are held.
  - Payment statuses are classified per rail (`PaymentStatusVocabularyFor`). A refund or dispute against a captured payment is reported for a person instead of read as already captured. Bill.com's behaviour is unchanged.
  - New provider type `HubSpotPayments` in `metadata/payment-provider-types` (driver `HubSpotPaymentsProvider`, which refuses every checkout verb). It reaches hosts with the release's metadata sync.

- fde8cc8: Cancelling a subscription whose type does not refund (`CancellationRefundMode` = `NoRefund`) now keeps what was invoiced for a later term, such as a renewal booked and invoiced ahead (#560). The term is still canceled and grants no access, but nothing is reversed and the invoiced amount stays on AR. A later term not invoiced yet is still reversed in full, which withdraws its instalments and credits nothing. A partly invoiced one refuses the cancel, since withdrawing only its remaining instalments is not supported yet. Types that refund are unchanged: a later term is reversed in full. `LaterTermCancellationContext` gains a required `Billing` field, so a host that calls `DecideLaterTermCancellation` itself must pass it. This policy is provisional until it is confirmed on #560.
- 3388b7e: Schema for referral programs. New `ReferralProgram` entity (company, name, `DaysPerReferral`, active) and `OrderConcession.ReferralProgramID`.
- 3388b7e: Referral programs. A Duration concession naming an active `ReferralProgram` of the order's company, on a term bought by a renewal line that has not started yet, adding no more than the program's `DaysPerReferral`, is Approved by the program with no Sales Authority or approver. More days, or an inactive program, route as usual. Naming a program on a term that is not a renewal, on a renewed term that has started (from the second year on, the term the customer is in was bought by last year's renewal), on a non-Duration concession, or without the Referral reason category is refused.
- a184085: A return against an order billed by instalment records the credit memo it booked on each returning line (`CreditMemoAmount`, zero when it credited nothing), so the return order's `Balance` is what the customer was credited rather than the full value of its lines (#661). RV5 and RV11 check both balances.
- b0deb81: A partial return against an order billed by instalment lowers the origin's instalments not yet invoiced by the returned units' share of what they still bill, pro rata, and records it on the returning line (`ScheduleReduction`) (#661). A whole-order return records it too and cancels the instalments as before. The schedule check and each instalment invoice read the origin's lines less these reductions, alongside approved amount changes, so the lowered instalments still invoice. A reduction that needs a credit memo (more than the uninvoiced instalments bill, or below what is already paid on one) refuses the return. `contract-reversal` gains RV11; RV7's figures follow the lowered instalments.
- 59a2c13: Running a band alongside existing coverage now needs a permission and a reason (bizapps-orders#511).

  - At confirm, a line whose overlap passes only because it is marked to run alongside (`ExtendExisting`) is refused unless the confirming user holds the new `MJ.BizApps.Orders.Coverage.RunAlongside` authorization and the line's `CoverageOverlapReason` is not blank. The check fails closed: without the authorization row, no line can run alongside. The Account Director role holds it.
  - The order lines editor shows a required reason box once the box is ticked, and disables the tick for a user without the grant. Unticking clears the reason.
  - A bundle line's reason reaches the band lines it expands to, as its acknowledgment does.
  - The "Overlapping Subscriptions" query returns `LaterOverlapReason`.
  - New shared helpers: `COVERAGE_RUN_ALONGSIDE_AUTH`, `CoverageOverlapReasonMissing`, `UserCanRunAlongside`, `RunAlongsideRefusal`.

- 4c28b84: Products that always need approval. The confirm gate holds a draft order while a line whose product requires sale approval (`RequiresSaleApproval`, inherited Product -> category chain -> type) has no Approved Price or Scope concession decided under the ConcessionLimit rule. Such a concession is valued at zero when nothing is given away against an engine price, always goes to the ConcessionLimit role whatever the requester's authority, and cannot be decided by its requester. Renewal lines, bundle components and reversals are not held. New exports: `ResolveRequiresSaleApproval`, `SaleApprovalFacts`, `ProductsRequiringSaleApproval`.
- c03ff3d: Signed amendments on concessions. `SignedAmendmentReference` can be set or corrected on an Approved concession after its decision, and is refused on a Pending or Rejected one. New shared view "Concessions: Approved, No Signed Amendment".
- 3f8c3a0: A change to a term's dates is split by kind instead of measured as one number (#307, #507). `SplitTermDateChange` replaces `TermDateChangeDays` and returns the shift (start and end moving together), the days added and the days removed. `MaxTermExtensionDays` again limits days added only, as its column description says: a shift is a term change, not a sales concession, and a shortening is an early termination that is always an exception. `AssessConcession` takes the days added; `ConcessionTierMeasure.TermDateChangeDays` becomes `TermLengthChangeDays`, the days added or removed, so a shift meets no tier's day threshold. New pure rules for the amendment path: `RouteTermShortening` (the ConcessionLimit tier whose thresholds a shortening meets, else finance review; the threshold-free floor tier does not count) and `ShiftNeedsFinanceReview`. A new Orders setting, `TermShiftReviewDays`, is the day count at or above which a shift goes to finance review; empty, the shipped value, reviews every shift. A Duration concession is always a pure extension, so its checks and routing are unchanged.
- 920b008: A booked term's start and end can be moved together, at the same price (#507). `Orders.AmendArrangement` takes a `NewStartDate`; the end follows it unless given. It records a Shift `OrderConcession` valued at zero, which goes through under the `TermShiftReviewDays` setting and at or above it waits for the finance acknowledgment role (`AmendmentAcknowledgmentRole`); the requester cannot decide it. A holder of that role can escalate it to the ConcessionLimit tier it meets with `EscalateOrderConcessionID` (or `OrderConcessionEntityServer.EscalateShift`). An approved shift moves the term, the selling line's service period, the subscription's start when it started with the term, access, and the instalments not yet invoiced when the term's line is all the order bills. Recognition offsets every staged entry dated on or after the effective day, re-spreads the term's whole amount from the new start with a full first period, and corrects periods already behind the effective day with one catch-up or reversal dated that day (`PlanTermShift`). A `Rescheduled` subscription event and the re-cut acknowledgment task record it. A shortening, and a shift combined with an extension, are refused. New check bundle `term-shift` (TS1–TS6).

### Patch Changes

- 3388b7e: `Orders.AmendArrangement` takes an optional `ReferralProgramID` for a referral extension (#529). It is set on the Duration concession the operation records, so in-program days are approved by the program and applied in the call, and more days are recorded Pending. `Preview` reports the program and whether it would approve (`ReferralProgram`, `ApprovedByReferralProgram`). The program's rule now lives in one function, `CheckReferralProgram`, used by the concession and the operation.
- 9e4c8df: An amount change's credit memo has a customer document (#684). `Orders.GenerateInvoice` and `Orders.SendDocument` take `OrderConcessionID` and render the credit memo that approved change issued: its number, the line's net and tax credited, the invoice or order it was applied to, and the credit left to the customer (refunded when they asked for it). It is built from what the approval logged on the `AmountChanged` subscription event, not recomputed. `Orders.SendDocument` sends it by email also when the order's company invoices through Bill.com, which carries no credit memos, and another concession still pending on the order does not hold it. Re-rendered invoices show the credit: an instalment invoice lists the memos that credited it and asks for its balance, and a whole-order document subtracts each approved amount change's memo and schedule reduction, as the order's balance does. The acknowledgment task for an amount change with a memo tells accounting to send it. Integration checks AC7–AC9 render the memo and the credited invoices.
- 008f08f: Concession approval tasks find each approver's Person through the user's own People link first: `LinkedEntityRecordID`, when the user's `LinkedEntityID` is People or an IS-A subtype of it. `People.LinkedUserID`, which bizapps-common deprecated and a platform that binds users through a People subtype leaves empty, is the fallback for users without that link. Before, an approver bound only through a People subtype resolved to no Person, so recording a concession that needs approval was refused.
- adad687: A bundle's component lines now take the bundle line's ship-to, stated start, subscription action and renewal target (#548). A subscription sold inside a bundle goes to the person or organization the bundle line names, starts on the date it states, and renews the subscription it names instead of starting a second one. The renewal target goes only to the component selling the renewed subscription's product; when no component, or more than one, sells it, the save is refused. On later saves of a draft, a component follows a changed bundle line unless its own value was changed on the component.
- a58c964: Payment drivers report a charge's buyer (e-mail and name) and, through `ListChargeItems`, the gateway prices its hosted checkout or payment link sold. Stripe reads them from the charge's billing details and the Checkout Session on its intent. Used to choose the product and buyer of an order created from a charge that matched nothing (#481).
- 2972434: Renewals of subscriptions with a kept card are now charged. A new daily job, `Orders — Charge Renewals (daily)` (Action `Orders.ChargeRenewals`, shipped disabled and set to preview), charges the subscription's renewal card off-session on the renewal order's due day and captures the payment through `Orders.CapturePayment`, dated the business day the gateway took the money. A declined charge, or a demand that the absent customer authenticate (SCA), is retried on the days in the new `RenewalChargeRetryDays` setting (default `3,7,11` days after the due day) and stops at the access cutoff. Each attempt is its own payment intent and a `PaymentSucceeded` or `PaymentFailed` subscription event naming the attempt, the reason and the next attempt day. The gateway idempotency key is the order and the attempt day, so a second run on the same day charges nothing.

  `Orders.SpawnRenewals` now makes a renewal-card subscription's renewal due on the new term's first day, so the access cutoff counts from the first charge. Subscriptions without a renewal card keep the invoice-day due date and are not charged.

  On the payment driver seam: a saved-card charge the gateway declines now returns the intent it opened (`CreateIntentResult.ProviderIntentID`, `FailureCode`, `RequiresAuthentication`), and `OpenPaymentIntent` records it as a Failed intent. A successful saved-card charge reports `CapturedAt`. The Stripe stub answers saved-card charges by Stripe's test card names (`pm_card_chargeDeclined`, `pm_card_authenticationRequired`).

- 3ec829a: Self-serve checkout records two pieces of VAT location evidence on the order beside its billing address (#480): the issuing country of the card that paid, as Stripe reports it, and the country of the buyer's IP address, read from a header the proxy or CDN in front of MJAPI sets. The header is named by the checkout edge's new `IPCountryHeader` setting; unset, no IP country is recorded. A checkout whose countries cannot be resolved still completes, with the value null.
- The `@mj-biz-apps/common-*` pins and floors move to 5.53.0, the release with the Organization form's Staff section, so one copy of each common package installs.
- 5606499: Confirming an order no longer clears `OrderLine.SubscriptionID` or the term's service period on subscription lines (#631). Booking now stamps the journal entry and advances the running totals on the line copies it read and the subscription step saved, instead of the copies held in `this.Lines`, which predate the subscription step and wrote its columns back as NULL. The lines in `this.Lines` then take the booked values without being marked dirty. New integration check SB33 covers it.
- 49a6d65: A Flat-priced line whose price does not divide by the quantity (Flat 100.00 at quantity 3, unit price 33.33) is now worth the flat amount everywhere, not 3 × 33.33 = 99.99 (#579). Pricing stores the rule's figure on the line, `OrderLine.ExtendedAmount`, and the line total, the charge, tax and promotion bases, the journal entry's discount split and the invoice's list amount read it. The invoice no longer prints a one-cent Adjustment or Discount row for such a line, and a draft line saved again or confirmed later keeps 100.00. Changing the quantity or unit price without re-pricing clears the figure, so the line goes back to quantity × unit price. Lines written before the column existed have no figure; the invoice lists one at its net when the gap to quantity × unit price is within rounding (half a cent per unit) and no discount is recorded.
- bc1778f: An instalment invoice on a multi-line order bills each line what it has left after an amount change or a return lowered one of them (#681). Each invoice records what it billed per line and part, and later invoices take that as billed instead of slicing the invoiced instalments again against the lowered lines. Instalments invoiced before the record existed are rebuilt against the lines as booked. A return's reduction is measured against the same figures.
- 17e183d: A tag set by hand on an order line is now written to the line's stored dimension rows when the order saves, replacing the derived value on that axis. Before, only the journal entry used the hand-set tag, so the line's stored tags kept the default and disagreed with what was booked. Clearing the hand-set tag restores the derived value on the next save.
- 0cdc7b6: An order line that names no ship-to is now for the same party everywhere (#622). The subscription holder, the entitlement-grant beneficiary and the gift-card recipient all fall back from the line's ship-to to the order's ship-to, then the order's bill-to (`ResolveLineParty`); grants and gift cards used to skip the order's ship-to. A grant that belongs to a subscription now takes the subscription's holder, so a renewal's access goes to the renewed subscription's holder and an organization filled in from the person's affiliation carries over to the grant. Existing grants and gift cards are not changed.
- 8525cc2: A card payment that matched no order or invoice can become a paid order. The `Orders.CreateOrderFromProviderPayment` remote operation reads a charge from the payment gateway and, in the payment provider's company, creates and confirms an order with one line of the product the caller names, at the charge's gross amount, billed to the buyer the caller names. It records the gateway intent and captures the charge against the order, so the gateway's fee is booked and the bank deposit that follows, net of that fee, matches. It refuses a charge that has not succeeded, has any refund, has no gateway intent, is in another currency, or belongs to an intent Orders opened. The order confirms through the ordinary path, so a charge below the product's price waits on an approved concession, and an order that would total more than the charge (tax or charges) is refused. One order per charge: a repeat call returns the first order and finishes its capture if that had failed. These orders carry `Origin = 'ProviderPayment'`.
- 4f1f89a: `OrderLine.CoverageOverlapReason` (migration `V202610131509`): why a line marked to run alongside existing coverage in its subscription family should be billed as well (bizapps-orders#511). Nullable, with no constraint; confirm is what requires it.
- dfcc809: The charge reconciliation turns a card charge that matched no order into a paid order (#481). On a real run (not Preview), a charge without a payment, on a gateway intent Orders did not open, becomes an order when every gateway price its hosted checkout or payment link sold maps to one product in the provider's price map (`Payment Provider Prices`) and its buyer e-mail finds a person, or carries a name to create one with. The order is created through `Orders.CreateOrderFromProviderPayment`'s path, so the same checks apply. Created orders come back in the output's `OrdersCreated` (and the Action's `OrdersCreated` output) and are not raised; a charge the rules cannot decide is raised as before, with the reason added. A provider with no mapped price is not read and behaves as before.
- 7cc1751: Review fixes. An order created automatically from an unmatched charge books the units the checkout bought, at the charge divided by them; a charge that does not divide into a unit price at the line's four decimals, or a checkout line with a quantity that is not a whole number, is left to finance. Applying an amount change on an order billed as a whole plans against the balance before its own credit memo, so the refund or credit it reports matches the preview (integration check AC11). A return against an instalment-billed order renders a document that asks for the credit memo only, with the part taken off the origin's uninvoiced instalments shown on its own row. A reconciliation run that creates an order for a charge clears the exception an earlier run raised for it. HubSpot payments, which are recorded Unmatched until their deal can be read, no longer fail the poll run on their own. The generated spawn-renewals output type carries the renewal promotion codes.
- 21f2d6e: Pricing filters escape charge codes, promotion codes and fee types with `EscapeSQLString` from `@memberjunction/global`, and refuse price list, category, product and row IDs that are not UUIDs. The UUID guards now live in `orders-entities` and are re-exported from the server package's `sql-guards`, which also re-exports MJ's `EscapeSQLString` in place of its local copy.
- 4c88fcd: The renewal charge pass books money the gateway took but no payment recorded on any day, including after the last retry day and when automatic renewal was turned off or the card deactivated; such an order is only captured, never charged again. The update-card link is sent only once the failed charge's `PaymentFailed` event is saved, so a rerun on the same day cannot send it twice; when the event cannot be saved the order is reported as a failure and the link waits for the pass that records it.
- e43db9f: `Orders.SpawnRenewals` carries promotions flagged `AppliesToRenewals` into automatic renewals. It reads the codes recorded on the line that bought the expiring term, presents the flagged ones on the renewal order, and lets the pricing engine decide whether each still applies. Each candidate reports `RenewalPromotionCodes` (carried) and `UnusableRenewalPromotionCodes` (with the reason); the order notes and the `RenewalOrderSpawned` event record the same. A code that no longer applies leaves the renewal at the undiscounted price. Preview runs the same engine without saving.
- 9c40399: The update-card link follows the person who owns the declined renewal card. On a gift, where the renewal order bills the beneficiary, the e-mail, the checkout session, the payment and the new card are now the buyer's; the old card's gateway customer is reused only when it belongs to the payer, so a card never joins another person's customer. The renewal order's bill-to is unchanged. The link is also refused, on opening and before the payment opens, unless the subscription is Active with automatic renewal on, so a cancelled subscription's open renewal can no longer be paid through it.
- c418914: A renewal card's first failed charge (a decline, or a bank's request that the absent buyer authenticate) now e-mails the subscription's bill-to person a link to pay the renewal with a new card. The e-mail is two new MJ Templates, `Orders: Renewal Payment Link` and `Orders: Renewal Payment Link Subject`, sent through the `Email` delivery channel.

  The link, `<RenewalPaymentLinkBaseUrl>/renew/<token>`, opens the checkout widget that sold the subscription in a pay-renewal mode: it shows the renewal order and the amount due, and pays the open renewal order on-session with no new order and no re-pricing. Paying keeps the new card (same gateway customer, `setup_future_usage`), makes it the subscription's renewal card, and books the payment through the ordinary checkout capture, which restores any access the cutoff suspended.

  The token is the renewal order id, the subscription id and an expiry, signed with HMAC-SHA256; it carries no personal data, expires seven days after the access cutoff, and is refused once the renewal is paid. Configure the secret in the `ORDERS_RENEWAL_LINK_SECRET` environment variable (32 characters or more) and the link address in the new `RenewalPaymentLinkBaseUrl` setting; without either, no link is sent.

  New: `GET /checkout/renew/:token` on the checkout edge, `renewalToken` on `POST /checkout/initialize`, `CheckoutSessionService.InitializeRenewalPaymentSession`, the `renewal-token` attribute on `<mj-orders-checkout>`, and `ReplaceCardOnSubscriptionIDs` / `OwnerOrganizationID` on `SaveCheckoutInstrumentForRenewals`.

- a20dbf0: A finance reviewer can turn a charge-without-payment finance exception into a paid order without leaving the app. On accounting's Finance Exception form, an open `PROVIDER_CHARGE_MISMATCH` exception for a gateway charge Orders holds nothing for shows a panel that asks for the product, the buyer and an optional organization. It calls the new `Orders.ResolveChargeException` remote operation, which reads the payment provider and charge from the exception, books the order through `Orders.CreateOrderFromProviderPayment`, then clears the exception as Corrected with a note naming the order and payment. The caller must hold the authorization to clear finance exceptions; that is checked before anything is booked. Other kinds of mismatch, and charges Orders opened itself, are refused and the panel does not show on them. If the clear fails after the order is booked, running it again clears the exception without booking a second order.
- 78ff171: A draft return line's allocated `DiscountAmount` is recomputed from the origin on each save until the order's money is locked, so a draft whose quantity changes carries the new quantity's share (#668). A return of 4 units of a line sold 4 × 100 less a 50 order-level discount, cut to 2 units before confirming, now carries 25 and refunds −175.00 instead of keeping 50 and refunding −150.00. A discount the caller set is kept: in the same save it is left as stated, and from an earlier save it is recognized by not matching, within a cent, the share the line's previous quantity inherited.
- bc4607f: A return of a Flat-priced line now credits the amount the line was booked at, not quantity × unit price (#651). A full return of Flat 100.00 at quantity 3 credits −100.00 instead of −99.99, and at quantity 7 −100.00 instead of −100.03. The return line takes its share of the origin's `ExtendedAmount`, negated, while it is at the origin's unit price; a stated unit price or amount is kept as stated. Partial returns split the amount, and the allocated `DiscountAmount`, by cumulative rounding, as returned tax already was, so a series of returns gives back exactly what was booked (33.33, 33.34, 33.33). An origin booked before `ExtendedAmount` was stored uses the invoice's test: with no discount and a net within half a cent per unit of quantity × unit price, the net is the amount. A subscription cancellation's reversal line no longer copies the unit price itself; the order save settles it from the origin like any return.
- d77b2bd: Saving the card at checkout for renewals writes it through the wallet's embedded Payment Detail, so the wallet's save no longer fails with "Company cannot be null". A renewal charge whose payment provider is inactive or not configured is no longer logged as an unknown-outcome failure, so the order is not held and a later pass charges it once the provider is fixed.
- 11afb0b: An approved Seats concession adds its seats to the subscription term (#686). Before, it recorded the added quantity and its value, but `SubscriptionTerm.Quantity` kept the seats bought, so grants and renewals ignored the added seats.

  - Approved on a booked term, the term's seat count rises in the approval's transaction and the term's `PerUnit` entitlement grants are resized to it. The renewal, which buys the expiring term's seats, bills them at the full price.
  - Approved on a draft order's line, confirm counts the line's approved Seats concessions with the seats bought when it creates the term.
  - Recording one is refused when the term is not Scheduled or Active, or when its renewal is already placed (the renewal was priced from the old count), and when it adds a fractional number of seats.
  - A Seats concession on a line that bought no term is recorded and valued as before.

- 3869621: A confirmed subscription line keeps its link to the subscription and its settled service period. Booking saved an older in-memory copy of each line after the link was written, which put both back to their pre-confirm values. A line that cannot be saved with its link now fails the confirm with the refusing rule's message instead of confirming without it (#583 item 20).
- b1b4844: A subscription bought at quantity N records N seats on its term (#589). Confirm writes the quantity as entered onto `SubscriptionTerm.Quantity`, before proration scales the line's quantity to price a short first period. Entitlement grants and renewals read the term's seats, so 10 seats bought over a half-length first period now grant and renew 10, not 5. A fractional quantity is refused. The subscription's term cards show the seat count.
- Updated dependencies [e384e15]
- Updated dependencies [9a78b8e]
- Updated dependencies [67e1dbd]
- Updated dependencies [3bbd5d6]
- Updated dependencies
- Updated dependencies [3c16360]
- Updated dependencies [1a69590]
- Updated dependencies [d3ba6b5]
- Updated dependencies [df7ff8d]
- Updated dependencies [49a6d65]
- Updated dependencies [f3ff9c4]
- Updated dependencies [77050bc]
- Updated dependencies [968549b]
- Updated dependencies [3f2f22a]
- Updated dependencies [c0d0b84]
- Updated dependencies [60f4ef3]
- Updated dependencies [8525cc2]
- Updated dependencies [4f1f89a]
- Updated dependencies [4ba919b]
- Updated dependencies [465980d]
- Updated dependencies [49c52df]
- Updated dependencies [dfcc809]
- Updated dependencies [313f19f]
- Updated dependencies [32aa1b2]
- Updated dependencies [55dd0ca]
- Updated dependencies [e51a86a]
- Updated dependencies [7cc1751]
- Updated dependencies [21f2d6e]
- Updated dependencies [a33ca5a]
- Updated dependencies [6f50258]
- Updated dependencies [37f31ea]
- Updated dependencies [3388b7e]
- Updated dependencies [e43db9f]
- Updated dependencies [a20dbf0]
- Updated dependencies [500e533]
- Updated dependencies [59a2c13]
- Updated dependencies [4c28b84]
- Updated dependencies [44a267d]
- Updated dependencies [72f235c]
- Updated dependencies [0ab95c6]
- Updated dependencies [01f209b]
- Updated dependencies [3f8c3a0]
- Updated dependencies [55343b7]
- Updated dependencies [920b008]
  - @mj-biz-apps/orders-entities@5.33.0

## 5.32.1

### Patch Changes

- d120083: The packages' dependencies on each other are caret ranges (`^5.32.0`) instead of exact versions. A host that pins or overrides one package of this app at a later compatible version no longer forces an exact-match copy of its siblings. Changesets keeps the caret and moves its floor on each release.
  - @mj-biz-apps/orders-entities@5.32.1

## 5.32.0

### Patch Changes

- @mj-biz-apps/orders-entities@5.32.0

## 5.31.0

### Minor Changes

- 1f5d3f6: `Orders.CapturePayment` now returns each order effect's `PaymentStatus` (`Unpaid`, `PartiallyPaid` or `Paid`), derived from the order's totals. It was read from a column the order no longer has, so it was always missing. The invoice builder no longer carries the same dead field.

### Patch Changes

- 8f105ee: `Orders.PollExternalPayments` follows the scheduled poll job's state on every run that would write, whoever calls it (#583): with no job installed or the job not Active it refuses and records nothing; with the job in Preview it runs as a preview and says so; only an Active job out of Preview records cash. The rule moved from the Bill.com webhook into `orders-entities` (`ClassifyPollJob`, `ClassifyPollJobs`, `LoadPollJobState`), and the webhook reads it from there. On the External Invoicing queue page, "Check for payments now" is disabled while the job is off, runs as a labelled preview while the job previews, and asks for confirmation before a live run.
- 0ef01d0: Checkout completion creates a new payer's and new attendees' Person records only after the payment checks out, so a refused payment leaves none behind; existing Persons are still resolved first and priced with. A per-unit product line whose quantity differs from the number of unit-detail sets sent is refused at draft and completion instead of booking a different number of units (#583 items 13, 14).
- 98ba1d8: Checkout field discovery sends a value-list field its values as `options`, so the widget's select has choices; a NOT NULL field with a database default is no longer required; NVARCHAR(MAX) (stored as Length -1) maps to a textarea, and the 255 threshold is read in characters. The `checkout-complete` event carries the applied promotion code as `coupon` (#583 items 9, 10, 11).
- 1ea0ecf: The peer ranges for `@mj-biz-apps/common-entities` and `@mj-biz-apps/common-ng` start at 5.52.0 instead of 5.49.0. `@mj-biz-apps/common-server` 5.52.0, which accounting's server package needs, pins `common-entities` 5.52.0 exactly, so a host that resolved orders' floor got a second copy of the common entity classes. With the floor at 5.52.0 the workspace resolves one copy.
- aa84d29: Checkout mints GuestOrder claims through MJ's `IdentityClaimEngineServer` (`@memberjunction/core-entities-server`), with claim e-mails off until a template and the portal base URL are configured. The claim drivers register against MJ's `BaseIdentityClaimDriver` (`@memberjunction/core-entities`); the local stand-in is removed. Redeeming a GuestOrder claim now finds the order's entitlement grants through `OrderHeaderID` (it filtered on a column the view does not have), and reports a failure when they cannot be read instead of skipping them (#583 items 7, 8).
- 0feb8d2: The payment poll gate is per provider (#608). A scheduled poll job that sets `PaymentProviderID` governs only that provider; jobs that set none govern every provider without a job of its own. `Orders.PollExternalPayments` gates each provider in the run separately: a provider whose job is off is skipped, one in Preview runs as a preview, and the run fails only when every provider was skipped. The Bill.com webhook checks the notified provider's jobs. Adds `ClassifyPollJobsFor`, `ClassifyPollJobGroups`, `PollJobProviderID` and `LoadPollJobs` to `orders-entities`; `LoadPollJobState` takes an optional provider ID.
- 6f8bcf7: Bill.com payment poll: the refresh after a capture now fetches each invoice row by its own BILL invoice ref, so a payment that covers several invoices no longer writes one invoice's status and due amount onto another's row.
- 8073f27: The server bootstrap now calls `LoadProductPriceEntityServer()`, so the price-rule collision check survives tree-shaking like its neighbours (#583). `orders-ng` drops the unregistered PriceList, Promotion, Subscription and SubscriptionTerm form components and `BizAppsProductFormComponent` (none rendered as an entity's form), and the parked `transfer-pending/` workspace-tabs copy, which `@memberjunction/ng-ui-components` 6.1.5 now exports.
- Updated dependencies [8f105ee]
- Updated dependencies [1f5d3f6]
- Updated dependencies [1ea0ecf]
- Updated dependencies [52e3762]
- Updated dependencies [f8b53d9]
- Updated dependencies [bcdb1dc]
- Updated dependencies [e98b880]
- Updated dependencies [50de8dc]
- Updated dependencies [0feb8d2]
- Updated dependencies [d462e77]
- Updated dependencies [cb861ae]
- Updated dependencies [06ee0ac]
  - @mj-biz-apps/orders-entities@5.31.0

## 5.30.0

### Minor Changes

- ac78d0d: Access override approvals are assigned and guarded (bizapps-orders#360). A `WaivePaymentHold` or `DeferCutoff` request's approval task goes to the order company's `ApprovalCFOUserID`, or, when that user is the requester, to the role named by the new `AccessOverrideFallbackApproverRole` setting; a request nobody could approve is refused. Only an assignee may decide, never the requester, and an approval after the override's last day is refused. Account Director and Finance may request either override.
- 23d9f7f: A line's `DiscountPct` is now a concession. The confirm gate holds an order whose lines carry a `DiscountPct` until an Approved Price concession covers it, the same as a price below the engine's; one concession covers both on the same line. Recording a Price concession values the discount (gross × `DiscountPct`), so it is Approved inside the requester's Sales Authority and Pending otherwise. A renewal line's carried-forward discount, bundle components and reversals are not counted. The price-below-engine finance exception reports discounts on the same terms. New exports: `LineConcessionTerms`, `LineConcessionFacts`.
- 7fe01d1: `Orders.CheckEntitlement` and `Orders.ListEntitlements` say why access is held and when a past-due renewal loses it (#269). A `Suspended` answer now carries `SuspensionReason`: `AwaitingPayment` (a new purchase waiting for its first payment), `PastDue` (a renewal past the cutoff) or `AwaitingActivation`, or null for a suspension with no recorded reason. While a renewal is past due but still has access, `AccessCutoffDate` is the last day it keeps it, the overdue worklist's `GraceThroughDate`, or an approved cutoff deferral's last day when later. `Decision` is unchanged, so callers matching `Suspended` keep working.
- d8efa9f: Another app can now refuse an order's confirm, through a seam beside the one that refuses a line edit.

  Confirming is where an order stops being a proposal: journal entries are written, a subscription may be created, recognition follows. Orders enforces its own rules — a legal status, a bill-to party, at least one line, a service period where one is needed — but it cannot know that an app upstream has a reason to say "not yet".

  The case this exists for: Sales closes a deal Won, which mints the order; the deal is then reopened to Open; the order is confirmed from the order screen and books anyway, leaving an Open deal sitting on a booked order. Sales already refuses the reverse.

  Nothing registers into this on the day it ships, and it cannot: Sales resolves this package from the registry and cannot call a function that has not been published. `HostOrderConfirmVeto()` returns null until something registers, the check returns early, and no host behaves differently.

- ba20d3e: The `OrderConfirmed` outbound event carries the buyer's checkout answers as `CheckoutAnswers[]` (`QuestionKey`, `QuestionLabel`, `Answer`, `OtherText`), empty when the checkout asked nothing (#322). Confirming an order now writes the answers attached to it: the booking save skipped the order's related collections so it could price the lines first, and that skip also left the answers unwritten. The "Other" text of a select question is capped at the question's own `maxLength`, as the answer is.

### Patch Changes

- 557b6b3: The order form's access overrides panel offers Approve and Reject only to an assignee of the approval task who is not the requester, and Approve only on or before the override's last day (bizapps-orders#517). Everyone else sees whom the request is waiting on. The decision rule (`AccessOverrideDecisionRefusal`) and the assignee read (`LoadAccessOverrideAssignees`) move to `@mj-biz-apps/orders-entities` so the browser and the server share them.
- 573ff96: `Orders.AmendArrangement`'s generated input and output types now match the operation: `OrderHeaderID` and `NewPaymentTermsTypeID` for a change of payment terms, `SubscriptionTermID` and `NewEndDate` optional, and the payment-terms fields of the output. The input interface is declared once, and the server operation uses the generated types.
- 5cd3382: A band-overlap refusal at confirm (and from `Orders.CheckCoverageOverlap`) now offers cancelling the held band first when that would let the line confirm: every overlapping band is an existing subscription that is not already cancelled, and its type's `CancellationMode` is `Immediate`. The message says when to start the new band: the day after the cancellation date, or after the type's grace period when it has one, since grace keeps access and access is what the check reads. Under `EndOfTerm` and `EndOfBillingPeriod`, coverage runs on after a cancellation, so the option is not offered. `FamilyCoverageTerm` and `CoverageOverlap` carry the band's `CancellationMode`, `GracePeriodDays` and whether it can still be cancelled.
- c89ac1b: A refund made at the payment gateway is booked in Orders without a manual step. On `charge.refunded` for a payment Orders opened, the charge's cumulative refunded amount is compared with the refunds Orders holds against the payment; the gateway's refunds not yet held (matched by refund id, or by amount for one recorded by hand without an id) are booked through `Orders.RefundPayment` with their refund ids, so a refund already recorded is never booked twice. What cannot be booked — the payment is not captured, more is refunded than was captured, the amounts do not match, or `Orders.RefundPayment` refuses — is raised as a `PROVIDER_REFUND_NOT_BOOKED` finance exception. A refund remains a concession: it does not cancel a subscription or remove access. New driver call `ListRefunds` (Stripe: `GET /v1/refunds`). New exports: `BookProviderRefunds`, `PlanProviderRefundBooking`, `UnmatchedGatewayRefunds`, `StripeRefundFromObject`, `AddCreatedRange` and the refund types.
- 063bb40: A bundle line is expanded once. Saving a draft again after its lines changed used to add a second set of component lines, doubling the order, and the new set carried none of the edits made to the first, so an overlap acknowledged on a band inside a bundle came back unacknowledged and confirm refused it. A bundle line that already has children now updates them to its current quantity and price instead (a child whose quantity or price was set by hand keeps it). An overlap acknowledgment on the bundle line is copied to its component lines, so a bundle confirmed in one step can acknowledge a band inside it.
- 0db962e: MemberJunction and other BizApps packages are peer dependencies with caret ranges (`^6.1.5` for
  MemberJunction, `^5.49.0` for common, `>=0.21.0` for accounting; no `~`, nothing in
  `dependencies`), so a 6.2 host keeps one copy of each instead of installing a second tree. MemberJunction
  devDependencies and the root `pnpm.overrides` use the same `^6.1.5` floor. Adds `check-dependency-model` to CI.
- 0c4815c: Confirming a saved draft that carries a promotion code records the promotion once. The code rides the order, so the confirm re-decides it, and it used to write a second set of adjustment rows beside the draft's. A save that re-decides a saved order's promotions now removes the earlier promotion rows for those lines first and keeps each line's manual discount. A requested manual discount is consumed by the save that applies it, so saving the same order object again no longer grants it twice, and a single-use code a draft already took is no longer counted against the same order at confirm.
- 036923f: A tax rate, amount or override stated on a draft is kept when the draft is confirmed. The request lived only in memory, so a confirm from a reloaded draft resolved tax from the ship-to address and replaced the stated rows. The walk now reads a saved order's stated tax charges back as requests, and a restated override keeps its reason and the user who made it. A re-price also removes the order's zero-amount tax rows, which have no allocation to reach them by. Requested charges are consumed once the save commits, so confirming the same order object no longer writes them a second time.
- 5d531bf: Confirming a saved draft with taxed lines books balanced entries. Each pricing save re-resolves tax, and the confirm used to add its tax charge rows beside the draft's, so booking credited the tax twice and refused the entry as unbalanced. A save of an unbooked order now removes the earlier tax rows for the lines it re-priced before writing the new ones, and a line re-priced to no tax has its `LineTax` cleared.
- 6c5e3e2: Intercompany is between legal entities, not companies. A Division, Department or Branch uses the books of its legal entity (`AccountingEngineBase.LegalEntityFor`, bizapps-accounting 0.21.0).

  - Payment allocation: cash collected for a line of a company on the same legal entity books no Due To / Due From. The line's receivable is credited in the collector's entry, tagged with the line's dimensions. Between different legal entities the `IntercompanyAccountMatch` is looked up by the legal-entity pair, so the match rows for the legal entities cover every company under them.
  - Account resolution: a Division's line resolves its legal entity's GL accounts. The company default is looked for on the Division's own company record, then on its legal entity's, and the D6 cross-company check compares against the legal entity.
  - A Division with no parent, a parent with no profile, or a loop refuses booking with a message naming the company.
  - The "intercompany entries will be created" hints on the allocation grid and the account-credit page count legal entities.

  Requires BizApps Accounting >= 0.21.0: every `@mj-biz-apps/accounting-*` dependency is `>=0.21.0`, so one copy of `accounting-engine-base` loads.

- d0c3fa6: Two checks of Orders against the payment gateway. A webhook endpoint drift check finds each live provider's endpoint at the gateway (the one whose URL ends in the provider's id) and reports one that is missing, disabled, or does not send every event kind the driver handles; it runs once at server start and as the `Orders.CheckPaymentWebhookEndpoints` Action, and drift is logged as an error and fails the run. A charge reconciliation, the `Orders.ReconcilePaymentProviderCharges` remote operation and Action, matches the gateway's charges and refunds for a window of business days to Orders' intents and captured payments and reports a charge with no payment, a payment with no charge, and a refunded charge whose payment carries fewer refunds; with `Preview` false each is raised as a `PROVIDER_CHARGE_MISMATCH` finance exception. It corrects nothing. Both scheduled jobs ship disabled, the reconciliation in preview. New driver calls: `ListCharges`, `RetrieveCharge`, `ListWebhookEndpoints`, `ListsCharges`. A restricted gateway key needs read access to webhook endpoints, charges and refunds.
- ff4e795: Every verified payment webhook delivery is now recorded in `PaymentWebhookDelivery`, including the ones Orders does not apply: an event kind it does not act on (`kind_not_handled`), an intent it did not open (`unknown_intent`, for example a payment taken in the gateway's dashboard), an unreadable body, a duplicate, an out-of-order event, or one it failed to apply. A redelivery updates its row. The duplicate check now also reads this table, so an event applied earlier is recognised even after a later event replaced the id stamped on the intent. Recording never changes the response the gateway gets. A shared default view, "Payment Webhook Deliveries: Not Applied", lists the skipped and failed deliveries without the kinds Orders does not act on. New exports: `RecordWebhookDelivery`, `FindPriorDelivery`, `DeliveryOutcomeFor`, `WebhookReasonCode` and the delivery types.
- 307859d: A payment webhook event older than the one that set an intent's current status no longer moves the status backwards. `PaymentIntent.LastEventAt` now holds the gateway's time of that event (Stripe `created`) rather than the time Orders received it, and a status-bearing event created before it is answered as already applied and changes nothing; on a same-second tie a settled status (Succeeded, Canceled) is kept. A checkout's gateway read stamps `LastEventAt` too. New exports: `IsOutOfOrderIntentEvent`, `SETTLED_INTENT_STATUSES`.
- Updated dependencies [557b6b3]
- Updated dependencies [573ff96]
- Updated dependencies [9647922]
- Updated dependencies [0db962e]
- Updated dependencies [0c4815c]
- Updated dependencies [036923f]
- Updated dependencies [5d531bf]
- Updated dependencies [7fe01d1]
- Updated dependencies [de9be4d]
- Updated dependencies [d8efa9f]
- Updated dependencies [ba20d3e]
- Updated dependencies [330c0e5]
- Updated dependencies [a1810fd]
- Updated dependencies [f22d329]
- Updated dependencies [d0c3fa6]
  - @mj-biz-apps/orders-entities@5.30.0

## 5.29.0

### Minor Changes

- edea1b5: A typed promotion code and a verified member code no longer stack at the public checkout unless the host says so. `CheckoutMemberDiscountDecision` gains `TypedCode`: `'Replace'` (the default) prices the member code and reports the typed code as not used; `'Yield'` prices the typed code and sets the member code aside with a `MemberDiscountMessage`; `'Stack'` prices both and leaves it to the promotions' own stacking settings. Under `'Replace'` and `'Yield'`, when the engine declines the winning code, the other is priced instead. The draft snapshots only the codes it priced. The element's member-discount notice no longer says "standard rate" when the buyer's own code was priced.

### Patch Changes

- 41efacb: Thirteen Orders operation classes now extend their generated base and so carry its `RequiredScope`: Advance Order State, Amend Arrangement, Apply Account Credit, Cancel Subscription, Check Entitlement, Detect Overlapping Subscriptions, List Entitlements, Preview Price, Price Order, Record Access Override Decision, Refund Payment, Request Access Override and Spawn Renewals. Before this, MJAPI skipped the API-key scope check for them and any valid key could call them. The generated base for Amend Arrangement now carries `orders:subscriptions:write`, the scope its metadata declares. Cancel Subscription's `Decision` dates are typed as ISO strings, the form they already took on the wire.
- Updated dependencies [9d0e76d]
- Updated dependencies [41efacb]
- Updated dependencies [2cec5c3]
  - @mj-biz-apps/orders-entities@5.29.0

## 5.28.0

### Minor Changes

- 07793bc: The overlapping-subscriptions review and the nightly exception check pair bands by subscription family.

  - The "Overlapping Subscriptions" query has a new `MatchBasis`, `SameFamily`: two products with the same `Product.SubscriptionFamilyID`. `SameCategory` (same category and subscription type) now applies only when at least one of the two products has no family; products in different families are never paired.
  - The query returns `LaterOverlapAcknowledged`, the later subscription's `OrderLine.AcknowledgesCoverageOverlap`. Acknowledged pairs stay on the review list.
  - `Orders.DetectOverlappingSubscriptions` raises `SameFamily` pairs whatever `IncludeSameCategory` says, and leaves out a `SameFamily` pair whose later line acknowledged the overlap.

- d3b9c7d: The renewal pass reprices each renewal instead of copying the prior line: a first-term discount lapses unless the subscription carries it, a price typed below list lapses to the prior list price, a product with an Active successor renews as the successor at its list price, and an annual increase (subscription, product, category chain, then company) applies when the new term crosses an anniversary of the subscription's start. Every candidate, preview included, reports its base price, increase and final price; the order notes and renewal event record them. A line the pass priced is exempt from the concession gate while its price is unchanged. New field categories place the renewal inputs with each entity's renewal and default settings.
- 93213ea: A different band of the same subscription offering no longer books a second, overlapping subscription without anyone noticing.

  Confirm found an existing subscription by product, so a holder with coverage under one band who ordered another band got a new subscription for the same dates, billed and recognized alongside the first.

  - A product joins a subscription family (the `SubscriptionFamily` table, one per selling company) through `Product.SubscriptionFamilyID`, picked on the product form's Subscription section. A product can only join a family of its own company, and not a family marked inactive; a family's company cannot change once saved.
  - At confirm, a subscription line whose term overlaps the holder's coverage under another band of its family, within the product's company, follows the stricter `ConcurrencyMode` of the two bands' types (`RejectDuplicate`, then `ExtendExisting`, then `AllowMultiple`): `AllowMultiple` proceeds, `RejectDuplicate` refuses, and `ExtendExisting` refuses unless the line sets `OrderLine.AcknowledgesCoverageOverlap`. The refusal names the family, the subscription and the overlapping dates, and says to start the band after the existing coverage ends or to mark the line to run alongside it. Two bands on one order are checked against each other.
  - A cancelled subscription still counts until its coverage ends: its terms that are not Canceled or Lapsed count in full, and a Canceled term counts through `Subscription.EndDate`.
  - `Orders.CheckCoverageOverlap` (new, read-only): runs the same check over a saved draft. The order lines editor calls it after each save and shows the result on the line, with the acknowledgment checkbox ("Run alongside the existing coverage. Both will be billed.") where it applies.

  Products with no family behave as before.

  An organization-held subscription bought with a contact person is now found again at confirm (#317). The subscription stores that person, and the lookup required it to be empty, so a re-order of the same product booked a second subscription without `ConcurrencyMode` running. Under `Organization`, and under `Holder` when no person was resolved, the lookup now matches the organization whatever person is stored. Under `Holder` when a person was resolved, and for seats under `Individual`, it matches the exact organization and person, so a coworker's purchase at the same organization does not extend another person's subscription. Under `Holder`, when the organization was stated on the line or the order rather than inferred from the person's employer, the lookup also matches that organization's subscription stored with no person, so a re-order naming a contact extends a subscription first bought with none. The same rule applies to the family check above. Among several matches, an Active or Trialing subscription is chosen first, then a Paused one, then a Canceled one, and among equals the one stored for the ordered person, then the newest.

  A product created on the server takes its product type's defaults again. The server's product class extended the generated class instead of `ProductEntity`, and replaced it, so a product saved there with only a type failed for lack of a revenue recognition type and left the subscription type and taxability empty.

### Patch Changes

- 01810a7: The Subscription and Project / Implementation product types now default to the `OnFirstPayment` grant timing. A new order for a product of either type, with no timing set on the product or its category, holds its entitlement grants until the first payment arrives; a renewal keeps access until it is `RenewalAccessCutoffDaysPastDue` days past due. Grants already written keep the timing they were confirmed with.
- a2dc752: Build and run on MemberJunction's 6.1 LTS line (`~6.1.5`), the host LTS version, with one copy of each MJ package. Generated code is regenerated by MJ 6.1.5 CodeGen from a database built from migrations: Order Lines load over GraphQL again (`OrderHeader` has its `@Field`), every entity reports field-level security, and every non-trivial CHECK constraint has a matching `Validate*()` method.
- Updated dependencies [a2dc752]
- Updated dependencies [c5ea664]
- Updated dependencies [d9d9413]
- Updated dependencies [d3b9c7d]
- Updated dependencies [93213ea]
- Updated dependencies [6777eb5]
  - @mj-biz-apps/orders-entities@5.28.0

## 5.27.0

### Minor Changes

- d1cfdcf: The Bill.com rail invoices an order once, through the order company's connection, whatever company owns each product, so payment arrives at the order's company and the intercompany legs move each product company's share. The external invoicing worklist offers one whole-order unit per order, for the order's company, numbered as the order. Issuing refuses a product company named for a whole-order unit, and refuses to send beside a per-company invoice an order already holds from before this release, naming the invoice to cancel. Instalments are unchanged: each is its own unit, through the rail of the company on the row.
- d1cfdcf: An order is invoiced as one document, from the order's company, whatever company owns each product: one per instalment when it has a schedule, one for the whole order otherwise. The -A/-B company letters are gone from new document numbers. Only an instalment of a schedule written per product company before this release, on an order that had already issued under it, is still rebuilt per company under the number it froze. Asking for a product company's document (`OnlyCompanyID`, the `CompanyID` action input) now returns a refusal with result code `NOT_ORDER_COMPANY` that names the order's company. `Orders: Generate Invoice` no longer returns `SPLIT_BY_COMPANY`.
- d1cfdcf: A payment schedule now belongs to the order's company: new rows are stamped with the order header's CompanyID and together bill the whole order, whatever company owns each product. The ledger stays per product company: `CompanySlices` divides each row among the companies whose lines it bills, tying both ways, and the booking switch, the cash split, the deposit release and the instalment billing entry all read the schedule through it. Issuing an instalment on a multi-company order posts one billing entry per product company under one document number, with no company letter. Renewal orders get one schedule row for the whole order. Rows written per company by an order that had already issued an instalment keep working as before.

### Patch Changes

- a023cbc: A payment captured in the same save that creates its payment detail (the payment form's Capture & Book on an unsaved payment) no longer fails with "Could not read the payment's instrument to book a gift card redemption: no such record". The gift card lookup ran before the save wrote the new detail; it now reads a new or edited detail from memory and only reads the database for an unchanged saved one.
- b9900b7: An order line for a product written outside the API process after it started (a catalog loader, raw SQL, another replica) no longer fails with "CompanyID: Company cannot be null". `OrdersEngine.EnsureProducts` / `RequireProduct` reload the product catalog once on a cache miss; the company stamp, subscription term and service period, journal-entry and progress recognition lookups use them, and fail naming the product when it is still missing.
- Updated dependencies [b9900b7]
- Updated dependencies [148b74c]
- Updated dependencies [d1cfdcf]
  - @mj-biz-apps/orders-entities@5.27.0

## 5.26.0

### Minor Changes

- 3ebb622: Booking now obeys the dimensions a GL account link requires (`GLAccountLinkDimension`). Confirm, progress recognition and instalment billing refuse an order line whose journal entry lines lack a dimension their account's link lists, after Dimension Defaults, derived tags and the line's own tag are merged. The error names the line, the role, the account and the missing dimension codes, and nothing is posted.

  **Upgrade note:** a host with dimensions listed on GL account links but no Dimension Defaults loaded will start refusing those bookings. Load Dimension Defaults (or remove link dimensions that are not meant to be enforced) before upgrading.

- d1fd2e0: Progress attestation warns on the date entered instead of on posted batches. `Orders.RecordProgress` no longer returns `ClosedPeriodWarning`: a Posted journal-entry batch in the month said nothing about whether finance had closed it once batches are built daily, so every past month warned. It now returns an advisory `BackDatedWarning` when `MeasurementDate` is two or more months before the current business month, and `FutureDateWarning` now fires for any date after today rather than after the current month's end. The prior month and earlier in the current month do not warn. Both are advisory on preview and post, supersede included. The supersede's reversal and catch-up dating is unchanged. The attestation screen shows the new warning in the preview, the confirm dialog and the notice after posting.

### Patch Changes

- bf3ed93: `Orders.CancelSubscription` now cancels the subscription's later terms too (#406). A term that starts after coverage ends, such as a renewal booked ahead, is stamped Canceled and reversed in full on the same reversal order, whatever the type's refund mode; the policy is `SubscriptionBehavior.DecideLaterTermCancellation` and can be overridden. The output, preview included, gains `LaterTerms` and `TotalRefundAmount`, and the lifecycle event records the later terms. A request that falls before every term now acts on the next term to start rather than the latest. A whole term sold on an instalment-billed order, which every automatic renewal is, is reversed as an order-line return is: booking credits what was invoiced and withdraws the instalments not yet invoiced. Only part of a term on such an order still refuses the cancel. The reversal order points at the order that sold the first reversed term, so it takes that order's addresses.
- 8ab937f: Self-serve checkout refuses a purchase the buyer already has (#323). The draft step refuses when the resolved Person holds an Active or Trialing subscription to a product on the draft, and a host can refuse for its own reasons by registering a `CheckoutPrePurchaseCheck` subclass. The payment-intent step runs both checks again. The draft now resolves the Person again when the buyer changes their e-mail. `<mj-orders-checkout>` shows the refusal and, when the reason is an existing subscription, dispatches a `checkout-already-subscribed` DOM event whose detail carries product ids and no personal data.
- 8df4d53: Confirm now says when it moves a subscription line's service dates. A line for a product the subscriber already holds extends that subscription and starts the day after current coverage ends; the stated start used to disappear with only a server log line. The confirm records the stated and settled dates on the subscription's `Extended` event, `OrderHeaderEntity.Confirm()` reloads the lines and returns the moved lines, `OrderHeaderEntity.LoadDisplacedTermStarts()` reads them back for a booked order, and the order form shows a notice after Confirm and whenever the order is opened.
- 5ca8b93: A subscription line can now say what confirm should do when the customer already holds the product. The line editor finds the live subscription and asks: add the line as that subscription's next term, or start a new subscription that keeps the line's dates. The answer is stored in `OrderLine.SubscriptionAction` and applied by `SubscriptionBehavior`; a `RejectDuplicate` type still refuses a second subscription. A new subscription now starts at term 1 even when the subscriber holds another one; it used to continue the other subscription's term count.
- d0b9bbd: One rule for which Person an e-mail address means, shared by the checkout and the entitlement reads. When several Persons carry the same address, the checkout used to take whichever row came back first, and `Orders.CheckEntitlement` / `ListPersonEntitlements` answered no grant. Both now use `ResolvePersonByEmail`: the Person that already has Orders activity (an order billed to them, a subscription or grant for them), then the oldest, then the lowest ID. A returning buyer stays on one Person, and an entitlement check by e-mail answers for the Person the purchase went to.
- 2b8d2a5: Reject a bill-to name or invoice number too long for the invoice rail instead of failing at send time. When an order whose selling company invoices through Bill.com is created, changes payer, or books, the bill-to organization or person name is checked against BILL's customer name. The check runs again before the BILL customer is created, and the invoice number is checked against BILL's before the invoice is sent. The message names the field and the limit, and nothing is truncated. Limits come from the BillCom connector's integration metadata.
- f697eee: `Orders.SpawnRenewals` renews a subscription every cycle, not only the first (#267).

  The idempotency guard treated any order line naming the subscription in `RenewsSubscriptionID` as this cycle's renewal, and returned true on both of its branches. Once a subscription had renewed once, every later cycle was skipped as "a renewal order already exists for this term", and the subscription ended at the close of its second term.

  The guard now counts only a renewal line on an order that is not voided and that has not yet produced a term. Earlier cycles' renewals each booked a term naming their line, so they no longer count. A renewal drafted or quoted by hand for the current cycle still holds the job off, so the customer is not billed twice. A voided renewal no longer blocks the job.

- Updated dependencies [bf3ed93]
- Updated dependencies [8df4d53]
- Updated dependencies [8dd30b8]
- Updated dependencies [25b0dd1]
- Updated dependencies [d1fd2e0]
- Updated dependencies [aab09c1]
  - @mj-biz-apps/orders-entities@5.26.0

## 5.25.0

### Patch Changes

- Updated dependencies [00f6713]
  - @mj-biz-apps/orders-entities@5.25.0

## 5.24.0

### Minor Changes

- 36b3869: The anonymous checkout now keeps the buyer's card when the order sells an auto-renewing subscription, so the renewal can be charged later. Before paying — when the order does not exist yet, so the decision is made from the products in the priced draft — it reuses or creates the buyer's gateway customer (found through their own wallet, never by e-mail; a first-time buyer with no person record yet gets a customer opened for the checkout session, and the card is filed under the person completion creates) and asks the gateway to keep the card (`setup_future_usage: off_session` on Stripe); after the capture books, it files the card in the buyer's wallet (`PaymentDetail` + `CustomerPaymentMethod`) and sets it as each new subscription's renewal card (new `Subscription.DefaultCustomerPaymentMethodID`). Keeping the card is fail-soft: a failure is logged and never blocks or reverses the sale.

  A widget can require an automatic-renewal agreement (`autoRenewConsentText`): the widget shows a required checkbox, the server refuses to open a payment intent without it, and the checkout session records the widget's own wording and the time (new `CheckoutSession.AutoRenewConsentAt` / `AutoRenewConsentText`).

  New on the payment driver seam: `BasePaymentProvider.EnsureCustomer` (with `CheckoutSessionID` as an owner for a buyer with no person yet), `CreateIntentRequest.SaveInstrumentForReuse`, and `RetrieveIntentResult.Instrument` (the paid card's token and display fields). Charging the kept card at renewal is not in this release.

- 4f68e25: Public checkout can apply a verified-member discount. A host sets `member-token` on `<mj-orders-checkout>`; `/draft` passes it to the `BaseCheckoutMemberDiscountResolver` the widget names in `Configuration.memberDiscountResolver`, which returns a promotion code priced through the promotion engine. The session keeps the code, never the token, and `/complete` re-prices and books with it. A rejected token prices at the standard rate with a message; a token sent to a widget that cannot verify one is refused. The checkout total now includes line discounts, which it previously omitted. It also now includes tax and charges, so a taxable product sold through the public checkout charges tax at checkout; before, the charge left tax out while the order still booked it. If a settled payment no longer covers the re-priced total at `/complete` (for example, the member promotion ended after the draft), no order is booked, the buyer gets a plain message, and a checkout alert is raised so staff can refund.
- 5c49cb5: A typed promotion code that belongs to a member promotion is refused at the public checkout, so a member price needs a verified token. `BaseCheckoutMemberDiscountResolver` gains `IsMemberPromotionCode`; `/draft` asks every registered resolver before pricing a typed code and refuses one any of them claims. The base implementation claims every code, so a host's resolver must override it to name its own codes, or typed codes stay off at every checkout.
- 297fe94: A posted progress observation can be superseded, so a mistyped date no longer freezes the line. `Orders.RecordProgress` takes an optional `SupersedesMeasurementID` naming the line's latest observation; for a user holding the new `MJ.BizApps.Orders.Progress.Supersede` authorization (shipped with an `Orders Revenue Supervisor` role, assigned alongside Engagement Lead because a supersede is itself an attestation and still needs `MJ.BizApps.Orders.Progress.Attest`), it reverses that observation's recognition on the observation's own date — or, when that month already has a Posted batch for the line's company, on day 1 of the first later month without one (returned as `ReversalDate`; a failed batch read refuses the supersede) — then posts the new observation's catch-up from the restored total, booked no earlier than that reversal date so nothing new posts into the closed month (returned as `CatchUpDate`; the observation keeps the date the supervisor chose) — all in one transaction, with no row edited. `OrderLineProgressMeasurement` gains `SupersedesMeasurementID` (at most one row per observation, by filtered unique index) and `ReversalJournalEntryID`; a superseded row stays Posted and immutable and stops counting as the line's last observation, in the ordering guard and on the worklist. `UQ_OLPM_Period` becomes a unique index filtered to observations that replace nothing, so a replacement may carry the replaced observation's date and a wrong percent is corrected on the day it was attested. A measurement date after the current business month's end now returns an advisory `FutureDateWarning` on preview and post; forward dating is still allowed. The attestation screen offers "Supersede last" to users with the grant and shows the new warning in the preview and the confirm dialog; the same users get "Show 100%", since the worklist omits completed lines and a mistyped 100% must stay reachable.

### Patch Changes

- 21ade73: Checkout account step: every `Created` account now gets the verification wording (#395). After the buyer sets a password the widget tells them to verify the e-mail before signing in, instead of saying they can sign in straight away when the host left out `VerificationRequired`. `/checkout/account` reports `VerificationRequired: true` for every `Created` account. `CheckoutAccountResult.VerificationRequired` is deprecated and ignored; hosts need not set it.
- 5939a65: The public checkout's success screen says whether the buyer's access is ready. `POST /checkout/access-status` reduces the order's outbound deliveries from consumers that declare `GatesAccess` to `Ready`, `Pending`, `Failed` or `NotTracked`; the success screen polls it for up to a minute, in a rate-limit window of its own so polling cannot use up the buyer's allowance for the password step, shows copy the widget can override in `accessMessages`, dispatches `checkout-access-state`, and follows `redirectUrl` once the state settles. With no gating consumer nothing changes.
- fee2c37: Self-serve checkout collects the buyer's billing location and refuses payment without it, and payment
  intents refuse any currency but USD.

  - The checkout widget asks for billing country, state or province (US, CA and AU) and postal code, from
    ISO 3166 lists. `CheckBillingLocation` and the lists are exported from `orders-entities`.
  - `CheckoutSessionService.UpdateDraft` takes the location as a new argument before `contextUser`,
    prices tax from it, and returns the tax in `Tax`. A draft, payment intent or completion without a
    valid location is refused.
  - `CompleteCheckout` records the location as a Common `Address`, links it to the buyer as their Billing
    address, and sets it as the order's bill-to and ship-to address.
  - `OpenPaymentIntent` refuses a currency other than USD (`SUPPORTED_PAYMENT_CURRENCY`), since orders do
    not record a currency. A widget with no configured currency opens in USD.
  - `OrderPricingContext.ShipToAddress` lets a caller price tax for a location that has no Address row yet.

- 54d4e4a: Checkout: when a later draft changes the session's e-mail, the payer Person is resolved again for the new address (or left for completion to resolve or create), so pricing and the order's bill-to and ship-to follow the new e-mail. Booking the settled payment now restamps the payment intent's bill-to person with the order's when an earlier intent still names the previous payer (#393).
- 7126955: After a confirmed checkout, the redirect to `redirectUrl` carries the order number as `?order=<number>` (both the Angular element and the fallback host page), so the landing page knows which order completed. A widget can set `sendReceipt: true` to have the payment gateway e-mail its own receipt to the buyer: the intent carries a new `ReceiptEmail` (Stripe `receipt_email`). The e-mail is hashed into the intent's idempotency key, so a buyer who changes their e-mail can still reopen payment.
- 3b94fb5: The anonymous checkout takes a promotion code when the widget sets `allowCoupons: true`. The widget shows a promo-code field with Apply; `/draft` accepts `promotionCodes` (at most one, trimmed, up to 60 characters; refused when the widget doesn't take codes), prices it through the promotion engine and returns `AppliedPromotionCodes`, `UnusablePromotionCodes` (with the engine's reason) and `Discount`. An unusable code is priced without and not kept. The applied code rides the session snapshot, so `/complete` prices and books the order with the same code — the engine writes the adjustment and counts the redemption, and the total still equals the amount paid. If the server's total differs from what the buyer was shown, the first Pay press stops and shows the new total. Promotions on renewal orders are not in this release.
- 266995a: The order header Total now includes tax and charges when lines are priced in the browser (#405). Both pricing paths read a priced line back through one shared helper, `ReadPricedLineAmounts`, so the local path's gross is net plus charges plus tax, matching `Orders.PriceOrder`.
- 71ad081: A return refunds the tax its sale collected, in the jurisdictions that collected it.

  A reversal line's tax is no longer resolved from the return's own ship-to address and date. It is
  the origin line's tax charges, per jurisdiction, scaled by the quantity returned and negated, with
  cumulative rounding so a series of partial returns refunds exactly what was collected. Before this, a
  return that named no address refunded no tax, and one that named an address refunded at that
  address's current rate.

  A return of a line billed by instalment refunds no tax: its tax reaches the ledger one instalment
  at a time, so a share of the line's tax would debit Sales Tax Payable for tax never invoiced. The
  test is the one the credit memo uses, so the two cannot disagree about a line.

  A reversal order that states no address now takes its bill-to and ship-to from the order it
  reverses, and a reversal line its origin line's ship-to; confirm copies the origin's address
  snapshot rather than re-reading the Address row. A subscription cancellation now records the order
  it reverses.

- 09e42d1: `Orders.CheckEntitlement` and `Orders.ListEntitlements` deny an `OnPaidInFull` grant, or an `OnFirstPayment` new purchase, from the day after its order's approved `WaivePaymentHold` ends unpaid, instead of granting until the nightly `EnforcePaymentGatedAccess` job suspends the grant (#404). The read path uses the job's `DecideGrantStatus` and `ApplyAccessOverrides` on the business-time-zone day, only ever tightens access, applies whether or not the renewal cutoff is on, and fails closed when the order's payment facts cannot be read. New pure helper `ReadTimeWaiverExpirySuspension`; the internal loader `LoadReadTimeCutoffSuspensions` is now `LoadReadTimePaymentSuspensions`.
- Updated dependencies [5939a65]
- Updated dependencies [fee2c37]
- Updated dependencies [36b3869]
- Updated dependencies [4f68e25]
- Updated dependencies [7126955]
- Updated dependencies [3b94fb5]
- Updated dependencies [266995a]
- Updated dependencies [59efbe7]
- Updated dependencies [297fe94]
- Updated dependencies [71ad081]
  - @mj-biz-apps/orders-entities@5.24.0

## 5.23.1

### Patch Changes

- Updated dependencies [b49eff4]
- Updated dependencies [529fe84]
  - @mj-biz-apps/orders-entities@5.23.1

## 5.23.0

### Minor Changes

- cd97084: Paid checkouts now record each post-payment step (Confirm, Capture) in `CheckoutSessionStep`: every attempt, its source (checkout, webhook or replay), and how it ended. A shared view, "Checkouts: Needs Review", lists failed steps and steps left running for more than 15 minutes. `Orders.ReplayCheckoutStep` lets a holder of `MJ.BizApps.Orders.Checkout.Replay` (the new Checkout Operator role) re-drive a failed Capture through the same idempotent CapturePayment. Replaying a succeeded step does nothing, and Confirm is not replayable. The terminal-capture Task is now raised once per terminal failure instead of once per replay.
- 8fe29eb: Route Pending concession approvals through the tasks app.

  A Pending concession held the order's confirm and document send, and nothing told an approver it was
  waiting.

  - Recording a Pending concession raises its own `APPROVAL_REQUEST` task in the tasks app, titled
    with the order, the concession and its amount (for example `SO-1042: 25% discount, 3,000.00`).
    The task links the order and that concession. `OrderHeader.ApprovalTaskID` points at the order's
    most recent open approval task.
  - The task is assigned to the active holders of the `ConcessionLimit` rule's role, other than the
    requester, through the active `MJ_BizApps_Common: People` record linked to each holder's user:
    the tasks app notifies and lists assignees by person. A holder with no such record is skipped and
    logged.
  - Recording a Pending concession is refused when the tasks app is not installed, or when no holder
    of the rule's role other than the requester has a linked person record.
  - A terminal decision recorded on the task approves or rejects only that task's concession, as the
    user who recorded it, with the decision's note. The concession's own role check still applies.
    When the concession refuses the decision, it stays Pending, a fresh task is raised for it under
    the same title, the order points at that task, and the reason is recorded on the refused task.
  - Withdrawing a Pending concession cancels its task and removes its link. Deciding it on its own
    record completes its task when approved and cancels it when rejected.
  - `@mj-biz-apps/tasks-entities` is a required peer dependency of
    `@mj-biz-apps/orders-core-entities-server`, `>=1.4.1 <2.0.0`.

- 348b2ab: Value a concession however it is delivered, and approve it before the customer sees it.

  The sales guardrails valued a concession only as a percentage off price, so a term extended at no
  charge, seats added at no charge or a product added at no charge computed to 0% and cleared every
  check.

  - New `OrderConcession` entity. A concession is valued on save at the arrangement's own rate: a term
    extension at the term's amount over its length, a typed price at its reduction from the engine
    price, added seats at the line's unit price. Within the requester's `SalesAuthority` it is Approved
    on save; outside it, it is Pending until a holder of the `ConcessionLimit` rule's role approves or
    rejects it. Each records the delivery form and a reason category (Retention, Referral, Other).
  - `SalesAuthority` gains `MaxConcessionValue` and `MaxTermExtensionDays`. An extension at or above
    `MaxTermExtensionDays` needs approval, so a limit of 30 escalates a 30-day extension. A manual discount now
    escalates on either its percentage or its absolute value. For Duration and Seats concessions an
    unset limit grants no authority.
  - `SalesRule.RuleType` gains `ConcessionLimit`.
  - An order cannot be confirmed, and its documents cannot be sent, while a concession on it is Pending,
    or while a line on an unconfirmed order carries a stated price below its engine price with no
    approved concession covering it. Every line with a stated price is checked, whether it was typed in
    the editor or set through the API, except a bundle component, priced at its share of the bundle,
    and a reversal, priced from the line it unwinds. The order itself still saves.
  - A removed draft line takes its concessions with it, including decided ones.
  - A saved `SubscriptionTerm`'s `StartDate`, `EndDate` and `Amount` can no longer be edited. Extend a
    term by recording a Duration concession.

- 43cb51e: Limit concessions as a share of the order's net total, in every delivery form (#306).

  - `SalesAuthority` gains `MaxConcessionPctOfContract`. Every concession on an order that is not
    Rejected, together, is measured as a share of the order's net total (its lines after discounts,
    before tax and charges, reversal lines left out). At or above the limit, a concession needs
    approval, whatever its delivery form. With the limit set, an order with no net total needs
    approval too.
  - Each `OrderConcession` records the `OrderNetTotal` and `CumulativeShare` it was measured against.
  - An unconfirmed order whose share has since reached the limit of a concession approved on the
    requester's own authority cannot be confirmed until that concession is withdrawn and recorded
    again. Such a concession can now be withdrawn while its order is not confirmed.

- 69060ae: A nightly check raises a finance exception for each pair of live subscriptions for one holder whose terms overlap (finance exception type `OVERLAPPING_SUBSCRIPTION`). The new remote operation `Orders.DetectOverlappingSubscriptions` reads the type's settings through `Accounting.GetFinanceExceptionTypes` and does nothing when the type is missing or inactive, runs the saved query "Overlapping Subscriptions", leaves out same-category pairs when `IncludeSameCategory` is false, and raises through `Accounting.RaiseFinanceExceptions`: one exception per pair against the later subscription, dated to the business day, attributed to whoever confirmed the later order, with no creator restriction when that is not recorded (a booked order's confirmer cannot be filled in later, so an unresolved row could never be cleared). A re-run raises nothing new. A pair that could not be raised is reported and fails the run. The `Orders.DetectOverlappingSubscriptions` Action is the scheduler's way in, and the daily job "Orders — Detect Overlapping Subscriptions (daily)" ships disabled. Requires the BizApps Accounting release that provides the finance exception operations.
- 498ce77: Payment intents carry a description, so a gateway dashboard shows what a charge was for: the first line's product, "+N more" for further lines, and the order number (#327). `CreateIntentRequest` and `OpenIntentRequest` take an optional `Description`; `OpenPaymentIntent` builds one from the order when a caller passes an `OrderHeaderID` and no description, which covers renewal and back-office charges. Drivers gain `UpdateIntent`, implemented for Stripe. A checkout opens its intent before the order exists, so it describes the products first and sends the order number and `OrderHeaderID` to the gateway once the order is committed. The `Orders.OpenPaymentIntent` action takes a `Description` input.
- dfa3dc8: A confirmed order's payment terms change only through an approved Terms concession.

  `OrderConcession` gains a `Terms` delivery form carrying the prior and new payment terms; its value is the
  change in days to payment. It always goes to approval and the requester cannot decide it. Approving it moves
  the order's terms and its due date to the order date plus the new terms' days. The order entity and trigger
  51018 refuse a direct edit. `Orders.AmendArrangement` takes `OrderHeaderID` and `NewPaymentTermsTypeID` to
  preview or record the change. The due date stays correctable without approval.

- b5e97d0: An approved Duration concession now extends its term.

  Approving the concession applies the extension in the same transaction:

  - The term's `EndDate` and its line's `ServicePeriodEnd` move to the new end.
  - Every staged `RevenueRecognition` entry dated on or after the effective date is mirrored on its own date, and what those entries were going to recognise is spread again from the first of them to the new end, using the term's own driver and cadence. There is no catch-up and no receivable entry.
  - Access grants that follow the term run to the new end.
  - An `Extended` subscription event names the concession and pairs each offset with the entry it offsets.
  - A task is assigned to every active holder of the acknowledgment role except the requester, carrying the old and new schedules.

  The renewal follows the new end because `SpawnRenewals` reads the latest term.

  An extension is refused, both when it is recorded and when it is approved, if:

  - the term's renewal is already placed;
  - an entry it would offset is already in a journal-entry batch;
  - no acknowledgment role is configured (the new `AmendmentAcknowledgmentRole` setting, empty by default); or
  - nobody but the requester holds that role.

  `Orders.AmendArrangement` previews an extension without writing anything, or records it. A change of amount is refused for now.

  A booked term's dates can still be changed only through this path. The server subclass `SubscriptionTermEntityServer` admits the amendment's own write and no other.

### Patch Changes

- 319018d: Checkout widgets can offer choice groups ("choose N of M") in `Configuration.choiceGroups`: options, `min` and `max`. The widget renders them as checkboxes and keeps Pay disabled until each group has its minimum. `/draft` accepts `choices`. The payment intent and completion refuse picks outside `min`..`max` or options not in the list. `CompleteCheckout` records each pick on the order line as an Order Line Choice before `Confirm()`. A Product Entitlement with `ChoiceGroupKey` / `ChoiceOptionValue` set is granted only on a line carrying that pick, and `Orders.SpawnRenewals` copies the picks onto the renewal line so those entitlements renew. The shared check is `CheckCheckoutChoices` (`checkout-choices.ts`).
- afbfd22: A cleared Bill To Person stays cleared. The server save fills party defaults only from what changed in that save, and never copies the ship-to person into an empty bill-to, so a cleared party field is not refilled by that save or a later one. Clearing or replacing a person takes the ship-to person and employer organizations that were filled in from them along with it, and a replacement person brings their own ship-to copy. Values the user set are kept. The order form no longer shows the name of a party that was cleared.
- bf20bfa: A concession's `OrderNetTotal` and `CumulativeShare` are measured again when it is decided, not only when it is recorded. The record shows the share the decision was made at, not the one the draft had when the concession was recorded.
- 44ba79b: Move to MemberJunction 6.1.4 (the 6.1 LTS line) from 6.1.0-edge.5, and require BizApps Accounting 0.17.0 or later, the first release with the finance exception operations that progress posting, the overlap check and the below-engine check call. `mjVersionRange` is now `>=6.1.4 <7.0.0`.
- a05a122: Outbound events: Orders tells registered `OrdersOutboundConsumer` subclasses when a sale confirms (renewals included; not returns, cancellations, amendments or credits) and when an entitlement grant is created or its status changes. Events are recorded in the same transaction as the change (a transactional outbox) and sent after it by the new `Orders — Dispatch Outbound Events` scheduled job and, for a completed checkout, right after `/complete`. Delivery is at least once with a stable event id, retried with backoff (a `Deliver` call is bounded at 30 seconds) and dead-lettered after 24 hours. A new `EntitlementGrantEntityServer` records grant changes whoever makes them. With no consumer registered, nothing is recorded. See `docs/outbound-events.md`.
- 78878b3: `Orders.DetectOverlappingSubscriptions` uses AccountingBridge's finance exception contract and operation lookup instead of its own copy, so every orders detector changes in one place when accounting's contract does. Behaviour is unchanged: a refused batch is still reported pair by pair and later batches still run.
- 7d375f5: An order line refuses a `ParentOrderLineID` unless bundle expansion wrote it. The concession confirm gate does not re-price a bundle component, so a parent set through the API would have let an ordinary line skip it. Clearing a parent is still allowed. Integration check BN13 covers the refusal.
- 69aff1b: Record a booked line priced below its engine price with no approved concession as a finance
  exception.

  - The booking save raises `PRICE_BELOW_ENGINE_UNAPPROVED` through `Accounting.RaiseFinanceExceptions`,
    inside the booking transaction, for each line whose stated price is below its engine price by more
    than any Approved concession on it covers. The amount is the uncovered value; the exception is
    keyed on the order line and dated the business day of the confirm. Nothing is refused: this
    records the bookings the confirm gate lets through, such as a save with no context user.
  - The lines are judged by the confirm gate's own evaluation (`FindUncoveredLinePrices`), so bundle
    components, reversals, the engine's own price and a named list pick raise nothing.
  - The type's configuration is read through `Accounting.GetFinanceExceptionTypes`; a missing or
    inactive type raises nothing. Accounting is consulted only when a line needs raising.
  - A raise that fails fails the booking, so an exception is never silently lost.

- 399a517: `MaxTermExtensionDays` now limits any change to a term's dates, not only days added. A change is measured
  as the larger of how far the term's start and end move (`TermDateChangeDays`), so an extension, a
  shortening and a shift of N days each escalate at a limit of N. It is checked for every concession that
  changes a term's dates, whatever its form.
- Updated dependencies [319018d]
- Updated dependencies [cd97084]
- Updated dependencies [afbfd22]
- Updated dependencies [348b2ab]
- Updated dependencies [bf20bfa]
- Updated dependencies [43cb51e]
- Updated dependencies [69060ae]
- Updated dependencies [44ba79b]
- Updated dependencies [76053c0]
- Updated dependencies [dfa3dc8]
- Updated dependencies [399a517]
- Updated dependencies [b5e97d0]
  - @mj-biz-apps/orders-entities@5.23.0

## 5.22.0

### Minor Changes

- 2aca048: Finance exception review for percentage-of-completion progress. Nothing is blocked: each flagged item still posts and also lands on accounting's review list through `Accounting.RaiseFinanceExceptions`, with thresholds read from `Accounting.GetFinanceExceptionTypes` (a missing or inactive type raises nothing). `Orders.RecordProgress` raises `PROGRESS_JUDGMENT_CALL` inside its own transaction, after the observation is written, when the catch-up is a backward slide, is the line's first posted observation, or exceeds `MaxSingleObservationAmount` — one exception per observation naming every reason, keyed on the observation; a failure to raise fails the attestation, and `Preview` raises nothing. New operation `Orders.DetectUnattestedProgress`, with a Custom Action of the same name and a daily scheduled job that ships Disabled, raises `PROGRESS_UNATTESTED` for every active, booked, not-complete POC line on the progress worklist whose last attestation, or whose booking when never attested, is more than `MaxDaysWithoutAttestation` days before the business day — one exception per line per month (`<OrderLineID>|<YYYY-MM>`), amount the value not yet recognised, creator the last attester; a failed raise fails the run. `Orders.GetProgressWorklist` rows gain `LastAttestedByUserID` and `ConfirmedAt`.

### Patch Changes

- Updated dependencies [2aca048]
  - @mj-biz-apps/orders-entities@5.22.0

## 5.21.0

### Minor Changes

- 4d6f410: Approved exceptions to payment-gated access (#268). An `EntitlementAccessOverride` on one order
  keeps its grants `Active` past the rule that would suspend them:

  - `WaivePaymentHold` lifts the hold on grants awaiting payment (`AwaitingPayment`).
  - `DeferCutoff` lifts the renewal cutoff (`PastDue`).

  Every override carries a reason and a last day (`EffectiveThrough`), and applies only to the order
  it names; a later renewal or a revised order is a different order. `Orders.RequestAccessOverride`
  needs the authorization for the override type (`MJ.BizApps.Orders.Access.Override.WaivePaymentHold`
  or `.DeferCutoff`, or their parent). No role holds them yet. The request raises an
  `ORDERS_ACCESS_OVERRIDE` approval task, unassigned: who approves is #360.

  An override takes effect only once approved, through `Orders.RecordAccessOverrideDecision` or by
  closing the task in the Tasks inbox. An approval re-decides the order's grants at once. The payment
  path and the nightly pass honour an approved override through its last day. After that day, the
  nightly pass re-decides the grants without the override and marks it `Expired`.

  The order form gains an Access Overrides section listing the order's overrides, with a request form
  and approve / reject on open requests.

  `@mj-biz-apps/orders-core-entities-server` now peers on `@mj-biz-apps/tasks-core`.

- 1901f73: Checkout widgets can ask the buyer questions before payment (#322). `CheckoutWidgetConfiguration.questions` defines `select` or `text` questions, with `required` and an `otherOptionKey` whose choice requires a free-text answer. The widget renders them and keeps Pay disabled until required ones are answered. `/draft` stores the answers; `/payment-intent` and `/complete` refuse a missing required answer, before any intent opens or Person is created. The confirmed order records each answer as an Order Checkout Answer, saved in the booking transaction through the new `OrderHeader.CheckoutAnswers` collection. The check is shared: `CheckCheckoutAnswers` in `@mj-biz-apps/orders-entities`.

### Patch Changes

- 854a137: Checkout can run a host's account step after payment. A host registers a `CheckoutAccountStep` subclass. `/complete` confirms the order without waiting on the host and answers `AccountStep: true`; the widget then calls `POST /checkout/account`, which calls the host's `EnsureAccount` (limited to `HostTimeoutSeconds`, default 10) and returns `Account: { Outcome, Message?, CanSetPassword, VerificationRequired }` (`Created`, `Exists` or `Failed`). For `Created` the public checkout shows a password form, and `POST /checkout/account/password` passes the password to the host's `SetPassword` — once, only for the account this checkout created, within `PasswordWindowMinutes` (default 5), never stored or logged. `Failed` offers "Try again". A host answers `NotApplicable` for a checkout it makes no logins for, which then has no account step. The seam requires the host to keep a created account unable to sign in, and unlinked from the Person, until the e-mail is verified. With no step registered, checkout behaves as before.

  **Host obligations.** The checkout never proves the buyer owns the e-mail they typed. A host that registers a `CheckoutAccountStep` must keep an account it answers `Created` unable to sign in until it has verified the e-mail (for example with an e-mailed link), and must not link the new login to `PersonID` until then. It should answer `Created`, not `Exists`, for an account it already created for the same `SessionID`. Until #395 is fixed, also answer `VerificationRequired: true`: without it, the widget tells the buyer they can sign in straight away. Details are in "Account Step After Payment" in `docs/checkout-widget-and-session-architecture.md`.

- 6e5077d: `<mj-orders-checkout>` can be embedded inside another widget. New attributes: `email` prefills the e-mail field while it is empty; `source` and `source-ref` say where the checkout came from and are kept on the checkout session as `MetadataJSON.Attribution` (`NormalizeCheckoutAttribution`; an unreadable one is dropped, never refused). A host dispatches `checkout-reset` on the element to return it to a blank form; it is refused with `checkout-reset-refused` while a payment is in flight or the account step is unsettled, it always starts a new session, and it reads `email`, `source` and `source-ref` again for the next conversation.
- 61fb0e6: `Orders.CheckEntitlement` and `Orders.ListEntitlements` deny an `OnFirstPayment` renewal from the day its order reaches `RenewalAccessCutoffDaysPastDue`, instead of granting until the nightly `EnforcePaymentGatedAccess` job suspends the grant (#287). The read path uses the job's `DecideGrantStatus` and `ApplyAccessOverrides` on the business-time-zone day, only ever tightens access, and fails closed when the order's payment facts cannot be read. New pure helper `ReadTimeCutoffSuspension`.
- Updated dependencies [4d6f410]
- Updated dependencies [6e5077d]
- Updated dependencies [1901f73]
- Updated dependencies [53d6fd8]
- Updated dependencies [68402d5]
- Updated dependencies [18b10d7]
- Updated dependencies [497fc57]
- Updated dependencies [2831b2f]
- Updated dependencies [f263124]
- Updated dependencies [704eec2]
- Updated dependencies [fd0cfac]
- Updated dependencies [528b483]
- Updated dependencies [fa90781]
  - @mj-biz-apps/orders-entities@5.21.0

## 5.20.0

### Minor Changes

- 7af7a46: Two attestation controls from progress-attestation review. `Orders.RecordProgress` returns a `ClosedPeriodWarning` when the measurement date falls in a month accounting has already posted a journal-entry batch for — advisory on both the preview and the live path, never blocking, since the batch build stays the control and attestation must not be gated on a state the attester cannot change. The screen shows it above the table, in the confirm dialog, and on the notice after a post made anyway. And the immutability trigger now looks forward as well as back: promoting an observation from Draft to Posted is refused outright by the trigger (51031), and inserting a row already Posted is refused by a new `OrderLineProgressMeasurement` server subclass unless `Orders.RecordProgress` is the one saving it. A posted observation carries a recognition amount and a journal entry id, and the only thing making those true is that the entry was written in the same transaction.
- 41d32be: Bill.com integration: invoices out, payments in.

  **The seam.** `BaseInvoiceRail` is the outbound-invoice counterpart of `BasePaymentProvider`: a
  class-factory base keyed by `PaymentProviderType.Code`, with one implementation, `BillComInvoiceRail`,
  over the published `@memberjunction/connector-bill-com` through a stubbable `BillComGateway`. Per-company
  configuration is a `PaymentProvider` row of the new type `BillCom` whose new `CompanyIntegrationID`
  column points at the `MJ: Company Integrations` row the connector resolves credentials from — a
  pointer, never a secret.

  **Billing units, not orders.** One Bill.com invoice per `(order, selling company, instalment | none)`.
  An order billed as a whole is invoiceable at Confirmed; an instalment (PR #220) once its number is
  frozen. The send is decoupled from both events: `Orders.SendExternalInvoices` works a computed worklist
  (`Orders.GetExternalInvoicingWorklist`) through `Orders.IssueExternalInvoice`, which claims the unit
  with a `Sending` row before the rail is called so a double send fails here rather than at Bill.com.
  `Orders.CancelExternalInvoice` archives an unpaid invoice and is blocked when money has been applied;
  on an instalment it leaves the rail facts as history, because accounting ruled that an issued instalment is
  never re-issued — the replacement carries the next number. A send that times out leaves the unit
  claimed on purpose, and `Orders.AdoptExternalInvoice` is the other half of resolving that: it records
  the reference the rail already holds, after reading the invoice back and refusing a total that does not
  tie. Native email delivery refuses a unit that is invoiced through the rail.

  **Payments are polled, once.** Bill.com publishes no payment-received webhook, so
  `Orders.PollExternalPayments` reads receivable payments since a stored watermark, matches
  `invoicePayments[]` to `ExternalInvoice` rows by the rail's invoice id (all or nothing), and captures
  each cleared payment through `Orders.CapturePayment` with `IdempotencyKey = 'billcom:<id>'`. Unknown
  statuses are held, unmatched invoices capture nothing, reversals are flagged for a person. A verified
  Bill.com invoice webhook (`POST /webhooks/billcom/:providerId`, HMAC-SHA256) only nudges that poll to
  run now.

  **Schema.** New tables `ExternalInvoice`, `ExternalCustomer`, `ExternalPayment`,
  `PaymentProviderSyncState`; new nullable `PaymentProvider.CompanyIntegrationID`. Three new `V`
  migrations, plain DDL per the convention set on PR #220; the FK to `OrderHeaderPaymentSchedule` is added
  only where that table exists. Applied to a development database, with the CodeGen output folded under
  each migration's banner. A fourth migration, `BillCom_Metadata_Sync`, carries the declarative metadata —
  the `BillCom` provider type, the six remote operations, the two Actions with their 22 params and the two
  scheduled jobs — because `metadata/` is a dev-time source no host installs. It was generated from a
  database that did not hold those rows, so every statement is an `spCreate`, and each is guarded on the
  primary key or the row's natural key so a host that already has the row is left alone.

  **Verified live against the BILL sandbox**, not only in unit tests: customer and invoice create,
  archive, duplicate-number refusal, payment polling, and the full capture chain — a confirmed order
  issued to Bill.com, a payment recorded there, and the poll capturing it, with the order balance going
  to zero and accounting booking DR Cash / CR Accounts Receivable against the confirm entry's DR AR /
  CR Sales. Re-polling from an earlier watermark captured nothing further.

  Two defects in `@memberjunction/connector-bill-com` 0.3.1 surfaced and were filed upstream
  (MemberJunction/Integrations #390 and #391, fixed in PR #392): every generic request repeated the API
  version and 404'd, and invoice archive had no connector verb. Both are released in 0.3.2, which this
  change depends on; the local workarounds are gone and archive goes through the connector's own verb.

  **The screens.** An **External invoicing** panel on the order form lists what the rail holds for that
  order and carries the two acts a person may take; it hides itself entirely for a company with no rail,
  so orders invoiced natively look untouched. An **Invoicing queue** page under Receivables shows what is
  waiting to send and what the payment poll could not finish, and can run either job by hand — which
  matters because both ship disabled and somebody has to prove them first. The billing worklist gains a
  column naming the rail a company invoices through, so issuing an instalment tells the truth about what
  happens next.

  Every label is read from the `PaymentProvider` row: no screen says Bill.com. The rule that decides when
  Send may be offered lives in a pure module (`external-invoice-view.ts`) and is unit-tested, because
  offering it against a unit already live — or one whose last send was never confirmed — is how one
  billing unit becomes two invoices in a customer's inbox.

  **Scheduling.** Two Actions and two `MJ: Scheduled Jobs` rows (half-hourly send in business hours,
  hourly poll), both shipped **Disabled and set to Preview**, like the renewal job, and installed by the
  metadata migration above. Enabling them is a deliberate act, and the webhook follows the poll job rather
  than overriding it.

  **Host setup.** Nothing runs until a host configures it: with no `BillCom` provider row, the rail is
  inert. To use Bill.com, a host needs:

  1. **The connector, loaded in MJAPI.** Add `@memberjunction/connector-bill-com` 0.3.2 or later to
     MJAPI's dependencies and to `dynamicPackages` in its `mj.config.cjs`, with
     `StartupExport: 'registerConnector'`, the way other MJ connectors are loaded. No orders package
     depends on it; without it, every Bill.com call fails with "No connector registered".
  2. **The integration rows, per company.** An `MJ: Credentials` row for the Bill.com session, with its
     `environment`; an `MJ: Company Integrations` row that uses it, on the Bill.com `MJ: Integrations`
     row; and a `PaymentProvider` of type `BillCom` whose `CompanyIntegrationID` points at that Company
     Integration. Orders creates none of these, and refuses a live provider pointed at a sandbox
     credential.
  3. **The jobs, enabled deliberately.** Enable a job, read one Preview run, then turn Preview off.
  4. **Optionally, the webhook.** The receiver mounts itself at `POST /webhooks/billcom/:providerId` from
     `@mj-biz-apps/orders-server`'s package manifest; no host config is needed. To use it, create the
     Bill.com subscription and set `<CredentialsRef>_WEBHOOK_SECRET` to its `securityKey`, where
     `CredentialsRef` is the value on the `BillCom` provider row. Without the key, every delivery is
     refused, and the hourly poll still captures payments.

- 2ddd206: The three rules for reversing a scheduled order (D92 §6), as pure functions on `ContractBalance`.

  `InstalmentsToCancel` picks the instalments a reversal withdraws — live and never billed, tested on `DocumentNumber` rather than `Status` so a row the customer holds an invoice for is never quietly removed. `ProratedCreditMemo` gives a reversing line its share of the origin's billed-but-not-earned balance, prorated to the quantity still left, and counts staged releases dated before the reversal as earned, less what earlier reversals of the same line already mirrored back (`StagedEarnedThrough`); revenue already recognised stays recognised. `RefuseEarnedNotBilled` refuses a reversal that would strand an earned-but-unbilled balance in Unbilled Receivable, naming the lines, the amounts and the instalment due as of the reversal's date to issue first; on a staged line it counts the staged-earned figure, since stored `RecognizedToDate` does not. `RefuseEarlierThanPriorReversal` refuses a reversal dated before an already-confirmed reversal of the same line, naming that reversal's order and date.

  A reversal of an order billed by instalment books that memo or nothing, never the mirrored value entry; mirrors only the recognition releases dated after the reversal; reduces the origin line's `BilledToDate` by the memo; and withdraws unissued instalments only once the whole order is reversed. `Orders.CancelSubscription` refuses a term on an instalment-billed order for now.

- d71575a: Orders now record who confirmed them. `OrderHeader.ConfirmedByUserID` (FK to `__mj.User`) is written by the booking save from the save's context user, in the same write as `ConfirmedAt`, and is NULL when the booking has no context user. Orders booked before this release keep NULL: who confirmed them is not recorded anywhere, so nothing is backfilled. Once an order has a `ConfirmedAt` the column cannot change: `Validate()` refuses it with the other booked header fields, and trigger 51017 refuses it at the database. Migration `V202609281000` adds the column, the trigger and their CodeGen output.
- a67d0ef: Cash against a scheduled order is a customer deposit until the instalment is billed.

  A scheduled company books no value at confirm, so until an instalment is invoiced there is no receivable for cash to clear. `PaymentAllocationFactory` now credits Accounts Receivable only up to what that company has invoiced and not been paid, and credits the new `Customer Deposits` GL role for the rest. The role resolves per order line through the same product, category, product type, company walk as every other role, and a payment that needs it with no account linked is refused, naming the role and the company. An order with no schedule rows books the single AR credit it always did. Unnamed cash beyond what the schedule's rows can still hold is not a deposit: it credits AR as a customer credit, as on an unscheduled order.

  Issuing an instalment posts the invoice at full value and then clears whatever the customer had prepaid with a separate `Dr Customer Deposits / Cr AR` pair, sized from how much the rows' held deposits fell when the row became billed. Each instalment's bill is sliced so it equals its schedule row to the cent, and each line's pieces still sum to the line. A refund mirrors what the payment booked: the part the refund takes out of held deposits debits Customer Deposits and the rest debits AR. Reversing lines keep the order line and the instalment each original line named, so a refund of cash that named an instalment comes off that instalment. The Pending-to-Captured webhook promotion reads the schedule before the header is saved, and two lines of one payment naming different instalments each consume their own row.

  `spRecalcOrderHeaderPaymentSchedule` cascades unnamed cash into invoiced instalments before merely scheduled ones, so the rollup and the ledger agree about which instalment the money settled (`V202609260100`).

  `OrderHeaderPaymentScheduleEntityServer` refuses a `Scheduled` row reaching `Invoiced`, or acquiring a `DocumentNumber` or `InvoicedAt`, unless `Orders.IssueInstalmentInvoice` is the caller.

  Needs the `Customer Deposits` role from bizapps-accounting #194 on the target database.

- 102ea17: Percentage-of-completion revenue recognition. `RevenueRecognitionType.ScheduleBasis` (`AtBooking` | `OnMeasurement`; defaults to `AtBooking`, so the three existing types are unchanged) and the new `OrderLineProgressMeasurement` table — one attested observation of cumulative percent complete per line per period, immutable once posted. A `ProgressRecognitionDriver` family alongside the booking drivers, with `ManualAttestation` shipped. New operation `Orders.RecordProgress` posts the cumulative catch-up (`LineTotalNet × percent − the line's RecognizedToDate`) as a `RevenueRecognition` entry crediting Sales, debiting Deferred Revenue up to the line's deferred balance and Unbilled Receivable beyond it (D92 rule 2); a backward slide mirrors the same entry; a zero delta succeeds and writes nothing; `Preview` computes without writing. The operation advances the line's `RecognizedToDate` in the same transaction as the entry, and is gated on the order being confirmed rather than on the line carrying a booking entry, since a POC line on a company with a payment schedule books no value entry at confirm. `Orders.GetProgressWorklist` lists open POC lines with their last observation. Metadata: the Percentage of Completion rev-rec type and the Project / Implementation product type. Receivables rail gains a Progress attestation page.

### Patch Changes

- 22ee8ec: Spending a gift card now reduces its balance: capturing a gift-card payment passes the card to the stored-value driver, writes a Redeem StoredValueTransaction and lowers CurrentBalance in the payment's transaction (Depleted at zero). An overdraw is refused with nothing spent. Refunding it writes a Refund transaction and restores the balance. Closes #302.
- d0c5fcd: A gift card spent as a tender now debits the issuing company's Gift Card Liability (Deferred Revenue when none is linked, with a warning) instead of Cash. Credit AR is unchanged and a refund mirrors it. Account credit and every other tender book exactly as before. Closes #300.
- 8d3df77: A deferred line that neither an event nor a subscription dates can now be given its service period on the order screen, and Confirm stays disabled, naming the line, until both dates are set. `OrdersEngine.ServicePeriodSource(productID)` says where a line's window comes from (`NotRequired`, `Event`, `Subscription` or `Line`); `OrderHeaderEntity.LinesMissingServicePeriod()` lists the lines still without one. A refused Confirm, Void or Reopen now puts the previous status back (`OrderHeaderEntity.SaveStatus`) and shows the reason, instead of leaving the order reading the new status with every later save failing.
- ada18e6: Spawned renewals now carry a one-row payment schedule per company, due on the day the renewal pass runs plus the customer's payment terms (never later than the new term's start), so under D92 the renewal is invoiced (with an invoice number) inside its confirm and AR is dated the invoice day rather than the new term's first day. Instalment invoice entries (automatic and manual) are now dated by the business day rather than the UTC day. Removes the unused `SCHEDULE_DEFAULTS.RenewalLeadDays` constant.
- Updated dependencies [a1114ed]
- Updated dependencies [7af7a46]
- Updated dependencies [41d32be]
- Updated dependencies [0bcafbd]
- Updated dependencies [d71575a]
- Updated dependencies [3a8b6b2]
- Updated dependencies [e131f07]
- Updated dependencies [102ea17]
- Updated dependencies [8d3df77]
  - @mj-biz-apps/orders-entities@5.20.0

## 5.19.0

### Minor Changes

- e7680ea: Keep each order's customer address as it was at the time of sale.

  Confirming an order now copies its bill-to and ship-to addresses, and each line's own ship-to, onto
  the order as JSON (`OrderHeader.BillToAddressSnapshot`, `ShipToAddressSnapshot`,
  `OrderLine.ShipToAddressSnapshot`). The invoice, the order form and the order document read the
  snapshot on a confirmed order, so editing a customer's address no longer moves their earlier sales.

  Once an order is confirmed, an address it names cannot be replaced or cleared; an empty one can be
  filled once, and the server snapshots it on that save. The entity refuses the edit, and triggers
  51015 (header) and 51016 (line) refuse it at the database. Draft and Quoted orders keep following
  the live address. The migration backfills snapshots for orders that are already Confirmed, from
  their current Address rows.

### Patch Changes

- Updated dependencies [8ee3f8d]
- Updated dependencies [e7680ea]
  - @mj-biz-apps/orders-entities@5.19.0

## 5.18.0

### Minor Changes

- b3ef9d2: Payment-gated access. Adds a grant timing, `OnFirstPayment`, set on a
  product, category or product type like the other timings:

  - A new purchase's grants are written `Suspended` (`AwaitingPayment`) and become `Active` when the
    first amount due is paid: the first instalment of each company's schedule, or the whole order when
    there is no schedule.
  - A renewal's grants are `Active` at confirm and are suspended (`PastDue`) once the renewal order is
    `RenewalAccessCutoffDaysPastDue` days past due. The setting defaults to 14, and `off` disables it.

  Grants are re-decided inside every payment capture and reversal, so card, settled ACH, check,
  refunds and returned debits all resolve through the order's `AmountPaid`. A refund the seller issues
  is added back before deciding, so it never takes access away; only a returned debit does. A renewal
  counts days past due from its next unpaid due date, so a part-payment that leaves that date unpaid
  does not delay the cutoff. A new nightly job,
  `Orders — Enforce Payment-Gated Access (daily)`, applies the renewal cutoff. It ships `Disabled` and
  set to Preview. `OnPaidInFull` grants now also become `Active` when the balance clears after confirm.

  Schema: `EntitlementGrant` gains `GrantTimingApplied`, `SuspendedAt` and `SuspensionReason`, and the
  three grant-timing columns accept `OnFirstPayment`. `PaymentHeader` gains `ReversalSource`
  (`Refund` or `BankReturn`), required on every reversal and backfilled on existing ones. The overdue worklist fills `GraceThroughDate`
  for renewals that still have access. Identity claims no longer lift a payment hold.

### Patch Changes

- c8ad04a: An invalid `Date` passed as a caller-supplied day is refused rather than read as today (#272).

  `Orders.PreviewPrice` (`AsOf`), `Orders.SpawnRenewals` (`AsOfDate`) and `Orders.CancelSubscription` (`RequestDate`) accept `Date | string`, but only the string form was validated. `new Date('garbage')` reached `CalendarDayOrToday`, which reads it as no day and falls back to today — a quote, a renewal pass or a cancellation for a day the caller never named. Each now refuses it with `Success: false` and "`<field>` is not a valid date." before any provider work.

  The three sites share one boundary check, `RequireOptionalDay` in `sql-guards.ts`, which validates both forms: an empty value is `null`, a string goes through `RequireDate`, and a `Date` is accepted only when it names an instant. `Orders.CancelSubscription` now returns a malformed `RequestDate` as its own refusal instead of throwing.

- Updated dependencies [b3ef9d2]
- Updated dependencies [5b5ebef]
  - @mj-biz-apps/orders-entities@5.18.0

## 5.17.0

### Minor Changes

- d0489c4: Freeze the selling company, order date and parties on a confirmed order.

  - A line on a Confirmed order keeps the company it was sold under. `OrderLineEntityServer` no
    longer re-stamps `CompanyID` from the product once the order is booked, and trigger 51003 now
    refuses a change to it. Draft and Quoted orders still re-stamp from the product.
  - A booked header refuses changes to `OrderDate`, `OrderType` and `ReversesOrderHeaderID` (added to
    `ORDER_HEADER_MONEY_FIELDS` alongside `CompanyID`) and to a bill-to party that is already set
    (new `ORDER_HEADER_SET_ONCE_FIELDS`), from `Validate()`, with a message naming the field.
  - New trigger `trg_OrderHeader_ImmutableAfterConfirm` backs that at the database: the same columns
    (51013), and `Status` cannot leave Confirmed (51014).
  - The order form shows Order Date and the bill-to party read-only on a booked order, as it already
    did Company and Order Type, with a note saying why.
  - The guest-order claim no longer re-points a booked order's bill-to. It fills an empty one, and
    moves the ship-to on its own, so the claim succeeds.

  Direct SQL that rewrote these columns on booked orders is now refused; stand the trigger down the
  way the existing immutability triggers are for a data reset.

- b550e40: Every value that names a calendar day is derived from the business day rather than the clock instant
  (#209).

  A SQL `DATE` is a calendar day with no time. `new Date()` is an instant, and an instant serialises in
  UTC — so a record stamped at 9 PM Eastern was dated tomorrow. A reversal fell in a different period
  from the capture it reverses, a credit settled an order on a day that had not started, an invoice was
  printed with tomorrow's date beside a due date counted from a different calendar, and the journal
  entries followed the wrong day with them. Same defect shape as the order-date case,
  fixed the same way.

  Two helpers hold the rule so it is stated once rather than re-derived per site. `AsDateValue(cell)`
  (orders-entities) gives the calendar day a value names, pinned to midnight UTC — which also stops a
  supplied instant carrying its time into a `date` column. `CalendarDayOrToday(cell, provider, user)`
  (core-entities-server) adds the fallback: today's business day when the value names no day, warming
  `BusinessTimeZoneEngine` only on that path, so a metadata read never runs inside a write transaction
  to compute a day that was supplied anyway. Where no provider exists — the browser, the entity layer —
  the pairing is `AsDateValue(x) ?? TodayAsDateValue()`.

  Converted, twenty-eight sites: the reversal factory and the applied-account-credit operation, the
  capture operation, the initial payment, the entitlement grant's validity start, the subscription
  booking day and the cancellation request day, the allocation and processing-fee journal entries, the
  payment line's allocation entry, the order journal entry's effective date, the affiliation as-of day
  on both sides, `PreviewPrice` and `SpawnRenewals`, the checkout service's pricing as-of day, the
  pricing service's four `AsOf` values and the order-line and order-header ones, the order-lines
  editor's dimension catalog and pricing context, the Angular payment form's cleared date field, the
  invoice document's printed date and days-until-due countdown, and the integration harness's own
  fixtures — a test suite that dates its rows from the clock cannot measure this defect.

  Caller-supplied days are refused rather than absorbed. `AsDateValue` answers `null` for a well-formed
  day that does not exist (`2026-02-30`) instead of throwing a `RangeError` its callers cannot defend
  against; `RequireDate` rejects such a day rather than letting `Date.parse` roll it forward to another
  one; and `Orders.CapturePayment`, `Orders.PreviewPrice`, `Orders.SpawnRenewals`,
  `Orders.CancelSubscription` and the invoice render boundary that `Orders.GenerateInvoice` and
  `Orders.SendDocument` share each refuse it, because a quote, a renewal pass, an invoice or a payment
  silently answered for today is wrong with nothing to notice. A day given as a real `Date` rather
  than a string is still accepted everywhere the interface promises one: only text is validated.

  Two source guards cover all five packages — core-entities-server, entities, orders-ng, orders-server
  and the integration harness. One fails if any file stamps a column the migrations declare as `DATE`
  from a bare `new Date()`; the other fails on "a day in hand, else the clock" under any binding name,
  which is the spelling that twice reached a date column through a differently-named variable. Sites
  that cannot be driven in a unit test are pinned positively to the expression they must use.

  No schema change: a `DATE` column is read from UTC parts and written as UTC midnight. The business
  time zone decides only what "today" is.

- 19983f5: A scheduled order books only what it has invoiced (D92).

  Confirming an order used to raise the whole contract value on the balance sheet the day it was signed. For a three-year contract billed annually that put three years of receivable there before anyone had billed a penny, and it made Deferred Revenue mean "contract value" rather than "billing ahead of performance". Now the order and its schedule stay in the subledger and the GL records what happened: billed, collected, earned.

  A company billed by instalment books no value at confirm except the instalments already due on the order date, which confirm issues through the same act a person triggers later — `IssueInstalment`, one function, so the document number, the stamps and the entry are identical whichever route raised them. Each remaining instalment is booked when it is invoiced.

  Every order line now carries `BilledToDate` and `RecognizedToDate` (migration `V202609230400`, with this app's CodeGen output folded below the banner). The gap between them is the line's balance-sheet position, and two ordering rules follow from it: invoicing credits **Unbilled Receivable first**, up to the line's `max(0, R − B)`, then Deferred; recognising debits **Deferred first**, up to `max(0, B − R)`, then Unbilled. That is `SplitContraLegs` in `ContractBalance.ts`, and its test walks all nine steps of Scenario 4 including the backward slide from 45% to 40%. The totals are stored signed, so an origin line and its reversals net to zero, and they are advanced by the same transactions that book the entries — a separate writer is how a total drifts from the ledger it summarises.

  Unbilled Receivable now means what the standard means by a contract asset: service delivered that the contract does not yet let us bill. That is a different thing from the future instalments the superseded D89 revision parked in the same account.

  An order with no payment schedule — dues, events, and everything the go-live conversion brings in — books exactly what it booked before, asserted on the entry's shape rather than its totals. A gift card sold to a company billed by instalment is refused with an explanation rather than guessed at. An entry that needs an Unbilled Receivable leg is refused when the company has no Unbilled Receivable account linked, rather than posted to Deferred Revenue, so a company billed by instalment cannot confirm an order with an up-front line, or issue an instalment against earned-but-unbilled revenue, until that link exists. And a cancelled instalment no longer gives its document number back: Bill.com 422s on a duplicate and archiving keeps the number reserved, so the count includes cancelled rows and issuing refuses a number already held by a sibling.

### Patch Changes

- Updated dependencies [d0489c4]
- Updated dependencies [acb0405]
- Updated dependencies [5630121]
- Updated dependencies [b550e40]
- Updated dependencies [19983f5]
  - @mj-biz-apps/orders-entities@5.17.0

## 5.16.0

### Minor Changes

- 2e9e3dd: `V202609221500__DimensionDefault` could not apply on any host but the one it was generated from.

  It seeds five `EntityFieldValue` rows for `OrderLine.FulfillmentStatus` against the hardcoded
  `EntityFieldID` `F04330BA-4A37-4674-A2FE-237CE04E2C52`. CodeGen mints EntityField IDs per host, so that
  GUID exists only on the authoring database. Everywhere else:

                                                                                                                The INSERT statement conflicted with the FOREIGN KEY constraint
                                                                                                                "FK_EntityFieldValue_EntityField"

  which aborts the entire migration. On the host application stage it killed the 5.15.0 upgrade at batch 19 of 30
  and left the app registered `Error`.

  **This is a regression of the 5.11.0 fix** — same GUID, same five values — which corrected the identical
  defect in `V202609061900`. Regenerating a migration from the authoring database re-emitted the hardcoded
  ID, and nothing in CI catches it.

  The field is now resolved by natural key (`Entity.BaseTable = 'OrderLine'` + `EntityField.Name =
'FulfillmentStatus'`), with a `THROW` if genuinely absent rather than a silent no-op. Each value is
  guarded independently on `(EntityFieldID, Value)` and on its own row ID, so a host carrying some of them
  already — which includes every host that ran the 5.11.0 fix — keeps its rows and gains only what is
  missing.

  Edited in place rather than superseded, because a later migration cannot rescue this one: it aborts the
  run before anything after it executes. No host carries a checksum for it, since it cannot have applied
  successfully anywhere but the authoring database.

### Patch Changes

- Updated dependencies [2e9e3dd]
  - @mj-biz-apps/orders-entities@5.16.0

## 5.15.0

### Minor Changes

- 09624cb: Derive an order line's GL dimensions instead of waiting for someone to type them.

  An order line could already state ONE dimension tag by hand. The chart-of-accounts design needs five
  axes on a revenue line and needs them with no human in the loop, which is what
  downstream tracking actually asks for. This adds the derivation.

  `DimensionDefault` is the product half of the mapping: polymorphic over Product, ProductCategory,
  ProductType and Company and date-effective, so it is resolved by the same precedence
  `GLAccountResolver` already walks for accounts — product, its category and that category's
  ancestors, its product type, then the line's company. Most specific wins **per dimension** rather
  than per walk, so a category can supply Venture while the product supplies Product and both land on
  the line. That is what lets a venture be stated once instead of copied onto every product.

  Two axes cannot come from a mapping table, because they are facts about the line rather than the
  product. ARR-Type reads the subscription decision the save already carries — `CreateNew` is New,
  `ExtendExisting` and `Reactivate` are Renewal — rather than `SubscriptionTerm.TermNumber`, which is
  not written until later in the same save. Vintage reads the event's own year, in UTC, so an event
  starting just after midnight is not filed under the previous year by a server west of the venue.
  Both resolve by CODE, because the ids are minted per environment by whatever pulls the dimensions
  out of Business Central; a missing dimension or value yields no tag rather than a guess.

  The derived values are written as `OrderLineDimension` child rows, so a line can carry all five
  axes. `OrderLine.DimensionID` / `DimensionValueID` become the **human override**: `MergeLineDimensions`
  already gives the column precedence over a child row naming the same axis, so setting a tag by hand
  overrules what was derived for that one axis and nothing else. Where the product mapping and a
  line-level rule name the same axis, the rule wins — it was computed from this line.

  Stamping is diffed rather than delete-and-reinsert, so saving an unchanged order writes nothing to
  the change log, and booked lines are skipped because their tags are what the journal entry already
  carries. The whole pass leaves early when no `Dimension` rows exist at all, which is every
  environment until the ERP sync has run — so this ships inert and starts working when the dimensions
  arrive.

  Nothing here refuses a booking. An unmapped product yields no tags and books untagged, which is the
  state every line was in before this existed; refusing would turn a half-configured mapping into an
  outage across every order.

- 21167e2: Order Headers: stop emitting the geocoding columns, so the view and the generated types agree again.

  `Entity.SupportsGeoCoding` was set on Order Headers at some point, so CodeGen emitted `__mj_Latitude` /
  `__mj_Longitude` into `vwOrderHeadersGenerated` along with a join to `[__mj].[vwRecordGeoCodes]`. The
  generated TypeScript was later regenerated with the flag off, dropping both fields from the entity and
  GraphQL types — but **CodeGen only adds geo columns, it never removes them**, so the view kept them.

  Between 5.13.0 and 5.14.0 the two halves diverged:

  |                         | `__mj_Latitude` |
  | ----------------------- | --------------- |
  | 5.13.0 generated code   | present         |
  | 5.14.0 generated code   | **gone**        |
  | the view, both releases | present         |

  A client builds its query from live `__mj.EntityField` metadata, which reflects the **view**, so it asks
  for `_mj__Latitude` (GraphQL reserves a leading `__`). The API type, built from the generated code, has
  no such field:

      Cannot query field "_mj__Latitude" on type "mjBizAppsOrdersOrderHeader_"

  Single-record load and save on Order Headers both fail. Grids keep working, because views do not go
  through the generated type — which is what made it look like a deployment problem rather than a
  packaging one. Reported as downstream tracking; root cause in #238.

  **The view loses the columns rather than the generated code regaining them.** Order Headers has no use
  for geocoding and the columns have never carried a value — 120 rows on the reporting host, none with a
  latitude.

  Both statements in the migration are required, and neither is sufficient alone: clearing the flag leaves
  the existing columns in place, and recreating the view without also clearing the flag lets the next
  CodeGen run add them straight back. `AutoUpdateSupportsGeoCoding` is cleared too, so the flag is not
  re-derived.

  The recreated view is the CodeGen output from `V202609061900` minus exactly the two select expressions
  and the `vwRecordGeoCodes` join, so a later regeneration against a host with the flag off is a no-op.
  `CREATE OR ALTER` because the view exists on every installed host.

- 7ec08da: Payment schedules on the order header. New `OrderHeaderPaymentSchedule` table: one row per instalment with a stamped `CompanyID`, its own `AmountPaid`/`Balance` rollup, and invoice identity (`DocumentNumber`, `InvoicedAt`, `InvoicedByUserID`, `JournalEntryID`) frozen at invoicing; `ExternalSystem`/`ExternalInvoiceRef`/`SentAt` for the outbound integration to write. `PaymentLine.OrderHeaderPaymentScheduleID` aims a payment at one instalment; unnamed payments cascade oldest-due-first. `vwOrderHeaders` gains `NextDueDate` and `IsOverdue` ages on it. New operations `Orders.IssueInstalmentInvoice` (freeze number, stamp, advance; idempotent; calls the AR-reclass seam the host application-25 fills) and `Orders.GetBillingWorklist` (instalments due with no invoice), with a Billing worklist page on the Receivables rail. Confirm refuses a schedule that does not tie to the lines, naming the shortfall. Per-instalment invoice documents via `PaymentScheduleID` on `Orders.GenerateInvoice`. An order with no schedule behaves exactly as before.
- 5293c47: Make the order line price picker mean what it says, and require a reason for an override.

  The picker behind the pencil had three faults in one control.
  Its Default row did nothing: the option's value was the empty string, and the `<select>`'s bound
  value was applied before its conditional options existed, so the browser fell back to the first row
  — Default — while the component still believed the line was on a custom amount. Choosing Default was
  then choosing what the DOM already had, and no change event fired. Selection is now bound per option
  and Default carries a real sentinel value.

  The "overridden" badge stuck after a return to list price, because every named-rule pick set
  `PriceOverridden` whether or not the pick differed from the default. The flag is now derived: a pick
  or a typed amount that lands on the engine default restores the default and clears the flag, the
  reason and any custom amount; only a price that actually deviates is flagged. A saved line put back
  on Default is stamped with the rules' answer rather than its stored baseline, which may itself have
  been the override.

  To make that comparison exact, `Orders.PriceOrder` now reports, per line, the rule that produced the
  price (`ProductPriceID`) and the engine's default (`Default`: unit price, rule id, rule name) — for
  a pinned line too. `OrderPricingService` gains `IncludeDefaultsForStatedLines`, an opt-in that
  resolves the rules for a stated line without stamping it and reports the answer in `EngineDefaults`;
  the save path does not set it. With the default known by id, the picker no longer lists the rule the
  engine already chose: Default is that rule, named and priced, and a product with one applicable rule
  offers Default and Custom amount alone.

  `PriceOverrideReason` is now required when `PriceOverridden` is set. The order line's `ValidateAsync`
  refuses the save with "Enter a reason for the price override", and the panel marks the explanation
  required and keeps Done disabled until it has text. The rule fires only when the override itself is
  being written — a new line, or a saved one whose price or override fields changed — so lines
  converted from the previous system, which carry overridden prices with no reason, stay loadable and
  editable for everything else. No database constraint; the field's metadata description now says it
  is required when the price is overridden.

### Patch Changes

- 426e730: A discount can be recorded on an order line.

  `OrderLine` has carried `DiscountPct` and `DiscountAmount` since the baseline, the booking entry has
  had a Sales Discounts leg driven by both since the baseline, and `SalesAuthority` has existed to gate
  who may grant one. Nothing in the product could reach any of it: the only control on a line was the
  price picker, and a price override is different economics. An override says the price was different;
  a discount says the list price held and value was given away, and only the second is reportable as
  discounting. The Sales Discounts account could therefore only ever hold figures the Business Central
  conversion put there. That is downstream tracking.

  The control is a Discount block inside the price editor, drawn apart from the price picker on
  purpose. It takes a percentage or an amount — one concession expressed two ways, resolved to one
  number by `ManualDiscountAmount` before anything judges it — a mandatory reason, and it shows what is
  left to discount as you type. It writes no discount field. It stages an unsaved row on
  `Order.Adjustments`, which is the channel `OrderEntityServer` already drains at save time, so the
  concession goes through `AuthorizeManualDiscount` and leaves an adjustment row naming the line, the
  reason, the authority that permitted it and any approver. A discount written straight onto the line
  would produce the same number with none of that.

  Four defects in the engine had to be fixed for that channel to work, none of which could surface
  before something used it:

  A discount aimed at ONE line silently became an order-level one. The pricing walk keys lines
  positionally — an unsaved line has no key yet — so a caller naming a real `OrderLine.ID` matched
  nothing, and an unmatched target fell through to the order-level branch and was allocated pro-rata
  across every line on the order. `Orders.PriceOrder` had the same fault by a different route: its
  input names a target by `LineIndex` and passed it through under a field the engine reads as an id.
  Both spellings now resolve, and a line this order does not have is refused rather than widened.

  The preview ignored `DiscountPct` outright. Both pricing paths computed a line's net as
  `gross − DiscountAmount` while `OrderLineEntityServer` and the journal entry apply the percentage, so
  a line carrying one was quoted at a figure the ledger would never book. Converted orders carry that
  field today, so this was live before anything in the product could set it. Both paths now go through
  `NetAfterDiscount`, which is the function the line itself uses.

  A second discount replaced the first. The stamp assigns `DiscountAmount`, which is correct for a run
  that decided every discount on the line and wrong for a manual one that knows only about the new
  request — the stored figure was erased while the earlier adjustment rows survived describing money
  the line no longer showed. The running total is now seeded with what the line already carries, so
  concessions accumulate, and a second one is judged against what is LEFT rather than against the
  original line value. Stacking to a free line one authorized slice at a time is no longer possible.

  A discount larger than the thing it discounts was accepted. It floored the net at zero and, for a
  zero or negative amount, failed at `CK_OrderAdjustment_Amount` — a constraint name, to someone who
  had typed a number. Both are refused with a sentence now.

  A fifth was the header-only shortcut in `OrderEntityServer.Save`, which asks whether the LINES are
  dirty. Staging a request touches no line, so the flow a person actually runs — open a saved draft,
  discount a line, save — skipped the drain, the authorization and the stamp, and handed the staged row
  to the graph as an ordinary related record: an adjustment with no authority, no allocation and no
  change to the line. The shortcut now also asks whether anything is staged. Staged CHARGES had the
  same hole and are covered by the same clause; nothing caught either, because every existing check
  composes an order and confirms it in one go, which always takes the full walk.

  Two things are deliberately not here. Removing a discount that has already been saved needs reversal
  semantics on the adjustment rows and is not in this change — the control removes a staged request
  only. An over-cap discount is blocked on screen rather than escalated, because the approval routing
  it would escalate into is downstream tracking and does not exist yet.

  **This ships inert without data.** `AuthorizeManualDiscount` refuses a user who holds no
  `SalesAuthority`, on the rule that absence is not permission, so the control tells such a user what is
  missing instead of offering a concession the save would refuse. Authority rows for the reps, and one
  `SalesRule` of type `DiscountLimit`, are configuration someone has to create.

- c869137: A confirmed order containing a subscription or membership line can be returned again.

  Service-period inheritance for reversal lines landed separately and is already on `next`; this
  carries the rest of what that defect needs.

  The recognition CADENCE is now inherited too. The window says which months a reversal covers; it
  does not say how they are cut, and that arrived separately through a map built only where terms are
  created — a path a reversal never takes — so it fell back to one month. A quarterly or annual
  subscription therefore unwound into more, smaller releases than it was sold with: the year netted to
  zero while every month inside it was wrong, which no balance check can see. The cadence now comes
  from the `SubscriptionTerm` the origin line bought rather than from the product's current rules, so
  re-pointing a product at a different subscription type cannot restate an outstanding return. This
  half also fixes `Orders.CancelSubscription`, whose reversal lines had the same gap.

  Two further defects on the Return page, both found while tracing the first:

  - Reversal lines were written with a POSITIVE quantity. The sign is the switch the journal entry
    factory reads to decide whether to mirror an entry, so a return booked the sale's entry — debiting
    the customer again for goods coming back — while the document was labelled a credit memo and the
    entitlements were revoked. Every other caller writes it negative.
  - The per-line maximum ignored prior returns, because the page hard-coded them to zero. It now asks
    the new read-only `Orders.GetPriorReturns` operation, which answers from the same rule the server
    refuses an over-return with: reversals sum across orders, and Draft and Voided returns do not
    count. The server always enforced the real cap, so this was a display fault, not a hole.

- Updated dependencies [09624cb]
- Updated dependencies [426e730]
- Updated dependencies [21167e2]
- Updated dependencies [7ec08da]
- Updated dependencies [5293c47]
- Updated dependencies [c869137]
  - @mj-biz-apps/orders-entities@5.15.0

## 5.14.0

### Minor Changes

- bc6588e: Order Date defaults to today in the business time zone, "overdue" is judged against it, and the
  Orders/Payments dashboards' day bars no longer disagree with themselves.

  An order entered at 9 PM Eastern on the 27th was dated the 28th: `new Date()` is an instant and an
  instant serialises in UTC. `OrderDate` now defaults to `TodayAsDateValue()`, the business calendar
  day pinned to UTC midnight, on the entity, in checkout and in the overdue worklist's "as of" default.
  `Today()` and `LocalDay()` in `date-cell.ts` read the zone from bizapps-common's
  `BusinessTimeZoneEngine` instead of the browser. `vwOrderHeaders.IsOverdue` compares `DueDate`
  against `bt.Today` from `fnBusinessToday()` rather than `CAST(GETUTCDATE() AS date)`, and the view
  text is now emitted by `OverdueViewSQL()` with a test that the committed migration matches it.

  That same `LocalDay()` switch from the browser's zone to the business zone exposed a latent bug in
  the Orders and Payments dashboards: each "last 7 days" bar chart keyed its bars by business day but
  labelled them with the viewer's own local weekday, so a viewer sitting in a different zone than the
  business one saw a bar labelled with one day counting another day's rows. Both dashboards now build
  their bars with a shared `BuildDayBars` helper that derives the label from the same calendar-day key
  used to filter, so the two cannot diverge.

  Requires `@mj-biz-apps/common-entities` 5.43.0.

- 2ce84d1: Expands EventProduct with EventFormat and VirtualMeetingUrl, and expands EventOrderLine with AttendanceStatus, Badge tracking/overrides, TicketTier, TableAssignment, SpecialRequests, and CheckInNotes.
- e1f4e15: Let an order line state a GL dimension, and carry it down to the journal entry.

  `OrderJournalEntryFactory` has ridden dimension tags onto every journal entry line an order line
  produces since the baseline — the AR debit, the revenue or deferred credit, the discount debit, each
  charge and tax credit, and both legs of every recognition release. But nothing ever tagged an order
  line, so every order-originated entry reached the ledger carrying none, silently and permanently:
  the line freezes once `JournalEntryID` is stamped.

  `OrderLine` gains nullable `DimensionID` and `DimensionValueID`, both foreign-keyed into
  `__mj_BizAppsAccounting`. Both, not one: a dimension names the axis and the value names the point on
  it, and a journal entry line's tag is the pair — so a dimension id alone could not be passed down.
  `CK_OrderLine_DimensionPair` makes "both or neither" a database rule, and
  `OrderLineEntityServer.ValidateAsync` reports it in words before the constraint has to.

  A details button on each line card opens a slide-in panel holding the two pickers, with values read
  from accounting as they stand on the order's own date — `DimensionValue` is effective-dated, and a
  back-dated order has to offer the values that were live when it was placed. Changing the dimension
  clears the value, because a value belongs to exactly one axis. A booked line shows its tag
  read-only.

  The factory now merges the line's column tag with any `OrderLineDimension` child rows, with the
  column winning on its own axis: accounting refuses a journal entry line tagged twice on one
  dimension, so a conflict would otherwise fail the whole booking rather than show itself.

  Three migrations, and none is optional: the columns, then the CodeGen output for them (EntityField
  registrations, the rebuilt `vwOrderLines`, `spCreateOrderLine` and `spUpdateOrderLine`, and the
  rebuilt `vwEventOrderLines` for the IS-A child). A host's `mj.config.cjs` carries this app's schema
  in `excludeSchemas`, so `mj codegen` on a host will register the fields in metadata but will not
  rebuild the view or the procedures — leaving an entity that declares fields its base view cannot
  produce, which reads as "no data" rather than an error.

  Note the shape this fixes and the shape it does not: one tag per line means a revenue line can be
  filed under Venture **or** Product **or** ARR-Type, not all of them. The chart-of-accounts design
  asks for five axes on a revenue line.

- 49217aa: Give the renewal operation a scheduler, and a schedule that ships disabled.

  `Orders.SpawnRenewals` has been correct and uncalled since it was written. It is a remote operation,
  which is the API a browser calls, and renewals have no browser — a term expires whether or not
  anyone opens the app that week. UAT found the symptom while ordering a subscription product: every
  subscription sat at term 1 and nothing ever generated the next one.

  MJ's scheduler dispatches Actions and Agents, and no driver takes an operation key, so the missing
  piece is an adapter. `Orders: Spawn Renewals` is that Action and holds no renewal logic of its own:
  it reads parameters, routes through the provider — which runs the operation's `Authorize` hook — and
  reports what came back. Selection, the booking path and both idempotency guards stay in the
  operation, where the check suite already holds them.

  The trap the adapter exists to survive: a `ScheduledJob` stores every parameter as text, so a job
  configured for preview hands the Action the string `"false"`, and `"false"` is truthy. Read as a
  plain boolean, a job set to preview bills real customers on the one run nobody expected to write
  anything. Both spellings are read explicitly and anything else is refused rather than guessed.

  The daily job ships `Disabled` **and** set to `Preview`, which guard different mistakes: the status
  keeps a lower environment from scheduling live billing the moment this metadata lands in it, and the
  preview flag means even an enabled job reports its list and stops. Going live is therefore two named
  acts — enable, read the candidates, confirm, then turn preview off — and only the second one bills
  anybody. `MaxCount` caps a single pass at 25 so a mis-set lead time invoices a handful of customers
  and gets noticed rather than invoicing the book; the remainder is not lost, since those
  subscriptions are still due tomorrow.

  Three checks cover the wiring (SR12–SR14): the Action reaches the operation, preview survives the
  scheduler's string encoding in both directions, and the schedule's configuration names an ActionID
  that exists while shipping disabled and set to preview. That last one catches the expensive failure
  — a job whose configuration points at nothing runs every night, fails every night, and renews
  nobody, which looks exactly like the subscriptions not being due yet.

  `MaxCount` now bounds a preview as well as a live pass. It was keyed on orders PLACED, which stays
  zero on a preview, so the cap never bound there: the list a person confirmed at the gate was every
  subscription in the window, and the pass that followed stopped at 25. The gate is only a gate if the
  two are the same list.

  A pass that leaves a due subscription unrenewed now reports `PARTIAL` and `Success: false`. The
  operation catches each booking failure so one bad row cannot stop the batch, and it reports success
  regardless — which meant a night on which every renewal threw wrote a green run, and a job that
  notifies only on failure told nobody. That is indistinguishable from nothing having been due, which
  is the symptom this whole change exists to end.

### Patch Changes

- 56eb169: Fold the dimension CodeGen output into the migration that caused it, per the repo convention.

  `V202609191200` added `OrderLine.DimensionID` / `DimensionValueID` and its CodeGen output shipped as
  a second file, `V202609191205__..._Metadata.sql`. The convention everywhere in this repo is that
  CodeGen output is appended to the migration that caused it, below a run of blank lines and a
  do-not-hand-edit banner — the shape the baseline migration carries and `scripts/append-codegen.sh`
  produces. The separate file is removed and its contents now sit below that banner.

  The appended block also gains the two foreign-key indexes,
  `IDX_AUTO_MJ_FKEY_OrderLine_DimensionID` and `IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID`. CodeGen
  creates these on a dev loop, but a host never runs it for this schema — `mj.config.cjs` carries the
  app's schema in `excludeSchemas` — so like the view and the procedures they have to ship in the
  migration.

  Adds unit coverage for the both-or-neither rule on `OrderLineEntityServer.ValidateAsync`. The data
  was never at risk, since `CK_OrderLine_DimensionPair` refuses a half-set row; what the check buys is
  a refusal that names the missing half on the line that is missing it, rather than a CHECK-constraint
  violation raised from inside the order's transaction after every other line has been written.

  Note for anyone who has already applied `V202609191200`: editing it changes its Flyway checksum, so
  that database needs a repair before its next `mj migrate`.

- f652c6f: Carry dimensions onto payment journal entry lines.

  No journal entry line produced by a payment carried a dimension — not the intercompany legs, not
  cash, not AR. Accounting had accepted them since its contract was written: `JournalEntryLineDraft`
  declares `Dimensions?`, the pipeline validates them and the engine writes
  `JournalEntryLineDimension` rows. The orders side simply had nowhere to put them —
  `PaymentJELine` had no field — so the values were resolved and then dropped.

  Two sources now reach the ledger.

  The **counterparty** pinned per leg on the `IntercompanyAccountMatch`: the collector's Due To names
  the owning company, the owner's Due From names the collector. `ResolveIntercompanyAccounts` had
  always returned these; both callers kept the two GL account IDs and discarded the rest. Today the
  per-entity Due To / Due From accounts are what tell the two legs apart, so the omission reads as a
  reporting gap. Under a chart of accounts with one shared receivable and one shared payable it stops
  being one: accounting merges same-side lines on (account, dimension set), so two owners' credits
  would collapse into a single netted line that cannot be split, matched or eliminated.

  The **settled order line's own tags**, onto the cash, AR and intercompany lines alike. Booking
  debits AR under those tags; clearing the receivable untagged leaves every dimension permanently out
  of balance on an account that nets to zero in total. A company's share is split by distinct tag set
  and pro-rated by line amount, with the largest slice absorbing the residue — the rule
  `AllocateByCompany` already used, rather than a second one that could drift from it.

  A pin with no value is skipped rather than defaulted or refused. `IntercompanyAccountMatchDimension`
  makes `DimensionValueID` nullable to mean "take it from context", and its own definition says an
  intercompany leg has no context to take one from. Refusing to book would turn a legal configuration
  into an outage.

  An order whose lines carry no dimensions produces exactly the entries it produced before, line for
  line.

  Also shared what the two booking paths had been duplicating — the intercompany lookup and the
  order-line loader — since keeping one copy each is how this came to need the same fix in two files.

  The pipeline is only half of it: the counterparty values and the per-pair pins are configuration. A
  match with nothing pinned books exactly as it does today.

- Updated dependencies [bc6588e]
- Updated dependencies [2ce84d1]
- Updated dependencies [e1f4e15]
  - @mj-biz-apps/orders-entities@5.14.0

## 5.13.0

### Minor Changes

- 92f7e68: Order lines can now be frozen by the app that owns the record they were derived from.

  A line saved through a grid is validated by Orders' own rules and nothing else. Orders knows that a
  booked order takes corrections through reversal orders; what it cannot know is that some other app
  has a reason of its own to freeze the line.

  The case that prompted this: Sales closes a deal, the deal locks
  because a contract was derived from its terms, and the order's lines are exactly what that contract
  was derived from. A tester added a line to a Won deal through the "What's being sold" grid and it
  saved, because the deal's lock only runs when the DEAL is saved.

  **A seam rather than a lookup.** The obvious fix is for the order line to look up the deal. It is the
  wrong one: this package does not depend on Sales, and Sales depends on it. Reaching for
  `MJ_BizApps_Sales: Deals` here would invert the dependency chain and bake one consuming app's concept
  into the app every other consumer builds on. So Orders asks — `RegisterOrderLineEditVeto` — and the
  app with the stake answers.

  **Creates, updates AND deletes.** `refuseNewLineOnBookedOrder` returns early on `IsSaved`, because
  Orders' own booked rule is about adding to a booked order. A deal lock is not: a line that already
  exists is what the contract was derived from, so changing it after the close is the damaging case.
  `Delete()` never calls `ValidateAsync`, so it is overridden too — otherwise the grid's delete button
  would be the one way through a lock that refuses everything else, and deleting that line is the worst
  of the three, not the least.

  **A vetoer that throws has REFUSED.** Letting the exception escape would surface as an unhandled
  error on a grid; swallowing it and allowing the edit would let a frozen line change because the thing
  guarding it was briefly unreachable. Both paths resolve through one function so that case cannot be
  written correctly in one place and backwards in the other, and the refusal names the fault and says
  what did not happen.

  The registry is empty by default, so a host that does not run Sales pays nothing and refuses nothing.

  **Nothing registers into it yet, and that is why this merges first.** Sales resolves
  `orders-entities` from npm, so the Sales side cannot call `RegisterOrderLineEditVeto` until this has
  shipped. Inert on every host until it does; tracking issue item 1 is not closed until Sales registers one.

  **Orders own writes go past the check.** It is asked on every save of a line, and Orders saves lines
  constantly after a deal is won — fulfilment, the journal entry id once the order books, bundle
  quantity ripples, the reversal line on a subscription cancel. The vetoer is handed an order id, a
  line id and create/update/delete, so it cannot tell those from a person typing in a grid; the
  distinction is made where it is known, by `MarkAsOrdersOwnWrite`. The deal close itself was never
  affected, because the deal server confirms the order before writing the Won status — everything
  after the close would have been.

  **The WHOLE-ORDER path is scoped to booking, not exempted.** A line reaches the database two ways: on
  its own, which is what the deal form's grid does, and as part of the order graph, header and lines
  together, which is what the deal workspace does. An earlier revision set the bypass unconditionally in
  the graph loops, on the reasoning that it belongs wherever `BypassBookedCheck` is set. That put the
  reported defect back on a different screen: the grid refused a line on a Won deal while the workspace
  saved the whole order and was never asked. The two flags part company there — `BypassBookedCheck`
  means "the header already ran the booked rule", which is true, and `BypassExternalEditVeto` means
  "this write is Orders' own", which that loop cannot claim, since it runs on any header save with dirty
  lines. It is now `this.bookingInFlight`: booking is Orders confirming its own order, and nothing at the
  header level runs the external veto. `deleteRemovedLines` gets the same treatment — it set no bypass
  at all, so a veto during a booking-time removal would have refused the close that creates the record
  being protected.

  **THE VETO IS ASKED ONCE PER LINE, and a vetoer that reads the database has to expect that.**
  Every line save asks, so one order-graph save of a five-line order consults it six times (measured, not reasoned). A fifty-line order asks fifty times. That is the right shape — each
  line is a separate write and a vetoer is entitled to answer differently per line — but it means an
  implementation that looks a record up per call will issue one query per line. The context carries
  `OrderHeaderID`, which is the natural key to cache on for the life of a request. Written down here
  because it is an expectation on the CONSUMER that no signature expresses.

  **The vetoer is handed a user.** It has to read something to answer, and on the server that read
  needs one. It matters more than usual because the seam fails closed: a vetoer that throws for want of
  a user would refuse every line edit on every order.

  29 tests. Six of them drive `OrderLineEntityServer` itself rather than the registry, which is how a
  refused DELETE was found to throw instead of refusing: it assigned onto `LatestResult`, and core
  returns null from that getter on an entity that was loaded and never saved — while typing it
  non-null, so nothing caught it.

  All three graph loops are covered, not just the one the defect was reported on. The save loop and the
  removal loop are each driven for real, in both directions; the subscription loop is held by a
  structural check, because reaching it needs a provider, a user and a decisions map, which would test
  the harness rather than the rule. That check asserts the one property all three share and any fourth
  loop would inherit: the bypass is never assigned unconditionally, which is the exact shape of the
  defect found in review.

  Writing those turned up a write this description was already claiming: the journal entry id, stamped
  once the order books. `resolveOrderLineForStamp` walks UP the IS-A chain, so what gets saved is the
  parent Order Line of an Event or Subscription line — an object no graph loop has touched, as is a line
  loaded fresh because it was not in `this.Lines`. Nothing refuses it today, since Sales confirms the
  order before writing the Won status and the freeze is not yet in place, but that is an ordering in
  another repository and this write has no reason to depend on it. It is marked now, and driven.

  Each of the six mutants — one per loop, dropping and inverting the removal loop's assignment, and
  unmarking the stamp — fails the suite.

### Patch Changes

- Updated dependencies [92f7e68]
  - @mj-biz-apps/orders-entities@5.13.0

## 5.12.2

### Patch Changes

- 24c8436: Delete removed order lines when the order save takes line persistence over from MJ's standard companion pass.

  `OrderEntityServer.Save()` passes `SkipRelatedCollections` so that lines can be expanded, priced and taxed before they are written, and `savePendingLines()` stands in for the pass it skipped. That stand-in only ever inserted and updated — `Lines.Removed` was never drained — so a line removed from a draft stayed in the database. With a replacement added, the orphan still held `LineNumber 1`, the replacement was re-sequenced to `1`, and the insert failed on `UQ_OrderLine_OrderHeader_LineNumber`. With nothing added there was no error at all: the save reported success and the row remained.

  Removals are now issued at the top of the save transaction, before anything renumbers or writes a line — the order MJ's own collection pass uses, and for the same reason. A removed line's price components, charge and adjustment allocations, adjustments and dimensions come out with it, because the generated `spDeleteOrderLine` does not cascade.

  The delete fires `trg_OrderLine_RollupTotals`, so the header's totals are re-read from the row before the header itself is written. Without that, the save puts the caller's pre-delete figures back — invisible when a replacement line is added, because its insert fires the trigger again, but a removal that empties an order left it reading a total for lines it no longer had.

  - @mj-biz-apps/orders-entities@5.12.2

## 5.12.1

### Patch Changes

- @mj-biz-apps/orders-entities@5.12.1

## 5.12.0

### Minor Changes

- b8b2131: Fix PaymentLines query to use vwPaymentLines view with user permissions, expose \_mj**Latitude / \_mj**Longitude in GraphQL schema, and forward-heal Event Products IS-A parent fields.
- ecbfe69: Support prospective subtype resolution with SubtypeSelector and EnsureISAChild for OrderLine extension entities.

### Patch Changes

- 888983a: Name the price rule that actually won on the order line instead of labelling every resolved price "base price". The winning rule's name already reached the browser as the resolution walk's `Base`/`Rule` component label and was being discarded, so a line priced off a member list read as base-priced. Also fixes both component mappers, which read a field named `Kind` where the resolver emits `ComponentType`, and names the rule (with a currency symbol) in the override picker's `Default` row.
- 9b63bf1: Honor a term start stated on a subscription order line instead of always deriving it from the order date (#121). `OrderDate` remains the booking date and still dates the booking journal entry; a `ServicePeriodStart` set on the line now starts the term on that date, with the subscription type's rules computing the end (and any anchored-period proration) from it. An extension continues existing coverage as before, and reports a stated start only when the term genuinely begins on a different date. The order line editor gains a "Term start" field on subscription lines that shows the order date as its default and offers a reset back to it; on a line renewing live coverage the field is read-only and shows the date the term will actually begin, since a renewal continues where existing coverage ends.
- Updated dependencies [b8b2131]
- Updated dependencies [e9bf1f9]
- Updated dependencies [ecbfe69]
  - @mj-biz-apps/orders-entities@5.12.0

## 5.11.0

### Patch Changes

- Updated dependencies [a6ad8c5]
  - @mj-biz-apps/orders-entities@5.11.0

## 5.10.0

### Patch Changes

- Updated dependencies [76b3d3e]
  - @mj-biz-apps/orders-entities@5.10.0

## 5.9.0

### Patch Changes

- Updated dependencies [e121d98]
  - @mj-biz-apps/orders-entities@5.9.0

## 5.8.0

### Patch Changes

- Updated dependencies [2981938]
  - @mj-biz-apps/orders-entities@5.8.0

## 5.7.0

### Minor Changes

- bbb5171: OrdersEngine now caches Products, Product Prices, Product Categories, Product Types, Subscription Types, and Revenue Recognition Types (@RegisterForStartup). Confirm, pricing, checkout, fulfilment, and the catalog picker read those arrays instead of per-call RunView. Confirm looks up rev-rec types by normalized ID and inherits ProductType.DefaultRevenueRecognitionTypeID when the product left it blank. GL Account Roles stay on AccountingEngineBase; booking no longer force-refreshes that cache. Confirm also inherits ProductType.DefaultSubscriptionTypeID when the product left SubscriptionTypeID blank. `@mj-biz-apps/accounting-engine-base` is a real dependency of orders-core-entities-server (static import, declared in package.json), not a peer. Local filter-eval helpers are PascalCase (`EvaluateFilter`, `IsCompositeFilter`, `ParseFilterField`). Order-line price override is a pencil that expands a named-price picker (custom amount only when Custom is selected) plus Override Explanation when the price diverges from default. OrderLine gains PriceOverridden and PriceOverrideReason. Ship/bill addresses bind AddressID from the party; custom addresses can be linked onto the person/org profile.

### Patch Changes

- a436049: License declarations now agree on BUSL-1.1 everywhere.

  The manifest was corrected earlier; the README badge still advertised ISC, which is the
  first license statement a reader meets and outranked `LICENSE`, `package.json`,
  `mj-app.json` and every workspace package in practice. The badge now reads BUSL-1.1 and
  links to `LICENSE`.

- Updated dependencies [a436049]
- Updated dependencies [bbb5171]
- Updated dependencies [bb9a5f2]
- Updated dependencies [4dfa35c]
  - @mj-biz-apps/orders-entities@5.7.0

## 5.6.0

### Minor Changes

- e48bc43: Stop the order Balance rendering as a dash, and stop it erasing itself.

  `TotalGross`, `AmountPaid`, `Balance` and `FulfillmentStatus` on `OrderHeader` are maintained by
  `spRecalcOrderHeaderTotals`, which the OrderLine and PaymentLine triggers fire. On a
  create-and-confirm the header is written before any line exists, so `Balance` is legitimately NULL
  at that moment — and `OrderEntityServer.Save()` never read the refreshed row back onto the entity.
  `SaveEntityGraphOperation` returns `root.GetAll()`, so the browser adopted that NULL, and
  `FormatMoney` renders NULL as an em-dash. A confirmed, unpaid $895 order therefore reported its
  balance as `—`, which in that formatter means "not computed", not "nothing owed".

  The stored value did not survive either. Every SP-parameter field is sent on the next update
  regardless of dirty state, and a nullable column carrying NULL emits `@<Col>_Clear=1`, which
  `spUpdateOrderHeader` obeys by writing NULL over the trigger's value; a stale `AmountPaid = 0` needs
  no flag at all to overwrite a captured payment. So editing anything on a confirmed order erased its
  totals — the figures payment allocation and the aging report read.

  - `OrderEntityServer` now adopts the row's rollups before `Save()` returns, on the full path (after
    lines, payments, entitlements, inside the transaction) and on the header-only shortcut, where the
    refresh exists to overwrite whatever the caller believed about those four columns before the
    update is sent.
  - The merge rule moved to `OrderRollupBehavior` and is explicit that the ROW wins, including when it
    reports NULL: a row saying "not computed yet" is more current than an entity's leftover figure.
  - The order form's Balance and Paid tiles no longer return a bare dash for a record that exists.
    `AmountPaid` is NOT NULL, and the balance falls back to the pricing preview's total less anything
    paid, so an unsaved draft shows real figures instead of two dashes.
  - `V202609021530__v0.1.x__Repair_OrderHeader_Rollups.sql` re-derives `TotalGross`, `AmountPaid` and
    `Balance` from lines and captured payments for the rows that disagree with them, repairing orders
    already erased. It deliberately leaves `FulfillmentStatus` alone: that column has unrelated drift
    from never being backfilled when it was added, and correcting it inside a money repair would
    quietly change what the fulfilment queue shows.

### Patch Changes

- @mj-biz-apps/orders-entities@5.6.0

## 5.5.0

### Patch Changes

- Updated dependencies [24f8625]
  - @mj-biz-apps/orders-entities@5.5.0

## 5.4.0

### Patch Changes

- Updated dependencies [d29cc6c]
  - @mj-biz-apps/orders-entities@5.4.0

## 5.3.0

### Patch Changes

- Updated dependencies [4fcc102]
- Updated dependencies [406bcaa]
  - @mj-biz-apps/orders-entities@5.3.0

## 5.2.1

### Patch Changes

- @mj-biz-apps/orders-entities@5.2.1

## 5.2.0

### Minor Changes

- c724132: Add CheckoutWidget, CheckoutWidgetDistribution, and CheckoutSession entities, embedded checkout widget component, and session management with atomic Compare-and-Swap state transitions and identity claiming.
- 44944fd: Add the entitlement read contract: `Orders.CheckEntitlement` and `Orders.ListEntitlements` evaluate in-force access (status + window + subscription access-through) instead of polling `EntitlementGrant.Status`. Cancel now revokes standing grants when access-through has already passed.

### Patch Changes

- e21ad46: Host the Angular checkout widget as an Angular Element on `GET /checkout/:slug`, retrieve Stripe intent status on complete (localhost has no webhook), skip a second confirmCardPayment when the intent already succeeded, and book `Orders.CapturePayment` after confirm so AmountPaid / PaymentHeader land without waiting for Stripe to POST. Stripe Capture treats an already-captured automatic-capture intent as success.
- 07e0b10: Checkout hardening wave: fix the blocking defects and ship the anonymous edge.

  Defect fixes in CheckoutSessionService:

  - The payer Person is now resolved (find-or-create by the session's captured email) at
    completion and stamped onto the session and the order's BillTo/ShipTo — previously every
    widget order failed OrderHeaderEntity.Validate() with no customer.
  - A session acquires a payment intent through the new OpenPaymentIntentForSession (amount
    from the session's server-priced snapshot, provider from the widget's Configuration
    paymentProviderId); the completion gate now verifies the intent's STATE (Succeeded, as
    advanced by the signature-verified webhook) and that its amount covers the re-priced
    total — mere existence of an intent id no longer books an order.
  - The GuestOrder claim mint uses the real IdentityClaimEngineServer import (the previous
    MJGlobal.ClassRegistry duck-type was dead code) and passes the entity GUID.
  - EntitlementGrantClaimDriver.OnRevoke stamps RevokedAt + RevocationReason (the generated
    validation rule rejected Revoked-without-RevokedAt, so revocations silently no-oped) and
    failures are logged instead of swallowed; OnExpire logs failed saves.

  Session hardening:

  - ClientSessionKey is re-verified (constant-time) on every mutating call; ExpiresAt is
    enforced past initialization (expired sessions transition to Expired); completion is
    replay-safe (a Confirmed session returns its existing order) and never reverts to Open
    once the order has committed; server-side quantity/line caps apply when unconfigured;
    hand-rolled SQL escaping replaced with the sql-guards helpers; secret-shaped keys are
    stripped from the Configuration returned to anonymous callers; Person rows are no longer
    minted on the draft path; the platform-specific GETUTCDATE() filter is now portable.

  The anonymous checkout edge (new):

  - CheckoutServerExtension (DriverClass 'OrdersCheckoutEdge') mounts pre-auth REST routes
    POST /checkout/{initialize,draft,payment-intent,complete} via the serverExtensions
    mechanism, with fail-closed gates: body cap, per-IP(+slug) rate limiting, per-widget
    origin allowlist (Configuration.allowedOrigins) with scoped CORS grants, and optional
    Cloudflare Turnstile (Configuration.requireTurnstile + Settings.TurnstileSecretEnvVar).
    Writes run as the configured ServiceUserEmail principal (system-user fallback). The
    claim-driver Load anchors are now called from LoadBizAppsOrdersServer so the drivers
    survive tree-shaking.

- 844f85d: Public checkout URL is `GET /checkout/:slug` on the existing `OrdersCheckoutEdge` (vanilla HTML talking to the POST edge). The server package publishes `MJ_SERVER_EXTENSIONS` (and `package.json` `memberjunction.serverExtensions`) so a host that lists `@mj-biz-apps/orders-server` in `dynamicPackages.server[]` auto-loads the webhook and checkout edge. Initialize writes a SKU-resolved `productId` onto Configuration so that page can draft a line.
- c490929: Checkout follow-up from the #115/#116 security review: fail-closed open catalog without widget CompanyID; do not serve the element source map on the public payment route unless opted in; book CapturePayment from payment_intent.succeeded (including AlreadyApplied retries); require a CSP nonce on the host page renderer.
- d8d94c7: Declare `@mj-biz-apps/tasks-entities` as a type-only optional peer (devDependency + optional peerDependency). The import is `import type`, so hosts without bizapps-tasks must not be forced to install it.
- ce76550: Type the checkout-capture terminal Task through `@mj-biz-apps/tasks-entities` (typed `TypeID`/`Name`/`Status` setters and TaskType.ID getter) instead of untyped `.Set()` / `.Get()`.
- cf88598: Resolve the GENERAL TaskType by Code before raising a checkout-capture terminal Task, so TypeID is set and the row can save.
- f426462: Classify checkout CapturePayment webhook failures: terminal refusals (and events older than 12h) return 200 plus a `[CHECKOUT-CAPTURE-TERMINAL]` marker so Stripe does not retry for three days; transient failures still 500. Stripe `created` is carried as `WebhookEvent.OccurredAt`.
- 8ad33a8: Route `Orders.PreviewPrice` through `OrderPricingService` (the same walk save and `Orders.PriceOrder` use) instead of calling `ResolvePrice` directly. Price resolution now loads rules from every in-force list assigned to the customer, so a member list cannot lose to catalog `BCP-STD` when both assignments are Priority 0.
- 6367347: Restore local definitions of the identity-claim driver contracts so the repo builds against
  published MemberJunction again.

  `orders-core-entities-server` imported `BaseIdentityClaimDriver`, `ClaimContext`,
  `ClaimRedeemContext` and `ClaimResult` from `@memberjunction/core-entities`, and
  `EscapeSQLString` from `@memberjunction/global`. None of those five symbols exist in any
  published MJ package — verified against `6.1.0-edge.3`, the newest published edge and the version
  the lockfile pins, whose tarballs contain no occurrence of any of them (`@memberjunction/global`
  ships `Escape` and `EscapeHTML`). The imports resolved only for developers dev-linked to an MJ
  working tree, so CI failed with ten TS2305 errors, the package did not compile, and three test
  suites could not load at all — `EntitlementGrantClaimDriver`, `GuestOrderClaimDriver`, and
  `registry-parity`, the last of which imports the package by name and takes its 76 checks down with
  it. `Class extends value undefined` was the `@RegisterClass`/`extends` on an undefined import.

  The contracts now live in `identityClaimContracts.ts` and `EscapeSQLString` in `sql-guards.ts`,
  both marked as fallbacks with the deletion steps in their headers. Keeping the contracts in one
  module rather than inline per driver means the eventual swap back is a specifier change at four
  import sites, and any drift between this shape and the published one surfaces as a compile error
  at exactly those sites.

  `CLAUDE.md`'s SQL-safety rule mandated the `@memberjunction/global` import that caused half of
  this, so it now points at `sql-guards.ts` and says why.

  No behaviour change: 1235 unit tests pass, up from 989 running with 3 suites dead.

- Updated dependencies [e21ad46]
- Updated dependencies [07e0b10]
- Updated dependencies [c490929]
- Updated dependencies [2daf9b9]
- Updated dependencies [94af4e5]
- Updated dependencies [d0e5450]
- Updated dependencies [8ad33a8]
  - @mj-biz-apps/orders-entities@5.2.0

## 5.1.0

### Minor Changes

- c094b64: Add `CustomerPaymentTerms` — the terms a particular buyer negotiated

  Date-effective and optionally scoped to one selling company, keyed on organization or person the way
  `CustomerTaxExemption` and `CustomerPaymentMethod` already are. Not an IS-A extension of
  `AccountingCompanyProfile`: that profile IS-A `Company` and describes the SELLER, whereas a buyer
  here is an Organization or a Person — there is nothing to extend.

  Seeds the six standard `PaymentTermsType` rows the walk resolves against; the table had none.

- 7d04b06: Upgrade MemberJunction from 5.50 to 6.1.0-edge.1, and declare four dependencies that were resolving
  by accident.

  The upgrade itself is clean: none of the APIs removed in 6.x — `BeginISATransaction` /
  `CommitISATransaction` / `RollbackISATransaction`, `BaseEntity.ProviderTransaction`,
  `PropagateTransactionToParents()` — had a single call site here. The 21 `BeginTransaction()` sites
  use the depth-counted primitive that survives and is now what IS-A chains use too.

  All five repos move together because `BaseEntity` became generic in 6.x (`BaseEntity<unknown>`), so
  a package still on 5.x consuming an entity class built against 6.x fails to compile.

  **Four undeclared dependencies surfaced**, each previously satisfied by a stale repo-level
  `node_modules` left over from a pre-workspace `npm install`. Once that hoisting was removed they
  stopped resolving, which is the correct behaviour and would have broken any standalone consumer too:

  - `@memberjunction/actions`, `@memberjunction/actions-base` and `@memberjunction/templates` are
    imported by `packages/Server` (the invoice, payment-intent and send-document actions) and were
    declared nowhere. Added as peer dependencies, matching that package's convention for MJ packages.
  - `@angular/cdk` is imported by the workspace tab strip in `packages/Angular` and was declared
    nowhere. Added as a peer at the `>=21.0.0 <22.0.0` range the rest of the workspace uses.

  Also declares `vitest` at the repo root, where `vitest.config.ts` lives. It was declared only in
  individual packages, so the repo-wide suite could not be launched from the root.

  Verified: 31 packages build clean, and the full unit suite passes — 39 files, 1062 tests.

- c094b64: Resolve and store `OrderHeader.DueDate` from payment terms (D83)

  Nothing derived a due date. `DueDate` was only ever what a caller passed, `PaymentTermsType` had no
  rows, and `Orders.GetOverdueWorklist` returned zero rows against 67 orders carrying an unpaid
  balance — a collections screen reporting a quiet afternoon because its only input was null on every
  row.

  Adds a resolution walk (the third of this shape after GL accounts and price): stated `DueDate` →
  stated `PaymentTermsTypeID` → the buyer's `CustomerPaymentTerms` → the selling company's
  `AccountingCompanyProfile.DefaultPaymentTermsTypeID` (which existed and nothing read) → due on
  receipt. Resolved once at confirm and STORED, so aging, the worklist and the invoice all read one
  date instead of deriving three.

  Terms are deliberately not per-product: they are a property of the deal, and an order carrying a
  Net 30 and a Net 60 product has no coherent answer.

- 78ae16a: Lift the pricing walk out of `OrderEntityServer` into `OrderPricingService`, and expose it as
  `Orders.PriceOrder` so a whole order can be priced without saving it.

  The walk — resolve each line's price, then promotions, then charges, then tax — was private methods
  on the entity reading its own fields. That meant the UI could not ask what an order would cost
  without saving one, and `Orders.PreviewPrice` could only answer for a single line, which its own
  description admits is advisory: promotions stack against ORDER totals, charges apportion ACROSS
  lines, and tax computes on the discounted amount.

  Now one implementation with two callers. `OrderEntityServer.Save()` prices before it persists;
  `Orders.PriceOrder` prices and persists nothing. The operation's input mirrors the entity shape
  rather than being a DTO, so the object the client prices is the object it later saves.

  Also adds section mapping to `OrderHeaderEntity` — which editing section a validation failure belongs
  to. Metadata-only logic, so the browser gets it without a round trip.

- c094b64: Enforce the order lifecycle: guard illegal status transitions in `OrderEntityServer.Save`

  `CK_OrderHeader_Status` enforced the legal SET of statuses and nothing enforced the legal MOVES.
  `Fulfilled → Draft` saved. `Voided → Confirmed` saved — a voided order could come back to life,
  keep the journal entries its reversal had already unwound, and be shipped, with every row valid and
  the constraint satisfied.

  New `OrderStatusBehavior` owns the transition table and the predicates six modules previously spelled
  out as ad-hoc string sets that had drifted apart (one of them guarded against `Cancelled`/`Canceled`,
  which are not legal order statuses at all). The guard runs in `Save`, the one path every write goes
  through, and refuses with a reason rather than a bare `false`.

- 3c2b404: Move payment allocations onto a related-record collection, and let the graph write them.

  `Payment Headers → Payment Lines` is declared as `RelatedRecordCollection` metadata, so `Lines`
  exists on both tiers. `PaymentHeaderEntityServer` drops its `_lines` array and its `savePendingLines`
  loop entirely: a payment's allocations are complete when they arrive — the caller supplies them,
  whether that is manual entry, an order's initial payment or a reversal — and the gateway has already
  settled by then, so there is nothing left to decide and no reason to keep ownership of the write.

  The graph does it better than the loop it replaces: removals run before inserts, and the foreign key
  is stamped at execution time, so it is correct even though the header's key is minted by that same
  save.

  No `Sequence` policy, unlike order lines: an allocation is identified by which order line it pays,
  not by position, and `PaymentLine` has no line-number column.

  `AllocatedAt` is now defaulted before the header save rather than during the line loop. It is
  `NOT NULL` and no caller is required to author it, so companion validation — which runs from the
  parent's save, before any line's own `Save()` — would otherwise reject allocations from every caller
  that relied on the fallback.

- 49d9ef3: Promotion codes, charges and manual discounts can reach the engine from a browser again. They were transient arrays only the server could fill, so when `OrderDraft` was deleted the wire went with it: a code or a charge entered on screen was priced into the preview and then silently dropped at confirm, and the customer was billed a number the screen never showed. Charges and adjustments are now related-record collections — a client stages the row it is asking for and the engine completes it — and promotion codes are an `EntityCompanion`, because a code has no child row of its own and only the engine can turn one into an `OrderAdjustment`. Also fixes `ORDER_ENTITY = 'MJ_BizApps_Orders: Orders'`, an entity name that does not exist, used by every new-order and open-order path in the workspace. `MJOOrderEntryService` is now `MJOPricingScheduler` and holds only the debounce and the out-of-order guard; `SaveOrThrow`, `Confirm` and `LoadWithLines` moved onto `OrderHeaderEntity` where a non-Angular host can reach them.
- 6e8eba0: The pricing engine moves into the browser-safe package and the price strip runs it locally. `OrderPricingService`, `PriceResolver`, `PromotionEngine`, `TaxResolver`, `ChargeEngine`, `OrdersEngine` and the three behaviour modules — 3,716 lines — always could run on either tier: they use `RunView`, `IMetadataProvider` and `MJGlobal` and nothing else. They sat in the server package by convention, and that convention was the only thing making a price preview cost a round trip. An order with no promotion code and no custom pricing plugin now prices with no server call at all, from the SAME code the booking walk runs. Anything a plugin decides, or any promotion code, escalates to `Orders.PriceOrder` — plugins are server-side code the browser's class factory does not have, and redemption caps change with orders other people are placing.
- 389a381: Move order lines onto an MJ 6.1 related-record collection, and split the order rules across the two
  tiers.

  `Lines` is now declared as `EntityRelationship.RelatedRecordCollection` metadata, so CodeGen emits a
  typed accessor onto the GENERATED entity class and both tiers have it. That replaces a `_lines`
  array with a getter/setter pair that existed only on the server, and it is what lets the browser
  compose an order and ship the whole graph in one call.

  Adds `OrderHeaderEntity`, a shared client+server subclass holding every rule decidable without the
  database — the status-transition guard, the must-have-a-payer rule and the must-have-something-to-book
  rule — so the browser refuses those before a round trip and every other caller still gets them.
  `OrderStatusBehavior` moved down to the entities package with it (it was pure, with zero imports).

  Also fixes a cross-repo break: `AccountingCompanyProfile.DefaultPaymentTermsTypeID` was removed by
  bizapps-accounting (their issue #22, on the correct grounds that payment terms are an orders
  concern), and orders kept reading it — so every order whose customer had no negotiated terms failed
  the company-default step of the due-date walk. The column now lives on `OrderCompanyPolicy`.

  `ExpectedGrossTotal` on `Orders.ConfirmOrder` is now enforced. It was accepted and read by nothing.

- b6031e2: Remove `OrderDraft` and the four remote operations that existed only to carry it. `Orders.SaveOrder`, `Orders.ConfirmOrder`, `Orders.PreviewOrder` and `Orders.PreviewConfirm` are gone — composing and booking an order is `order.Save()` through MJ 6.1's entity graph, and pricing without writing is `Orders.PriceOrder`. `Orders.CreateOrderInState` is renamed to `Orders.AdvanceOrderState` and now takes an `OrderHeaderID`: it starts where the save finishes, and refuses an order that never booked rather than producing one that reads Fulfilled with no ledger behind it. A migration deletes the retired operation rows, because `mj sync push` only reconciles rows it is given and would leave them Active with no code behind them.
- c094b64: Retire `RevenueRecognitionSchedule`, `RevRecScheduleLine` and `OrderLine.RevenueRecognitionScheduleID` (D84)

  Kept as "the computed envelope for MRR/ARR display and the computation trail", and never written by
  anything — 14 lines in the review seed carry a deferred recognition type and none had a schedule.

  Both purposes are already served by what recognition actually produces. The releases ARE a schedule:
  forward-dated, balanced and queryable in `JournalEntry`/`JournalEntryLine`, and the trail is those
  entries plus `OrderLinePriceComponent`. A second copy of the same facts is free to drift, and empty
  tables that look authoritative are worse than absent ones — a report writer finds them and assumes
  they are the source of truth. Forecasting belongs in an FP&A layer, not beside the ledger.

  Revenue recognition itself is unchanged; `RevenueRecognitionType` and the forward-dated entries stay.

### Patch Changes

- 319f76e: A booked order can no longer add, remove, or reprice lines, or restate the initial tender. Validate refuses those edits, the form hides the catalog picker, and the unused Fast Entry page is removed.
- c094b64: Correct CI's stale figures and stop claiming changesets are enforced

  The workflow described 217 integration checks and 250 unit tests; there are 366 and 999.
  `migrations/_README.md` said a changeset was required "(CI enforces)" — there was no changeset
  tooling in the repo at all, and the claim sat unenforced through several schema changes. The rule
  above it claimed migration timestamps were CI-enforced too; no such check has ever existed either.
  Both now state what is true, which is that they are review items.

  Adds `@changesets/cli` configured against this repo's `next` trunk, and an ADVISORY warning
  annotation on pull requests. Advisory rather than a gate on purpose: a red X on a documentation PR
  with no version impact is a check people learn to ignore.

- b32c32a: Confirm-after-draft loads Lines and writes them before Status flips.

  A GraphQL form save reloads the header only. Changing Status to Confirmed then
  walked an empty collection, created no membership term, and EvenOverTime
  refused. Existing draft lines were then UPDATEd after the header was already
  Confirmed, so trigger 51003 rolled back inside INSERT-EXEC.

  `OrderHeaderEntity.EnsureLinesLoaded` is the shared read. The server persists
  prorated line money while the header is still Draft, then flips Status.

- 4cbd90e: Read date cells through `ToISODate` instead of `String(cell).slice(0, 10)`, which yields
  `'Thu Jul 30'` for a `Date` and compares as less than nothing. Fixes two all-zero dashboard charts,
  a year column reading `'Mon '`, and an expired tax-exemption certificate that never warned.
- fad54cb: PaymentDetail is an owner-held 1:1 embed on the wallet, payment header, and order intent FK. Booking and capture skip related collections so the detail persists with the header.
- 1d23637: A new Draft with no lines now mints OrderNumber instead of failing the insert. Subscriptions consume accounting-ng's deferred-revenue waterfall (the 3-column stub is gone) and label the rail Terms. Event-line extensions reload CompanyID/UnitPrice from the saved parent after the graph returns.
- 5b379d1: Fix four money and subscription defects found by stressing the UI

  Twenty-six adversarial orders were designed with their expected results written BEFORE running them,
  then driven through the real UI and checked against the database. Four defects survived that, and
  none would have been found by reading the code.

  **A flat price billed the wrong amount.** A `Flat` rule's total was reconstructed as
  `quantity × derived_rate`, so three of a 100.00 flat pack billed **99.99** — a flat amount that
  cannot be represented as a unit rate loses money on every sale. `LineGross` is now the single
  definition of a line's gross, shared by all six consumers, and takes the exact extended amount the
  pricing pass computed rather than re-deriving it. Booked lines short-circuit entirely, because their
  money is frozen by trigger 51003 and any figure that cannot be reproduced from stored state alone
  would fail the confirm.

  **Two lines for one subscription created two subscriptions** instead of extending one — duplicate
  billing and a customer holding two overlapping terms.

  **Subscriptions booked to the order header's company**, not the line's, putting the wrong company on
  the ledger for any multi-company order.

  **`OrderLine.SubscriptionID` was never written back**, so the link existed in one direction only —
  which is also what hid the duplicate-subscription bug from the first validator, which reported "no
  subscriptions" and passed a broken order.

  Also refuses products that are discontinued or outside their sale window at confirm, tested against
  the ORDER's date rather than today's.

- 79bb2b3: A check number typed on Fast Entry never reached confirm.

  `InitialPaymentTypeID` and `InitialPaymentAmount` are columns and already crossed
  the wire. The reference is not a column — it lives on `PaymentDetail` after
  confirm — so both screens kept it as page state. The server only looked at
  `InitialPaymentDetailID`, which Fast Entry never set, and refused with
  "Check payments need a reference number".

  The typed number now rides `Order.InitialPaymentReference` (a companion, like
  promotion codes). Confirm creates the `PaymentDetail` from it and attaches that
  to the payment.

- 25c6b24: Declare BUSL-1.1 in mj-app.json. The LICENSE file and every package
  already state BUSL-1.1; the app manifest still said ISC, so anything
  reading the manifest saw the wrong license.
- 797303e: Move to MemberJunction 6.1.0-edge.3, and make `orders-ng` loadable by Node.

  The workspace was on a half-applied edge.2 line: `@memberjunction/ng-hierarchy-tree` was pinned to
  `6.1.0-edge.2` while the peer ranges asked for `^6.1.0-edge.1`, and the two `@mj-biz-apps/common-*`
  dependencies were pinned to `5.33.2`, which predates the components this package imports. Both now
  point at versions that exist and agree: MJ at `6.1.0-edge.3`, common at `>=5.35.0`.

  `orders-ng` shipped ESM that only a bundler could load. It declares `"type": "module"`, but its
  build was `ngc` alone — and `tsconfig.angular.json` sets `"moduleResolution": "bundler"`, which
  permits extensionless relative specifiers and emits them verbatim. Node's ESM resolver rejects
  those, so `import('@mj-biz-apps/orders-ng')` failed with `ERR_MODULE_NOT_FOUND` naming a file that
  was present in the package. 274 of the 346 relative specifiers in `dist` were affected, 19 of them
  emitted by ngc itself for template component references, which no source-level change can reach.

  The fix is the one the rest of this workspace already used: run `tsc-alias -f`
  (`--resolveFullPaths`) after the build. The other five `orders-*` packages build with
  `tsc && tsc-alias -f` and have zero extensionless specifiers; the Angular package builds with `ngc`
  and was the only one that skipped it. Adding it takes `dist` to 0 extensionless and 0 unresolvable
  specifiers with no source changes.

  Test-side, eight Angular suites could not load at all, and had been invisible while CI was failing
  earlier in the job. Same root cause, in dependencies rather than here: every BizApps `*-ng` package
  has this defect (`accounting-ng` 218 specifiers, `common-ng` 81, `tasks-ng` 64). `vitest.config.ts`
  now inlines those so Vite resolves them instead of Node — the real modules stay in the graph, so
  unlike the `accounting-engine-base` alias beside it, nothing is stubbed and the class-registration
  assertions still test real registrations.

  Verified: 31 packages build clean; 64 test files, 1232 tests pass.

- 65ebe2c: GL account resolution now walks product → category → product type → company, and
  ORD-WORLD seeds the accounts, dimensions, and company-level AR links a confirm needs.

  Booking also force-refreshes the accounting engine so MJAPI sees links written by
  ORD-00 in another process, instead of reporting "No GL account is linked for role
  Accounts Receivable" against a company that already has the link.

- f4cce15: State the overdue rule once, in `overdue.ts`, and have `GetOverdueWorklist` read it. Three surfaces
  derived it independently and only one excluded a voided order — so a voided order with a stale
  balance appeared on collections lists as money owed.
- 65b60a9: Default price/tax/secret resolvers are intentionally registered with no ClassFactory key. Mark those registrations so Explorer/MJAPI stop warning at boot, and probe for a plugin key before CreateInstance so the walk does not fall back (and warn) on every Product/Category/Company miss.
- 75b331e: Stamp JournalEntryID on the Order Line parent and skip re-saving a clean IS-A line extension. Confirming an event order no longer fails with Field OrderHeader does not exist on Event Order Lines.
- Updated dependencies [933075e]
- Updated dependencies [319f76e]
- Updated dependencies [b32c32a]
- Updated dependencies [c094b64]
- Updated dependencies [4cbd90e]
- Updated dependencies [fad54cb]
- Updated dependencies [e468e73]
- Updated dependencies [a09b96c]
- Updated dependencies [be5005a]
- Updated dependencies [0ff52d7]
- Updated dependencies [5b379d1]
- Updated dependencies [0db0276]
- Updated dependencies [79bb2b3]
- Updated dependencies [25c6b24]
- Updated dependencies [7d04b06]
- Updated dependencies [797303e]
- Updated dependencies [be5bcde]
- Updated dependencies [c094b64]
- Updated dependencies [54b33f0]
- Updated dependencies [f4df491]
- Updated dependencies [f59a6fb]
- Updated dependencies [78ae16a]
- Updated dependencies [c094b64]
- Updated dependencies [f4cce15]
- Updated dependencies [6e50c38]
- Updated dependencies [6e6ec69]
- Updated dependencies [49d9ef3]
- Updated dependencies [6e8eba0]
- Updated dependencies [65b60a9]
- Updated dependencies [389a381]
- Updated dependencies [b6031e2]
- Updated dependencies [c094b64]
- Updated dependencies [72e0e8e]
  - @mj-biz-apps/orders-entities@5.1.0
