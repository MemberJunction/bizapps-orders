# Standing Orders

Standing Orders automate fulfillment of **new editions of physical product series** (books, reference manuals, standards, periodic publications) whenever a successor product becomes active along `Product.SuccessorProductID` + `Product.EditionNumber`.

Unlike Subscriptions (which bill on a calendar cadence for ongoing access), Standing Orders trigger **only when a new physical edition is published** and guarantee via database uniqueness that **no customer ever receives the same edition twice**.

---

## 1. Data Model (`Product.EditionNumber` + 3 Tables)

Migrations: [`migrations/V202612311400__v7.3.x__Standing_Orders.sql`](../migrations/V202612311400__v7.3.x__Standing_Orders.sql) and PostgreSQL counterpart [`migrations-pg/V202612311400__v7.3.x__Standing_Orders.pg.sql`](../migrations-pg/V202612311400__v7.3.x__Standing_Orders.pg.sql).

```mermaid
erDiagram
    Product ||--o| Product : "SuccessorProductID (EditionNumber++)"
    StandingOrder ||--o{ StandingOrderLine : "StandingOrderID"
    StandingOrderLine ||--o{ StandingOrderFulfillment : "StandingOrderLineID"
    Product ||--o{ StandingOrderLine : "TrackedProductID"
    Product ||--o{ StandingOrderFulfillment : "FulfilledProductID"
    OrderHeader ||--o{ StandingOrderFulfillment : "OrderHeaderID"
    OrderLine ||--o{ StandingOrderFulfillment : "OrderLineID"
    CustomerPaymentMethod ||--o{ StandingOrder : "CustomerPaymentMethodID"
    PaymentTermsType ||--o{ StandingOrder : "PaymentTermsTypeID"
```

- **`Product.EditionNumber`:** Positive integer validated on save (`ValidateProductEditionChain`) to be strictly increasing along `SuccessorProductID`, disallowing cycles, capping walks at 200 hops, and refusing `EditionNumber` on subscription products (`SubscriptionTypeID IS NOT NULL`).
- **`StandingOrder`:** Customer enrollment header (`CompanyID`, payer, `ShipToAddressID`, mutually exclusive payment mode, `MaxEditions`, `Status` `Active|Paused|Ended`, `PauseReason`, `PauseSource`, `PausedAt`, `PausedByUserID`, `StartDate`, `EndDate`, `OwnerUserID`, `SalesRepUserID`, `LastRunAt`).
- **`StandingOrderLine`:** One tracked product series (`TrackedProductID`, `Quantity`, `MaxUnitPrice`, `IncludeCurrentEdition`, plus nullable override columns `Status`, `PauseReason`, `PauseSource`, `PausedAt`, `PausedByUserID`, `StartDate`, `EndDate`, `MaxEditions`).
- **`StandingOrderFulfillment`:** One row per `(StandingOrderLineID, FulfilledProductID)` with `Status` (`Ordered|Held|Skipped|Cancelled`), `HoldReason`, `SkipReason`, `OrderHeaderID`, `OrderLineID`. Enforced by **`UQ_StandingOrderFulfillment_Line_Product (StandingOrderLineID, FulfilledProductID)`** inside the order-creation transaction so concurrent or repeated runs can never send the same edition twice.

---

## 2. Three Mutually Exclusive Payment Modes

Enforced at both the database (`CK_StandingOrder_PaymentMode`) and server (`ValidateStandingOrderPaymentMode`):

| Mode | Fields Set | Order Confirmation Behavior |
|---|---|---|
| **Free Order** | `IsFreeOrder = 1`, `FreeOrderReason` non-empty, `CustomerPaymentMethodID = NULL`, `PaymentTermsTypeID = NULL` | Places a confirmed free order with engine pricing + 100% giveaway discount (`DiscountPct = 1`, `$0` AR, zero `PaymentHeader` rows). |
| **Saved Card / ACH** | `IsFreeOrder = 0`, `CustomerPaymentMethodID` set, `PaymentTermsTypeID = NULL` | Charges the customer's active `CustomerPaymentMethod` via `OpenPaymentIntent` (reusing the payment-method vault rather than cloning `PaymentHeader` rows). Confirms automatically on charge capture. |
| **Invoice Terms (Net-30)** | `IsFreeOrder = 0`, `CustomerPaymentMethodID = NULL`, `PaymentTermsTypeID` set | Confirms immediately with open receivable due per `PaymentTermsType` and zero `PaymentHeader` rows. |

---

## 3. Header vs. Line Override Precedence (`StandingOrderBehavior.EffectiveLine`)

1. **Header gates everything:** If `StandingOrder.Status` is `Paused` or `Ended`, NO line runs — even if `line.Status = 'Active'`.
2. **Line status override:** When header is `Active`, each line resolves `line.Status ?? 'Active'`. Pausing or ending one line skips only that series.
3. **Date narrowing:** `EffStart = max(header.StartDate, line.StartDate ?? header.StartDate)`, `EffEnd = min(header.EndDate, line.EndDate)`. Lines may narrow the header window, never widen it (`ValidateLineDateNarrowing`).
4. **`MaxEditions` override:** `line.MaxEditions ?? header.MaxEditions` (counted per line as `Status = 'Ordered'` fulfillments).
5. **Independent pause audit:** Pausing the header leaves each line's own `Status` untouched so resuming the header preserves line-level pauses.
6. **Auto-end:** When `header.EndDate` passes or every line is effectively ended/exhausted, the runner auto-transitions the header to `Ended`.

---

## 4. Edition Qualification, Grouping, Holds & `Task Links`

- **Walk & qualification (`StandingOrderBehavior.QualifyingEditions`):**
  - Walks `SuccessorProductID` starting from `TrackedProductID` (included iff `IncludeCurrentEdition = true`).
  - Skips `Draft`, `Discontinued`, and `EOL` editions while **continuing to walk past them** to active successors.
  - Evaluates `AvailableFrom <= asOf <= AvailableTo` and intentionally ignores `IsSellableNew` (standing orders fulfill editions restricted to existing enrollees).
  - **Newest-only:** Selects the single highest `EditionNumber` qualifying edition and permanently records any older qualifying editions as `Status = 'Skipped', SkipReason = 'SupersededByNewerEdition'`.
- **Combined orders:** Qualifying lines are grouped by `(CompanyID, BillTo, ShipToAddressID, PaymentMode, CustomerPaymentMethodID | PaymentTermsTypeID)` so a customer receiving two new editions on the same run gets one combined `OrderHeader` (and one shipping box).
- **Price cap hold:** If an edition's priced unit price exceeds `line.MaxUnitPrice`, ONLY that line is dropped (`StandingOrderFulfillment.Status = 'Held', HoldReason = 'PriceCapExceeded'`) while sibling lines in the same group still ship cleanly.
- **Declined card / payment failure hold:** The draft `OrderHeader` stays `Draft` (cannot enter `Orders.GetFulfillmentQueue`), the `StandingOrder` pauses with `PauseSource = 'PaymentFailure'`, fulfillments are marked `Held`, and an **`ORDERS_STANDING_ORDER_REVIEW`** Task is raised and linked via **`Task Links`** to the `StandingOrder`, the Draft `OrderHeader`, and each held `StandingOrderFulfillment`.

---

## 5. Operations, Schedule & CRM Signal Hook

- **`Orders.RunStandingOrders`:** Evaluates eligible standing orders, honors `StandingOrderRunIntervalDays` (default `7` days; set to `14` for biweekly cadence via weekly cron, evaluated per standing order), and supports `Preview: true` (writes nothing). Supplying explicit `StandingOrderIDs` bypasses the interval gate for targeted manual runs. The scheduled job ships **`Status: Disabled`** and **`Preview: true`**.
- **`Orders.ResolveStandingOrderHold`:** Resolves held fulfillments (`Action: 'Retry' | 'Skip' | 'Cancel'`). `Skip` records `ManualSkip` so the edition never re-fires; `Retry` re-attempts placement, synchronizes payment-mode changes (`Free`, `InvoiceTerms`, or `SavedCard`) on single-mode Drafts (refusing combined Drafts whose parent standing orders now have conflicting payment modes), and completes capture recovery when a `Succeeded` `PaymentIntent` already exists.
  - **Operator recovery for `PaymentOutcomeUnknown`:**
    1. **In-flight ACH/bank settlement (`[PendingPaymentIntent:<id>]`):** Once the bank returns/fails the intent and its `PaymentIntent.Status` updates to `Failed`, `Retry` automatically recognizes the known decline and allows a fresh charge (optionally with `NewCustomerPaymentMethodID`).
    2. **Gateway timeout / unrecorded attempt (`[UnrecordedGatewayAttempt:<key>]`):** `Retry`, `Skip`, and `Cancel` are all refused until an operator checks the payment gateway portal:
       - If **no charge exists** at the gateway, check **Confirmed no gateway charge exists** (passing `ConfirmNoExistingCharge: true` and `OperatorConfirmationNote`) and click **Retry** to re-charge/place, or **Skip** / **Cancel** to void the Draft order (never deleted, preserving the audit trail).
       - If **a charge did succeed** at the gateway (after a timeout where no local `PaymentIntent` row was created — note that gateway webhooks ignore unknown intents), a developer or administrator with `PaymentIntent` create access (`cdp_Developer` / `cdp_Integration` role) records the settled `MJ_BizApps_Orders: Payment Intents` row with `PaymentProviderID`, `ProviderIntentID`, `Amount`, `Status = 'Succeeded'`, and `OrderHeaderID`, then clicks **Retry** — the operation detects the `Succeeded` intent and runs idempotent capture-only recovery without charging the customer again.
- **`Orders.PauseStandingOrdersForSignal`:** Idempotent CRM signal hook (`SignalID` dedup) allowing external account-health or churn events to pause matching standing orders with `PauseSource = 'CRMSignal'`.

---

## 6. UI Surface & Verification

- **`BizAppsStandingOrderFormComponent`** (`packages/Angular/src/lib/custom/StandingOrder/standing-order-form.component.ts`): Mutually exclusive 3-mode payment selector, line overrides table, and inline **Held Fulfillments** lane invoking `OrdersResolveStandingOrderHoldOperation` directly (zero data-access service layer).

> **Conceptual UI Illustration** *(rendered design mockup illustrating the Standing Order form and inline holds lane; live Explorer captures are tracked as follow-up work once seeded Explorer demo data includes Shipping & Standing Order fixtures)*:

![Standing Order Form — Conceptual Illustration](images/omnibus/standing-order-form.png)

- **Unit tests:** `packages/CoreEntitiesServer/src/__tests__/StandingOrders.test.ts` & `packages/Angular/src/__tests__/shipping-and-standing-orders-ui.test.ts`.
- **Integration checks:** `packages/IntegrationTests/src/checks/standing-orders.checks.ts` (`SO1`–`SO9`).
