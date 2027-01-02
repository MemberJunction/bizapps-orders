# @mj-biz-apps/orders-ng

## 7.3.0

### Minor Changes

- ed11ef2: Omnibus release adding Free Orders (100% giveaway discount GL booking), Shipping Engine (6 tables, MJ: Credentials integration, 6 carrier drivers including FedEx/UPS/USPS v3/DHL Express/EasyPost/Manual, OutboundEvent ShipmentStatusChanged, webhook extension, shipping queue UI), and Standing Orders (Product.EditionNumber, 3 tables with line overrides and 3 mutually exclusive payment modes, linked review Tasks, CRM signal hook, standing order UI). Note: Inventory & COGS accounting is intentionally out of scope and will be added once inventory exists.
- cc858c0: Add nullable `GiftMessage` (`NVARCHAR(1000)`) and `GiftCardSignature` (`NVARCHAR(250)`) columns across `OrderHeader`, `OrderLine`, `StandingOrder`, and `StandingOrderLine` (SQL Server + PostgreSQL parity):

  - Shared L0 `ResolveEffectiveGiftNote(line, header)` and `PropagateStandingOrderGiftNotes(items)` helpers for clean order-level default + per-line override semantics without cross-standing-order leakage on combined runs.
  - Automatic propagation in `Orders.RunStandingOrders` from `StandingOrder` → `OrderHeader` and `StandingOrderLine` → `OrderLine`.
  - HTML-escaped, single-pass `RenderPackingSlipTemplate` and `'Orders: Standard Packing Slip'` template support for order-level gift notes and per-line gift note overrides.
  - Angular UI controls on Order Header (Details tab), Order Line Details panel, Standing Order (Overview tab), and Standing Order Line inline override drawer.

- 594904f: Scrub internal host, company, personal, and tracking references from comments, documentation, tests, mockups, changelogs, and metadata descriptions (`minor` required by the metadata changeset guard for scrubbed `metadata/` descriptions).
- f3ac363: Wave 4 Unified Inbox notifications integration for BizApps Orders:
  - Enriched `Payment Needs Review` metadata (`DefaultPriority: "High"`, `DefaultNeedsAction: true`, `WrapInBrandKit: true`) and updated `PaymentReviewNotification` to pass forward-compatible Edge 10 fields (`priority`, `needsAction`, `sourceApplicationId`, `resourceEntityName`).
  - Added `Orders: Approval Outcome` notification type metadata and wired requester-only delivery when an Order Concession, Refund Request, or Entitlement Access Override approval is approved or rejected (zero approver duplication; self-decisions skipped).
  - Registered `OrdersApprovalDetailPlugin` in `@mj-biz-apps/orders-ng` against the `BaseTaskApprovalDetailPlugin` `StampClassName` anchor for Order Concessions, Refund Requests, and Entitlement Access Overrides with synchronous `BuildSummary` and `RunView`-backed `LoadEnrichedSummary`.

### Patch Changes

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

- f414228: Expose four additional compiled Angular Home / dashboard widgets for Orders and register them as `MJ: Components` records in `metadata/applications/.orders-application.json`:

  - `OrdersReviewQueueWidget` (`OrdersReviewQueue`) — pending review orders and embedded approval inbox
  - `OrdersPaymentsSummaryWidget` (`OrdersPaymentsSummary`) — cash received, pending capture, fees, tender mix, and recent payments
  - `OrdersExternalInvoicingQueueWidget` (`OrdersExternalInvoicingQueue`) — failed/in-flight external invoices and external payment exceptions
  - `OrdersRecentOrdersWidget` (`OrdersRecentOrders`) — latest commercial orders with status filters and open balances

  Adds `ExternalInvoice` and `ExternalPayment` entries to `MJO_ENTITIES`, exports all widget retention helpers from `public-api.ts`, and adds unit/DOM/hygiene coverage.

- 33a9148: Send and print one invoice row per allocated order line when an installment has `InstalmentLineAllocation` rows. Rows are ordered by `OrderLine.LineNumber` ascending at quantity 1 and each allocation's gross amount, tying to the installment total. Adds optional `InstalmentLineAllocation.InvoiceText` (editable in the payment schedule editor and carried through `Orders.ReplacePaymentSchedule`) with fallback chain `allocation.InvoiceText` → `orderLine.InvoiceText` → product name (with service period); the installment's own `InvoiceText` is sent as the invoice-level `Memo` when itemized. Unallocated installments keep their existing single-row behavior.
- 86dc8cc: MJ Pages / Web Studio checkout widget. A new `mj-orders-checkout` Page Widget Type (seeded under `metadata/page-widget-types/`) embeds a published Checkout Widget in an MJ Pages block through the island adapter at `GET {RootPath}/page-island.js`, which mounts `<mj-orders-checkout>` or frames the host page with `?embed=1`, reports `Checkout Start` / `Checkout Complete` to Web Studio, and passes the block's `ButtonLabel` and `CompactMode` to the checkout. The Page Composer config picker (`MJOrdersCheckoutPageWidgetConfig`) lists published checkouts with product names from the `OrdersEngine` catalog, and shows widgets with malformed or productless configuration but does not let them be selected. `account`, `access-status` and `element` are now reserved and can no longer be distribution slugs.

### Patch Changes

- 9e8bdc6: A confirmed renewal line shows its own term start again. The Order form read a
  renewal line's start as "the day after the subscription's current term ends" whatever the order's status.
  Confirm creates the term the line bought, so on a booked order that date was the start of the next
  renewal, one whole term late and after the term end shown beside it. A booked renewal line now shows the
  period confirm wrote on it, still read-only, with a hint in the past tense. Draft and quoted orders are
  unchanged, and nothing stored changes.
- b5b7302: Request and decide concessions directly from the order form without selecting line GUIDs:

  - Adds a "Request concession" action beside each line-level concession blocker under "Before this can be confirmed", opening a pre-filled dialog that shows the line summary, delivery form, computed value, and whether the user's authority covers it, who must approve it, or that nobody else could, before saving.
  - Shows a compact Concessions list directly on the order form with status, approver details, Approve / Decline buttons for the people who decide each one (the escalated approver when `ConcessionSelfApprovalEscalation` applies), and Withdraw for the requester, an approved one included while the order is a draft or quote, after a confirmation. Says so when the list cannot be read.
  - Replaces the raw GUID `OrderLineID` field on the Order Concessions form with a human-readable line dropdown limited to the chosen order's lines.
  - Withdraws a Pending or Approved Price or Scope concession (and closes its open tasks) when an edit to an unconfirmed order line or a new manual discount leaves the line giving away more or less than the concession's value, in a different form, or nothing at all. The concession and the closed task say why. Confirming an order never withdraws one, and a read that fails refuses the save instead.

- 304d4d5: Allow combining a picked revenue band with a negotiated price override when the bill-to organization has no revenue on record. The band stays on `ProductPriceID` as the list-price baseline so confirm can evaluate the override through the normal concession and review checks, and lines already saved with a typed price and no band prompt for a band on the order screen. Switching to another band keeps the negotiated price and its reason, and the picker's first row puts the line back on the band's price. A subscription sold at a price typed against a picked band renews, with the band's price as its prior list price. The picker always shows what the line is charged, including after the buyer's revenue becomes known or the band is repriced, and its band prompt says whether picking a band keeps or replaces the price.
- 70f9b11: Harden external link and `mailto:` dispatch in `DispatchFormNavigation` for Explorer and Electron desktop compatibility:

  - Validate `external-link` URLs to allow only `https:` and `http:` protocols (rejecting control characters, relative paths, and unsafe schemes) and always open via `window.open(url, '_blank', 'noopener,noreferrer')` rather than `'_self'`.
  - Dispatch validated `mailto:` links via a detached `<a href="mailto:...">` click instead of `window.open(..., '_self')` so Electron never disrupts the main frame.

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

### Minor Changes

- 1e7a059: Person and Organization forms show real order figures again on MJ 6.3 (#1225), and only to users who
  may see every company's orders. `Party Orders Overview` and `Party Order Lifetime` read the business
  day from the table function `fnBusinessToday()`, which MJ 6.3's saved-query relation gate refuses;
  they now use the scalar `fnBusinessDayOf(SYSDATETIMEOFFSET())`. MJ applies no Record Access filter to
  a saved query, so both queries now carry `MJ: Query Permissions` for Developer and Integration, the
  roles the Orders 7 migrations exempt from the Order Headers and Subscriptions read filters. The header
  strip and overview panel run the queries only for a user who reads both entities unfiltered; everyone
  else gets the RunView figures, which apply Record Access. A refused query is logged before the
  fallback, and a fallback count that fails shows "—" instead of "0". The query SQL and its permissions
  reach a host through the release's `*__Metadata_Sync.sql` migration.

### Patch Changes

- 475467c: Add responsive mobile layouts across Orders widgets, forms, panels, and shared kit styles (`orders-kit.css`, payment header workbench, payment schedule editor, product pricing and accounting widgets, checkout widget, external invoicing and payment journal panels, order document table, and dashboard widgets) so narrow viewports stack cleanly without horizontal overflow while preserving desktop layouts unchanged.
- Updated dependencies [ea4d3a3]
- Updated dependencies [ab99352]
  - @mj-biz-apps/orders-entities@7.1.0

## 7.0.0

### Major Changes

- 27e892b: Release BizApps Orders `v7.0.0` on the MemberJunction `6.3` release line (`>=6.3.0-edge.4 <6.4.0`) with `@mj-biz-apps/common-*`, `@mj-biz-apps/tasks-*`, and `@mj-biz-apps/accounting-*` `>=7.0.0 <8.0.0`, full PostgreSQL 17 migration parity, Refund Requests, Record Access / RLS policies, pluggable dashboard widgets, and Chief of Staff skill metadata.

### Minor Changes

- 91ae624: Set `Orders` application to `DefaultForNewUser: false` and `DefaultSequence: 520`, and declaratively disable the generated `__mj_BizAppsOrders` schema application via `metadata/applications/.schema-app-disabled.json`.
- 0ac8322: No one approves their own refund. While the RefundApprovalThreshold setting is set, a refund is requested on its payment with an amount and a reason, approved through a Tasks approval by someone other than the requester, then issued by the requester for exactly the approved amount. New RefundRequest table, the Orders.RequestRefund, Orders.RecordRefundRequestDecision and Orders.WithdrawRefundRequest operations, the ORDERS_REFUND_APPROVAL task type with its hook action, and a Refund Requests panel on the payment form. Orders.RefundPayment now refuses without an approved request instead of letting the person issuing a refund approve it.
- f5c3a07: The confirm gate judges an order as a whole on price. A line priced below its engine price is no longer a concession when the order's lines priced above a positive engine price make up for it, as when an upgrade is split into the existing plan and an upsell line. A product sold at a negotiated price lists at 0 and makes up for nothing. `Orders.ConfirmReadiness` returns the new `ConcessionNotes`, and the order form lists them under "When this is confirmed". Discounts, held manual discounts and products given away are still counted, a line whose Price or Scope concession was rejected is not netted, a netted line counts at its stated price in the concession share's catalog total, and booking raises no price-below-engine exception for a netted line.
- fbea264: One person may no longer both record and replace progress on the same order. `Orders.RecordProgress` refuses a supersede from a user who signed an ordinary posted observation on any line of the order, and an ordinary observation from a user who signed a replacement there. `Orders.GetProgressWorklist` returns the reason per row (`RecordBlockedReason`, `SupersedeBlockedReason`), and the progress page hides Replace and disables posting with that reason shown. The worklist output type is a metadata change, so this is a minor.
- 95adf1e: Register compiled Orders dashboard part widgets (`OrdersRevenuePipelineWidget`, `OrdersFulfillmentExceptionsWidget`) as `MJ: Components` child records in `metadata/applications/.orders-application.json` for central Part Gallery discovery.
- 1b6066a: Add two pluggable compiled Angular dashboard widgets (`OrdersRevenuePipelineWidget` for `home`, `dashboard`, and `desktop-widget` surfaces; `OrdersFulfillmentExceptionsWidget` for `home`, `dashboard`, `mobile`, and `tray` surfaces) registered under `BaseDashboardPart` with `WidgetDiscoveryMetadata` (`sourceApp: 'Orders'`), `WidgetHostProps` support, `@memberjunction/ui-primitives-core/angular` composition on bare frameless `<mj-surface>` shells, and batched `RunViews` (`ResultType: 'simple'`) reads.
- 7717d15: Adopt `@memberjunction/ui-primitives-core/angular` primitives (`<mj-surface>`, `<mj-card>`, `<mj-stat-tile>`, `<mj-badge>`, `<mj-row>`, `<mj-icon>`) across Orders section shells, panels, and primary Orders/Payments dashboards, relax Angular 21 caret devDependency pins, migrate Explorer tab and worklist UI preferences from browser `localStorage` to `UserInfoEngine`, and standardize Font Awesome 6 Free Solid icons across `@mj-biz-apps/orders-ng`.

### Patch Changes

- 89aabea: Upgrade `OrdersEngine` with impersonation-safe `ProviderToUse` routing, client-side user-change cache eviction, explicit `CacheLocal: true` reference metadata flags, and O(1) indexed caches for `Payment Providers`, `Price Lists`, `Price Tiers`, `Promotion Types`, `Order Company Policies`, `Subscription Families`, `Product Bundle Items`, and `Dimension Defaults`. Collapse unbatched `RunView` waterfalls across Angular form panels, pages, data queries, pricing resolvers, and server worklist operations into `OrdersEngine` reads and single-request `rv.RunViews([...])` batches.
- 4958773: The product pricing widget imports `CompositeFilterDescriptor` from `@memberjunction/core`, where MJ has always defined it. MJ `next` no longer re-exports it from `@memberjunction/ng-filter-builder`, so the old import did not compile against MJ `next`.
- 072e3fd: Remove standalone Playwright visual harnesses and screenshot baselines from `@mj-biz-apps/orders-ng`, directing visual verification to live MJ Explorer review.
- f1e232a: Migrate 8 read-only Orders form overview and header panels (`overview-cards.component.ts`, `document-hero.component.ts`, `organization-header.panel.ts`, `person-header.panel.ts`, `organization-orders-overview.panel.ts`, `person-orders-overview.panel.ts`, `document-overviews.panels.ts`, and `commercial-overviews.panels.ts`) to `@memberjunction/ui-primitives-core/angular` (`<mj-surface>`, `<mj-card>`, `<mj-stat-tile>`, `<mj-metric>`, `<mj-badge>`, `<mj-row>`, `<mj-icon>`) with semantic `--mj-*` tokens and zero layout drift, deferring `catalog-overviews.panels.ts` and `lookup-headers.panels.ts` to a follow-up wave.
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

- 10e9141: Remove the global `.hidden` utility from the Orders kit stylesheet. The kit is global once any Orders section renders, and its `display: none !important` overrode MJ Explorer's own `.shell-container.hidden` loading state (collapsing the tab area to 0x0 so a record opened next could stay empty) and hid the available-field rows in MJ's view-config panel (MemberJunction/MJ#7515). No Orders template used it; the mockups keep their copy in `mockups/assets/app.css`. A guard test now scans the kit and every `ViewEncapsulation.None` component's styles and rejects `!important` on any rule whose selector does not name an `mjo-` class or element, and any rule on the bare `.hidden` class.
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
- a02554a: An order line now has a Description field on its card in the Order form, for a product whose name does not say what was sold. The invoice and the invoicing rail already print a line's description after the product name; until now there was nowhere to type one. The field takes up to 500 characters and stores one line of text, is editable while the order is, and shows as text on the card afterwards.

### Patch Changes

- e639391: Catalog: the New button opens a New product dialog instead of a blank form. Step 1 saves the product as Draft with a base price (default 0) in one save; step 2 shows the GL accounts it inherits, lets the user link any that are missing, and activates it after the same readiness check the product header runs. The readiness check moved into a shared `CheckProductReadiness`.
- 49f81db: The Order form now says what is required in place of "Need a…": a bill-to party, at least one line, a service period and a check or ACH reference before an order can be confirmed, and a dimension value before it can be saved. The reasons `OrderHeaderEntity.ConfirmEligibility()` returns for a missing bill-to party, a missing line and a missing service period changed with them.
- 054e377: New and row double-click now work on every grid. The Pricing, Promotions and Charges & tax tabs open a blank form on New and open the record on double-click; New on the orders, payments and subscriptions grids opens a blank form for that entity, and on the fulfillment queue it starts an order. Double-clicking a fulfillment-queue line opens its order rather than an empty one.
- Updated dependencies [7e0be9a]
- Updated dependencies [49f81db]
- Updated dependencies [a02554a]
- Updated dependencies [7bb746d]
  - @mj-biz-apps/orders-entities@5.54.0

## 5.53.0

### Patch Changes

- 5fb6170: Receivables screens: the billing worklist lists only confirmed orders' instalments and disables Issue invoice otherwise; Account credits re-reads its credits when shown again or when a selected row is missing from them; the external payment poll holds a payment that would pay more than an order or instalment still owes, instead of capturing it twice.
- c5d34c9: The Receivables worklists (Billing worklist, Overdue worklist, Invoicing queue, Progress attestation) share one filter row: a Company filter listing the companies with rows on the page, a count of the rows listed, Refresh, and an export of the rows listed to Excel or CSV. The company choice is one choice across Receivables, Customer A/R included. It, each page's date filter and the Invoicing queue's open tab are kept in the tab's address and follow Back and Forward. The tiles are the quick filters, and every date reads MM/DD/YYYY. On Billing worklist, Invoicing queue and Progress attestation there is also a search; column headers sort, a third click returning the list to its own order; a row opens in a panel beside the list with its full detail and the act on it; order numbers are links; and the list shows placeholder rows while loading and keeps its headings and a totals row in view while it scrolls. A row a filter hides is closed or unticked, so no action runs against a row that is not on screen. The worklist table's rows are one tab stop with arrow keys between them, on the Renewals page too.

  Billing worklist: the 30-day window is now a choice (7, 30, 60 or 90 days, 12 months, all dates, or custom dates), and several installments can be ticked and issued together, each on its own so one refusal does not stop the rest. Overdue worklist: the page now counts as overdue only invoiced amounts past their due date, each installment aged from its own date, as Customer A/R does; `Orders.GetOverdueWorklist` and `IsOverdue` are unchanged, and the order grid stays the generic grid. An order whose only late installments were never invoiced is not counted; a tile counts those and leads to the Billing worklist. The aging bar's bands and an age filter narrow the tiles, the grid and the export together; under a band the Past due tile is the band's own amount, and the export carries each band's amount per order. Credit available counts each customer once. Invoicing queue: "Send all waiting" sends for the chosen companies only, states the 25-per-run limit, and says when what is listed differs from what is sent; setting payments aside asks for its reason and its date guard in a dialog that names what will be set aside and what is left out before anything is written; payment exceptions show the customer, the provider and its company. Progress attestation: the period, percent, preview and warnings are in the line's side panel, with a quick filter for lines not attested this month.

- Updated dependencies [5935635]
- Updated dependencies [301e0d3]
- Updated dependencies [6e3da0f]
  - @mj-biz-apps/orders-entities@5.53.0

## 5.52.0

### Minor Changes

- 4325ab4: Customer A/R now opens on the whole book: one row per customer with A/R, past due, each aging bucket, what is scheduled but not yet invoiced, and the next due date and amount, sortable and totalled. Choosing a customer folds that table into a side list and opens their detail beside it; the open customer is kept in the tab's address. A/R and its aging count invoiced amounts only: a scheduled instalment has no invoice behind it, so it is shown as its own figure and is never aged, and one whose date has arrived is flagged as ready to invoice and can be issued from the row. Open items list one row per invoice or instalment with its company, invoice number, invoice date, due date, days past due, amount, paid and balance; the columns sort, and A/R and scheduled are subtotalled apart. The customer's name links to their record, payments and subscriptions open their own records, and a Last payment card sits beside Next due. Added a Company filter, search, quick filters on the tiles, Refresh, Record payment, and exports (an aging summary and an open-items detail, Excel or CSV, stamped with the as-of day, with A/R and scheduled amounts in separate columns). Dates on the page read MM/DD/YYYY. The page now reads every open order (the read it replaces stopped at 5,000, newest first), keeps what is on screen when a read fails, and says so when a customer's history cannot be read. The Receivables menu descriptions were reworded.

### Patch Changes

- f1ba3a8: Accounting ranges accept 1.x (`>=0.24.0 <2.0.0`), here and in `mj-app.json`. Accounting's first release from the `lts/6.2` line is 1.0.0, so a `<1.0.0` bound would keep a host on that line from installing it with orders.
- 3791a27: Peer ranges on other BizApps packages now have an upper bound at the next major (accounting `<1.0.0`, tasks `<2.0.0`, common `<6.0.0`), matching `mj-app.json`. An open `>=` range would let a host pair this release with another app's next major, which belongs to a different release line.
  - @mj-biz-apps/orders-entities@5.52.0

## 5.51.0

### Minor Changes

- 3caa683: Confirm no longer moves a subscription line to the next term without anyone deciding it. A direct order is refused while a line for a product its subscriber already holds has not chosen between renewing that subscription and "Create new subscription" (checkout and provider-payment orders keep the subscription type's rule). When a line's stated start does move to the next term, confirm refuses the order if its payment schedule still falls due before that term starts, naming the line, both periods and the instalments, instead of invoicing them early. The order line card warns about those instalments as soon as the renew choice is made, testing every moved line against the gross of the lines on screen. `orders-entities` exports `FindInstalmentsBeforeMovedTerms`, `DescribeInstalmentsBeforeMovedTerm`, `ExplainInstalmentsBeforeMovedTerms` and `ExplainUnansweredHeldLines`.
- aacb117: Renewals: a prior line longer than the renewal term renews at the term's share of its price, typed or engine-priced, and a shorter one renews unscaled with a review note; Spawn Renewals reports both. Revenue bands: an unpicked band on one line no longer unprices the rest of the order on screen, Confirm accepts a band picked on the line, and bands are listed by lower edge.
- dab3dc1: Go-live fixes: a Confirmed order header, and a company's last schedule row on one, refuse DELETE (51019, 51020); the confirmation stamp is server-owned and put back if booking rolls back; a $0 line on a booked order keeps its money; Bill.com finds an existing customer by account number, creates one only when allowed, and tells finance when an invoice is ready; per-order "Check for payments now"; the payment webhook writes on its own provider; a settled checkout intent is not moved back; approval roles, permissions and the Senior Finance (AR) override grant; and smaller concession, review-task, renewal and pricing fixes.

### Patch Changes

- 05d15e9: Customer A/R and the Orders dashboard now age an order billed in instalments by each instalment's own due date. Before, the whole balance aged on the order's single due date, so one late instalment made the entire balance past due and the date never moved as instalments were paid. The dashboard's Overdue amount is now the money that is late, matching the aging bar, and the overdue count above the orders list uses the next unpaid instalment's date like the list it labels. On Customer A/R the open items show the next due date. Orders with no instalments read as before.
- 645dfa3: Checkout element: `capture-cookies` attribute, the embedding page URL and its referrer host, kept on the checkout session as `MetadataJSON.Tracking` for outbound consumers. The page URL keeps only its origin, path and tracking parameters (`utm_*` and ad click ids).
- a436df1: `@mj-biz-apps/orders-ng` exports the order lines editor (`MJOOrderLinesEditorComponent`, selector `mjo-order-lines-editor`) and its discount draft types, so other apps can edit an order's lines inside their own forms.
- b416a08: The product pricing screen hides prices kept for orders created before a past cutover (Applicability `Order.__mj_CreatedAt lt <cutover>`) with the inactive and expired ones, behind "Show inactive". They show as "Orders before <date>" and are not offered for activation. New `OlderOrdersCutoff` reads the cutover from a row's Applicability.
- af72a2d: Order line product picker: add an "Only selling company products" checkbox, checked by default. Unchecking it lists every company's products for multi-company deals; while checked, the list says how many search matches other companies have.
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

- 543e594: The order line prompt for a product the customer already has is reworded as a question: "Is this line a renewal of that subscription, or a new one?" The choices are now "Renew <subscription>" and "Create new subscription", each showing the dates it gives the line, and the hint under them says when renewing will run on different dates from the ones entered. Wording only: what confirm does with each answer is unchanged.
- b17f317: The Orders home shows an "Orders awaiting review" card: the Order Review tasks assigned to the signed-in user or to a role they hold, through the Tasks approval inbox, so finance can review and decide them without opening the Tasks app. orders-ng now declares `@mj-biz-apps/tasks-ng` as a peer (`^1.13.0`, the release with role-assigned tasks), and the app manifest requires bizapps-tasks 1.13.0 or later.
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

- 4a60083: Restore the declarative `[mjRecordLink]` directive (removed while the app built against MJ 6.1 LTS) now that MJ pins are on the 6.2 LTS line, which ships it.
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

- b7f802f: Products, Price Lists, Subscriptions and Subscription Terms forms keep the side-rail items they had before MJ 6.2. MJ 6.2 files every panel mounted at a field slot, and every panel that replaces a generated field section, inside the Details rail item. Promotions, Accounting, Fulfillment, Subscriptions, Volume simulator and both Deferred Revenue panels now mount after related, so each stays its own rail item after Details. The Products header claims the generated sections Accounting and Subscriptions draw, and the Details panel claims `catalogLifecycle` itself, which retires the render-nothing lifecycle claim panel.
- Updated dependencies [c2060b4]
- Updated dependencies [f6c0da6]
  - @mj-biz-apps/orders-entities@5.48.0

## 5.47.1

### Patch Changes

- d790722: The payment exceptions tab can set one or many Held, Unmatched or Refused payments aside with a required reason, and filter by payment date. A set-aside of several rows leaves out Unmatched payments not dated before the chosen day, and the External Payment entity refuses setting aside a row with cash recorded or without a reason. The tab now shows each row's reason, which it left blank before.
- Updated dependencies [d790722]
  - @mj-biz-apps/orders-entities@5.47.1

## 5.47.0

### Minor Changes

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

### Patch Changes

- Updated dependencies [c0ea095]
  - @mj-biz-apps/orders-entities@5.47.0

## 5.46.0

### Patch Changes

- Updated dependencies [bde9dcc]
  - @mj-biz-apps/orders-entities@5.46.0

## 5.45.0

### Patch Changes

- Updated dependencies [38ecc01]
  - @mj-biz-apps/orders-entities@5.45.0

## 5.44.0

### Minor Changes

- a17a7bf: The order line editor keeps showing the name, subscription flag and quantity cap of a line whose product is not sold new; only its add-product picker leaves such products out. `GetCatalogOptions` takes `includeNotSellableNew` (default off), which keeps those products and marks them `NotSellableNew`. Product names sort decimals by value, so "$1.25M" comes before "$1.5M" (`CompareProductNames`).
- 601f3d3: The add-product picker orders numbers in product names by value, so revenue bands list as $1M-$2M, $2M-$5M, $10M-$15M instead of putting $10M first. `RankCatalogMatches` now accepts any row with `Name`, `SKU` and `CompanyID` (the new `RankableProduct`) and returns the same row type, so another app's picker can rank its own rows.

  Products gain `IsSellableNew` (default on). A product with it off stays Active, so orders, imports and renewals that already hold it keep saving, but the add-product pickers stop offering it for a new sale. Use it for catch-all products imported invoice lines book to, and products kept only for converted subscriptions.

- a4dba56: A payment can be dated the day its money arrived. The order's initial payment has an optional "Received on" day (new column `OrderHeader.InitialPaymentReceivedDate`); the payment created at confirm takes it, and the order's date when it is blank. Finance can change a captured payment's date from the payment form or the order's Payment tab: the save moves the payment's journal entries to the same day through accounting's `Accounting.RedatePendingJournalEntries`, and refuses with accounting's message once any of them is batched. Trigger 51005 no longer freezes `PaymentDate`; the new check 51033 refuses a date change once any of the payment's entries is batched or posted. Needs a bizapps-accounting release that has the operation.
- d2a22a0: The external payment poll no longer reports a failed run while payments wait for a person. A run that leaves unmatched, refused, re-applied or reversal-needed payments now succeeds with `ATTENTION`, and each payment the run moved into one of those states (or from one to another) gets one "Payment Needs Review" notification, in-app and email by default, sent to the poll job's notify user, else its owner, else the user running the poll. Payments already waiting from earlier runs are not announced again, so the hourly job stops sending the same failure notice every hour. A notice that cannot be sent is logged and does not fail the run. Adds the notification type, its email template and a template category in `metadata/`; the release's Metadata_Sync migration carries them.
- 7b693a7: `Orders.PreviewPrice` takes `IgnoreSellability`, which prices a product whatever its Status and availability window. The product header's Activate check uses it, so a priced Draft product no longer reads as "could not be checked". Entering edit mode closes the readiness warning, and Activate refuses to save once the form is in edit mode.
- cc62ad9: A product's Accounting tab now shows an "Effective accounts" block: for Sales, Deferred Revenue, Sales Discounts, Sales Returns and Allowances and Accounts Receivable, the account an order line books to and whether it comes from the product, its category or a parent category, its product type, or the company default, with roles that resolve nowhere flagged. It reads a new read-only remote operation, `Orders.ExplainProductGLAccounts`, which runs the same walk confirm books through.
- de11edd: Progress attestation follows finance's books-closed-through date instead of posted batches. `Orders.RecordProgress` reads the line's company's `AccountingCompanyProfile.BooksClosedThroughDate` once per call and refuses a measurement date on or before it, on preview and post and on a supersede, with the message "This month has already been closed by finance. Please contact them to proceed." If that date cannot be read, the attestation is refused; a line with no company, no profile or no date has nothing closed. A supersede's reversal is dated on the replaced observation's own date, or on the first open day when finance has closed that month, and the message says why it moved. The replacement's catch-up always posts on the date entered, so `CatchUpDate` equals `MeasurementDate` whenever there is a catch-up. The supersede no longer reads journal entry batches. The attestation screen's supersede text matches. It needs accounting 0.24.0, the first release with `BooksClosedThroughDate` and the shared closed-books rule, so the accounting peer ranges and the `mj-app.json` dependency now start at 0.24.0.

### Patch Changes

- ea6f7b7: The product form shows one revenue recognition value: the Accounting section now shows the type resolved from its ID, as the header does, instead of the record's cached name, which could still read the previous type. When the product sets none, both places show its product type's default and say "from product type".
- e7740d1: The payment header's payer (Bill to Organization and Person) and the event order line's attendee search with the fast party picker from common (nothing listed until two characters, prefix search on indexed columns) instead of the stock lookup.
- 235438d: A Draft product now shows a banner in its header, "Draft — not sellable on deals or orders", with an Activate button. Activate first checks for a price in force today and for Sales and Deferred Revenue GL accounts, lists anything missing, and lets the user activate anyway or cancel. The Status field moved out of Fulfillment into a new Lifecycle section with Available From, Available To and Is Sellable New.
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

### Patch Changes

- 8c86619: Add an Export button (Excel or CSV, through MJ's export dialog) to the order's Accounting tab, on both Rolled up and By line. By line exports one row per journal line: entry number, entry type, description, company, effective and posting dates, batch, batch status, account, debit, credit, and one column per dimension. Rolled up exports one row per company, account and dimension set. Both follow the As-of date and the Effective/Posting toggle, so the file holds what the screen shows.

  The rollup now matches journal line dimensions to their lines regardless of ID letter case.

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

- 367a402: Revenue-band pricing: an offering priced by the buyer's revenue is one product with a price row per band, instead of one product per band. A band row's Applicability tests the new `BillToOrganizationRevenue.AnnualRevenue` source, filled from the host's registered `BaseOrganizationRevenueProvider`; the price trail names the band and the revenue figure used. When the revenue is unknown, pricing refuses with `RevenueBandRequiredError` and `ListApplicablePrices` offers every band (`IsRevenueBand`, `BandUndecided`); the order line's price picker shows those bands to any user editing the order, and picking one is not an override. The product price "When" builder offers the revenue field. New exports: `BaseOrganizationRevenueProvider`, `LoadOrganizationRevenue`, `IsRevenueBandApplicability`, `ORGANIZATION_REVENUE_SOURCE`, `ProductHasRevenueBands`, `IsLineOnUndecidedBand`.

### Patch Changes

- fb48fbb: A product that names no subscription type of its own but inherits one from its product type is now a subscription everywhere confirm treats it as one. `FindUnansweredHeldLines` asks the extend-or-new question for it, the order line screen shows its term start (and a bundle containing it shows one too), `OrdersEngine.ServicePeriodSource` takes its service period from the term, a bundle component of it inherits the start and subscription answer, and a checkout selling it saves the instrument for renewals. `orders-entities` exports `ResolveSubscriptionTypeID` (the product's own type, else its product type's default) and `OrdersEngine.ResolveSubscriptionTypeID(productID)`; `orders-core-entities-server` re-exports the function from there.
- 135f01f: The order form's Payment tab lists the order's payment schedule: each instalment's due date, amount, status, invoice number and when its AR was raised, linked to the journal entry. An order with no schedule says its full value is raised to AR at confirm. `OrderHeaderEntity.LoadPaymentSchedule()` reads the rows, and the form's Refresh reads them again, so rows added elsewhere appear without reopening the order.
- Updated dependencies [fb48fbb]
- Updated dependencies [78b298a]
- Updated dependencies [135f01f]
- Updated dependencies [1f58444]
- Updated dependencies [ce26b74]
- Updated dependencies [367a402]
  - @mj-biz-apps/orders-entities@5.40.0

## 5.39.0

### Minor Changes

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

### Patch Changes

- de88adf: Move the order's "Send to Bill.com" button from the collapsed External invoicing panel at the foot of the form into the form toolbar, in the slot Confirm order holds before the order is booked. The External invoicing panel keeps the invoice rows, the warning that blocks a send, and the actions on a selected invoice, and opens after a send so the result is in view.

  Overlapping loads of the External invoicing panel (a save, the toolbar's Refresh, an action's own reload) no longer let an older load overwrite a newer one's invoice rows and Send state.

- 262caff: Grids built on a preset view finish loading.

  Customer A/R's Open items and Payments' Account credits sat on "Loading MJ_BizApps_Orders: Order Headers..." with 0 records, under headers that had already counted the money correctly. The data was never the problem: a reproduction showed around 2,800 API calls, every one returning the right rows, while the grid rendered nothing.

  Each page handed `mj-entity-viewer` a view it built in a getter that returned a fresh object literal. Angular compares an `@Input()` by reference, so the viewer's `ViewEntity` setter ran on every change-detection pass, and its last branch reloads whenever the records are not in yet, which is exactly the state an unfinished load is in. Each pass restarted the load, and the response triggered the next pass.

  The four pages that build their own view - Customer A/R, Account credits, Overdue worklist and Fulfillment queue - now hold the object and hand back the same reference until its inputs change. The two that were not reported shared the pattern and so shared the defect, waiting on timing rather than on being noticed.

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

### Minor Changes

- d0ecc66: The order header's Ship to and Bill to organization and person lookups use the shared fast party picker (`bizapps-party-field` from `@mj-biz-apps/common-ng` 5.56.0): nothing is listed until two characters are typed, then one prefix search finds people by last name, display name, email or email domain and organizations by name, legal name or website domain. Requires `@mj-biz-apps/common-ng` >= 5.56.0.

### Patch Changes

- f5d774f: The Orders dashboard and Customer A/R age open balances by the same rule.

  The dashboard's first aging tile read "Current (0-30 days)" and swept in everything up to thirty days past due, so overdue money was reported as "Due or recently invoiced" while Receivables showed the same balances as 1-30 days late. The totals agreed and only the labels disagreed, which is the hardest kind to notice, because each page looks right on its own. The two also broke the top end differently: 61-90 and 90+ on the dashboard, 61+ on Receivables.

  `AgingBucketOf` now states the rule once, beside the bucket type both screens already shared. Current means NOT YET DUE, then 1-30, 31-60 and 61+ days past due. An order with no due date has no age and counts as current.

  The dashboard's tiles follow the four buckets the shared aging bar draws, which is also what its colour ramp was validated for.

- 0e30741: Receivables → Subscriptions opens a subscription's form (#932). Double-clicking a row, or pressing the new
  **Open** button in the side panel, now opens the Subscription form, where **Cancel subscription** is.
  Before, double-click only filled the side panel, the page had no output for the section to route, and the
  form (and so Cancel) could not be reached from the app. New `SubscriptionOpened` output, wired in the
  section shell beside `OrderOpened` / `PaymentOpened` / `ProductOpened`.
- Updated dependencies [5fe872a]
- Updated dependencies [0baf0fd]
- Updated dependencies [68f8cc1]
  - @mj-biz-apps/orders-entities@5.38.0

## 5.37.0

### Minor Changes

- 0983af2: Checkout: a verified member sees their discount before pressing Pay (#919). With a `member-token` on `<mj-orders-checkout>`, once the e-mail is valid and the billing location is complete, the element drafts the form in the background (debounced 400 ms, again when the e-mail, location or quantity changes, stale answers dropped) with the token and no typed code. When the draft reports `MemberDiscountApplied`, the widget shows "<code> member discount: −<amount>", the total and the Pay button show the server's total, and the promo-code box is hidden, so one press of Pay charges it. A token that earns nothing keeps the full price and the notice at Pay, as before; without a token nothing is sent early. When the host also sets `email`, the e-mail field is read-only while the token is attached. The widget gains the `memberDiscount` and `lockEmail` inputs and the `quoteRequested` output.

### Patch Changes

- 1cf9fa1: `FindExistingHolding` and `FindUnansweredHeldLines` count every subscription that has not ended (Active, Trialing, Paused) as held, so the extend-or-new question is asked for a paused subscription too. The status set is exported as `EXISTING_HOLDING_STATUSES`.

  The order screen's "extend" choice now says what confirm will do: a next term for an active holding, or the subscription type's reactivation rule (reactivate, or a separate subscription) for a paused one. `ExtendOutcomeFor` and `ExtendChoiceTextFor` give the same wording to other screens.

- Updated dependencies [1cf9fa1]
- Updated dependencies [336603c]
  - @mj-biz-apps/orders-entities@5.37.0

## 5.36.1

### Patch Changes

- 0c499b2: A paid checkout no longer shows a parser error when `/complete` outlasts the CDN or proxy in front of the server. The checkout element and the fallback host page read only JSON replies; a gateway error page or no reply becomes "Checkout could not reach the server". After payment, a reply like that, or a session still `Processing`, means the server may still be booking the order, so the checkout shows "Payment received. Finishing your order…" and sends `/complete` again every 3 s for up to 2 minutes. `/complete` is replay-safe, so the retry returns the confirmed order. If the wait runs out, the buyer is told the payment went through and not to pay again.
  - @mj-biz-apps/orders-entities@5.36.1

## 5.36.0

### Patch Changes

- 7af3d40: The subscription form has a Cancel subscription control (#702). The person cancelling keeps the subscription type's own rule (the default, which sends no timing) or overrides it with end of term or immediately, adds a reason, previews what `Orders.CancelSubscription` would do (coverage end, access end, refund, later terms), and then confirms; changing the choice discards the preview. It is offered to a viewer who may update subscriptions, on an Active, Trialing or Paused subscription.
- 5a511c5: Call NotifyLoadComplete() when the initial Orders section page finishes mounting, and replace capped 500-row entity_object GetOrders({ Preset: 'all' }) reads on the Orders dashboard, order document, and Customer AR pages with targeted/uncapped queries.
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

- 303849b: Checkout account step: a host can set or remove the verification wording. `CheckoutAccountResult` takes `VerificationNote` (text, or `null` for none) and `PasswordSetMessage` on a `Created` answer; the widget shows them in place of its default verification text, and keeps the default when a host gives none. The contract now lets a host allow sign-in before verification as its own choice, while still not linking the login to the matched Person until the e-mail is verified.

### Patch Changes

- Updated dependencies [8a9d2f9]
- Updated dependencies [48ea049]
  - @mj-biz-apps/orders-entities@5.35.0

## 5.34.1

### Patch Changes

- 5dcc41e: Hosted checkout page no longer stretches checkboxes to full width: the page's field rule skips checkboxes and radios, and the checkout widget sizes its own checkboxes and keeps their labels at normal weight, so the auto-renew consent and choice lists lay out correctly on any host page.
  - @mj-biz-apps/orders-entities@5.34.1

## 5.34.0

### Patch Changes

- Updated dependencies [59236a8]
  - @mj-biz-apps/orders-entities@5.34.0

## 5.33.0

### Minor Changes

- 1a69590: Schema for concession approval tiers (#308). `SalesRule` gains, for ConcessionLimit rules only: `ConcessionTier` (rank), the thresholds `MinConcessionValue`, `MinConcessionPctOfContract` and `MinTermExtensionDays`, and `RequiresDecisionWithinAuthority` (bit, default 0). A CHECK keeps them empty on other rule types. Existing rules keep no tier, no thresholds and no sign-off. Schema only; the behaviour ships separately.
- 968549b: New entity `Instalment Line Billings` (#681): what each instalment invoice billed each order line, part by part (the net, the tax and charges no charge allocation covers, and each allocated charge type). Written by the server when an instalment is invoiced, so later invoices can take earlier ones as billed instead of slicing them again against lines an amount change or a return has lowered.
- 3f2f22a: Order Concessions gain the fields of a change to a booked term's amount (#506): `NewAmount`, `AppliesToPaymentScheduleID` (the invoiced instalment the reduction is about) and `ScheduleReduction` (what an approved change took off the instalments not yet invoiced). An order's `Balance` subtracts its approved schedule reductions. `ReasonCategory` gains `Dispute`, and Subscription Events gain the `AmountChanged` event type.
- c0d0b84: Order Concessions gain the credit memo an amount change issues (#662): `CreditMemoAmount`, `CreditMemoNumber` (unique) and `RefundRequested`. Order Header Payment Schedules gain `AmountCredited`, what credit memos credited on an invoiced instalment; its `Balance` and the cash cascade net it out. An order's `Balance` subtracts approved credit memos as well as schedule reductions.
- 60f4ef3: The order form splits a line of an event that requires attendee information into one line per seat (#615).

  - Raising quantity above 1 on such a line turns it into that many quantity-1 lines, each opening on its own attendee block, with a notice saying so. Confirm books that event only in this shape.
  - The new lines copy the product, price (including an override and its reason), dimension, ship-to and service period. A manual discount stays on the first line; the notice says so when there was one.
  - `OrderHeaderEntity.SplitLineIntoSeats` and the `attendee-seats` helpers (`RequiresAttendeePerSeat`, `ExtraSeatLinesNeeded`, `SplitIntoSeatLines`) hold the rule, so any order editor can use it.

- 4ba919b: Order Lines gain two fields for a return against an order billed by instalment (#661): `ScheduleReduction` (the returned units' share of what the origin's instalments had not yet invoiced) and `CreditMemoAmount` (the credit memo the return booked). An origin order's `Balance` subtracts what its returns took off its instalments, and a return order's `Balance` counts each such line at its credit memo rather than its full value.
- 59a2c13: Running a band alongside existing coverage now needs a permission and a reason (bizapps-orders#511).

  - At confirm, a line whose overlap passes only because it is marked to run alongside (`ExtendExisting`) is refused unless the confirming user holds the new `MJ.BizApps.Orders.Coverage.RunAlongside` authorization and the line's `CoverageOverlapReason` is not blank. The check fails closed: without the authorization row, no line can run alongside. The Account Director role holds it.
  - The order lines editor shows a required reason box once the box is ticked, and disables the tick for a user without the grant. Unticking clears the reason.
  - A bundle line's reason reaches the band lines it expands to, as its acknowledgment does.
  - The "Overlapping Subscriptions" query returns `LaterOverlapReason`.
  - New shared helpers: `COVERAGE_RUN_ALONGSIDE_AUTH`, `CoverageOverlapReasonMissing`, `UserCanRunAlongside`, `RunAlongsideRefusal`.

- 55343b7: Schema for shifting or shortening a booked term (#507). Order Concessions gain two delivery forms, `Shift` (start and end moved by the same number of days) and `Shorten` (a later start or an earlier end), and four date fields, `PriorStartDate`, `PriorEndDate`, `NewStartDate` and `NewEndDate`, recorded only on those forms; `CK_OrderConcession_TermDates` holds the rules for each. Subscription Events gain the `Rescheduled` and `Shortened` event types. `ConcessionDeliveryForm` follows the new forms. The code that records and applies a shift lands separately.

### Patch Changes

- The `@mj-biz-apps/common-*` pins and floors move to 5.53.0, the release with the Organization form's Staff section, so one copy of each common package installs.
- 0f4e9a5: The order line details panel's value list offers only the values the order's company uses in its own Dimension Defaults (on the company, its products or its categories), with a "Show all" switch. The line's current and stamped values are always listed, and an axis the company uses no value of offers every value.
- 8b8d99a: The order line details panel lists the tags a saved line books, each marked as a default or set on the line, and asks before a hand-set value replaces a default. A line not yet saved says its defaults are assigned on save. The line card's details button reports default tags instead of "No dimension".
- fad4476: The Order Header form shows `IPCountry` and `CardIssuingCountry` under Billing and Shipping. `metadata/entity-fields` now carries the display names and System Metadata section for the four bill-to/ship-to latitude and longitude fields, and sections for `IPCountry`, `CardIssuingCountry`, `SourceCheckoutWidget` and `ConfirmedByUser`, so CodeGen on a database built from migrations reproduces the committed Order Header code and form (#491).
- 4f1f89a: `OrderLine.CoverageOverlapReason` (migration `V202610131509`): why a line marked to run alongside existing coverage in its subscription family should be billed as well (bizapps-orders#511). Nullable, with no constraint; confirm is what requires it.
- 32aa1b2: New table `PaymentProviderPrice` (entity `Payment Provider Prices`): which Orders product a payment gateway's price sells, per payment provider. The charge reconciliation reads it to choose the product of an order created from a card payment that matched no order (#481). A price with no active row creates no order, so an empty table changes nothing.
- c418914: A renewal card's first failed charge (a decline, or a bank's request that the absent buyer authenticate) now e-mails the subscription's bill-to person a link to pay the renewal with a new card. The e-mail is two new MJ Templates, `Orders: Renewal Payment Link` and `Orders: Renewal Payment Link Subject`, sent through the `Email` delivery channel.

  The link, `<RenewalPaymentLinkBaseUrl>/renew/<token>`, opens the checkout widget that sold the subscription in a pay-renewal mode: it shows the renewal order and the amount due, and pays the open renewal order on-session with no new order and no re-pricing. Paying keeps the new card (same gateway customer, `setup_future_usage`), makes it the subscription's renewal card, and books the payment through the ordinary checkout capture, which restores any access the cutoff suspended.

  The token is the renewal order id, the subscription id and an expiry, signed with HMAC-SHA256; it carries no personal data, expires seven days after the access cutoff, and is refused once the renewal is paid. Configure the secret in the `ORDERS_RENEWAL_LINK_SECRET` environment variable (32 characters or more) and the link address in the new `RenewalPaymentLinkBaseUrl` setting; without either, no link is sent.

  New: `GET /checkout/renew/:token` on the checkout edge, `renewalToken` on `POST /checkout/initialize`, `CheckoutSessionService.InitializeRenewalPaymentSession`, the `renewal-token` attribute on `<mj-orders-checkout>`, and `ReplaceCardOnSubscriptionIDs` / `OwnerOrganizationID` on `SaveCheckoutInstrumentForRenewals`.

- a20dbf0: A finance reviewer can turn a charge-without-payment finance exception into a paid order without leaving the app. On accounting's Finance Exception form, an open `PROVIDER_CHARGE_MISMATCH` exception for a gateway charge Orders holds nothing for shows a panel that asks for the product, the buyer and an optional organization. It calls the new `Orders.ResolveChargeException` remote operation, which reads the payment provider and charge from the exception, books the order through `Orders.CreateOrderFromProviderPayment`, then clears the exception as Corrected with a note naming the order and payment. The caller must hold the authorization to clear finance exceptions; that is checked before anything is booked. Other kinds of mismatch, and charges Orders opened itself, are refused and the panel does not show on them. If the clear fails after the order is booked, running it again clears the exception without booking a second order.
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

### Minor Changes

- b9a5618: The Organization form's Staff section (from `@mj-biz-apps/common-ng`) now shows order figures for the organization's staff: Staff LTV with how many staff have bought, Staff orders with open and overdue counts, active subscriptions and the last staff order date, plus Orders and LTV columns on each staff row. `OrdersStaffContributor` registers against Common's `OrganizationStaffContributor` plug-in point and uses the same definitions as the person header's `Party Order Lifetime` query: an order counts unless Voided, LTV is the sum of `TotalGross`, open means overdue or a balance due, and a subscription counts when its Status is Active. Requires `@mj-biz-apps/common-ng` 5.53.0 or later, the release that adds the Staff section.

### Patch Changes

- @mj-biz-apps/orders-entities@5.32.0

## 5.31.0

### Minor Changes

- 52e3762: Days now display and compare correctly in every browser zone.

  - **Date columns** (`date` in SQL: order, due, payment, term and price-list dates) read as their own day. A payment dated Oct 1 showed "Sep 30" in its own header, and in the subscription, term, price list, product and pricing-widget forms and the party orders overview, for anyone west of UTC. `FormatDate` and `DaysSince` read a `Date` by its UTC day and a string by its leading `YYYY-MM-DD`.
  - **Timestamps** (`datetimeoffset`: an event's start and end, a promotion's schedule, entitlement validity, subscription and stored-value events, an external invoice's sent date) display as the business-zone day they fell on, through the new `FormatInstantDate`, `FormatShortInstantDate` and `FormatInstantWindow`. Nothing infers which kind a value is from its time of day. A promotion starting at 7:00 PM Central now reads Oct 1, not Oct 2.
  - The orders dashboard's "days past due", the pricing page's list windows, and the customer AR, charges and tax, and subscriptions page dates no longer read "0 days" or "—" when a cell is a `Date`.
  - The party orders overview files orders by the month their date names and ends its six-month window at the business month. Its query and the party lifetime query count from the business day instead of the UTC clock.
  - "Today" comes from the business calendar instead of the UTC day, which is already tomorrow for the whole American evening. This covers the orders dashboard, overdue, customer AR, order document, product and party stats, a new or retired product GL link, revenue-recognition release on the subscriptions page, and `ResolveActiveEmployerOrganization`'s default as-of day.

### Patch Changes

- 8f105ee: `Orders.PollExternalPayments` follows the scheduled poll job's state on every run that would write, whoever calls it (#583): with no job installed or the job not Active it refuses and records nothing; with the job in Preview it runs as a preview and says so; only an Active job out of Preview records cash. The rule moved from the Bill.com webhook into `orders-entities` (`ClassifyPollJob`, `ClassifyPollJobs`, `LoadPollJobState`), and the webhook reads it from there. On the External Invoicing queue page, "Check for payments now" is disabled while the job is off, runs as a labelled preview while the job previews, and asks for confirmation before a live run.
- 98ba1d8: Checkout field discovery sends a value-list field its values as `options`, so the widget's select has choices; a NOT NULL field with a database default is no longer required; NVARCHAR(MAX) (stored as Length -1) maps to a textarea, and the 255 threshold is read in characters. The `checkout-complete` event carries the applied promotion code as `coupon` (#583 items 9, 10, 11).
- 1ea0ecf: The peer ranges for `@mj-biz-apps/common-entities` and `@mj-biz-apps/common-ng` start at 5.52.0 instead of 5.49.0. `@mj-biz-apps/common-server` 5.52.0, which accounting's server package needs, pins `common-entities` 5.52.0 exactly, so a host that resolved orders' floor got a second copy of the common entity classes. With the floor at 5.52.0 the workspace resolves one copy.
- 0feb8d2: The payment poll gate is per provider (#608). A scheduled poll job that sets `PaymentProviderID` governs only that provider; jobs that set none govern every provider without a job of its own. `Orders.PollExternalPayments` gates each provider in the run separately: a provider whose job is off is skipped, one in Preview runs as a preview, and the run fails only when every provider was skipped. The Bill.com webhook checks the notified provider's jobs. Adds `ClassifyPollJobsFor`, `ClassifyPollJobGroups`, `PollJobProviderID` and `LoadPollJobs` to `orders-entities`; `LoadPollJobState` takes an optional provider ID.
- 8073f27: The server bootstrap now calls `LoadProductPriceEntityServer()`, so the price-rule collision check survives tree-shaking like its neighbours (#583). `orders-ng` drops the unregistered PriceList, Promotion, Subscription and SubscriptionTerm form components and `BizAppsProductFormComponent` (none rendered as an entity's form), and the parked `transfer-pending/` workspace-tabs copy, which `@memberjunction/ng-ui-components` 6.1.5 now exports.
- 06ee0ac: Both built-in checkout clients now complete Cloudflare Turnstile, so a widget can set `requireTurnstile` (#592). Before, neither `<mj-orders-checkout>` nor the fallback page sent a token, and every initialize and complete answered 403. The edge's 403 now names the site key (new `TurnstileSiteKey` edge setting, paired with `TurnstileSecretEnvVar`); the clients render the challenge, retry once, and get a fresh token for each later initialize or complete. The checkout page's CSP allows `https://challenges.cloudflare.com`. An edge that requires Turnstile without a site key fails closed with a 503.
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

- 330c0e5: Migration `V202610081700` adds `PaymentWebhookDelivery`: one row per verified payment-gateway webhook event, with what Orders did with it (`Outcome`: Applied, AlreadyApplied, Ignored, Rejected, Failed), a `ReasonCode`, the intent and charge ids, and when it happened and arrived. Unique per provider and gateway event id. The entity class, GraphQL type and generated form carry it.

### Patch Changes

- 557b6b3: The order form's access overrides panel offers Approve and Reject only to an assignee of the approval task who is not the requester, and Approve only on or before the override's last day (bizapps-orders#517). Everyone else sees whom the request is waiting on. The decision rule (`AccessOverrideDecisionRefusal`) and the assignee read (`LoadAccessOverrideAssignees`) move to `@mj-biz-apps/orders-entities` so the browser and the server share them.
- 9647922: On a saved order, clearing or replacing the bill-to or ship-to person also clears an organization that is that person's employer (#356). Which organization a default filled in is remembered only while the order is open, so on a reopened order the previous person's employer stayed as the payer. The order form says what it removed and offers Undo, for an order that should keep billing that organization. `ClearPersonParty` is now async and returns the organizations it cleared this way; `RestorePartyOrganizations` puts them back.
- 0db962e: MemberJunction and other BizApps packages are peer dependencies with caret ranges (`^6.1.5` for
  MemberJunction, `^5.49.0` for common, `>=0.21.0` for accounting; no `~`, nothing in
  `dependencies`), so a 6.2 host keeps one copy of each instead of installing a second tree. MemberJunction
  devDependencies and the root `pnpm.overrides` use the same `^6.1.5` floor. Adds `check-dependency-model` to CI.
- 4ee89e6: The order line editor's note for a user with no Sales Authority no longer says the order would be refused at save. It now says discounting needs an authority, and that a price below list saves but holds the confirm until a concession covering it is approved.
- de9be4d: `orders-entities` exports the "customer already holds this product" lookup behind a subscription line's extend-or-new question: `FindExistingHolding`, `HoldingSubscriberFor` and `FindUnansweredHeldLines`. It uses `RunView` only, so another app's server can refuse a confirm or a close while a line for a held product has no `SubscriptionAction`, using the same rule the order screen asks with. A failed read throws instead of reporting no holding. `orders-ng`'s `GetExistingHolding` and the order line editor now call it.
- 7859dd4: Orders entity forms no longer put fields in the generic Details panel (#276). CodeGen's AI layout pass fills a blank field category only when it sees a new entity or field, so fields added later landed in Details. They now get a section in `metadata/entity-fields`, with `GeneratedFormSection` set to `Category` (the existing renewal-pricing and concession-limit entries lacked it, so those fields stayed in Details too), and the forms are regenerated. CI fails a PR whose generated forms put fields in Details.
- a480015: The Payment Webhook Deliveries form groups its fields in sections (Delivery Details, Payment References, Outcome, Receipt History, System Metadata) instead of the generic Details panel. The entity was created by a CodeGen run without its AI layout pass, so no field had a category; they are set in `metadata/entity-fields`.
- a5518a9: A new event product stays on the key it was written under. On MJ 6.1.x, saving a new Product with an Event Products extension writes both rows under a server-minted key while the open form kept the browser's unwritten key, so prices and GL links added before closing the form named a Product that does not exist. After a new product's first save the form now reloads it under the extension's written key, and after any reload the Event & Venue section rebinds to the Event Products record the product will save.
- 6c5e3e2: Intercompany is between legal entities, not companies. A Division, Department or Branch uses the books of its legal entity (`AccountingEngineBase.LegalEntityFor`, bizapps-accounting 0.21.0).

  - Payment allocation: cash collected for a line of a company on the same legal entity books no Due To / Due From. The line's receivable is credited in the collector's entry, tagged with the line's dimensions. Between different legal entities the `IntercompanyAccountMatch` is looked up by the legal-entity pair, so the match rows for the legal entities cover every company under them.
  - Account resolution: a Division's line resolves its legal entity's GL accounts. The company default is looked for on the Division's own company record, then on its legal entity's, and the D6 cross-company check compares against the legal entity.
  - A Division with no parent, a parent with no profile, or a loop refuses booking with a message naming the company.
  - The "intercompany entries will be created" hints on the allocation grid and the account-credit page count legal entities.

  Requires BizApps Accounting >= 0.21.0: every `@mj-biz-apps/accounting-*` dependency is `>=0.21.0`, so one copy of `accounting-engine-base` loads.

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

### Patch Changes

- edea1b5: A typed promotion code and a verified member code no longer stack at the public checkout unless the host says so. `CheckoutMemberDiscountDecision` gains `TypedCode`: `'Replace'` (the default) prices the member code and reports the typed code as not used; `'Yield'` prices the typed code and sets the member code aside with a `MemberDiscountMessage`; `'Stack'` prices both and leaves it to the promotions' own stacking settings. Under `'Replace'` and `'Yield'`, when the engine declines the winning code, the other is priced instead. The draft snapshots only the codes it priced. The element's member-discount notice no longer says "standard rate" when the buyer's own code was priced.
- Updated dependencies [9d0e76d]
- Updated dependencies [41efacb]
- Updated dependencies [2cec5c3]
  - @mj-biz-apps/orders-entities@5.29.0

## 5.28.0

### Minor Changes

- d9d9413: Migration `V202610060656` adds `RenewalIncreasePercent` to `OrderCompanyPolicy`, `ProductCategory`, `Product` and `Subscription`, and `Subscription.CarryDiscountOnRenewal` (default off), the inputs the renewal pass uses to reprice a renewal. Includes its CodeGen output: entity fields, the Event Products IS-A field, the affected views and CRUD procs, and the generated entity, GraphQL and form fields.
- 93213ea: A different band of the same subscription offering no longer books a second, overlapping subscription without anyone noticing.

  Confirm found an existing subscription by product, so a holder with coverage under one band who ordered another band got a new subscription for the same dates, billed and recognized alongside the first.

  - A product joins a subscription family (the `SubscriptionFamily` table, one per selling company) through `Product.SubscriptionFamilyID`, picked on the product form's Subscription section. A product can only join a family of its own company, and not a family marked inactive; a family's company cannot change once saved.
  - At confirm, a subscription line whose term overlaps the holder's coverage under another band of its family, within the product's company, follows the stricter `ConcurrencyMode` of the two bands' types (`RejectDuplicate`, then `ExtendExisting`, then `AllowMultiple`): `AllowMultiple` proceeds, `RejectDuplicate` refuses, and `ExtendExisting` refuses unless the line sets `OrderLine.AcknowledgesCoverageOverlap`. The refusal names the family, the subscription and the overlapping dates, and says to start the band after the existing coverage ends or to mark the line to run alongside it. Two bands on one order are checked against each other.
  - A cancelled subscription still counts until its coverage ends: its terms that are not Canceled or Lapsed count in full, and a Canceled term counts through `Subscription.EndDate`.
  - `Orders.CheckCoverageOverlap` (new, read-only): runs the same check over a saved draft. The order lines editor calls it after each save and shows the result on the line, with the acknowledgment checkbox ("Run alongside the existing coverage. Both will be billed.") where it applies.

  Products with no family behave as before.

  An organization-held subscription bought with a contact person is now found again at confirm (#317). The subscription stores that person, and the lookup required it to be empty, so a re-order of the same product booked a second subscription without `ConcurrencyMode` running. Under `Organization`, and under `Holder` when no person was resolved, the lookup now matches the organization whatever person is stored. Under `Holder` when a person was resolved, and for seats under `Individual`, it matches the exact organization and person, so a coworker's purchase at the same organization does not extend another person's subscription. Under `Holder`, when the organization was stated on the line or the order rather than inferred from the person's employer, the lookup also matches that organization's subscription stored with no person, so a re-order naming a contact extends a subscription first bought with none. The same rule applies to the family check above. Among several matches, an Active or Trialing subscription is chosen first, then a Paused one, then a Canceled one, and among equals the one stored for the ordered person, then the newest.

  A product created on the server takes its product type's defaults again. The server's product class extended the generated class instead of `ProductEntity`, and replaced it, so a product saved there with only a type failed for lack of a revenue recognition type and left the subscription type and taxability empty.

- 6777eb5: Migration `V202610060655` adds `SubscriptionFamily`: the products that are bands of one subscription offering, owned by one selling company, with `Code` unique within that company. `Product.SubscriptionFamilyID` (nullable) puts a product in a family, and `OrderLine.AcknowledgesCoverageOverlap` (default false) marks a line meant to run alongside coverage the holder already has in the same family. The entity classes, GraphQL types and generated forms carry the new entity and both columns.

### Patch Changes

- a2dc752: Build and run on MemberJunction's 6.1 LTS line (`~6.1.5`), the host LTS version, with one copy of each MJ package. Generated code is regenerated by MJ 6.1.5 CodeGen from a database built from migrations: Order Lines load over GraphQL again (`OrderHeader` has its `@Field`), every entity reports field-level security, and every non-trivial CHECK constraint has a matching `Validate*()` method.
- d3b9c7d: The renewal pass reprices each renewal instead of copying the prior line: a first-term discount lapses unless the subscription carries it, a price typed below list lapses to the prior list price, a product with an Active successor renews as the successor at its list price, and an annual increase (subscription, product, category chain, then company) applies when the new term crosses an anniversary of the subscription's start. Every candidate, preview included, reports its base price, increase and final price; the order notes and renewal event record them. A line the pass priced is exempt from the concession gate while its price is unchanged. New field categories place the renewal inputs with each entity's renewal and default settings.
- Updated dependencies [a2dc752]
- Updated dependencies [c5ea664]
- Updated dependencies [d9d9413]
- Updated dependencies [d3b9c7d]
- Updated dependencies [93213ea]
- Updated dependencies [6777eb5]
  - @mj-biz-apps/orders-entities@5.28.0

## 5.27.0

### Patch Changes

- 352599e: The order line product picker shows the list price from the product's base price row only. It no longer shows `StandaloneSellingPrice`, which the line never prices from, and shows "No price" instead of $0.00 when the product has no base price row.
- Updated dependencies [b9900b7]
- Updated dependencies [148b74c]
- Updated dependencies [d1cfdcf]
  - @mj-biz-apps/orders-entities@5.27.0

## 5.26.0

### Minor Changes

- 8dd30b8: Migration `V202610032230` adds `OrderLine.SubscriptionAction` (`ExtendExisting` | `CreateNew` | NULL), the line's answer to what confirm should do when the subscriber already holds an active subscription to the product, with its CodeGen output: entity field and value list, the Event Order Lines IS-A field, the Order Line and Event Order Line views and CRUD procs, and the generated entity, GraphQL and form fields.
- d1fd2e0: Progress attestation warns on the date entered instead of on posted batches. `Orders.RecordProgress` no longer returns `ClosedPeriodWarning`: a Posted journal-entry batch in the month said nothing about whether finance had closed it once batches are built daily, so every past month warned. It now returns an advisory `BackDatedWarning` when `MeasurementDate` is two or more months before the current business month, and `FutureDateWarning` now fires for any date after today rather than after the current month's end. The prior month and earlier in the current month do not warn. Both are advisory on preview and post, supersede included. The supersede's reversal and catch-up dating is unchanged. The attestation screen shows the new warning in the preview, the confirm dialog and the notice after posting.

### Patch Changes

- 8ab937f: Self-serve checkout refuses a purchase the buyer already has (#323). The draft step refuses when the resolved Person holds an Active or Trialing subscription to a product on the draft, and a host can refuse for its own reasons by registering a `CheckoutPrePurchaseCheck` subclass. The payment-intent step runs both checks again. The draft now resolves the Person again when the buyer changes their e-mail. `<mj-orders-checkout>` shows the refusal and, when the reason is an existing subscription, dispatches a `checkout-already-subscribed` DOM event whose detail carries product ids and no personal data.
- 8df4d53: Confirm now says when it moves a subscription line's service dates. A line for a product the subscriber already holds extends that subscription and starts the day after current coverage ends; the stated start used to disappear with only a server log line. The confirm records the stated and settled dates on the subscription's `Extended` event, `OrderHeaderEntity.Confirm()` reloads the lines and returns the moved lines, `OrderHeaderEntity.LoadDisplacedTermStarts()` reads them back for a booked order, and the order form shows a notice after Confirm and whenever the order is opened.
- 762d58e: The Event details panel on an order line shows, read-only at the top, the event the line is for: the line product's name and the dates from its Event Products row. When the product has no Event Products row, the panel says so plainly instead of showing nothing.
- a95fb2f: The Event details panel on an order line stacks each field's label above its control, so the attendee Person lookup takes its column's width and an attendee can be searched and picked. The form's columns were narrower than mj-form-field's 200px side label, which left the lookup's input with no room to type.
- 5ca8b93: A subscription line can now say what confirm should do when the customer already holds the product. The line editor finds the live subscription and asks: add the line as that subscription's next term, or start a new subscription that keeps the line's dates. The answer is stored in `OrderLine.SubscriptionAction` and applied by `SubscriptionBehavior`; a `RejectDuplicate` type still refuses a second subscription. A new subscription now starts at term 1 even when the subscriber holds another one; it used to continue the other subscription's term count.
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

- 7126955: After a confirmed checkout, the redirect to `redirectUrl` carries the order number as `?order=<number>` (both the Angular element and the fallback host page), so the landing page knows which order completed. A widget can set `sendReceipt: true` to have the payment gateway e-mail its own receipt to the buyer: the intent carries a new `ReceiptEmail` (Stripe `receipt_email`). The e-mail is hashed into the intent's idempotency key, so a buyer who changes their e-mail can still reopen payment.
- 18b57aa: The public checkout now sends the `PASSWORD` state in `checkout-state-change` while the account step's password form shows after a sale, including on a reload that returns to the form, and `SUCCESS` once the password is set or skipped. A `checkout-reset-refused` sent while the form shows reports `PASSWORD`. The docs' events table lists the state (#396).
- 3b94fb5: The anonymous checkout takes a promotion code when the widget sets `allowCoupons: true`. The widget shows a promo-code field with Apply; `/draft` accepts `promotionCodes` (at most one, trimmed, up to 60 characters; refused when the widget doesn't take codes), prices it through the promotion engine and returns `AppliedPromotionCodes`, `UnusablePromotionCodes` (with the engine's reason) and `Discount`. An unusable code is priced without and not kept. The applied code rides the session snapshot, so `/complete` prices and books the order with the same code — the engine writes the adjustment and counts the redemption, and the total still equals the amount paid. If the server's total differs from what the buyer was shown, the first Pay press stops and shows the new total. Promotions on renewal orders are not in this release.
- c23c465: Checkout: a `checkout-reset` that loads after a failed one no longer stays on the "temporarily unavailable" banner or re-sends the old `checkout-error`. The load error is cleared at the start of every load (#397).
- 266995a: The order header Total now includes tax and charges when lines are priced in the browser (#405). Both pricing paths read a priced line back through one shared helper, `ReadPricedLineAmounts`, so the local path's gross is net plus charges plus tax, matching `Orders.PriceOrder`.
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

- b49eff4: The order screen shows a saved line's stored price as the line total and header Total.

  Once a line was saved and the order reopened, the pricing pass re-resolved it from today's rules
  unless its price was being edited, so the line total and the header Total could show list price
  while the unit price, Balance and the stored line carried the stored one. `StatedLineUnitPrice` now
  holds a line's price when it is being edited or is a positive stored price, the same test the save
  walk applies, and both pricing paths use it. The rules' price is still offered as the picker's
  Default, and a held line not overridden by hand keeps its rule's name on the price badge.

- 529fe84: A product now takes its product type's defaults when the type is chosen: revenue recognition type, subscription type and taxability (taxability resolves through the category chain first, then the type). Values the user sets are kept; a type switch replaces only values the previous type supplied. New products that reach save without them get the same defaults. The product header's type and rev-rec now follow edits instead of showing the values from when the form opened.
- 398b678: Receivables subscription panel: coverage terms and history show their dates, the revenue
  recognition card shows the subscription's real recognition journal entries (the same waterfall as
  the subscription form), and the renewal countdown runs to the latest term end instead of the
  subscription's final-service date. Term dates show the stored calendar day in every time zone. The
  renewal warning follows the renewal engine's rules (lead days from the subscription or its type,
  Active or Trialing only). A user without journal entry read permission sees a message instead of an
  empty recognition card. Recognition entry lines load in one query.
- Updated dependencies [b49eff4]
- Updated dependencies [529fe84]
  - @mj-biz-apps/orders-entities@5.23.1

## 5.23.0

### Minor Changes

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

- dfa3dc8: A confirmed order's payment terms change only through an approved Terms concession.

  `OrderConcession` gains a `Terms` delivery form carrying the prior and new payment terms; its value is the
  change in days to payment. It always goes to approval and the requester cannot decide it. Approving it moves
  the order's terms and its due date to the order date plus the new terms' days. The order entity and trigger
  51018 refuse a direct edit. `Orders.AmendArrangement` takes `OrderHeaderID` and `NewPaymentTermsTypeID` to
  preview or record the change. The due date stays correctable without approval.

### Patch Changes

- 319018d: Checkout widgets can offer choice groups ("choose N of M") in `Configuration.choiceGroups`: options, `min` and `max`. The widget renders them as checkboxes and keeps Pay disabled until each group has its minimum. `/draft` accepts `choices`. The payment intent and completion refuse picks outside `min`..`max` or options not in the list. `CompleteCheckout` records each pick on the order line as an Order Line Choice before `Confirm()`. A Product Entitlement with `ChoiceGroupKey` / `ChoiceOptionValue` set is granted only on a line carrying that pick, and `Orders.SpawnRenewals` copies the picks onto the renewal line so those entitlements renew. The shared check is `CheckCheckoutChoices` (`checkout-choices.ts`).
- afbfd22: A cleared Bill To Person stays cleared. The server save fills party defaults only from what changed in that save, and never copies the ship-to person into an empty bill-to, so a cleared party field is not refilled by that save or a later one. Clearing or replacing a person takes the ship-to person and employer organizations that were filled in from them along with it, and a replacement person brings their own ship-to copy. Values the user set are kept. The order form no longer shows the name of a party that was cleared.
- 44ba79b: Move to MemberJunction 6.1.4 (the 6.1 LTS line) from 6.1.0-edge.5, and require BizApps Accounting 0.17.0 or later, the first release with the finance exception operations that progress posting, the overlap check and the below-engine check call. `mjVersionRange` is now `>=6.1.4 <7.0.0`.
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
- 53d6fd8: Migration `V202609291300` adds the CheckoutSessionStep table: one row per checkout session per post-payment step (Confirm, Capture), with status, attempts, last error, whether that error is retryable, what started the last attempt and when. Includes its CodeGen output: the generated entity class, GraphQL type and form.
- 68402d5: Migration `V202609291306` adds the EntitlementAccessOverride table: a recorded exception to payment-gated access on one order (`WaivePaymentHold` or `DeferCutoff`), with a required reason and last day, its Tasks approval, and who decided it and when. A trigger stops the request and the decision being rewritten and limits the status moves. Includes its CodeGen output: the generated entity class, GraphQL type and form.
- 18b10d7: Migration `V202609291304` adds the OrderCheckoutAnswer table: one row per order per question a checkout widget asked the buyer, with the question's key, its label as the buyer saw it, the answer, and the free-text answer given after choosing "Other". Includes its CodeGen output: the generated entity class, GraphQL type and form.
- 497fc57: Migration `V202609291302` merges the confirmed-order guard triggers into one per table. `trg_OrderHeader_ImmutableAfterConfirm` now runs 51014, 51013, 51015 and 51017, and `trg_OrderLine_ImmutableAfterConfirm` runs 51002, 51003, 51016 and 51008. `trg_OrderHeader_AddressFrozenAfterConfirm`, `trg_OrderHeader_ConfirmedByFrozenAfterBooking` and `trg_OrderLine_AddressFrozenAfterConfirm` are dropped. Error numbers and messages are unchanged. When one write breaks two rules, the error returned now follows that order.
- 2831b2f: Migration `V202609291307` adds the OrderLineChoice table: one row per option a buyer chose from a checkout choice group ("choose N of M"), recorded on the order line. It adds `ChoiceGroupKey` and `ChoiceOptionValue` to ProductEntitlement, set together or not at all; set, the entitlement is granted only on a line that carries that choice. Includes its CodeGen output: the generated entity class, GraphQL type and form, and the regenerated Product Entitlement view and procs.
- f263124: Migration `V202609291301` restores trigger check 51008: once an order line's `JournalEntryID` is set it cannot be cleared or replaced. Two earlier redefinitions of `trg_OrderLine_ImmutableAfterConfirm` had dropped it.
- fa90781: Migration `V202609291308` adds the OutboundEvent and OutboundDelivery tables: a transactional outbox of `OrderConfirmed` and `GrantStatusChanged` events, and one delivery row per event per registered consumer with its status (`Pending`, `Delivered`, `DeadLettered`), attempts, next attempt, deadline and lease. Includes its CodeGen output: the generated entity classes, GraphQL types, forms, and the Outbound Events sections on the Order Header and Entitlement Grant forms.

### Patch Changes

- 854a137: Checkout can run a host's account step after payment. A host registers a `CheckoutAccountStep` subclass. `/complete` confirms the order without waiting on the host and answers `AccountStep: true`; the widget then calls `POST /checkout/account`, which calls the host's `EnsureAccount` (limited to `HostTimeoutSeconds`, default 10) and returns `Account: { Outcome, Message?, CanSetPassword, VerificationRequired }` (`Created`, `Exists` or `Failed`). For `Created` the public checkout shows a password form, and `POST /checkout/account/password` passes the password to the host's `SetPassword` — once, only for the account this checkout created, within `PasswordWindowMinutes` (default 5), never stored or logged. `Failed` offers "Try again". A host answers `NotApplicable` for a checkout it makes no logins for, which then has no account step. The seam requires the host to keep a created account unable to sign in, and unlinked from the Person, until the e-mail is verified. With no step registered, checkout behaves as before.

  **Host obligations.** The checkout never proves the buyer owns the e-mail they typed. A host that registers a `CheckoutAccountStep` must keep an account it answers `Created` unable to sign in until it has verified the e-mail (for example with an e-mailed link), and must not link the new login to `PersonID` until then. It should answer `Created`, not `Exists`, for an account it already created for the same `SessionID`. Until #395 is fixed, also answer `VerificationRequired: true`: without it, the widget tells the buyer they can sign in straight away. Details are in "Account Step After Payment" in `docs/checkout-widget-and-session-architecture.md`.

- 4d44098: Cancel on the public checkout resets the form (every field, the error banner and the card entry) and dispatches bubbling, composed `checkout-cancel` and `checkout-close` DOM events, so a host page that opens the checkout in a modal can close it. Cancel is ignored while a payment is in flight.
- 1179f2d: `<mj-orders-checkout>` dispatches bubbling, composed DOM events for the host page: `checkout-state-change` `{ state }` (`LOADING`, `CHECKOUT`, `PROCESSING`, `SUCCESS`, `ERROR`), `checkout-complete` `{ sessionId, productName, productId, amount, currency, coupon }` (amount in major units, currency upper-case, dispatched before any redirect), and `checkout-error` `{ message }`. No detail carries personal data.
- 6e5077d: `<mj-orders-checkout>` can be embedded inside another widget. New attributes: `email` prefills the e-mail field while it is empty; `source` and `source-ref` say where the checkout came from and are kept on the checkout session as `MetadataJSON.Attribution` (`NormalizeCheckoutAttribution`; an unreadable one is dropped, never refused). A host dispatches `checkout-reset` on the element to return it to a blank form; it is refused with `checkout-reset-refused` while a payment is in flight or the account step is unsettled, it always starts a new session, and it reads `email`, `source` and `source-ref` again for the next conversation.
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

- 102ea17: Percentage-of-completion revenue recognition. `RevenueRecognitionType.ScheduleBasis` (`AtBooking` | `OnMeasurement`; defaults to `AtBooking`, so the three existing types are unchanged) and the new `OrderLineProgressMeasurement` table — one attested observation of cumulative percent complete per line per period, immutable once posted. A `ProgressRecognitionDriver` family alongside the booking drivers, with `ManualAttestation` shipped. New operation `Orders.RecordProgress` posts the cumulative catch-up (`LineTotalNet × percent − the line's RecognizedToDate`) as a `RevenueRecognition` entry crediting Sales, debiting Deferred Revenue up to the line's deferred balance and Unbilled Receivable beyond it (D92 rule 2); a backward slide mirrors the same entry; a zero delta succeeds and writes nothing; `Preview` computes without writing. The operation advances the line's `RecognizedToDate` in the same transaction as the entry, and is gated on the order being confirmed rather than on the line carrying a booking entry, since a POC line on a company with a payment schedule books no value entry at confirm. `Orders.GetProgressWorklist` lists open POC lines with their last observation. Metadata: the Percentage of Completion rev-rec type and the Project / Implementation product type. Receivables rail gains a Progress attestation page.

### Patch Changes

- 864b546: A declined card or failed bank authentication in the checkout widget now shows the buyer only the gateway's message (e.g. "Your card has been declined."), without the bracketed error code. The code still appears in the widget's console warning for support.
- 0bcafbd: An event-type product with no Event Products row now shows the service-period fields on its order line, and Confirm names the line until both dates are set, instead of offering no fields while the server refuses every confirm. `OrdersEngine` caches Event Products (`EventProducts`, `EventProductByID`), and `ServicePeriodSource` returns `Event` only when the row exists — the same test the order save uses to stamp event dates. An order line whose service period ends before it starts is now refused by the line's own validation with a plain message, and the line editor shows it as the dates are typed.
- e131f07: A new payment can be captured from the Payments screen again. Receiving Company is filled from the allocated orders when they all belong to one company; when they span companies, capture is refused until one is chosen, with a message saying so. The payment detail now takes its company and tender from the header at every save (`PaymentHeaderEntity.SyncPaymentDetailFromHeader`), so a reference typed before the company was set no longer fails the save. A refused capture puts the previous status back (`PaymentHeaderEntity.SaveStatus`) instead of reading Captured with nothing saved. Wire and Internal Transfer show a reference field instead of the check panel, ACH shows its bank fields instead of the card panel, and an over-applied order shows its negative balance and the credit it creates instead of $0.00.
- 8d3df77: A deferred line that neither an event nor a subscription dates can now be given its service period on the order screen, and Confirm stays disabled, naming the line, until both dates are set. `OrdersEngine.ServicePeriodSource(productID)` says where a line's window comes from (`NotRequired`, `Event`, `Subscription` or `Line`); `OrderHeaderEntity.LinesMissingServicePeriod()` lists the lines still without one. A refused Confirm, Void or Reopen now puts the previous status back (`OrderHeaderEntity.SaveStatus`) and shows the reason, instead of leaving the order reading the new status with every later save failing.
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

### Patch Changes

- 5b5ebef: Share the order-line price picker. The rules behind it (`IsLinePriceOverridden`, `NamedPricesBesideDefault`, `RestoreLineDefault`, `PinLineToNamedPrice`, `PinLineToAmount` and the override-reason helpers) move to `@mj-biz-apps/orders-entities`, and the control becomes `<mjo-line-price-picker>` in `@mj-biz-apps/orders-ng`, with an `AllowCustomAmount` input for screens that offer named prices only. The order lines editor uses it with no change in behaviour, except that a line already on a typed amount now shows a disabled "Custom amount" row to a user who may not type one, instead of reading "Default".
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

- 1390c46: A return can be started from the UI.

  tracking issue. The Returns page rendered its origin card only when `Origin` was set, and `Origin` came
  only from `@Input() OriginOrderID` — which a repo-wide search finds in exactly one file, the page
  itself. Nothing ever set it. So the page showed _"Select an order to return / Choose the original
  order to start a return"_ and offered nothing to choose with, and a confirmed order could not be
  returned from the app at all. O-US4 had no user-facing route.

  The approved design had the answer: `mockups/orders/return.html` carries a block commented
  `<!-- origin picker -->` with a "Change origin order" control. The origin DISPLAY was built and the
  origin SELECTION was not. This finishes it — the picker in the empty state, the button on the origin
  card — rather than inventing an affordance.

  **Not fixed in the section shell**, which the issue offered as a lead. `orders-sections` hands a
  cached page its record by name, and the suggestion was to add a case for `OriginOrderID` beside
  `OrderID`/`RecordID`. But `PendingRecordID`'s only writer is `openRecord()`, which has **no callers**:
  orders open as Explorer record tabs through `openEntity` now. A case added there would never execute,
  and would read as a fix in review.

  Only BOOKED orders are offered, because that is what a return reverses — `IsBooked` is _"journal
  entries exist and the receivable is real"_, and `ReversalResolver` skips Draft and Voided on the
  server. Offering anything else would offer a choice the server refuses. Filtered server-side:
  `MJOGetOrdersOptions` records a real performance bug from fetching everything and filtering in the
  browser.

  Three things fixed on the way, all in the code this touches:

  - **`ngOnChanges`**, because `ngOnInit` runs once. A page handed its order after construction kept
    showing the previous origin for ever, which made the input-driven route broken by construction.
  - The origin is loaded **by `OrderHeaderID`** instead of reading every order and `.find`-ing one —
    the exact bug that options doc records against fast entry's customer picker.
  - **`notposted` renamed to `booked`** — and this is why the bump is `minor` rather than `patch`.
    It had no callers in this repo and named `Posted`, a status that has not existed since the order
    lifecycle collapsed (KI-27). But `MJOOrderPreset` is PUBLIC API: `public-api.ts` re-exports
    `lib/data/orders-queries`, and that file is the package's `main`/`types`. The type change alone
    would be a compile error an external caller could see and fix. The runtime half would not be:
    the preset `switch` ends `default: filters.push("Status <> 'Voided'")`, so a caller still passing
    `'notposted'` does not error — it silently receives **Draft + Quoted + Confirmed** where it
    previously received Confirmed only. A widened result set is not something to hand someone who
    accepted a patch upgrade. The rename is still right; the bump has to say so.
    `GetOrderSummary`'s `Counts.notposted` key and the preset docblock are renamed with it — the
    first pass left both behind, and `Counts` is `Record<string, number>` so the compiler stayed quiet.

- 98dd98a: The selling company on an order now comes from a configured default and asks before using any
  other company.

  The order's company is its owning company: it owns the receivable and receives the payment. Line
  revenue still follows each product's own company. The picker behind it lists every company the
  instance has, and the header form defaulted it to whichever company sorted first alphabetically —
  a rule that was neither written down nor visible to the person entering the order. An order owned
  by the wrong company looks entirely correct afterwards.

  That default is gone. The header renders `bizapps-selling-company-field` from
  `@mj-biz-apps/common-ng`, which defaults to the user's own company when they have one the instance
  knows, else the Common `DefaultSellingCompanyID` setting, and holds any other choice for
  confirmation before writing it. An instance that configures nothing gets a blank field rather than
  a guess; the order cannot save until a company is chosen.

  Raises the `@mj-biz-apps/common-ng` floor to `>=5.46.0`, matching the `common-entities` floors so
  one copy of that package resolves.

  The Bill To and Ship To pickers are not part of this: they need a platform lookup seam that is not
  on the release line this app targets.

### Patch Changes

- d3217cd: Make "Manage columns" work on the All Orders page and the Orders dashboard grids (Active Orders,
  Orders Explorer, Fulfillment Queue, Overdue Collections) by hosting them in `mj-view-workspace`, as
  the Catalog grids already are.

  The workspace takes no `GridState` input; it reads column state off the view it shows. So these
  grids now open on a real `MJ: User Views` row instead of the in-code grid state:

  - the unfiltered grids open on the shared "Orders: Working" view shipped in `metadata/user-views`,
    which carries the same columns and money formatting;
  - each preset (unpaid, overdue, credits, drafts, fulfillment queue) is a new, unsaved view owned by
    the current user, with the preset's filter and the working view's columns. Saving one from the
    workspace creates that user's own view rather than overwriting the shared one.

  If the shared view cannot be loaded, the Order Headers grids show an error instead of silently
  falling back to default columns.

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

- 381d610: The Product form's Accounting section now badges on the left rail when Company or Revenue
  Recognition Type is missing, before a save and after a failed one.

  Both columns are NOT NULL, so a new product cannot be saved without them, yet the rail put an error
  badge only on Details (Product Type, Product Category) and left Accounting clean. The section's four
  fields were declared inside the widget component's own template, and MemberJunction's collapsible
  panel reads its fields through a content query that cannot see past a child component's view. A
  section that sees no fields reports no required-and-empty count and claims none of the field-named
  errors a failed save publishes, so the two errors were left with no rail item to land on.

  The fields are now declared in the panel template and projected into the widget, the same shape the
  Fulfillment and Subscription sections already use. The widget keeps rendering the GL links.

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

### Patch Changes

- 7207f3c: Add an Order chip to the Subscription form header.

  A subscription booked from an order stored only `OrderLineID`, and the only way back was the Order
  Line ID field in the Subscription Overview panel — which opens the LINE. Reaching the order meant
  opening the line and navigating up from there, which a UAT tester hit while ordering a subscription
  product.

  The header now carries a related-records chip that opens the order directly, showing its order
  number rather than an id. The Order Line ID field is unchanged: it answers a different question —
  which line of the order bought this — and remains the way to the line.

  Built on `bizapps-related-chips` from `@mj-biz-apps/common-ng` rather than a chip of this app's own,
  so the resolve-and-hide rules are the shared ones: no chip for an order this user cannot read or
  that is not there, never an id in place of a name, and ctrl/cmd-click opens a new tab. That raises
  the `@mj-biz-apps/common-ng` floor to `>=5.44.0`, the release that introduces the component.

  A subscription stores no `OrderID`, so the chip names the order by a filter through `vwOrderLines`
  rather than by id — the reverse-link case the shared component exists to cover. The one consequence
  worth knowing: a read that throws drops the chip instead of rendering it unresolved, because the
  failed read also cost us the id to open.

- Updated dependencies [bc6588e]
- Updated dependencies [2ce84d1]
- Updated dependencies [e1f4e15]
  - @mj-biz-apps/orders-entities@5.14.0

## 5.13.0

### Patch Changes

- 2f2895b: Format Balance as currency on every Orders grid the app hosts.

  The grid renders a money column as currency only when the column declares
  `format: { type: 'currency' }` or its field name matches the core name heuristic
  (`amount`/`price`/`cost`/`total`). `TotalGross` matches that heuristic and `Balance` does not, so
  grids with no column state of their own — All Orders, and the dashboard's Active Orders, Orders
  Explorer and Overdue Collections panes — showed Total with a dollar sign and Balance as a raw
  number, as did Overdue one-time orders, the customer A/R open-items list and the account-credit
  picker. All seven now share `MJO_ORDER_HEADER_GRID_STATE`, which declares the currency format for
  both columns, so the formatting no longer depends on the field's name.

  Binding that state also changes the column set on those grids, deliberately. They previously rendered the entity's
  `DefaultInView` fields; they now render the eight columns of the "Orders: Working" saved view, so
  Payment Status and Bill To Person no longer appear and a positive balance is highlighted amber.

- 1d66218: Let the Product form edit Name, SKU and Description again.

  The Product hero header registers `replacesSectionKey: 'productIdentification'`, which tells MJ's
  form chrome to hide the generated section outright — no rail item, no entry in Manage Sections, no
  way back through the section search or the layout toggles. That section is the only place Name, SKU
  and Description render, and the hero showed them read-only: Name as an `<h1>`, SKU as a chip,
  Description nowhere at all. Name is required, so no product could be created and none could be
  renamed; the rail's error badge counted errors in a panel nobody could open.

  The hero now renders those three fields as real inputs when the form is in edit mode, and shows the
  description when it is not — the same contract the Common People and Organizations identity headers
  already honor. Claiming a generated section means owning its fields, so a test now asserts that the
  header renders every field of the section it claims.

- Updated dependencies [92f7e68]
  - @mj-biz-apps/orders-entities@5.13.0

## 5.12.2

### Patch Changes

- b20af95: Search the whole active catalog from the add-product box on an order line, rank the results, and give each row its own company.

  `GetCatalogOptions()` asked `GetProducts()` for 500 rows, and `GetProducts()` applied that cap by sorting the catalog by name and slicing — **before** any search ran. So on a catalog over 500 active products, everything sorting past the 500th name was unreachable from the picker no matter what an order taker typed, and nothing on screen said a product had been withheld. The cap bought nothing: `OrdersEngine` already loads the entire Products table into memory (`IgnoreMaxRows: true`, as every BaseEngine dataset does), so the slice only discarded rows the browser was already holding. `MaxRows` is now optional on `GetProducts()` and unbounded when omitted; a caller that genuinely wants a short list still passes one. `GetSellingCompanies()` loses the cap for the same reason and a sharper one — it derives companies from which companies own products, so the cap did not shorten that list, it dropped companies whose products all sorted past the 500th, and a company missing there cannot raise an order.

  Matching was `includes()` with no ranking, so typing `sum` put "Executive Summary Report" level with "Summit Ticket" in whatever order the catalog array arrived in. The new `RankCatalogMatches()` orders by name-starts-with, then SKU-starts-with, then contains; within a tier the order's own selling company comes first, then alphabetically. Relevance outranks company deliberately: cross-company selling is intended — one company sells another's products — so company is a disambiguator between similar names, not a filter, and burying an exact name match under every own-company partial match would hide the row someone typed out in full. The function is pure and exported so the ordering is testable without Angular.

  Each picker row now carries its company as its own marked element rather than as the third item in a muted "SKU · type · company" run, flagged when it differs from the order's selling company — the same test `ShowsForeignRevenue()` already applied to lines already added, so the label someone chose by is still there afterwards. Cross-company products keep appearing; they are marked, never hidden.

- 7c16e2d: Rewrite the Orders app's on-screen copy in plain business language, applying the screen-by-screen
  replacement list from section subtitles and rail descriptions, the Orders
  and Payments dashboards, the fulfillment, returns, refund, account-credit, customer A/R, overdue,
  subscriptions, products and pricing pages, the order document, and the shared allocation grid,
  journal-entry preview, order-stage notes and price badge. Headings now name what a panel shows and
  helper text says what the screen does; the design-rationale explanations are removed.
  - @mj-biz-apps/orders-entities@5.12.2

## 5.12.1

### Patch Changes

- b1159b5: Confirm before saving an event product whose effective revenue recognition type is not deferred, and fix the accounting widget's field layout so the revenue recognition picker is usable.
- c85f402: Resolve the product header and overview lookup names (type, category, rev-rec, successor) from their ids instead of the record's virtual name columns, which load null and go stale after a save.
  - @mj-biz-apps/orders-entities@5.12.1

## 5.12.0

### Minor Changes

- b8b2131: Fix PaymentLines query to use vwPaymentLines view with user permissions, expose \_mj**Latitude / \_mj**Longitude in GraphQL schema, and forward-heal Event Products IS-A parent fields.
- ecbfe69: Support prospective subtype resolution with SubtypeSelector and EnsureISAChild for OrderLine extension entities.

### Patch Changes

- 9c7680d: The Order Line form could not open once the price-override authorizations were seeded.

  `overrideKindFromLiveRoles` filters `MJ: Authorization Roles` to find out whether the current
  user may override a price. Its `ExtraFilter` referenced `Authorization` unbracketed, and
  `Authorization` is a RESERVED T-SQL keyword, so SQL Server rejected the entire statement:

      Incorrect syntax near the keyword 'Authorization'.

  The generated select list brackets the column (`[Authorization]`); only this hand-written
  filter did not, which is why nothing caught it.

  The bug has been present since the price-override feature shipped, but was unreachable: the
  call is gated on `priceOverrideCatalogInstalled()`, so on a host without the authorization
  catalog the query never ran. Seeding the three `MJ.BizApps.Orders.Price.*` authorizations
  switches the path on — so the form breaks on exactly the hosts that adopt the feature.

  `[RoleID]` and `[Type]` are bracketed in the same filter for consistency; neither is reserved,
  so neither was failing.

- 6a33597: Shows the order accounting tab gross, over every origin, with an As-of date and a date-basis toggle.

  The rolled-up view netted debits against credits per account and then dropped any account that came out at zero, with no idea what date anything was effective. On an event order the forward-dated recognition entry cancelled the booking credit, so the Deferred Revenue row disappeared and the screen read `Dr AR 895 / Cr Sales 895` — revenue on screen for an event that has not happened. It now sums debits and credits separately and keeps every account, so the money is visibly parked in deferred revenue and released into sales.

  Both views also now gather entries from every origin that affects the order — order lines, their subscription terms, payment allocation lines and the payment header fee entry — rather than from order lines alone, which had been hiding every membership recognition entry and every payment entry. A payment shared across orders shows its fee entry in full on each, labelled rather than pro-rated. An optional As-of date (blank by default, meaning the whole life of the order) and an Effective/Posting date basis apply to Rolled up and By line together, and By line now lists each entry unnetted with its batch, batch status and posting date. The Rev-Rec waterfall is unchanged.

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

- ba21e1a: Make "Manage columns" work on the Catalog grids by hosting them in `mj-view-workspace`.

  The kebab item was a dead control. `mj-entity-data-grid` does not own a column-management UI — it
  raises `ManageColumnsRequested`, the grid renderer forwards it as `configureRequested`, and
  `mj-entity-viewer` re-emits it as `ConfigureRequested`. The Catalog pages dropped
  `<mj-entity-viewer>` straight into their templates and subscribed to none of that, so the chain
  ended at an emitter with no listener: the menu closed and nothing happened, with no error anywhere
  to say why.

  `mj-view-workspace` is the host that closes the chain. It binds `(ConfigureRequested)` and owns
  `mj-view-config-panel`, where columns, sort and filters are actually chosen. All four Catalog grids
  (products, charge types, price rules, promotions) now go through it.

  The workspace brings its saved-view toolbar with it, so those grids also gain a view selector, a
  view-type switcher and view save/duplicate/delete. `AutoSaveView` is `true`, so the workspace
  persists view CRUD itself against `MJ: User Views` — a host that only forwarded the events would
  have replaced one dead control with several.

- 7b71dbc: Product form: the Subscription and Fulfillment sections no longer render a bare header when every field in them is empty, and the three widget panels stop duplicating the generated Catalog Lifecycle, Subscription and Entitlements, and Financial and Accounting sections. Status moves onto Fulfillment and CompanyID onto Accounting so no field is lost.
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
- 71ed7c7: Order-line override explanation is registered in metadata (EntityField, vwOrderLines, CRUD procs) so it persists. The reason shows under the consequence chips in view mode. The "Revenue to X" chip is hidden when X is the order's selling company.

### Patch Changes

- a436049: License declarations now agree on BUSL-1.1 everywhere.

  The manifest was corrected earlier; the README badge still advertised ISC, which is the
  first license statement a reader meets and outranked `LICENSE`, `package.json`,
  `mj-app.json` and every workspace package in practice. The badge now reads BUSL-1.1 and
  links to `LICENSE`.

- 4dfa35c: Unbreak the build: `FieldIsDirty` was called but never defined.

  `next` has not compiled since #155. Nine call sites across Entities and Angular call
  `BaseEntity.FieldIsDirty(...)`, which **does not exist in MemberJunction** — a code search across
  the whole MJ repo finds nothing, and 6.1.0-edge.5 is the newest edge. `orders-entities` failed to
  compile, which cascaded into `orders-core-entities-server` as dozens of "has no exported member"
  errors.

  Adds `anyFieldIsDirty(entity, names)` over MJ's real API (`GetFieldByName(name)?.Dirty`) and a
  `FieldIsDirty(...names)` method on `OrderLineEntity` and `OrderHeaderEntity`. Call sites holding a
  _generated_ entity type — `Lines.Items`, and the Angular services — go through the helper directly,
  since the generated class has no such method.

  Also fixes two unrelated breaks in the same run: `Products$`/`ProductPrices$` had no explicit
  return type, so TypeScript could not name the inferred `Observable` (TS2742) — `rxjs` is now a
  declared dependency rather than a transitive one — and `CreateEmptyFilter` was imported with the
  wrong casing (`createEmptyFilter`).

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

- 0149661: Product GL account links widget (#113).

  Products carried no revenue GL account, so every order line booked through the company
  default and nothing could be attributed per product. The Product form's accounting tab now
  embeds `product-gl-links`, which reads and writes the product's `GLAccountLink` rows by role,
  so a product can name its own revenue (and contra) accounts. The existing
  `product-accounting-widget` hands off to it rather than restating the same fields.

  Patch, not minor: this is Angular code only — no migration. A minor here would claim a schema
  change this release does not carry.

  NOT in this release: the `DefaultInView` / orders-working-view work merged in #128 is
  metadata-only (`metadata/entity-fields/.default-in-view.json`,
  `metadata/user-views/.orders-working-view.json`). `metadata/` reaches a host ONLY through a
  `*__Metadata_Sync.sql` migration, and this repo has none — so those rows ship to nobody until
  the build engineer generates one. See docs/database-migrations.md, "Metadata reaches a host
  only as a migration".

  - @mj-biz-apps/orders-entities@5.2.1

## 5.2.0

### Minor Changes

- c724132: Add CheckoutWidget, CheckoutWidgetDistribution, and CheckoutSession entities, embedded checkout widget component, and session management with atomic Compare-and-Swap state transitions and identity claiming.
- 2daf9b9: Fold inspected CodeGen output into a new migration so CRUD procedures and EntityField rows match columns added by later V migrations (PricingDriverClass, ProductType.Configuration, and related). A clean install was failing mj sync push of product-types on a stale spCreateProductType signature.
- d0e5450: Scope CodeGen heal EXECs with authored excludeSchemas plus `@IncludedSchemaNames` for the Orders schema, instead of photographing sibling Open Apps. Strip Common Activity Types field inserts and the unscoped field-from-schema heal that broke from-scratch migrate.

### Patch Changes

- e21ad46: Host the Angular checkout widget as an Angular Element on `GET /checkout/:slug`, retrieve Stripe intent status on complete (localhost has no webhook), skip a second confirmCardPayment when the intent already succeeded, and book `Orders.CapturePayment` after confirm so AmountPaid / PaymentHeader land without waiting for Stripe to POST. Stripe Capture treats an already-captured automatic-capture intent as success.
- c490929: Checkout follow-up from the #115/#116 security review: fail-closed open catalog without widget CompanyID; do not serve the element source map on the public payment route unless opted in; book CapturePayment from payment_intent.succeeded (including AlreadyApplied retries); require a CSP nonce on the host page renderer.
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

- e468e73: Event Order Line attendee is a required Person. Organizer notes, collapsed embeds, Confirm as a verb, Check/ACH reference on the Payment tab, and Product.MaxQuantityPerLine (event tickets seed to 1 — more people means more lines).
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

- 54b33f0: The custom Order Header form can collapse to customer + date + money so a large order gives its lines the vertical space. The expanded/collapsed preference lives in UserInfoEngine and applies only when opening an existing order — a new record always starts expanded. Leftover related (charges, adjustments, payment intents/lines) are inclusion None because the custom form already owns those surfaces.
- 93c297d: Always-on identity banners and Overview-first left-nav sections for the major Orders catalogue, price/promo, payment, and subscription entities. Order Headers are left for a follow-up.
- 5b379d1: Render the approved UI, on MJ's design system instead of beside it

  The approved UX design was written but never rendered: the stylesheet was never attached to a
  component, so the app shipped carrying the mockup's class names and none of its styles.

  Attaching it was the small half. The larger half was deleting what MJ already owns — banners are now
  `mj-alert` (43 of them), tabs are `mj-tab-nav`, inputs are MJ's own `mj-input` — so what remains in
  the kit is genuinely app-specific rather than a parallel copy of the design system. Every hardcoded
  hex became an `--mj-*` token, and the type scale bottoms out at `--mj-text-xs` (12px); smaller was
  rejected on accessibility grounds.

  Fixes the layout faults that came with never having rendered: sub-pages could not scroll, the page
  header reserved 29px for an always-empty toolbar, action bars floated mid-page instead of seating at
  the bottom, and non-interactive cards lifted on hover. Save errors were an undismissable wall of
  serialized JSON and now read as a sentence.

  Adds a unit test that fails the build when an `mjo-` class is used in a `.ts` or `.html` without
  being defined in the kit — it immediately caught a live `mj-search` typo that had been invisible.

- 95a4d5f: Lock the Order Header compose form (`ShowRelatedEntities: false`) so leftover related grids no longer appear under Lines. Payment Headers, Subscriptions, Subscription Terms, Products, Price Lists, and Promotions switch to the generated form plus contributions (identity headers, journals, term cards, rev-rec waterfall, catalog widgets, volume simulator) and left-nav chrome. Primary children stay first-class; satellite relationships go to More.
- 49d9ef3: Promotion codes, charges and manual discounts can reach the engine from a browser again. They were transient arrays only the server could fill, so when `OrderDraft` was deleted the wire went with it: a code or a charge entered on screen was priced into the preview and then silently dropped at confirm, and the customer was billed a number the screen never showed. Charges and adjustments are now related-record collections — a client stages the row it is asking for and the engine completes it — and promotion codes are an `EntityCompanion`, because a code has no child row of its own and only the engine can turn one into an `OrderAdjustment`. Also fixes `ORDER_ENTITY = 'MJ_BizApps_Orders: Orders'`, an entity name that does not exist, used by every new-order and open-order path in the workspace. `MJOOrderEntryService` is now `MJOPricingScheduler` and holds only the debounce and the out-of-order guard; `SaveOrThrow`, `Confirm` and `LoadWithLines` moved onto `OrderHeaderEntity` where a non-Angular host can reach them.
- 6e8eba0: The pricing engine moves into the browser-safe package and the price strip runs it locally. `OrderPricingService`, `PriceResolver`, `PromotionEngine`, `TaxResolver`, `ChargeEngine`, `OrdersEngine` and the three behaviour modules — 3,716 lines — always could run on either tier: they use `RunView`, `IMetadataProvider` and `MJGlobal` and nothing else. They sat in the server package by convention, and that convention was the only thing making a price preview cost a round trip. An order with no promotion code and no custom pricing plugin now prices with no server call at all, from the SAME code the booking walk runs. Anything a plugin decides, or any promotion code, escalates to `Orders.PriceOrder` — plugins are server-side code the browser's class factory does not have, and redemption caps change with orders other people are placing.
- b6031e2: Remove `OrderDraft` and the four remote operations that existed only to carry it. `Orders.SaveOrder`, `Orders.ConfirmOrder`, `Orders.PreviewOrder` and `Orders.PreviewConfirm` are gone — composing and booking an order is `order.Save()` through MJ 6.1's entity graph, and pricing without writing is `Orders.PriceOrder`. `Orders.CreateOrderInState` is renamed to `Orders.AdvanceOrderState` and now takes an `OrderHeaderID`: it starts where the save finishes, and refuses an order that never booked rather than producing one that reads Fulfilled with no ledger behind it. A migration deletes the retired operation rows, because `mj sync push` only reconciles rows it is given and would leave them Active with no code behind them.

### Patch Changes

- 319f76e: A booked order can no longer add, remove, or reprice lines, or restate the initial tender. Validate refuses those edits, the form hides the catalog picker, and the unused Fast Entry page is removed.
- 210c335: Fix three "the button does nothing" bugs with one root cause

  Pages are created imperatively through `ViewContainerRef.createComponent`, so anything that
  should travel with a navigation has to be handed over explicitly. Nothing was.

  - **Clicking an order in All orders did nothing.** `showPage` re-inserted the cached page
    and returned before passing the pending record — so it worked exactly once, before the
    editor had ever been visited, and was silently inert every time after.
  - **"Open in full editor" did nothing.** The section received the emitted draft and
    discarded it, so escalation landed on an empty workspace with the half-typed order gone.
    It now adopts the same draft INSTANCE, which is what makes the handoff lossless.
  - **"Take a payment" showed the previous payment.** The cached page came back with its
    state and nothing could blank it. Pages that can start fresh now expose `Reset()`; the
    cached view is asked rather than destroyed, so a part-typed order is still safe.

  Also locks a captured payment read-only — three triggers make the database refuse edits, so
  live fields were inviting typing that could never save.

- b32c32a: One Order Header form for new and existing records.

  `BizAppsOrderHeaderFormComponent` extends the generated form and wins
  ClassFactory for `MJ_BizApps_Orders: Order Headers`. Bill-to / ship-to
  summaries, context tabs (payment, charges, accounting, subscriptions),
  and always-visible lines use MJ collapsible panels (UserInfoEngine via
  FormStateService) and entity-viewer lists for related records. The Orders
  dashboard/list open a record through NavigationService.OpenEntityRecord.

- fe01054: Custom Products form overrides the CodeGen layout via ClassFactory.

  `BizAppsProductFormComponent` extends the generated Products form and
  registers under `MJ_BizApps_Orders: Products` after the generated module
  loads, so Explorer opens the custom form (identification + prices panels,
  optional EventProduct IS-A extension) instead of the generated field list.

- 4cbd90e: Read date cells through `ToISODate` instead of `String(cell).slice(0, 10)`, which yields
  `'Thu Jul 30'` for a `Date` and compares as less than nothing. Fixes two all-zero dashboard charts,
  a year column reading `'Mon '`, and an expired tax-exemption certificate that never warned.
- 1d23637: A new Draft with no lines now mints OrderNumber instead of failing the insert. Subscriptions consume accounting-ng's deferred-revenue waterfall (the 3-column stub is gone) and label the rail Terms. Event-line extensions reload CompanyID/UnitPrice from the saved parent after the graph returns.
- 7af4949: feat(orders-ng): add ProductCategoryHierarchyPanel with @memberjunction/ng-hierarchy-tree

  - Adds `ProductCategoryHierarchyPanel` registered on `MJ_BizApps_Orders: Product Categories` in the `after-related` slot.
  - Visualizes multi-level product category and catalog hierarchies with smooth pan, zoom, real-time search, and focus.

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

- be5bcde: Commit ORD-WORLD as the shared integration catalog, and seed Product Types as app metadata.

  The suite no longer fabricates `IT-ORD-*` companies, people, or products on every bundle. ORD-00
  loads a CSV world through BaseEntity (Beacon Crest Press, Harbor House, Orphan Ledger; eight
  customer orgs; ~33 people; priced catalog) and later bundles book against it inside rolled-back
  transactions. Types (Product Type, Charge Type, Rev Rec, Subscription, Payment) are looked up from
  `metadata/`, never created by the fixture. Fast Entry hides leftover `IT-ORD-*` rows so they cannot
  show up as unpriced picks.

- 170af56: Order Header Accounting is a rolled-up journal (debits then credits, account code + dimensions) or the per-line grid — one view at a time. Charges, journals and subscriptions hide New; payments still offer it.
- f4df491: Ship-to and bill-to on the order header can both collapse. Street addresses are owner-held embeds of Common Address (orphan on clear) and edit inline instead of a bare FK textbox.
- 04a43fd: Order header Total / Paid / Balance drop `.00` when every visible amount is a whole dollar, and keep two decimals on all three if any has cents.
- 801cc99: Order lines introspect ProductType.OrderLineExtensionEntity: Simple shows required extension fields, Extended embeds the plugin form. Party and company links emit Navigate so Explorer opens the record; consequence chips keep their chrome.
- 6b7bbbe: Order header Ship To sits on the left and starts expanded; Bill To is a slim rail that takes the width when selected. Person and Organization Orders grids pass every filter join field as NewRecordValues so a new order is linked back to the party.
- 210c335: Make the full order editor able to take an order

  It was a viewer. Opening it without a record handed it an undefined draft, so every field
  rendered its "— none —" fallback; and even with a draft it could only REMOVE lines, never
  add one, so its empty state named a requirement it gave you no way to meet.

  Adds an order workspace — several orders open at once, one tab each, on the same
  `mj-workspace-card` accounting uses rather than a second implementation of it. "New order"
  mints a real draft. Adds the inputs that were missing: a product picker that adds lines,
  party pickers in place of printed GUIDs, and the order's own fields (type, dates, PO number,
  initial payment tender and amount).

  An existing order now opens with its number, its real stage, and READ-ONLY once past Draft.
  It had been opening as an editable Draft, which invited edits to money that is already
  booked and that the immutability triggers would refuse anyway.

- 72e0e8e: Subscription form rail: Terms (renamed from Coverage Terms) then Deferred Revenue then Entitlement Grants, via relationship and contribution sortKey.
- 210c335: Hand several hand-rolled controls back to MJ, and get under the accessibility floor fixed

  A UI review pass, all of it the same shape: the app had reimplemented something MJ already
  ships, slightly worse.

  - **Six native `<select>` elements become `mj-dropdown`** — they were rendering the operating
    system's own list, a different control per platform, ignoring the design tokens entirely.
  - **`.mj-table` handed back to MJ.** The kit restated `width` and `border-collapse`
    identically to MJ's and replaced its tokenised type with a hardcoded `13px`. Only what MJ
    does not do is kept: the sticky header, tabular numerics, the sort affordance and the row
    states.
  - **Eight permanent `mj-alert`s become quiet notes.** An alert is for something that
    HAPPENED; these explained how a screen works, permanently, in a full-width coloured card
    above the work. Conditional alerts were judged individually and left alone.
  - **The confirm banner became one line**, with each outstanding item a button that jumps to
    the tab that owns it — it had been a card restating what the tab dots already said.

  Sizes below the 12px accessibility floor are fixed where touched: the table header was
  10.5px, its secondary text 11.5px, the sort caret 9px. All now `--mj-text-xs`.

  Also: pickers open on focus and close on click-away or Escape, the party search is debounced
  (it fired a server round-trip per keystroke), the workspace card sits inset on a toned page,
  and the payments dashboard no longer leaves a card-shaped hole where a duplicated CSS rule
  had collapsed a three-card row into two columns.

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
