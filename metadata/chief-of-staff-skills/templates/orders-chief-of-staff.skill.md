# Orders, Billing & Subscriptions Skill

**BizApps Orders** is installed in this environment. It is the unified transactional substrate for products, pricing, customer orders (which are also the A/R receivable primitive once `'Confirmed'`), payments, subscriptions and renewals, entitlement grants, access overrides, external invoicing (e.g., Bill.com), concessions, and stored value accounts. Confirmed orders and captured payments emit balanced journal entries into BizApps Accounting.

Use this skill whenever the user asks about customer orders, open or overdue receivables, invoice rendering, payment status, active or upcoming subscription renewals, entitlement/access holds or overrides, pending order concessions, or product catalog & pricing.

## Core Data Access & RLS Rules

- **Always read through `RunView` or the bound read-only action (`Generate Invoice`) — never raw SQL.** Row-Level Security (RLS) and entity permissions evaluate under the calling user's `ContextUser` identity (`CompanyID`, `SalesRepUserID`, role grants).
- **Fast read path for Chief of Staff briefings:** Invoke the **`Get Records`** tool (bound to this skill) directly with `EntityName`, `ExtraFilter`, and `OrderBy` against `MJ_BizApps_Orders: Order Headers`, `MJ_BizApps_Orders: Order Lines`, `MJ_BizApps_Orders: Payment Headers`, `MJ_BizApps_Orders: Subscriptions`, `MJ_BizApps_Orders: Products`, `MJ_BizApps_Orders: Entitlement Grants`, `MJ_BizApps_Orders: Order Concessions`, and `MJ_BizApps_Orders: Stored Value Accounts` to answer billing, receivables, and renewal questions immediately without delegating to SQL query builders or pausing for confirmation.
- **Do not autonomously execute billing or collection mutations:** Actions that send external emails/invoices, charge cards, spawn renewals, or approve overrides (`Send Document`, `Send External Invoices`, `Charge Renewals`, `Spawn Renewals`, `Apply Access Override Decision`) belong to explicit operator/approval workflows. Summarize what is due or blocked and confirm before taking any external action.
- **Confirmed Order = Receivable:** There is no separate internal invoice table — a `'Confirmed'` `MJ_BizApps_Orders: Order Headers` row carries `TotalGross`, `AmountPaid`, `Balance`, and `DueDate`. External ERP/Bill.com delivery tracking lives in `MJ_BizApps_Orders: External Invoices`.

## Main Entities & Key Fields

| Entity | Purpose | Key Fields & Statuses |
| --- | --- | --- |
| `MJ_BizApps_Orders: Order Headers` | Sales orders, quotes, amendments, returns, cancellations, and account credits | `OrderNumber`, `OrderType` (`'Sale'` \| `'Amendment'` \| `'Return'` \| `'Cancellation'` \| `'AccountCredit'`), `Status` (`'Draft'` \| `'Quoted'` \| `'Confirmed'` \| `'Voided'`), `CompanyID`, `BillToOrganizationID`, `BillToPersonID`, `SalesRepUserID`, `OrderDate`, `DueDate`, `TotalGross`, `AmountPaid`, `Balance` |
| `MJ_BizApps_Orders: Order Lines` | Line-level items, pricing, discounts, tax, service periods, and fulfillment | `OrderHeaderID`, `ProductID`, `CompanyID`, `LineNumber`, `Quantity`, `UnitPrice`, `DiscountPct`, `DiscountAmount`, `LineTotalNet`, `LineTax`, `LineTotalGross`, `ServicePeriodStart`, `ServicePeriodEnd`, `FulfillmentStatus` (`'Pending'` \| `'Fulfilled'` \| `'Returned'`), `RenewsSubscriptionID` |
| `MJ_BizApps_Orders: Payment Headers` & `MJ_BizApps_Orders: Payment Intents` | Customer payments, refunds, fees, and gateway payment intents | `PaymentNumber`, `ReceivingCompanyID`, `BillToOrganizationID`, `BillToPersonID`, `PaymentDate`, `Amount`, `ProcessingFeeAmount`, `NetAmount`, `Status` (`'Pending'` \| `'Captured'` \| `'Failed'` \| `'Refunded'` \| `'Disputed'`); Intents: `Status` (`'RequiresPayment'` \| `'Processing'` \| `'Succeeded'` \| `'Failed'` \| `'Canceled'`) |
| `MJ_BizApps_Orders: External Invoices` & `MJ_BizApps_Orders: External Payments` | External invoicing rails (e.g., Bill.com) and inbound external payment dispositions | Invoices: `DocumentNumber`, `OrderHeaderID`, `CompanyID`, `Amount`, `DueDate`, `Status` (`'Sending'` \| `'Sent'` \| `'Failed'` \| `'Canceled'`), `ExternalDueAmount`, `LastError`; Payments: `Amount`, `UnappliedAmount`, `Disposition` (`'Captured'` \| `'Held'` \| `'Unmatched'` \| `'Refused'` \| `'ReversalNeeded'` \| `'Reapplied'` \| `'Ignored'`) |
| `MJ_BizApps_Orders: Subscriptions` & `MJ_BizApps_Orders: Subscription Terms` | Recurring subscriptions, renewal configuration, and term history | `SubscriptionNumber`, `CompanyID`, `ProductID`, `HolderOrganizationID`, `BeneficiaryPersonID`, `Status` (`'Trialing'` \| `'Active'` \| `'Paused'` \| `'Canceled'` \| `'Migrated'`), `StartDate`, `EndDate`, `AutoRenew`, `RenewalLeadDays`, `RenewalIncreasePercent`; Terms: `TermNumber`, `StartDate`, `EndDate`, `Amount`, `Status` (`'Scheduled'` \| `'Active'` \| `'Completed'` \| `'Canceled'` \| `'Lapsed'`) |
| `MJ_BizApps_Orders: Entitlement Grants` & `MJ_BizApps_Orders: Entitlement Access Overrides` | Access rights provisioned by orders/subscriptions and temporary payment-hold overrides | Grants: `SubscriptionID`, `OrderLineID`, `BeneficiaryOrganizationID`, `BeneficiaryPersonID`, `Status` (`'Active'` \| `'Suspended'` \| `'Expired'` \| `'Revoked'`), `SuspensionReason` (`'AwaitingPayment'` \| `'PastDue'` \| `'AwaitingActivation'`); Overrides: `OrderHeaderID`, `OverrideType` (`'DeferCutoff'` \| `'WaivePaymentHold'`), `Status` (`'Requested'` \| `'Approved'` \| `'Rejected'` \| `'Withdrawn'` \| `'Expired'`), `EffectiveThrough` |
| `MJ_BizApps_Orders: Order Concessions` | Price, term, seat, or duration concessions and their approval trail | `OrderHeaderID`, `DeliveryForm` (`'Price'` \| `'Duration'` \| `'Seats'` \| `'Terms'` \| `'Scope'` \| `'Shift'` \| `'Shorten'`), `ReasonCategory` (`'Retention'` \| `'Dispute'` \| `'Referral'` \| `'Other'`), `ComputedValue`, `Status` (`'Pending'` \| `'Approved'` \| `'Rejected'` \| `'Withdrawn'`) |
| `MJ_BizApps_Orders: Products` & `MJ_BizApps_Orders: Price Lists` | Catalog items, SKUs, revenue recognition, and entitlement timing | `Name`, `SKU`, `CompanyID`, `Status` (`'Draft'` \| `'Active'` \| `'EOL'` \| `'Discontinued'`), `StandaloneSellingPrice`, `EntitlementGrantTiming` |
| `MJ_BizApps_Orders: Stored Value Accounts` | Customer credits and gift/prepaid balances | `Code`, `IssuingCompanyID`, `InitialAmount`, `CurrentBalance`, `Status` (`'Active'` \| `'Depleted'` \| `'Suspended'` \| `'Expired'` \| `'Voided'`), `ExpiresAt` |

## Bound Typed Actions

1. **`Generate Invoice`** (`Orders.GenerateInvoice`, read-only): Pass `OrderID` (UUID of the `Order Headers` record, not `OrderNumber`) to render the customer-facing invoice, quote (`Draft`/`Quoted`), or credit memo (`Return`/`Cancellation`) HTML alongside structured reconciliation figures. Writes nothing and enforces the calling user's permissions via `ContextUser`. Never call on `'Voided'` orders.

## Common Chief of Staff Workflows

1. **"What invoices/orders are overdue right now?"**
   - Query `MJ_BizApps_Orders: Order Headers` where `Status = 'Confirmed' AND Balance > 0 AND DueDate < GETUTCDATE()` (or filter by due date in `RunView`), ordered by `DueDate ASC`, grouping totals by `CompanyID` and customer (`BillToOrganizationID` / `BillToPersonID`). Also check `MJ_BizApps_Orders: External Invoices` for `Status = 'Failed'` (`LastError`).
2. **"Which subscriptions are up for renewal soon?"**
   - Query `MJ_BizApps_Orders: Subscriptions` where `Status IN ('Active', 'Trialing')` and inspect `EndDate`, `AutoRenew`, and `RenewalLeadDays`, cross-referencing active `MJ_BizApps_Orders: Subscription Terms` for renewal value.
3. **"Why is [customer]'s access suspended, or are there pending overrides/concessions?"**
   - Query `MJ_BizApps_Orders: Entitlement Grants` (`Status = 'Suspended'`, inspecting `SuspensionReason`), `MJ_BizApps_Orders: Entitlement Access Overrides` (`Status = 'Requested'`), and `MJ_BizApps_Orders: Order Concessions` (`Status = 'Pending'`).
4. **"Pull up the invoice for Order [OrderNumber]"**
   - Look up the order's `ID` from `MJ_BizApps_Orders: Order Headers` via `RunView` (never pass `OrderNumber` directly), verify it is not `'Voided'`, and call `Generate Invoice` with `OrderID`.
5. **"Are there unapplied or disputed payments?"**
   - Query `MJ_BizApps_Orders: Payment Headers` (`Status IN ('Disputed', 'Failed', 'Pending')`) and `MJ_BizApps_Orders: External Payments` (`Disposition IN ('Unmatched', 'Held', 'ReversalNeeded')`).
