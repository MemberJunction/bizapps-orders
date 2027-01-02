# @mj-biz-apps/orders-server

## 7.3.0

### Minor Changes

- ed11ef2: Omnibus release adding Free Orders (100% giveaway discount GL booking), Shipping Engine (6 tables, MJ: Credentials integration, 6 carrier drivers including FedEx/UPS/USPS v3/DHL Express/EasyPost/Manual, OutboundEvent ShipmentStatusChanged, webhook extension, shipping queue UI), and Standing Orders (Product.EditionNumber, 3 tables with line overrides and 3 mutually exclusive payment modes, linked review Tasks, CRM signal hook, standing order UI). Note: Inventory & COGS accounting is intentionally out of scope and will be added once inventory exists.
- cc858c0: Add nullable `GiftMessage` (`NVARCHAR(1000)`) and `GiftCardSignature` (`NVARCHAR(250)`) columns across `OrderHeader`, `OrderLine`, `StandingOrder`, and `StandingOrderLine` (SQL Server + PostgreSQL parity):

  - Shared L0 `ResolveEffectiveGiftNote(line, header)` and `PropagateStandingOrderGiftNotes(items)` helpers for clean order-level default + per-line override semantics without cross-standing-order leakage on combined runs.
  - Automatic propagation in `Orders.RunStandingOrders` from `StandingOrder` → `OrderHeader` and `StandingOrderLine` → `OrderLine`.
  - HTML-escaped, single-pass `RenderPackingSlipTemplate` and `'Orders: Standard Packing Slip'` template support for order-level gift notes and per-line gift note overrides.
  - Angular UI controls on Order Header (Details tab), Order Line Details panel, Standing Order (Overview tab), and Standing Order Line inline override drawer.

- 594904f: Scrub internal host, company, personal, and tracking references from comments, documentation, tests, mockups, changelogs, and metadata descriptions (`minor` required by the metadata changeset guard for scrubbed `metadata/` descriptions).

### Patch Changes

- 83f7c50: Fail closed with HTTP 503 and zero database reads/writes on public checkout routes when `Settings.ServiceUserEmail` is missing, blank, unresolved, or inactive instead of falling back to the system/owner user (`ORD-01`).

  **Operator action required:** Host deployments enabling `OrdersCheckoutEdge` must configure `Settings.ServiceUserEmail` (for example via `ORDERS_CHECKOUT_SERVICE_USER_EMAIL` in `mj.config.cjs`) to a dedicated, active checkout service principal; leaving it unset now intentionally returns HTTP 503 on all public checkout routes.

- Updated dependencies [2b131ae]
- Updated dependencies [ea7f8ac]
- Updated dependencies [ed11ef2]
- Updated dependencies [cc858c0]
- Updated dependencies [ce671d0]
- Updated dependencies [594904f]
- Updated dependencies [03ca5d4]
- Updated dependencies [f56d2a2]
- Updated dependencies [f3ac363]
  - @mj-biz-apps/orders-entities@7.3.0
  - @mj-biz-apps/orders-core-entities-server@7.3.0
  - @mj-biz-apps/orders-actions@7.3.0

## 7.2.0

### Minor Changes

- 83ce1eb: Event registration checkout widget improvements:

  - Allow 100% comp promotion codes (where `totalGross <= 0`) to complete checkout without requiring Stripe card entry while keeping the Stripe Element mounted.
  - Add configurable `unitLabel` (defaulting to `Attendee` for Event Order Lines) and `allowDifferentBuyer` so a billing contact can register on behalf of attendees with separate payer and attendee `Person` records.
  - Wire `ProductTypeConfiguration.fieldOverrides` (`hidden`, `label`, `placeholder`, `required`, `options`, `order`) into checkout auto-discovery and write allowlisting, and preserve auto-discovered `company`/`title` values onto `EventOrderLine.BadgeCompany`/`BadgeTitle`.

- 33a9148: Send and print one invoice row per allocated order line when an installment has `InstalmentLineAllocation` rows. Rows are ordered by `OrderLine.LineNumber` ascending at quantity 1 and each allocation's gross amount, tying to the installment total. Adds optional `InstalmentLineAllocation.InvoiceText` (editable in the payment schedule editor and carried through `Orders.ReplacePaymentSchedule`) with fallback chain `allocation.InvoiceText` → `orderLine.InvoiceText` → product name (with service period); the installment's own `InvoiceText` is sent as the invoice-level `Memo` when itemized. Unallocated installments keep their existing single-row behavior.
- 86dc8cc: MJ Pages / Web Studio checkout widget. A new `mj-orders-checkout` Page Widget Type (seeded under `metadata/page-widget-types/`) embeds a published Checkout Widget in an MJ Pages block through the island adapter at `GET {RootPath}/page-island.js`, which mounts `<mj-orders-checkout>` or frames the host page with `?embed=1`, reports `Checkout Start` / `Checkout Complete` to Web Studio, and passes the block's `ButtonLabel` and `CompactMode` to the checkout. The Page Composer config picker (`MJOrdersCheckoutPageWidgetConfig`) lists published checkouts with product names from the `OrdersEngine` catalog, and shows widgets with malformed or productless configuration but does not let them be selected. `account`, `access-status` and `element` are now reserved and can no longer be distribution slugs.

### Patch Changes

- Updated dependencies [c811856]
- Updated dependencies [83ce1eb]
- Updated dependencies [361312d]
- Updated dependencies [6bdad5b]
- Updated dependencies [33a9148]
- Updated dependencies [9b76ddc]
- Updated dependencies [e983157]
- Updated dependencies [b5b7302]
- Updated dependencies [b51885b]
- Updated dependencies [a8c2e55]
- Updated dependencies [0f5d54b]
- Updated dependencies [d443769]
- Updated dependencies [304d4d5]
  - @mj-biz-apps/orders-entities@7.2.0
  - @mj-biz-apps/orders-core-entities-server@7.2.0
  - @mj-biz-apps/orders-actions@7.2.0

## 7.1.0

### Patch Changes

- Updated dependencies [ea4d3a3]
- Updated dependencies [ab99352]
  - @mj-biz-apps/orders-entities@7.1.0
  - @mj-biz-apps/orders-actions@7.1.0
  - @mj-biz-apps/orders-core-entities-server@7.1.0

## 7.0.0

### Major Changes

- 27e892b: Release BizApps Orders `v7.0.0` on the MemberJunction `6.3` release line (`>=6.3.0-edge.4 <6.4.0`) with `@mj-biz-apps/common-*`, `@mj-biz-apps/tasks-*`, and `@mj-biz-apps/accounting-*` `>=7.0.0 <8.0.0`, full PostgreSQL 17 migration parity, Refund Requests, Record Access / RLS policies, pluggable dashboard widgets, and Chief of Staff skill metadata.

### Minor Changes

- 3547aba: Add the `Orders, Billing & Subscriptions` Chief of Staff skill under `metadata/chief-of-staff-skills/`, granted to `@lookup:MJ: AI Agents.Name=Chief of Staff` and bound to the read-only `Generate Invoice` action, along with metadata integrity and two-user RLS isolation tests.
- 0ac8322: No one approves their own refund. While the RefundApprovalThreshold setting is set, a refund is requested on its payment with an amount and a reason, approved through a Tasks approval by someone other than the requester, then issued by the requester for exactly the approved amount. New RefundRequest table, the Orders.RequestRefund, Orders.RecordRefundRequestDecision and Orders.WithdrawRefundRequest operations, the ORDERS_REFUND_APPROVAL task type with its hook action, and a Refund Requests panel on the payment form. Orders.RefundPayment now refuses without an approved request instead of letting the person issuing a refund approve it.
- 55f53d1: - **Chief of Staff Orders Skill (`metadata/chief-of-staff-skills/`)**: bind `Get Records` and `Get Record` actions (`MJ: AI Skill Actions`) alongside `Generate Invoice` and add fast-read-path guidance so Chief of Staff grounds live orders, receivables, payments, subscriptions, and stored-value briefings directly.

### Patch Changes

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
- Updated dependencies [0467baa]
  - @mj-biz-apps/orders-entities@7.0.0
  - @mj-biz-apps/orders-core-entities-server@7.0.0
  - @mj-biz-apps/orders-actions@7.0.0

## 5.57.0

### Patch Changes

- Updated dependencies [4c78687]
- Updated dependencies [3b3dd56]
- Updated dependencies [832d8e3]
- Updated dependencies [ffdb489]
- Updated dependencies [dda9b23]
  - @mj-biz-apps/orders-core-entities-server@5.57.0
  - @mj-biz-apps/orders-entities@5.57.0
  - @mj-biz-apps/orders-actions@5.57.0

## 5.56.0

### Patch Changes

- Updated dependencies [d01b471]
  - @mj-biz-apps/orders-entities@5.56.0
  - @mj-biz-apps/orders-core-entities-server@5.56.0
  - @mj-biz-apps/orders-actions@5.56.0

## 5.55.0

### Minor Changes

- d392585: An instalment can be tied to specific order lines. `Orders.ReplacePaymentSchedule` takes line allocations on each row (a dollar amount, or a percent of the line), and an allocated instalment bills exactly those lines; the others share what is left, as before. The split between product companies, the billing entry and how a payment on an instalment is applied all follow the allocation, where they used to assume every instalment bills every line pro rata. Adds the `InstalmentLineAllocation` table and a payment schedule editor on the order form. On a draft or quoted order a schedule that does not yet add up to the lines is saved with a warning and refused at confirm. A partial return or amount change is refused while an uninvoiced instalment is allocated; clear the allocations, record the change, and re-enter them. Adds `InvoiceText` to an instalment: when filled, the instalment's invoice prints it exactly, in place of "Installment 2 of 4", on our document and on the line sent to the external invoicing rail; when empty the standard wording prints. `Description` stays an internal note. Adds `InvoiceText` to an order line as well, for an order billed as a whole: when filled, the line's invoice row prints it exactly, in place of the product name, SKU, description and service period, on our document (`invoice-standard` template) and on the line sent to the rail.

### Patch Changes

- Updated dependencies [d392585]
- Updated dependencies [49364e2]
  - @mj-biz-apps/orders-entities@5.55.0
  - @mj-biz-apps/orders-core-entities-server@5.55.0
  - @mj-biz-apps/orders-actions@5.55.0

## 5.54.0

### Patch Changes

- Updated dependencies [7e0be9a]
- Updated dependencies [49f81db]
- Updated dependencies [a02554a]
- Updated dependencies [7bb746d]
  - @mj-biz-apps/orders-entities@5.54.0
  - @mj-biz-apps/orders-core-entities-server@5.54.0
  - @mj-biz-apps/orders-actions@5.54.0

## 5.53.0

### Patch Changes

- Updated dependencies [5935635]
- Updated dependencies [301e0d3]
- Updated dependencies [5fb6170]
- Updated dependencies [71b84b9]
- Updated dependencies [6e3da0f]
  - @mj-biz-apps/orders-core-entities-server@5.53.0
  - @mj-biz-apps/orders-entities@5.53.0
  - @mj-biz-apps/orders-actions@5.53.0

## 5.52.0

### Patch Changes

- f1ba3a8: Accounting ranges accept 1.x (`>=0.24.0 <2.0.0`), here and in `mj-app.json`. Accounting's first release from the `lts/6.2` line is 1.0.0, so a `<1.0.0` bound would keep a host on that line from installing it with orders.
- 3791a27: Peer ranges on other BizApps packages now have an upper bound at the next major (accounting `<1.0.0`, tasks `<2.0.0`, common `<6.0.0`), matching `mj-app.json`. An open `>=` range would let a host pair this release with another app's next major, which belongs to a different release line.
- Updated dependencies [f1ba3a8]
- Updated dependencies [3791a27]
  - @mj-biz-apps/orders-core-entities-server@5.52.0
  - @mj-biz-apps/orders-actions@5.52.0
  - @mj-biz-apps/orders-entities@5.52.0

## 5.51.0

### Patch Changes

- 645dfa3: Checkout element: `capture-cookies` attribute, the embedding page URL and its referrer host, kept on the checkout session as `MetadataJSON.Tracking` for outbound consumers. The page URL keeps only its origin, path and tracking parameters (`utm_*` and ad click ids).
- Updated dependencies [35d4f3c]
- Updated dependencies [05d15e9]
- Updated dependencies [645dfa3]
- Updated dependencies [3caa683]
- Updated dependencies [aacb117]
- Updated dependencies [dab3dc1]
- Updated dependencies [b416a08]
- Updated dependencies [f93cf40]
- Updated dependencies [546f9be]
- Updated dependencies [5162834]
- Updated dependencies [9a4efdd]
- Updated dependencies [c5d9e02]
  - @mj-biz-apps/orders-core-entities-server@5.51.0
  - @mj-biz-apps/orders-entities@5.51.0
  - @mj-biz-apps/orders-actions@5.51.0

## 5.50.2

### Patch Changes

- Updated dependencies [543e594]
  - @mj-biz-apps/orders-entities@5.50.2
  - @mj-biz-apps/orders-actions@5.50.2
  - @mj-biz-apps/orders-core-entities-server@5.50.2

## 5.50.1

### Patch Changes

- Updated dependencies [c8eedb2]
  - @mj-biz-apps/orders-entities@5.50.1
  - @mj-biz-apps/orders-core-entities-server@5.50.1
  - @mj-biz-apps/orders-actions@5.50.1

## 5.50.0

### Minor Changes

- f950cc2: A concession is withdrawn by setting its Status to `Withdrawn`, and stays on the order as a record. `OrderConcession` gains `WithdrawnByUserID` and `WithdrawnAt`, set exactly when it is Withdrawn; a concession withdrawn after approval keeps its approver and decision date. A Pending concession can be withdrawn, and so can an Approved one while its order is not confirmed and it names no booked term. Its requester may withdraw it without Update permission on Order Concessions, so a role with Create and Read only can replace one; anyone else needs Update. Withdrawing closes the concession's open tasks. A Withdrawn concession counts toward nothing: not the order's concession share, not the confirm gate, not the order's totals. Withdrawn is final. Deleting a concession works as before.

### Patch Changes

- Updated dependencies [f950cc2]
  - @mj-biz-apps/orders-entities@5.50.0
  - @mj-biz-apps/orders-core-entities-server@5.50.0
  - @mj-biz-apps/orders-actions@5.50.0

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
  - @mj-biz-apps/orders-core-entities-server@5.49.0
  - @mj-biz-apps/orders-actions@5.49.0

## 5.48.0

### Patch Changes

- Updated dependencies [c2060b4]
- Updated dependencies [f6c0da6]
  - @mj-biz-apps/orders-entities@5.48.0
  - @mj-biz-apps/orders-actions@5.48.0
  - @mj-biz-apps/orders-core-entities-server@5.48.0

## 5.47.1

### Patch Changes

- Updated dependencies [d790722]
  - @mj-biz-apps/orders-entities@5.47.1
  - @mj-biz-apps/orders-actions@5.47.1
  - @mj-biz-apps/orders-core-entities-server@5.47.1

## 5.47.0

### Patch Changes

- Updated dependencies [c0ea095]
  - @mj-biz-apps/orders-entities@5.47.0
  - @mj-biz-apps/orders-core-entities-server@5.47.0
  - @mj-biz-apps/orders-actions@5.47.0

## 5.46.0

### Patch Changes

- Updated dependencies [6426e7b]
- Updated dependencies [bde9dcc]
  - @mj-biz-apps/orders-core-entities-server@5.46.0
  - @mj-biz-apps/orders-entities@5.46.0
  - @mj-biz-apps/orders-actions@5.46.0

## 5.45.0

### Patch Changes

- Updated dependencies [90b45a9]
- Updated dependencies [38ecc01]
  - @mj-biz-apps/orders-core-entities-server@5.45.0
  - @mj-biz-apps/orders-entities@5.45.0
  - @mj-biz-apps/orders-actions@5.45.0

## 5.44.0

### Minor Changes

- a4dba56: A payment can be dated the day its money arrived. The order's initial payment has an optional "Received on" day (new column `OrderHeader.InitialPaymentReceivedDate`); the payment created at confirm takes it, and the order's date when it is blank. Finance can change a captured payment's date from the payment form or the order's Payment tab: the save moves the payment's journal entries to the same day through accounting's `Accounting.RedatePendingJournalEntries`, and refuses with accounting's message once any of them is batched. Trigger 51005 no longer freezes `PaymentDate`; the new check 51033 refuses a date change once any of the payment's entries is batched or posted. Needs a bizapps-accounting release that has the operation.
- d2a22a0: The external payment poll no longer reports a failed run while payments wait for a person. A run that leaves unmatched, refused, re-applied or reversal-needed payments now succeeds with `ATTENTION`, and each payment the run moved into one of those states (or from one to another) gets one "Payment Needs Review" notification, in-app and email by default, sent to the poll job's notify user, else its owner, else the user running the poll. Payments already waiting from earlier runs are not announced again, so the hourly job stops sending the same failure notice every hour. A notice that cannot be sent is logged and does not fail the run. Adds the notification type, its email template and a template category in `metadata/`; the release's Metadata_Sync migration carries them.
- cc62ad9: A product's Accounting tab now shows an "Effective accounts" block: for Sales, Deferred Revenue, Sales Discounts, Sales Returns and Allowances and Accounts Receivable, the account an order line books to and whether it comes from the product, its category or a parent category, its product type, or the company default, with roles that resolve nowhere flagged. It reads a new read-only remote operation, `Orders.ExplainProductGLAccounts`, which runs the same walk confirm books through.
- de11edd: Progress attestation follows finance's books-closed-through date instead of posted batches. `Orders.RecordProgress` reads the line's company's `AccountingCompanyProfile.BooksClosedThroughDate` once per call and refuses a measurement date on or before it, on preview and post and on a supersede, with the message "This month has already been closed by finance. Please contact them to proceed." If that date cannot be read, the attestation is refused; a line with no company, no profile or no date has nothing closed. A supersede's reversal is dated on the replaced observation's own date, or on the first open day when finance has closed that month, and the message says why it moved. The replacement's catch-up always posts on the date entered, so `CatchUpDate` equals `MeasurementDate` whenever there is a catch-up. The supersede no longer reads journal entry batches. The attestation screen's supersede text matches. It needs accounting 0.24.0, the first release with `BooksClosedThroughDate` and the shared closed-books rule, so the accounting peer ranges and the `mj-app.json` dependency now start at 0.24.0.

### Patch Changes

- Updated dependencies [3f9d524]
- Updated dependencies [4480151]
- Updated dependencies [a4dba56]
- Updated dependencies [5c9cdd5]
- Updated dependencies [a48a6e2]
- Updated dependencies [a17a7bf]
- Updated dependencies [fbf3ad4]
- Updated dependencies [d2a22a0]
- Updated dependencies [7b693a7]
- Updated dependencies [cc62ad9]
- Updated dependencies [de11edd]
  - @mj-biz-apps/orders-entities@5.44.0
  - @mj-biz-apps/orders-core-entities-server@5.44.0
  - @mj-biz-apps/orders-actions@5.44.0

## 5.43.0

### Patch Changes

- Updated dependencies [d45e6ae]
- Updated dependencies [534b368]
  - @mj-biz-apps/orders-entities@5.43.0
  - @mj-biz-apps/orders-actions@5.43.0
  - @mj-biz-apps/orders-core-entities-server@5.43.0

## 5.42.0

### Patch Changes

- Updated dependencies [5529725]
- Updated dependencies [72787da]
  - @mj-biz-apps/orders-entities@5.42.0
  - @mj-biz-apps/orders-core-entities-server@5.42.0
  - @mj-biz-apps/orders-actions@5.42.0

## 5.41.0

### Patch Changes

- Updated dependencies [0caaeb0]
- Updated dependencies [0045f58]
  - @mj-biz-apps/orders-entities@5.41.0
  - @mj-biz-apps/orders-core-entities-server@5.41.0
  - @mj-biz-apps/orders-actions@5.41.0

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

- Updated dependencies [fb48fbb]
- Updated dependencies [78b298a]
- Updated dependencies [135f01f]
- Updated dependencies [1f58444]
- Updated dependencies [ce26b74]
- Updated dependencies [367a402]
- Updated dependencies [8bc53d1]
  - @mj-biz-apps/orders-entities@5.40.0
  - @mj-biz-apps/orders-core-entities-server@5.40.0
  - @mj-biz-apps/orders-actions@5.40.0

## 5.39.0

### Minor Changes

- 65ddeb2: Create the gateway subscription after checkout (option E, E2). On a payment account whose type supports subscription billing (`PaymentProviderType.SupportsSubscriptionBilling`) and whose switch is on (`PaymentProvider.BillsSubscriptions`), both now read into `PaymentProviderConfig`, a checkout hands each new auto-renewing subscription to the gateway once its payment is booked and its card kept: a gateway subscription on the price flagged `UseForNewSubscriptions`, charging nothing now and first charging at 00:00 business time on the term's last day, whose id is then recorded on the subscription so Orders' renewal jobs skip it. A subscription whose latest term is still unpaid (a renewal Charge Renewals has not collected) stays with Orders until it is paid. New driver methods `CreateProviderSubscription`, `FindProviderSubscriptions`, `DescribeProviderPrice` and `LatestFirstChargeAt` refuse by default; Stripe implements them (`POST /v1/subscriptions` with `billing_cycle_anchor` and `proration_behavior=none`, with a 15-second timeout; its stub refuses), and a price whose billing period is not the term's is refused visibly. The id is recorded on a provider of its own. It never fails the sale, and every problem raises one open alert Task. The new `Orders.CreateProviderSubscriptions` action and its daily job (shipped Disabled, set to Preview and capped at 25 creations a pass) retry failures, create subscriptions whose first charge was too far out and backfill earlier buyers, searching the gateway first so none is created twice; the run fails only for a new problem. A host that turns `BillsSubscriptions` on must set that job Active and, after reading a preview, turn Preview off: until then a subscription the checkout could not hand over stays renewing in Orders.
- 117cd8a: Once a payment gateway bills a subscription, no Orders door changes it unseen (option E, E2b). `Orders.CancelSubscription` now reads a gateway-billed subscription at the gateway first (new driver method `DescribeProviderSubscription`, refusing by default; Stripe reads `GET /v1/subscriptions/:id`): a cancel after the gateway started a billing period Orders has not booked (its renewal at 00:00 on the term's last day) is refused with nothing changed, so the renewal it charged is refunded at the gateway rather than kept, and a cancel the gateway already completed is recorded, after the term too. Otherwise it cancels at the gateway first, before its transaction, and locks the subscription row so two simultaneous cancels cannot book two credit memos: the gateway must charge nothing after coverage ends (now, at its period end, or at that instant), and if it does not confirm nothing is written. New driver method `CancelProviderSubscription` refuses by default; Stripe implements it (reads the subscription, then `DELETE` or `cancel_at_period_end` / `cancel_at` with `proration_behavior=none`, verifying the answer; its stub refuses). The cancel output gains `Gateway`, the cancel panel says the gateway bills the subscription and previews what it will do, and the `Canceled` event records what the gateway did. A cancel is refused while an E2 alert says a gateway subscription may be billing unrecorded, when those alerts cannot be read for a gateway-billed subscription, and when no open term covers the request day. The new shared `SubscriptionEntity` refuses any other change to a gateway-billed subscription's billing columns on every tier (`PROVIDER_BILLED_FIELDS`), and refuses a gateway id typed onto an existing subscription (creating one with its id stays open, for importers), sanctioned server-side for the writes that told the gateway. An order can no longer extend, renew or reactivate a gateway-billed subscription; a cancelled one bought again starts fresh with a new gateway subscription, found by the checkout through its new term and created under a new idempotency key. A return of its sale and a Duration, Shift, Seats or amount-change concession on its term are refused. The hand-over stops a gateway subscription made for one cancelled meanwhile, never records one the subscription already cancelled, and searches again after every create (two live raise an urgent `AmbiguousAtGateway`). The checkout's returning-buyer refusal includes Paused subscriptions, and the daily job's preview now searches the gateway read-only.
- d6a280d: Subscriptions a payment gateway bills itself (option E, E1). A subscription whose `ProviderSubscriptionID` is set (Stripe's `sub_...`) is billed by the gateway named in its `PaymentProviderID`, so Spawn Renewals no longer places a renewal order for it and Charge Renewals no longer charges or captures one. Both jobs share one rule, `NotProviderBilledSql`, keyed on that marker alone. Orders itself has never written a gateway id, so on a host that hasn't imported any nothing renews differently today; the migration header has a two-line pre-flight for hosts that have.

  The migration adds the columns the next change reads to create gateway subscriptions: `PaymentProviderType.SupportsSubscriptionBilling` (the gateway can bill subscriptions; set for Stripe), `PaymentProvider.BillsSubscriptions` (this account does; off everywhere), and `PaymentProviderPrice.UseForNewSubscriptions` (the one price a new gateway subscription to a product uses). It also adds `UQ_Subscription_ProviderSubscriptionID` (one Orders subscription per provider and gateway id), `CK_Subscription_ProviderSubscriptionHasProvider` (an id needs its provider and may not be empty) and `UQ_PaymentProviderPrice_NewSubscriptionProduct` (one flagged active price per provider and product).

- 756afe7: New remote operation `Orders.ReplacePaymentSchedule` sets an order's payment schedule from a supplied list of rows (due date, amount, description). Instalments already invoiced, paid or written off must appear in the list with the same due date and amount and are kept unchanged; a list that changes or drops one is refused, naming the instalment. The other rows replace the order's Scheduled rows in place, numbered by due date, and must tie to the order's lines by the same check confirm and invoicing use. An order confirmed without a schedule (billed in full) cannot be given one, and a confirmed order billed by its schedule cannot have it removed. An instalment not yet invoiced that a payment names cannot be removed, re-dated or lowered below what is paid on it (`PAID_ROW_CHANGED`). The order's status is re-read under a lock inside the transaction, so a confirm that lands between the read and the write is honoured. All or none, and the same list sent twice writes nothing. Sales calls it to put a deal's schedule on its order at Close Won and when a won deal's schedule changes.

### Patch Changes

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

- Updated dependencies [fcc3ad9]
- Updated dependencies [e99a31e]
- Updated dependencies [1e2a5c6]
- Updated dependencies [65ddeb2]
- Updated dependencies [117cd8a]
- Updated dependencies [5342f5b]
- Updated dependencies [29af2af]
- Updated dependencies [06897c1]
- Updated dependencies [adb8e61]
- Updated dependencies [d6a280d]
- Updated dependencies [f129713]
- Updated dependencies [756afe7]
- Updated dependencies [4104f24]
  - @mj-biz-apps/orders-core-entities-server@5.39.0
  - @mj-biz-apps/orders-entities@5.39.0
  - @mj-biz-apps/orders-actions@5.39.0

## 5.38.0

### Patch Changes

- Updated dependencies [5fe872a]
- Updated dependencies [0baf0fd]
- Updated dependencies [68f8cc1]
- Updated dependencies [a9f4bfa]
  - @mj-biz-apps/orders-entities@5.38.0
  - @mj-biz-apps/orders-core-entities-server@5.38.0
  - @mj-biz-apps/orders-actions@5.38.0

## 5.37.0

### Patch Changes

- Updated dependencies [3ec257f]
- Updated dependencies [d429e9e]
- Updated dependencies [065481c]
- Updated dependencies [1cf9fa1]
- Updated dependencies [336603c]
- Updated dependencies [3982e30]
- Updated dependencies [dfc43ea]
  - @mj-biz-apps/orders-core-entities-server@5.37.0
  - @mj-biz-apps/orders-entities@5.37.0
  - @mj-biz-apps/orders-actions@5.37.0

## 5.36.1

### Patch Changes

- 0c499b2: A paid checkout no longer shows a parser error when `/complete` outlasts the CDN or proxy in front of the server. The checkout element and the fallback host page read only JSON replies; a gateway error page or no reply becomes "Checkout could not reach the server". After payment, a reply like that, or a session still `Processing`, means the server may still be booking the order, so the checkout shows "Payment received. Finishing your order…" and sends `/complete` again every 3 s for up to 2 minutes. `/complete` is replay-safe, so the retry returns the confirmed order. If the wait runs out, the buyer is told the payment went through and not to pay again.
- Updated dependencies [0e3b9fd]
- Updated dependencies [7756bb0]
  - @mj-biz-apps/orders-core-entities-server@5.36.1
  - @mj-biz-apps/orders-actions@5.36.1
  - @mj-biz-apps/orders-entities@5.36.1

## 5.36.0

### Patch Changes

- 4aa6783: Checkout: the Stripe publishable key the browser gets can come from the server environment. When a widget names a `paymentProviderId` and that provider's `CredentialsRef` resolves to a publishable key (the default secret resolver reads `<CredentialsRef>_PUBLISHABLE_KEY`, beside `<CredentialsRef>_API_KEY`), `/checkout/initialize` hands that key to the browser in place of the widget's `stripePublishableKey`, on both the ordinary and the renewal-payment session, so the host page and the Angular widget load Stripe.js with the same account's key as the server. Without the variable the widget's value is used as before. A key whose test/live mode disagrees with the account's (its API key's mode, else `IsLiveMode`) is logged as a warning by prefix only, and a provider that cannot be read is logged and falls back to the widget's key rather than failing the checkout. New exports: `ResolveCheckoutPublishableKey`, `ChooseCheckoutPublishableKey`, `StripeKeyModeOf`, `ResolvePaymentCredentials`; `PaymentCredentials` gains `PublishableKey`.
- Updated dependencies [4aa6783]
- Updated dependencies [db3aef7]
- Updated dependencies [4a7fbb0]
- Updated dependencies [eeb9cd5]
- Updated dependencies [5a490c4]
  - @mj-biz-apps/orders-core-entities-server@5.36.0
  - @mj-biz-apps/orders-entities@5.36.0
  - @mj-biz-apps/orders-actions@5.36.0

## 5.35.1

### Patch Changes

- Updated dependencies [82fa9ea]
  - @mj-biz-apps/orders-core-entities-server@5.35.1
  - @mj-biz-apps/orders-actions@5.35.1
  - @mj-biz-apps/orders-entities@5.35.1

## 5.35.0

### Patch Changes

- Updated dependencies [8a9d2f9]
- Updated dependencies [303849b]
- Updated dependencies [48ea049]
  - @mj-biz-apps/orders-core-entities-server@5.35.0
  - @mj-biz-apps/orders-entities@5.35.0
  - @mj-biz-apps/orders-actions@5.35.0

## 5.34.1

### Patch Changes

- 5dcc41e: Hosted checkout page no longer stretches checkboxes to full width: the page's field rule skips checkboxes and radios, and the checkout widget sizes its own checkboxes and keeps their labels at normal weight, so the auto-renew consent and choice lists lay out correctly on any host page.
  - @mj-biz-apps/orders-actions@5.34.1
  - @mj-biz-apps/orders-core-entities-server@5.34.1
  - @mj-biz-apps/orders-entities@5.34.1

## 5.34.0

### Patch Changes

- Updated dependencies [59236a8]
  - @mj-biz-apps/orders-entities@5.34.0
  - @mj-biz-apps/orders-actions@5.34.0
  - @mj-biz-apps/orders-core-entities-server@5.34.0

## 5.33.0

### Minor Changes

- 1a69590: Schema for concession approval tiers (#308). `SalesRule` gains, for ConcessionLimit rules only: `ConcessionTier` (rank), the thresholds `MinConcessionValue`, `MinConcessionPctOfContract` and `MinTermExtensionDays`, and `RequiresDecisionWithinAuthority` (bit, default 0). A CHECK keeps them empty on other rule types. Existing rules keep no tier, no thresholds and no sign-off. Schema only; the behaviour ships separately.
- 77050bc: The payment poll reads HubSpot Payments (#482). A `HubSpotPayments` provider row per company, pointing at that company's HubSpot portal, makes `Orders.PollExternalPayments` record every payment the portal collects in `ExternalPayment` when it is made, ahead of the payout.

  - Payments collected through the company's own Stripe account, or only recorded in HubSpot, are set aside (`Ignored`) so they are not booked twice.
  - A succeeded HubSpot-collected payment is `Unmatched`, with its gross, fee, net and buyer, until order matching by deal is possible; processing ones are held.
  - Payment statuses are classified per rail (`PaymentStatusVocabularyFor`). A refund or dispute against a captured payment is reported for a person instead of read as already captured. Bill.com's behaviour is unchanged.
  - New provider type `HubSpotPayments` in `metadata/payment-provider-types` (driver `HubSpotPaymentsProvider`, which refuses every checkout verb). It reaches hosts with the release's metadata sync.

- 968549b: New entity `Instalment Line Billings` (#681): what each instalment invoice billed each order line, part by part (the net, the tax and charges no charge allocation covers, and each allocated charge type). Written by the server when an instalment is invoiced, so later invoices can take earlier ones as billed instead of slicing them again against lines an amount change or a return has lowered.
- 3f2f22a: Order Concessions gain the fields of a change to a booked term's amount (#506): `NewAmount`, `AppliesToPaymentScheduleID` (the invoiced instalment the reduction is about) and `ScheduleReduction` (what an approved change took off the instalments not yet invoiced). An order's `Balance` subtracts its approved schedule reductions. `ReasonCategory` gains `Dispute`, and Subscription Events gain the `AmountChanged` event type.
- c0d0b84: Order Concessions gain the credit memo an amount change issues (#662): `CreditMemoAmount`, `CreditMemoNumber` (unique) and `RefundRequested`. Order Header Payment Schedules gain `AmountCredited`, what credit memos credited on an invoiced instalment; its `Balance` and the cash cascade net it out. An order's `Balance` subtracts approved credit memos as well as schedule reductions.
- 4ba919b: Order Lines gain two fields for a return against an order billed by instalment (#661): `ScheduleReduction` (the returned units' share of what the origin's instalments had not yet invoiced) and `CreditMemoAmount` (the credit memo the return booked). An origin order's `Balance` subtracts what its returns took off its instalments, and a return order's `Balance` counts each such line at its credit memo rather than its full value.
- 55343b7: Schema for shifting or shortening a booked term (#507). Order Concessions gain two delivery forms, `Shift` (start and end moved by the same number of days) and `Shorten` (a later start or an earlier end), and four date fields, `PriorStartDate`, `PriorEndDate`, `NewStartDate` and `NewEndDate`, recorded only on those forms; `CK_OrderConcession_TermDates` holds the rules for each. Subscription Events gain the `Rescheduled` and `Shortened` event types. `ConcessionDeliveryForm` follows the new forms. The code that records and applies a shift lands separately.

### Patch Changes

- 9e4c8df: An amount change's credit memo has a customer document (#684). `Orders.GenerateInvoice` and `Orders.SendDocument` take `OrderConcessionID` and render the credit memo that approved change issued: its number, the line's net and tax credited, the invoice or order it was applied to, and the credit left to the customer (refunded when they asked for it). It is built from what the approval logged on the `AmountChanged` subscription event, not recomputed. `Orders.SendDocument` sends it by email also when the order's company invoices through Bill.com, which carries no credit memos, and another concession still pending on the order does not hold it. Re-rendered invoices show the credit: an instalment invoice lists the memos that credited it and asks for its balance, and a whole-order document subtracts each approved amount change's memo and schedule reduction, as the order's balance does. The acknowledgment task for an amount change with a memo tells accounting to send it. Integration checks AC7–AC9 render the memo and the credited invoices.
- 2972434: Renewals of subscriptions with a kept card are now charged. A new daily job, `Orders — Charge Renewals (daily)` (Action `Orders.ChargeRenewals`, shipped disabled and set to preview), charges the subscription's renewal card off-session on the renewal order's due day and captures the payment through `Orders.CapturePayment`, dated the business day the gateway took the money. A declined charge, or a demand that the absent customer authenticate (SCA), is retried on the days in the new `RenewalChargeRetryDays` setting (default `3,7,11` days after the due day) and stops at the access cutoff. Each attempt is its own payment intent and a `PaymentSucceeded` or `PaymentFailed` subscription event naming the attempt, the reason and the next attempt day. The gateway idempotency key is the order and the attempt day, so a second run on the same day charges nothing.

  `Orders.SpawnRenewals` now makes a renewal-card subscription's renewal due on the new term's first day, so the access cutoff counts from the first charge. Subscriptions without a renewal card keep the invoice-day due date and are not charged.

  On the payment driver seam: a saved-card charge the gateway declines now returns the intent it opened (`CreateIntentResult.ProviderIntentID`, `FailureCode`, `RequiresAuthentication`), and `OpenPaymentIntent` records it as a Failed intent. A successful saved-card charge reports `CapturedAt`. The Stripe stub answers saved-card charges by Stripe's test card names (`pm_card_chargeDeclined`, `pm_card_authenticationRequired`).

- 3ec829a: Self-serve checkout records two pieces of VAT location evidence on the order beside its billing address (#480): the issuing country of the card that paid, as Stripe reports it, and the country of the buyer's IP address, read from a header the proxy or CDN in front of MJAPI sets. The header is named by the checkout edge's new `IPCountryHeader` setting; unset, no IP country is recorded. A checkout whose countries cannot be resolved still completes, with the value null.
- The `@mj-biz-apps/common-*` pins and floors move to 5.53.0, the release with the Organization form's Staff section, so one copy of each common package installs.
- 8525cc2: A card payment that matched no order or invoice can become a paid order. The `Orders.CreateOrderFromProviderPayment` remote operation reads a charge from the payment gateway and, in the payment provider's company, creates and confirms an order with one line of the product the caller names, at the charge's gross amount, billed to the buyer the caller names. It records the gateway intent and captures the charge against the order, so the gateway's fee is booked and the bank deposit that follows, net of that fee, matches. It refuses a charge that has not succeeded, has any refund, has no gateway intent, is in another currency, or belongs to an intent Orders opened. The order confirms through the ordinary path, so a charge below the product's price waits on an approved concession, and an order that would total more than the charge (tax or charges) is refused. One order per charge: a repeat call returns the first order and finishes its capture if that had failed. These orders carry `Origin = 'ProviderPayment'`.
- dfcc809: The charge reconciliation turns a card charge that matched no order into a paid order (#481). On a real run (not Preview), a charge without a payment, on a gateway intent Orders did not open, becomes an order when every gateway price its hosted checkout or payment link sold maps to one product in the provider's price map (`Payment Provider Prices`) and its buyer e-mail finds a person, or carries a name to create one with. The order is created through `Orders.CreateOrderFromProviderPayment`'s path, so the same checks apply. Created orders come back in the output's `OrdersCreated` (and the Action's `OrdersCreated` output) and are not raised; a charge the rules cannot decide is raised as before, with the reason added. A provider with no mapped price is not read and behaves as before.
- 32aa1b2: New table `PaymentProviderPrice` (entity `Payment Provider Prices`): which Orders product a payment gateway's price sells, per payment provider. The charge reconciliation reads it to choose the product of an order created from a card payment that matched no order (#481). A price with no active row creates no order, so an empty table changes nothing.
- 9c40399: The update-card link follows the person who owns the declined renewal card. On a gift, where the renewal order bills the beneficiary, the e-mail, the checkout session, the payment and the new card are now the buyer's; the old card's gateway customer is reused only when it belongs to the payer, so a card never joins another person's customer. The renewal order's bill-to is unchanged. The link is also refused, on opening and before the payment opens, unless the subscription is Active with automatic renewal on, so a cancelled subscription's open renewal can no longer be paid through it.
- c418914: A renewal card's first failed charge (a decline, or a bank's request that the absent buyer authenticate) now e-mails the subscription's bill-to person a link to pay the renewal with a new card. The e-mail is two new MJ Templates, `Orders: Renewal Payment Link` and `Orders: Renewal Payment Link Subject`, sent through the `Email` delivery channel.

  The link, `<RenewalPaymentLinkBaseUrl>/renew/<token>`, opens the checkout widget that sold the subscription in a pay-renewal mode: it shows the renewal order and the amount due, and pays the open renewal order on-session with no new order and no re-pricing. Paying keeps the new card (same gateway customer, `setup_future_usage`), makes it the subscription's renewal card, and books the payment through the ordinary checkout capture, which restores any access the cutoff suspended.

  The token is the renewal order id, the subscription id and an expiry, signed with HMAC-SHA256; it carries no personal data, expires seven days after the access cutoff, and is refused once the renewal is paid. Configure the secret in the `ORDERS_RENEWAL_LINK_SECRET` environment variable (32 characters or more) and the link address in the new `RenewalPaymentLinkBaseUrl` setting; without either, no link is sent.

  New: `GET /checkout/renew/:token` on the checkout edge, `renewalToken` on `POST /checkout/initialize`, `CheckoutSessionService.InitializeRenewalPaymentSession`, the `renewal-token` attribute on `<mj-orders-checkout>`, and `ReplaceCardOnSubscriptionIDs` / `OwnerOrganizationID` on `SaveCheckoutInstrumentForRenewals`.

- a20dbf0: A finance reviewer can turn a charge-without-payment finance exception into a paid order without leaving the app. On accounting's Finance Exception form, an open `PROVIDER_CHARGE_MISMATCH` exception for a gateway charge Orders holds nothing for shows a panel that asks for the product, the buyer and an optional organization. It calls the new `Orders.ResolveChargeException` remote operation, which reads the payment provider and charge from the exception, books the order through `Orders.CreateOrderFromProviderPayment`, then clears the exception as Corrected with a note naming the order and payment. The caller must hold the authorization to clear finance exceptions; that is checked before anything is booked. Other kinds of mismatch, and charges Orders opened itself, are refused and the panel does not show on them. If the clear fails after the order is booked, running it again clears the exception without booking a second order.
- f48b68f: `@mj-biz-apps/orders-server` declares `@mj-biz-apps/common-entities` and `@mj-biz-apps/common-server` (peers `^5.52.0`, exact devDependencies), which accounting's server package needs as peers. Without them, `auto-install-peers` picked a `common-entities` version for this package on its own, and the workspace installed a second copy of the common entity classes.
- ca98a5d: The checkout edge logs at startup when Turnstile is not configured, naming the missing setting (`TurnstileSecretEnvVar` or `TurnstileSiteKey`), so the gap shows before a widget that sets `requireTurnstile` answers 503. The checkout docs gain a step-by-step setup guide for a deployment, and `.env.example` names `CHECKOUT_TURNSTILE_SECRET` (#609).
- Updated dependencies [2cc0d55]
- Updated dependencies [e384e15]
- Updated dependencies [9a78b8e]
- Updated dependencies [67e1dbd]
- Updated dependencies [3388b7e]
- Updated dependencies [9e4c8df]
- Updated dependencies [008f08f]
- Updated dependencies [adad687]
- Updated dependencies [a58c964]
- Updated dependencies [2972434]
- Updated dependencies [3ec829a]
- Updated dependencies [3bbd5d6]
- Updated dependencies
- Updated dependencies [7d0ccf6]
- Updated dependencies [3f6fd86]
- Updated dependencies [3c16360]
- Updated dependencies [1a69590]
- Updated dependencies [d3ba6b5]
- Updated dependencies [5606499]
- Updated dependencies [cd5b92e]
- Updated dependencies [df7ff8d]
- Updated dependencies [49a6d65]
- Updated dependencies [f3ff9c4]
- Updated dependencies [77050bc]
- Updated dependencies [968549b]
- Updated dependencies [bc1778f]
- Updated dependencies [fde8cc8]
- Updated dependencies [17e183d]
- Updated dependencies [0cdc7b6]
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
- Updated dependencies [3388b7e]
- Updated dependencies [4c88fcd]
- Updated dependencies [e43db9f]
- Updated dependencies [9c40399]
- Updated dependencies [c418914]
- Updated dependencies [a20dbf0]
- Updated dependencies [500e533]
- Updated dependencies [a184085]
- Updated dependencies [78ff171]
- Updated dependencies [bc4607f]
- Updated dependencies [b0deb81]
- Updated dependencies [59a2c13]
- Updated dependencies [4c28b84]
- Updated dependencies [d77b2bd]
- Updated dependencies [11afb0b]
- Updated dependencies [44a267d]
- Updated dependencies [72f235c]
- Updated dependencies [c03ff3d]
- Updated dependencies [0ab95c6]
- Updated dependencies [3869621]
- Updated dependencies [b1b4844]
- Updated dependencies [01f209b]
- Updated dependencies [3f8c3a0]
- Updated dependencies [55343b7]
- Updated dependencies [920b008]
  - @mj-biz-apps/orders-core-entities-server@5.33.0
  - @mj-biz-apps/orders-entities@5.33.0
  - @mj-biz-apps/orders-actions@5.33.0

## 5.32.1

### Patch Changes

- d120083: The packages' dependencies on each other are caret ranges (`^5.32.0`) instead of exact versions. A host that pins or overrides one package of this app at a later compatible version no longer forces an exact-match copy of its siblings. Changesets keeps the caret and moves its floor on each release.
- Updated dependencies [d120083]
  - @mj-biz-apps/orders-core-entities-server@5.32.1
  - @mj-biz-apps/orders-actions@5.32.1
  - @mj-biz-apps/orders-entities@5.32.1

## 5.32.0

### Patch Changes

- @mj-biz-apps/orders-actions@5.32.0
- @mj-biz-apps/orders-core-entities-server@5.32.0
- @mj-biz-apps/orders-entities@5.32.0

## 5.31.0

### Patch Changes

- 8f105ee: `Orders.PollExternalPayments` follows the scheduled poll job's state on every run that would write, whoever calls it (#583): with no job installed or the job not Active it refuses and records nothing; with the job in Preview it runs as a preview and says so; only an Active job out of Preview records cash. The rule moved from the Bill.com webhook into `orders-entities` (`ClassifyPollJob`, `ClassifyPollJobs`, `LoadPollJobState`), and the webhook reads it from there. On the External Invoicing queue page, "Check for payments now" is disabled while the job is off, runs as a labelled preview while the job previews, and asks for confirmation before a live run.
- 0feb8d2: The payment poll gate is per provider (#608). A scheduled poll job that sets `PaymentProviderID` governs only that provider; jobs that set none govern every provider without a job of its own. `Orders.PollExternalPayments` gates each provider in the run separately: a provider whose job is off is skipped, one in Preview runs as a preview, and the run fails only when every provider was skipped. The Bill.com webhook checks the notified provider's jobs. Adds `ClassifyPollJobsFor`, `ClassifyPollJobGroups`, `PollJobProviderID` and `LoadPollJobs` to `orders-entities`; `LoadPollJobState` takes an optional provider ID.
- 8073f27: The server bootstrap now calls `LoadProductPriceEntityServer()`, so the price-rule collision check survives tree-shaking like its neighbours (#583). `orders-ng` drops the unregistered PriceList, Promotion, Subscription and SubscriptionTerm form components and `BizAppsProductFormComponent` (none rendered as an entity's form), and the parked `transfer-pending/` workspace-tabs copy, which `@memberjunction/ng-ui-components` 6.1.5 now exports.
- 06ee0ac: Both built-in checkout clients now complete Cloudflare Turnstile, so a widget can set `requireTurnstile` (#592). Before, neither `<mj-orders-checkout>` nor the fallback page sent a token, and every initialize and complete answered 403. The edge's 403 now names the site key (new `TurnstileSiteKey` edge setting, paired with `TurnstileSecretEnvVar`); the clients render the challenge, retry once, and get a fresh token for each later initialize or complete. The checkout page's CSP allows `https://challenges.cloudflare.com`. An edge that requires Turnstile without a site key fails closed with a 503.
- Updated dependencies [8f105ee]
- Updated dependencies [1f5d3f6]
- Updated dependencies [0ef01d0]
- Updated dependencies [98ba1d8]
- Updated dependencies [1ea0ecf]
- Updated dependencies [52e3762]
- Updated dependencies [f8b53d9]
- Updated dependencies [aa84d29]
- Updated dependencies [bcdb1dc]
- Updated dependencies [e98b880]
- Updated dependencies [50de8dc]
- Updated dependencies [0feb8d2]
- Updated dependencies [6f8bcf7]
- Updated dependencies [d462e77]
- Updated dependencies [8073f27]
- Updated dependencies [cb861ae]
- Updated dependencies [06ee0ac]
  - @mj-biz-apps/orders-entities@5.31.0
  - @mj-biz-apps/orders-core-entities-server@5.31.0
  - @mj-biz-apps/orders-actions@5.31.0

## 5.30.0

### Minor Changes

- 330c0e5: Migration `V202610081700` adds `PaymentWebhookDelivery`: one row per verified payment-gateway webhook event, with what Orders did with it (`Outcome`: Applied, AlreadyApplied, Ignored, Rejected, Failed), a `ReasonCode`, the intent and charge ids, and when it happened and arrived. Unique per provider and gateway event id. The entity class, GraphQL type and generated form carry it.

### Patch Changes

- 0db962e: MemberJunction and other BizApps packages are peer dependencies with caret ranges (`^6.1.5` for
  MemberJunction, `^5.49.0` for common, `>=0.21.0` for accounting; no `~`, nothing in
  `dependencies`), so a 6.2 host keeps one copy of each instead of installing a second tree. MemberJunction
  devDependencies and the root `pnpm.overrides` use the same `^6.1.5` floor. Adds `check-dependency-model` to CI.
- 6c5e3e2: Intercompany is between legal entities, not companies. A Division, Department or Branch uses the books of its legal entity (`AccountingEngineBase.LegalEntityFor`, bizapps-accounting 0.21.0).

  - Payment allocation: cash collected for a line of a company on the same legal entity books no Due To / Due From. The line's receivable is credited in the collector's entry, tagged with the line's dimensions. Between different legal entities the `IntercompanyAccountMatch` is looked up by the legal-entity pair, so the match rows for the legal entities cover every company under them.
  - Account resolution: a Division's line resolves its legal entity's GL accounts. The company default is looked for on the Division's own company record, then on its legal entity's, and the D6 cross-company check compares against the legal entity.
  - A Division with no parent, a parent with no profile, or a loop refuses booking with a message naming the company.
  - The "intercompany entries will be created" hints on the allocation grid and the account-credit page count legal entities.

  Requires BizApps Accounting >= 0.21.0: every `@mj-biz-apps/accounting-*` dependency is `>=0.21.0`, so one copy of `accounting-engine-base` loads.

- d0c3fa6: Two checks of Orders against the payment gateway. A webhook endpoint drift check finds each live provider's endpoint at the gateway (the one whose URL ends in the provider's id) and reports one that is missing, disabled, or does not send every event kind the driver handles; it runs once at server start and as the `Orders.CheckPaymentWebhookEndpoints` Action, and drift is logged as an error and fails the run. A charge reconciliation, the `Orders.ReconcilePaymentProviderCharges` remote operation and Action, matches the gateway's charges and refunds for a window of business days to Orders' intents and captured payments and reports a charge with no payment, a payment with no charge, and a refunded charge whose payment carries fewer refunds; with `Preview` false each is raised as a `PROVIDER_CHARGE_MISMATCH` finance exception. It corrects nothing. Both scheduled jobs ship disabled, the reconciliation in preview. New driver calls: `ListCharges`, `RetrieveCharge`, `ListWebhookEndpoints`, `ListsCharges`. A restricted gateway key needs read access to webhook endpoints, charges and refunds.
- Updated dependencies [ac78d0d]
- Updated dependencies [557b6b3]
- Updated dependencies [573ff96]
- Updated dependencies [5cd3382]
- Updated dependencies [c89ac1b]
- Updated dependencies [063bb40]
- Updated dependencies [9647922]
- Updated dependencies [0db962e]
- Updated dependencies [23d9f7f]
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
- Updated dependencies [6c5e3e2]
- Updated dependencies [d0c3fa6]
- Updated dependencies [ff4e795]
- Updated dependencies [307859d]
  - @mj-biz-apps/orders-core-entities-server@5.30.0
  - @mj-biz-apps/orders-entities@5.30.0
  - @mj-biz-apps/orders-actions@5.30.0

## 5.29.0

### Patch Changes

- Updated dependencies [edea1b5]
- Updated dependencies [9d0e76d]
- Updated dependencies [41efacb]
- Updated dependencies [2cec5c3]
  - @mj-biz-apps/orders-core-entities-server@5.29.0
  - @mj-biz-apps/orders-entities@5.29.0
  - @mj-biz-apps/orders-actions@5.29.0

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
- Updated dependencies [01810a7]
- Updated dependencies [a2dc752]
- Updated dependencies [c5ea664]
- Updated dependencies [07793bc]
- Updated dependencies [d9d9413]
- Updated dependencies [d3b9c7d]
- Updated dependencies [93213ea]
- Updated dependencies [6777eb5]
  - @mj-biz-apps/orders-core-entities-server@5.28.0
  - @mj-biz-apps/orders-entities@5.28.0
  - @mj-biz-apps/orders-actions@5.28.0

## 5.27.0

### Minor Changes

- d1cfdcf: An order is invoiced as one document, from the order's company, whatever company owns each product: one per instalment when it has a schedule, one for the whole order otherwise. The -A/-B company letters are gone from new document numbers. Only an instalment of a schedule written per product company before this release, on an order that had already issued under it, is still rebuilt per company under the number it froze. Asking for a product company's document (`OnlyCompanyID`, the `CompanyID` action input) now returns a refusal with result code `NOT_ORDER_COMPANY` that names the order's company. `Orders: Generate Invoice` no longer returns `SPLIT_BY_COMPANY`.

### Patch Changes

- Updated dependencies [d1cfdcf]
- Updated dependencies [a023cbc]
- Updated dependencies [b9900b7]
- Updated dependencies [d1cfdcf]
- Updated dependencies [148b74c]
- Updated dependencies [d1cfdcf]
- Updated dependencies [d1cfdcf]
  - @mj-biz-apps/orders-core-entities-server@5.27.0
  - @mj-biz-apps/orders-entities@5.27.0
  - @mj-biz-apps/orders-actions@5.27.0

## 5.26.0

### Minor Changes

- 8dd30b8: Migration `V202610032230` adds `OrderLine.SubscriptionAction` (`ExtendExisting` | `CreateNew` | NULL), the line's answer to what confirm should do when the subscriber already holds an active subscription to the product, with its CodeGen output: entity field and value list, the Event Order Lines IS-A field, the Order Line and Event Order Line views and CRUD procs, and the generated entity, GraphQL and form fields.

### Patch Changes

- Updated dependencies [bf3ed93]
- Updated dependencies [8ab937f]
- Updated dependencies [8df4d53]
- Updated dependencies [5ca8b93]
- Updated dependencies [3ebb622]
- Updated dependencies [8dd30b8]
- Updated dependencies [25b0dd1]
- Updated dependencies [d0b9bbd]
- Updated dependencies [d1fd2e0]
- Updated dependencies [aab09c1]
- Updated dependencies [2b8d2a5]
- Updated dependencies [f697eee]
  - @mj-biz-apps/orders-core-entities-server@5.26.0
  - @mj-biz-apps/orders-entities@5.26.0
  - @mj-biz-apps/orders-actions@5.26.0

## 5.25.0

### Patch Changes

- Updated dependencies [00f6713]
  - @mj-biz-apps/orders-entities@5.25.0
  - @mj-biz-apps/orders-core-entities-server@5.25.0
  - @mj-biz-apps/orders-actions@5.25.0

## 5.24.0

### Minor Changes

- 36b3869: The anonymous checkout now keeps the buyer's card when the order sells an auto-renewing subscription, so the renewal can be charged later. Before paying — when the order does not exist yet, so the decision is made from the products in the priced draft — it reuses or creates the buyer's gateway customer (found through their own wallet, never by e-mail; a first-time buyer with no person record yet gets a customer opened for the checkout session, and the card is filed under the person completion creates) and asks the gateway to keep the card (`setup_future_usage: off_session` on Stripe); after the capture books, it files the card in the buyer's wallet (`PaymentDetail` + `CustomerPaymentMethod`) and sets it as each new subscription's renewal card (new `Subscription.DefaultCustomerPaymentMethodID`). Keeping the card is fail-soft: a failure is logged and never blocks or reverses the sale.

  A widget can require an automatic-renewal agreement (`autoRenewConsentText`): the widget shows a required checkbox, the server refuses to open a payment intent without it, and the checkout session records the widget's own wording and the time (new `CheckoutSession.AutoRenewConsentAt` / `AutoRenewConsentText`).

  New on the payment driver seam: `BasePaymentProvider.EnsureCustomer` (with `CheckoutSessionID` as an owner for a buyer with no person yet), `CreateIntentRequest.SaveInstrumentForReuse`, and `RetrieveIntentResult.Instrument` (the paid card's token and display fields). Charging the kept card at renewal is not in this release.

- 4f68e25: Public checkout can apply a verified-member discount. A host sets `member-token` on `<mj-orders-checkout>`; `/draft` passes it to the `BaseCheckoutMemberDiscountResolver` the widget names in `Configuration.memberDiscountResolver`, which returns a promotion code priced through the promotion engine. The session keeps the code, never the token, and `/complete` re-prices and books with it. A rejected token prices at the standard rate with a message; a token sent to a widget that cannot verify one is refused. The checkout total now includes line discounts, which it previously omitted. It also now includes tax and charges, so a taxable product sold through the public checkout charges tax at checkout; before, the charge left tax out while the order still booked it. If a settled payment no longer covers the re-priced total at `/complete` (for example, the member promotion ended after the draft), no order is booked, the buyer gets a plain message, and a checkout alert is raised so staff can refund.
- 297fe94: A posted progress observation can be superseded, so a mistyped date no longer freezes the line. `Orders.RecordProgress` takes an optional `SupersedesMeasurementID` naming the line's latest observation; for a user holding the new `MJ.BizApps.Orders.Progress.Supersede` authorization (shipped with an `Orders Revenue Supervisor` role, assigned alongside Engagement Lead because a supersede is itself an attestation and still needs `MJ.BizApps.Orders.Progress.Attest`), it reverses that observation's recognition on the observation's own date — or, when that month already has a Posted batch for the line's company, on day 1 of the first later month without one (returned as `ReversalDate`; a failed batch read refuses the supersede) — then posts the new observation's catch-up from the restored total, booked no earlier than that reversal date so nothing new posts into the closed month (returned as `CatchUpDate`; the observation keeps the date the supervisor chose) — all in one transaction, with no row edited. `OrderLineProgressMeasurement` gains `SupersedesMeasurementID` (at most one row per observation, by filtered unique index) and `ReversalJournalEntryID`; a superseded row stays Posted and immutable and stops counting as the line's last observation, in the ordering guard and on the worklist. `UQ_OLPM_Period` becomes a unique index filtered to observations that replace nothing, so a replacement may carry the replaced observation's date and a wrong percent is corrected on the day it was attested. A measurement date after the current business month's end now returns an advisory `FutureDateWarning` on preview and post; forward dating is still allowed. The attestation screen offers "Supersede last" to users with the grant and shows the new warning in the preview and the confirm dialog; the same users get "Show 100%", since the worklist omits completed lines and a mistyped 100% must stay reachable.

### Patch Changes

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
- 3b94fb5: The anonymous checkout takes a promotion code when the widget sets `allowCoupons: true`. The widget shows a promo-code field with Apply; `/draft` accepts `promotionCodes` (at most one, trimmed, up to 60 characters; refused when the widget doesn't take codes), prices it through the promotion engine and returns `AppliedPromotionCodes`, `UnusablePromotionCodes` (with the engine's reason) and `Discount`. An unusable code is priced without and not kept. The applied code rides the session snapshot, so `/complete` prices and books the order with the same code — the engine writes the adjustment and counts the redemption, and the total still equals the amount paid. If the server's total differs from what the buyer was shown, the first Pay press stops and shows the new total. Promotions on renewal orders are not in this release.
- Updated dependencies [21ade73]
- Updated dependencies [5939a65]
- Updated dependencies [fee2c37]
- Updated dependencies [54d4e4a]
- Updated dependencies [36b3869]
- Updated dependencies [4f68e25]
- Updated dependencies [7126955]
- Updated dependencies [3b94fb5]
- Updated dependencies [5c49cb5]
- Updated dependencies [266995a]
- Updated dependencies [59efbe7]
- Updated dependencies [297fe94]
- Updated dependencies [71ad081]
- Updated dependencies [09e42d1]
  - @mj-biz-apps/orders-core-entities-server@5.24.0
  - @mj-biz-apps/orders-entities@5.24.0
  - @mj-biz-apps/orders-actions@5.24.0

## 5.23.1

### Patch Changes

- Updated dependencies [b49eff4]
- Updated dependencies [529fe84]
  - @mj-biz-apps/orders-entities@5.23.1
  - @mj-biz-apps/orders-core-entities-server@5.23.1
  - @mj-biz-apps/orders-actions@5.23.1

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
- bf20bfa: A concession's `OrderNetTotal` and `CumulativeShare` are measured again when it is decided, not only when it is recorded. The record shows the share the decision was made at, not the one the draft had when the concession was recorded.
- 44ba79b: Move to MemberJunction 6.1.4 (the 6.1 LTS line) from 6.1.0-edge.5, and require BizApps Accounting 0.17.0 or later, the first release with the finance exception operations that progress posting, the overlap check and the below-engine check call. `mjVersionRange` is now `>=6.1.4 <7.0.0`.
- a05a122: Outbound events: Orders tells registered `OrdersOutboundConsumer` subclasses when a sale confirms (renewals included; not returns, cancellations, amendments or credits) and when an entitlement grant is created or its status changes. Events are recorded in the same transaction as the change (a transactional outbox) and sent after it by the new `Orders — Dispatch Outbound Events` scheduled job and, for a completed checkout, right after `/complete`. Delivery is at least once with a stable event id, retried with backoff (a `Deliver` call is bounded at 30 seconds) and dead-lettered after 24 hours. A new `EntitlementGrantEntityServer` records grant changes whoever makes them. With no consumer registered, nothing is recorded. See `docs/outbound-events.md`.
- Updated dependencies [319018d]
- Updated dependencies [cd97084]
- Updated dependencies [afbfd22]
- Updated dependencies [8fe29eb]
- Updated dependencies [348b2ab]
- Updated dependencies [bf20bfa]
- Updated dependencies [43cb51e]
- Updated dependencies [69060ae]
- Updated dependencies [44ba79b]
- Updated dependencies [a05a122]
- Updated dependencies [78878b3]
- Updated dependencies [76053c0]
- Updated dependencies [7d375f5]
- Updated dependencies [498ce77]
- Updated dependencies [dfa3dc8]
- Updated dependencies [69aff1b]
- Updated dependencies [399a517]
- Updated dependencies [b5e97d0]
  - @mj-biz-apps/orders-entities@5.23.0
  - @mj-biz-apps/orders-core-entities-server@5.23.0
  - @mj-biz-apps/orders-actions@5.23.0

## 5.22.0

### Minor Changes

- 2aca048: Finance exception review for percentage-of-completion progress. Nothing is blocked: each flagged item still posts and also lands on accounting's review list through `Accounting.RaiseFinanceExceptions`, with thresholds read from `Accounting.GetFinanceExceptionTypes` (a missing or inactive type raises nothing). `Orders.RecordProgress` raises `PROGRESS_JUDGMENT_CALL` inside its own transaction, after the observation is written, when the catch-up is a backward slide, is the line's first posted observation, or exceeds `MaxSingleObservationAmount` — one exception per observation naming every reason, keyed on the observation; a failure to raise fails the attestation, and `Preview` raises nothing. New operation `Orders.DetectUnattestedProgress`, with a Custom Action of the same name and a daily scheduled job that ships Disabled, raises `PROGRESS_UNATTESTED` for every active, booked, not-complete POC line on the progress worklist whose last attestation, or whose booking when never attested, is more than `MaxDaysWithoutAttestation` days before the business day — one exception per line per month (`<OrderLineID>|<YYYY-MM>`), amount the value not yet recognised, creator the last attester; a failed raise fails the run. `Orders.GetProgressWorklist` rows gain `LastAttestedByUserID` and `ConfirmedAt`.

### Patch Changes

- Updated dependencies [2aca048]
  - @mj-biz-apps/orders-entities@5.22.0
  - @mj-biz-apps/orders-core-entities-server@5.22.0
  - @mj-biz-apps/orders-actions@5.22.0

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

- 6e5077d: `<mj-orders-checkout>` can be embedded inside another widget. New attributes: `email` prefills the e-mail field while it is empty; `source` and `source-ref` say where the checkout came from and are kept on the checkout session as `MetadataJSON.Attribution` (`NormalizeCheckoutAttribution`; an unreadable one is dropped, never refused). A host dispatches `checkout-reset` on the element to return it to a blank form; it is refused with `checkout-reset-refused` while a payment is in flight or the account step is unsettled, it always starts a new session, and it reads `email`, `source` and `source-ref` again for the next conversation.
- Updated dependencies [4d6f410]
- Updated dependencies [854a137]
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
- Updated dependencies [61fb0e6]
  - @mj-biz-apps/orders-entities@5.21.0
  - @mj-biz-apps/orders-core-entities-server@5.21.0
  - @mj-biz-apps/orders-actions@5.21.0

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

- d71575a: Orders now record who confirmed them. `OrderHeader.ConfirmedByUserID` (FK to `__mj.User`) is written by the booking save from the save's context user, in the same write as `ConfirmedAt`, and is NULL when the booking has no context user. Orders booked before this release keep NULL: who confirmed them is not recorded anywhere, so nothing is backfilled. Once an order has a `ConfirmedAt` the column cannot change: `Validate()` refuses it with the other booked header fields, and trigger 51017 refuses it at the database. Migration `V202609281000` adds the column, the trigger and their CodeGen output.
- 102ea17: Percentage-of-completion revenue recognition. `RevenueRecognitionType.ScheduleBasis` (`AtBooking` | `OnMeasurement`; defaults to `AtBooking`, so the three existing types are unchanged) and the new `OrderLineProgressMeasurement` table — one attested observation of cumulative percent complete per line per period, immutable once posted. A `ProgressRecognitionDriver` family alongside the booking drivers, with `ManualAttestation` shipped. New operation `Orders.RecordProgress` posts the cumulative catch-up (`LineTotalNet × percent − the line's RecognizedToDate`) as a `RevenueRecognition` entry crediting Sales, debiting Deferred Revenue up to the line's deferred balance and Unbilled Receivable beyond it (D92 rule 2); a backward slide mirrors the same entry; a zero delta succeeds and writes nothing; `Preview` computes without writing. The operation advances the line's `RecognizedToDate` in the same transaction as the entry, and is gated on the order being confirmed rather than on the line carrying a booking entry, since a POC line on a company with a payment schedule books no value entry at confirm. `Orders.GetProgressWorklist` lists open POC lines with their last observation. Metadata: the Percentage of Completion rev-rec type and the Project / Implementation product type. Receivables rail gains a Progress attestation page.

### Patch Changes

- 53efeb9: The checkout element bundle (`GET {RootPath}/element/main.js`, and its source map when served) now carries `Access-Control-Allow-Origin: *` and `Cross-Origin-Resource-Policy: cross-origin`, so a host on another origin can load it with `<script type="module">`. Before, the browser refused the cross-origin module and the widget never rendered. The bundle is public static code; the checkout POST routes keep applying each widget's `allowedOrigins`.
- Updated dependencies [a1114ed]
- Updated dependencies [7af7a46]
- Updated dependencies [41d32be]
- Updated dependencies [2ddd206]
- Updated dependencies [0bcafbd]
- Updated dependencies [22ee8ec]
- Updated dependencies [d0c5fcd]
- Updated dependencies [d71575a]
- Updated dependencies [3a8b6b2]
- Updated dependencies [e131f07]
- Updated dependencies [a67d0ef]
- Updated dependencies [102ea17]
- Updated dependencies [8d3df77]
- Updated dependencies [ada18e6]
  - @mj-biz-apps/orders-entities@5.20.0
  - @mj-biz-apps/orders-core-entities-server@5.20.0
  - @mj-biz-apps/orders-actions@5.20.0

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
  - @mj-biz-apps/orders-core-entities-server@5.19.0
  - @mj-biz-apps/orders-actions@5.19.0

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

- Updated dependencies [b3ef9d2]
- Updated dependencies [c8ad04a]
- Updated dependencies [5b5ebef]
  - @mj-biz-apps/orders-entities@5.18.0
  - @mj-biz-apps/orders-core-entities-server@5.18.0
  - @mj-biz-apps/orders-actions@5.18.0

## 5.17.0

### Minor Changes

- 19983f5: A scheduled order books only what it has invoiced (D92).

  Confirming an order used to raise the whole contract value on the balance sheet the day it was signed. For a three-year contract billed annually that put three years of receivable there before anyone had billed a penny, and it made Deferred Revenue mean "contract value" rather than "billing ahead of performance". Now the order and its schedule stay in the subledger and the GL records what happened: billed, collected, earned.

  A company billed by instalment books no value at confirm except the instalments already due on the order date, which confirm issues through the same act a person triggers later — `IssueInstalment`, one function, so the document number, the stamps and the entry are identical whichever route raised them. Each remaining instalment is booked when it is invoiced.

  Every order line now carries `BilledToDate` and `RecognizedToDate` (migration `V202609230400`, with this app's CodeGen output folded below the banner). The gap between them is the line's balance-sheet position, and two ordering rules follow from it: invoicing credits **Unbilled Receivable first**, up to the line's `max(0, R − B)`, then Deferred; recognising debits **Deferred first**, up to `max(0, B − R)`, then Unbilled. That is `SplitContraLegs` in `ContractBalance.ts`, and its test walks all nine steps of Scenario 4 including the backward slide from 45% to 40%. The totals are stored signed, so an origin line and its reversals net to zero, and they are advanced by the same transactions that book the entries — a separate writer is how a total drifts from the ledger it summarises.

  Unbilled Receivable now means what the standard means by a contract asset: service delivered that the contract does not yet let us bill. That is a different thing from the future instalments the superseded D89 revision parked in the same account.

  An order with no payment schedule — dues, events, and everything the go-live conversion brings in — books exactly what it booked before, asserted on the entry's shape rather than its totals. A gift card sold to a company billed by instalment is refused with an explanation rather than guessed at. An entry that needs an Unbilled Receivable leg is refused when the company has no Unbilled Receivable account linked, rather than posted to Deferred Revenue, so a company billed by instalment cannot confirm an order with an up-front line, or issue an instalment against earned-but-unbilled revenue, until that link exists. And a cancelled instalment no longer gives its document number back: Bill.com 422s on a duplicate and archiving keeps the number reserved, so the count includes cancelled rows and issuing refuses a number already held by a sibling.

### Patch Changes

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
  - @mj-biz-apps/orders-core-entities-server@5.17.0
  - @mj-biz-apps/orders-entities@5.17.0
  - @mj-biz-apps/orders-actions@5.17.0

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
  - @mj-biz-apps/orders-core-entities-server@5.16.0
  - @mj-biz-apps/orders-actions@5.16.0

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

### Patch Changes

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
  - @mj-biz-apps/orders-core-entities-server@5.15.0
  - @mj-biz-apps/orders-entities@5.15.0
  - @mj-biz-apps/orders-actions@5.15.0

## 5.14.0

### Minor Changes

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

- Updated dependencies [bc6588e]
- Updated dependencies [2ce84d1]
- Updated dependencies [56eb169]
- Updated dependencies [e1f4e15]
- Updated dependencies [f652c6f]
- Updated dependencies [49217aa]
  - @mj-biz-apps/orders-entities@5.14.0
  - @mj-biz-apps/orders-core-entities-server@5.14.0
  - @mj-biz-apps/orders-actions@5.14.0

## 5.13.0

### Patch Changes

- Updated dependencies [92f7e68]
  - @mj-biz-apps/orders-entities@5.13.0
  - @mj-biz-apps/orders-core-entities-server@5.13.0
  - @mj-biz-apps/orders-actions@5.13.0

## 5.12.2

### Patch Changes

- Updated dependencies [24c8436]
  - @mj-biz-apps/orders-core-entities-server@5.12.2
  - @mj-biz-apps/orders-actions@5.12.2
  - @mj-biz-apps/orders-entities@5.12.2

## 5.12.1

### Patch Changes

- @mj-biz-apps/orders-actions@5.12.1
- @mj-biz-apps/orders-core-entities-server@5.12.1
- @mj-biz-apps/orders-entities@5.12.1

## 5.12.0

### Minor Changes

- b8b2131: Fix PaymentLines query to use vwPaymentLines view with user permissions, expose \_mj**Latitude / \_mj**Longitude in GraphQL schema, and forward-heal Event Products IS-A parent fields.
- ecbfe69: Support prospective subtype resolution with SubtypeSelector and EnsureISAChild for OrderLine extension entities.

### Patch Changes

- Updated dependencies [b8b2131]
- Updated dependencies [e9bf1f9]
- Updated dependencies [888983a]
- Updated dependencies [ecbfe69]
- Updated dependencies [9b63bf1]
  - @mj-biz-apps/orders-entities@5.12.0
  - @mj-biz-apps/orders-core-entities-server@5.12.0
  - @mj-biz-apps/orders-actions@5.12.0

## 5.11.0

### Patch Changes

- Updated dependencies [a6ad8c5]
  - @mj-biz-apps/orders-entities@5.11.0
  - @mj-biz-apps/orders-core-entities-server@5.11.0
  - @mj-biz-apps/orders-actions@5.11.0

## 5.10.0

### Patch Changes

- Updated dependencies [76b3d3e]
  - @mj-biz-apps/orders-entities@5.10.0
  - @mj-biz-apps/orders-core-entities-server@5.10.0
  - @mj-biz-apps/orders-actions@5.10.0

## 5.9.0

### Patch Changes

- Updated dependencies [e121d98]
  - @mj-biz-apps/orders-entities@5.9.0
  - @mj-biz-apps/orders-core-entities-server@5.9.0
  - @mj-biz-apps/orders-actions@5.9.0

## 5.8.0

### Patch Changes

- Updated dependencies [2981938]
  - @mj-biz-apps/orders-entities@5.8.0
  - @mj-biz-apps/orders-core-entities-server@5.8.0
  - @mj-biz-apps/orders-actions@5.8.0

## 5.7.0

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
  - @mj-biz-apps/orders-actions@5.7.0
  - @mj-biz-apps/orders-core-entities-server@5.7.0
  - @mj-biz-apps/orders-entities@5.7.0

## 5.6.0

### Patch Changes

- Updated dependencies [e48bc43]
  - @mj-biz-apps/orders-core-entities-server@5.6.0
  - @mj-biz-apps/orders-actions@5.6.0
  - @mj-biz-apps/orders-entities@5.6.0

## 5.5.0

### Patch Changes

- Updated dependencies [24f8625]
  - @mj-biz-apps/orders-entities@5.5.0
  - @mj-biz-apps/orders-core-entities-server@5.5.0
  - @mj-biz-apps/orders-actions@5.5.0

## 5.4.0

### Patch Changes

- Updated dependencies [d29cc6c]
  - @mj-biz-apps/orders-entities@5.4.0
  - @mj-biz-apps/orders-core-entities-server@5.4.0
  - @mj-biz-apps/orders-actions@5.4.0

## 5.3.0

### Patch Changes

- Updated dependencies [4fcc102]
- Updated dependencies [406bcaa]
  - @mj-biz-apps/orders-entities@5.3.0
  - @mj-biz-apps/orders-core-entities-server@5.3.0
  - @mj-biz-apps/orders-actions@5.3.0

## 5.2.1

### Patch Changes

- @mj-biz-apps/orders-actions@5.2.1
- @mj-biz-apps/orders-core-entities-server@5.2.1
- @mj-biz-apps/orders-entities@5.2.1

## 5.2.0

### Minor Changes

- 2daf9b9: Fold inspected CodeGen output into a new migration so CRUD procedures and EntityField rows match columns added by later V migrations (PricingDriverClass, ProductType.Configuration, and related). A clean install was failing mj sync push of product-types on a stale spCreateProductType signature.
- 44944fd: Add the entitlement read contract: `Orders.CheckEntitlement` and `Orders.ListEntitlements` evaluate in-force access (status + window + subscription access-through) instead of polling `EntitlementGrant.Status`. Cancel now revokes standing grants when access-through has already passed.
- d0e5450: Scope CodeGen heal EXECs with authored excludeSchemas plus `@IncludedSchemaNames` for the Orders schema, instead of photographing sibling Open Apps. Strip Common Activity Types field inserts and the unscoped field-from-schema heal that broke from-scratch migrate.

### Patch Changes

- 8e42a02: Split the release into a version step and a publish step, so neither writes to a protected branch.

  `version.yml` (new, on `next`) turns pending changesets into a reviewable "Version Packages" PR —
  bumps, CHANGELOGs, the mj-app.json version and range, and a refreshed lockfile.
  `release-readiness.yml` (new) gates the version PR and any PR to `main`. `publish.yml` keeps only
  the publish half and refuses to run while changesets are pending.

  Ported from bizapps-accounting, where the old flow published 0.2.0 to npm and then failed to write
  the version bump back: `ci/commit_push.mjs` pushes straight to `main`, the `main-next-protect`
  ruleset requires a pull request, and `github-actions[bot]` cannot be granted a bypass. This repo
  carries the identical ruleset and would fail the same way on its first release.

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
- Updated dependencies [e21ad46]
- Updated dependencies [07e0b10]
- Updated dependencies [844f85d]
- Updated dependencies [c490929]
- Updated dependencies [d8d94c7]
- Updated dependencies [ce76550]
- Updated dependencies [cf88598]
- Updated dependencies [f426462]
- Updated dependencies [c724132]
- Updated dependencies [2daf9b9]
- Updated dependencies [94af4e5]
- Updated dependencies [44944fd]
- Updated dependencies [d0e5450]
- Updated dependencies [8ad33a8]
- Updated dependencies [6367347]
  - @mj-biz-apps/orders-core-entities-server@5.2.0
  - @mj-biz-apps/orders-entities@5.2.0
  - @mj-biz-apps/orders-actions@5.2.0

## 5.1.0

### Minor Changes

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

- c094b64: Enforce the order lifecycle: guard illegal status transitions in `OrderEntityServer.Save`

  `CK_OrderHeader_Status` enforced the legal SET of statuses and nothing enforced the legal MOVES.
  `Fulfilled → Draft` saved. `Voided → Confirmed` saved — a voided order could come back to life,
  keep the journal entries its reversal had already unwound, and be shipped, with every row valid and
  the constraint satisfied.

  New `OrderStatusBehavior` owns the transition table and the predicates six modules previously spelled
  out as ad-hoc string sets that had drifted apart (one of them guarded against `Cancelled`/`Canceled`,
  which are not legal order statuses at all). The guard runs in `Save`, the one path every write goes
  through, and refuses with a reason rather than a bare `false`.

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

- 5b379d1: Move the invoice, payment-intent and document-send actions into the server package

  They lived in `orders-actions` but depend on server-side entity behaviour, so the order → journal
  entry path could not be reached end to end from a running instance. Relocating them alongside the
  code they call makes that path reachable; the action bodies are unchanged.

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

- Updated dependencies [933075e]
- Updated dependencies [319f76e]
- Updated dependencies [c094b64]
- Updated dependencies [b32c32a]
- Updated dependencies [c094b64]
- Updated dependencies [4cbd90e]
- Updated dependencies [fad54cb]
- Updated dependencies [1d23637]
- Updated dependencies [e468e73]
- Updated dependencies [5b379d1]
- Updated dependencies [a09b96c]
- Updated dependencies [be5005a]
- Updated dependencies [0ff52d7]
- Updated dependencies [5b379d1]
- Updated dependencies [0db0276]
- Updated dependencies [79bb2b3]
- Updated dependencies [5b379d1]
- Updated dependencies [25c6b24]
- Updated dependencies [7d04b06]
- Updated dependencies [797303e]
- Updated dependencies [be5bcde]
- Updated dependencies [65ebe2c]
- Updated dependencies [c094b64]
- Updated dependencies [54b33f0]
- Updated dependencies [f4df491]
- Updated dependencies [f59a6fb]
- Updated dependencies [78ae16a]
- Updated dependencies [c094b64]
- Updated dependencies [f4cce15]
- Updated dependencies [3c2b404]
- Updated dependencies [6e50c38]
- Updated dependencies [6e6ec69]
- Updated dependencies [49d9ef3]
- Updated dependencies [6e8eba0]
- Updated dependencies [65b60a9]
- Updated dependencies [389a381]
- Updated dependencies [b6031e2]
- Updated dependencies [c094b64]
- Updated dependencies [75b331e]
- Updated dependencies [72e0e8e]
  - @mj-biz-apps/orders-entities@5.1.0
  - @mj-biz-apps/orders-core-entities-server@5.1.0
  - @mj-biz-apps/orders-actions@5.1.0
