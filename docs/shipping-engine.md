# Shipping Engine

BizApps Orders includes a **carrier-agnostic, multi-company shipping engine** covering label purchase, multi-box package planning, packing slips, weekly batch throttling, inbound carrier webhooks, tracking polls, and automatic order-line fulfillment on carrier pickup.

> **Accounting invariant (D15):** Shipping is strictly operational and **NEVER books journal entries**. `OrderShipment.CarrierChargeAmount` is informational only — carrier freight invoices belong in AP/GL, not on customer order booking.

---

## 1. Architecture & Data Model (6 Tables + Widened `OutboundEvent`)

Migrations: [`migrations/V202612311300__v7.3.x__Shipping_Engine.sql`](../migrations/V202612311300__v7.3.x__Shipping_Engine.sql) and PostgreSQL counterpart [`migrations-pg/V202612311300__v7.3.x__Shipping_Engine.pg.sql`](../migrations-pg/V202612311300__v7.3.x__Shipping_Engine.pg.sql).

```mermaid
erDiagram
    ShippingProvider ||--o{ ShippingProviderAccount : "ShippingProviderID"
    ShippingProviderAccount ||--o{ OrderShipment : "ShippingProviderAccountID"
    OrderHeader ||--o{ OrderShipment : "OrderHeaderID"
    OrderShipment ||--o{ OrderShipmentLine : "OrderShipmentID"
    OrderLine ||--o{ OrderShipmentLine : "OrderLineID"
    OrderShipment ||--o{ OrderShipmentEvent : "OrderShipmentID"
    ShipmentEventType ||--o{ OrderShipmentEvent : "ShipmentEventTypeID"
    OrderShipment ||--o{ OutboundEvent : "OrderShipmentID"
```

| Table | Purpose |
|---|---|
| `ShippingProvider` | Carrier driver catalog shipped OOTB (`FedEx`, `UPS`, `USPS`, `DHLExpress`, `EasyPost`, `Manual`). Links to its `MJ: Credential Types` row (`CredentialTypeID`, NULL for `Manual`), tracking URL template, and capability flags. Cached in `OrdersEngine.Instance.ShippingProviders`. |
| `ShippingProviderAccount` | A company's configured carrier account (`ShippingProviderID`, `CompanyID`, `CredentialID` FK to `__mj.Credential`, `CarrierAccountNumber`, `IsLiveMode`, `Status`, `Priority`, `StartsAt`, `EndsAt`, `IsDefault`, `WeeklyLabelLimit`, `ShipFromAddressID`, `DefaultServiceLevel`, `LabelFormat`, `ConfigJSON`). Cached in `OrdersEngine.Instance.ShippingProviderAccounts`. |
| `OrderShipment` | One physical box/parcel for an `OrderHeader`. Holds `ShippingProviderAccountID`, actual `CarrierCode`, `PackageSequence`, `Status`, `TrackingNumber`, `MasterTrackingNumber`, `CarrierShipmentRef`, `IdempotencyKey` (unique), `LabelFormat`, `LabelFileID`, `PackingSlipFileID`, `CarrierChargeAmount`, `CarrierAcceptedAt`, `DeliveredAt`, `LastErrorCode`, `LastError`. |
| `OrderShipmentLine` | Junction mapping `OrderShipment` ↔ `OrderLine` with `Quantity` (supports multi-box partial splits of a single `OrderLine`). |
| `ShipmentEventType` | Canonical tracking event vocabulary (`LabelCreated`, `DroppedOff`, `InTransit`, `OutForDelivery`, `Delivered`, `Exception`, `Cancelled`, `Returned`) with monotonic `Sequence` and `ResultingStatus`. Cached in `OrdersEngine.Instance.ShipmentEventTypes`. |
| `OrderShipmentEvent` | Append-only carrier tracking history with unique `(OrderShipmentID, CarrierEventKey)` deduplication across webhooks, polls, and manual entries. |

`OutboundEvent` is widened with nullable `OrderShipmentID` and event type `'ShipmentStatusChanged'` (see [`outbound-events.md`](outbound-events.md)).

---

## 2. Credentials & Security (`MJ: Credentials`)

**Zero secrets are ever stored in `ShippingProviderAccount.ConfigJSON` or `OrdersEngine`.**

1. **5 `MJ: Credential Types`** ship in [`metadata/credential-types/.shipping-credential-types.json`](../metadata/credential-types/.shipping-credential-types.json) with JSON Schema validation:
   - `FedEx API` (`clientId`, `clientSecret`, optional `childKey`/`childSecret`, `environment`, `webhookSecurityToken`)
   - `UPS API` (`clientId`, `clientSecret`, `environment`, `trackAlertCredential`)
   - `USPS API` (`consumerKey`, `consumerSecret`, `crid`, `mid`, `manifestMid`, `accountType`, `accountNumber`, `environment`)
   - `DHL Express API` (`apiKey`, `apiSecret`, `trackingApiKey`, `environment`)
   - `EasyPost API` (`apiKey`, `environment`, `webhookSecret`)
2. **`ConfigJSON` guard:** `ShippingProviderAccountEntityServer.Save` rejects any key matching secret/token/password/apiKey patterns via `FindSecretKeyInConfigJSON`.
3. **Runtime resolution (`ShippingProviderResolver`):**
   - Elevates via `IntegrationSystemUser(user)` to call `CredentialEngine.Instance.GetCredential(...)` (writing a standard MJ credential audit trail).
   - Enforces credential expiration (`CredentialExpiredError` → `ErrorCode = 'CredentialExpired'`).
   - Enforces strict environment parity (`EnvironmentMismatchReason`): `IsLiveMode = true` requires `environment === 'production'`; `IsLiveMode = false` requires `environment === 'sandbox'`.
   - Caches OAuth / Payment Auth tokens in process memory only (60-second early expiry), never persisted to disk or database.

---

## 3. All 6 `BaseShippingProvider` Drivers

| Code | Class | Auth | Label API | Cancel / Void | Tracking | Webhooks | Address Validation |
|---|---|---|---|---|---|---|---|
| `FedEx` | `FedExShippingProvider` | OAuth2 (`client_credentials` / `csp_credentials`) | `POST /ship/v1/shipments` | `PUT /ship/v1/shipments/cancel` | `POST /track/v1/trackingnumbers` + `LookupByReference` | HMAC-SHA256 (`x-fedex-signature`) | `POST /address/v1/addresses/resolve` |
| `UPS` | `UPSShippingProvider` | OAuth2 Basic Auth | `POST /api/shipments/v2403/ship` | `DELETE /api/shipments/v2403/void/cancel/{id}` | `GET /api/track/v1/details/{tn}` | Track Alert shared credential + optional `WebhookAllowedIPs` + **`RequiresPollConfirmation: true`** | `POST /api/addressvalidation/v2/3` (US/PR) |
| `USPS` | `USPSShippingProvider` | OAuth2 + Payment Auth Token (`X-Payment-Authorization-Token`) | `POST /labels/v3/label` | `DELETE /labels/v3/label/{tn}` (async refund) | `GET /tracking/v3/tracking/{tn}` | Poll-only in v1 (push gated by `EnablePushWebhooks`) | `GET /addresses/v3/address` (DPV + ZIP+4) |
| `DHLExpress` | `DHLExpressShippingProvider` | Basic Auth (MyDHL) + `DHL-API-Key` (Unified Track) | `POST /shipments` | Local void (untendered not billed) or `DELETE /pickups/{id}` | `GET /track/shipments` | Poll-only | `GET /address-validate` (serviceability) |
| `EasyPost` | `EasyPostShippingProvider` | Basic Auth (`apiKey:`) | `POST /v2/shipments` + `/buy` (100+ BYO carriers; stamps real `CarrierCode`) | `POST /v2/shipments/{id}/refund` | `GET /v2/trackers` (tracks any carrier) + `LookupByReference` | HMAC-SHA256 (`x-hmac-signature`) | `POST /v2/addresses` (`verify: ['delivery']`) |
| `Manual` | `ManualShippingProvider` | None (`CredentialID = NULL`) | Requires `ManualTrackingNumber` (no label file) | Local `Voided` | Via `Orders.RecordShipmentEvent` | N/A | Pass-through |

---

## 4. Account Selection, Fulfillment Rollup, Failure & Cancellation Rules

- **Account selection (`ShippingAccountSelector`):** Filters company accounts to `Status = 'Active'` and `StartsAt <= asOf < EndsAt`, optionally restricts by `CarrierCode`, and sorts by `IsDefault DESC, Priority ASC, Name ASC`.
- **Multi-box partial fulfillment (`LinesNowFulfilled`):** A shipment's carrier pickup (`DroppedOff` / `InTransit` / `OutForDelivery` / `Delivered`) stamps `CarrierAcceptedAt`. An `OrderLine` automatically invokes `Orders.FulfillOrderLines` only once the sum of `OrderShipmentLine.Quantity` across non-cancelled shipments with `CarrierAcceptedAt != null` meets `OrderLine.Quantity`.
- **Orphan-label mitigation & Manual Review recovery (C-2):** Before calling a carrier, `OrderShipment` atomically claims a lease (`Status = 'LabelRequested'`) and stamps a deterministic `IdempotencyKey`. When a carrier call times out or returns 5xx (`LastErrorCode = 'CarrierOutcomeUnknown'`), `Orders.RetryShipmentLabels` runs `LookupByReference` first for drivers that support reference lookup (`FedEx`, `EasyPost`) to adopt any orphaned label rather than double-purchasing. For carriers without a reference-lookup API (`UPS`, `USPS`, `DHL Express`), unknown-outcome retries and cancellations are held (`LastErrorCode = 'ManualReviewRequired'`, or `Status = 'CancelRequested'` on cancel) with a linked `ORDERS_SHIPMENT_EXCEPTION` Task so an operator verifies the carrier portal first.
  - **Operator release procedure (`ConfirmNoExistingLabel`):** Once an operator checks the carrier portal and confirms no active label was created (or voids any orphaned label in the portal), they click **Verify & resolve** on the row in `orders-shipping-queue-widget`, check the confirmation box, enter an `OperatorConfirmationNote`, and choose either **Confirm & Retry Label** (`Orders.RetryShipmentLabels` with `ConfirmNoExistingLabel: true`, which records the audit attestation in `Notes`, increments `LabelAttempt`/`IdempotencyKey`, and purchases a fresh label) or **Confirm & Close Cancel** (`Orders.CancelShipment` with `ConfirmNoExistingLabel: true`, which closes the `ManualReviewRequired` or `CancelRequested` row to `Cancelled`). Bulk **Retry failed** always excludes `ManualReviewRequired` and `CancelRequested` rows.
- **Weekly batch throttle:** `Orders.CreateShipmentLabels` enforces `ShippingProviderAccount.WeeklyLabelLimit` (or fallback `ShippingWeeklyLabelLimit` application setting) over the current UTC ISO week (Monday 00:00 UTC), fails closed if the usage count cannot be read, and returns excess shipments in `Throttled[]` without calling the carrier.
- **Pre-ship cancel & `AlreadyTendered`:** `Orders.CancelShipment` voids untendered labels and marks `OrderShipment.Status = 'Cancelled'` (leaving `OrderLine` Pending). If the carrier returns `AlreadyTendered`, the shipment is NOT voided and an **`ORDERS_SHIPMENT_EXCEPTION`** Task is raised and linked to both `OrderShipment` and `OrderHeader` via **`Task Links`**.
- **Packing slip gift notes (`RenderPackingSlipTemplate` & `ResolveEffectiveGiftNote`):** `Orders.GetShipmentDocuments` loads `GiftMessage` and `GiftCardSignature` from both `OrderHeader` and each packed `OrderLine`, resolving per-line effective values via `ResolveEffectiveGiftNote(line, header)` (non-blank line override wins independently over the order-level default). The shipped `'Orders: Standard Packing Slip'` template renders the order-level gift card block (`{% if HasGiftNote %}`) and any per-line gift note override (`{% if line.HasLineGiftOverride %}`), with strict HTML escaping and single-pass substitution on every interpolated value.

---

## 5. Inbound Webhooks & Remote Operations

- **Webhook endpoint (`ShippingWebhookExtension`):** `POST /webhooks/orders/shipping/:shippingProviderAccountId` (raw body parser). Verifies HMAC / shared credential BEFORE reading or writing any `OrderShipment` row; returns `401` on invalid signatures, `200` idempotently on duplicate `CarrierEventKey`.
- **Remote Operations:**
  - `Orders.PlanShipments` — create/update box splits on a confirmed order
  - `Orders.CreateShipmentLabels` — batch label purchase with weekly throttle & preview mode
  - `Orders.GetShipmentDocuments` — retrieve/generate combined label & packing slip artifacts
  - `Orders.CancelShipment` — void untendered label or raise `ORDERS_SHIPMENT_EXCEPTION` Task
  - `Orders.RetryShipmentLabels` — adopt orphaned labels or retry `LabelFailed` rows
  - `Orders.RecordShipmentEvent` — manual tracking milestone entry
  - `Orders.PollShipmentTracking` — scheduled poll for active shipments (`Status: Disabled`, `Preview: true` OOTB)
  - `Orders.GetFulfillmentQueue` — extended with `OpenShipments` per order and `ShipmentSummary` (`PlannedQuantity`, `ShippedQuantity`) per line

---

## 6. UI Surfaces & Verification

All screenshots below are **100% real live MJ Explorer HiDPI captures** (`1440×900 @2x`) taken against a live MJ Explorer + MJAPI + SQL Server host running `@mj-biz-apps/orders-ng` and `@mj-biz-apps/orders-server`.

### 6.1 Out-of-the-Box Shipping Providers Catalog (`orders-shipping-setup-panel`)
Six carrier drivers (`FedEx`, `UPS`, `USPS`, `DHL Express`, `EasyPost`, `Manual`) ship pre-registered with capability badges (`Labels`, `Void`, `Webhooks`, `Address Check`), `MJ: Credential Type` links, and carrier tracking URL templates.

![Out-of-the-Box Shipping Providers Catalog](images/omnibus/shipping-provider-catalog.png)

### 6.2 Shipping Provider Account Setup (`BizAppsShippingProviderAccountFormComponent`)
Each company configures carrier accounts with a pointer to an encrypted `MJ: Credentials` row (`CredentialID`), `ShipFromAddressID`, `Priority`, effective window (`StartsAt`/`EndsAt`), `Status`, `WeeklyLabelLimit`, `DefaultServiceLevel`, `LabelFormat`, non-secret `ConfigJSON`, and `Comments`.

![Shipping Provider Account Form](images/omnibus/shipping-provider-account-form.png)

### 6.3 Multi-Account Priority & Effective Schedule Windows (`orders-shipping-setup-panel`)
`ShippingAccountSelector` evaluates `Status = Active` and `StartsAt <= asOf < EndsAt`, sorting eligible accounts by `IsDefault DESC, Priority ASC, Name ASC` to select the winning `#1` account per company/carrier while gracefully skipping expired and future-scheduled contracts.

![Multi-Account Priority & Effective Schedule Windows](images/omnibus/shipping-multi-account-priority.png)

### 6.4 Batch Label Creation, Packing Slips, Box-Split Drawer & Weekly Throttle (`orders-shipping-queue-widget`)
The L2 compiled widget mounted in **Orders → Fulfillment queue → Shipping Queue** combines multi-select batch label purchase with weekly quota enforcement, red `LabelFailed` / `ManualReviewRequired` action-required lane, Manual tracking entry, and inline multi-box splitting:

![Shipping Queue — Batch Labels, Packing Slips & Weekly Throttle](images/omnibus/shipping-queue-batch-throttle.png)

### 6.5 Multi-Box & Partial-Fulfillment Split Drawer (`orders-shipping-queue-widget`)
Operators split any `OrderLine` across multiple boxes with real-time quantity conservation validation (`Box 1 + Box 2 = Line Total`), per-box weight, and service level override before invoking `Orders.PlanShipments`.

![Shipping Queue — Multi-Box Split Drawer](images/omnibus/shipping-box-split-drawer.png)

### 6.6 Shipment Tracking Timeline & Zero Accounting JEs (`orders-shipment-tracking-timeline`)
Monotonic 5-stage milestone progress (`LabelCreated` → `DroppedOff` → `InTransit` → `OutForDelivery` → `Delivered`), explicit **Zero Accounting Journal Entries (D15)** badge, `OutboundEvent` (`ShipmentStatusChanged`) indicator, multi-box carrier-pickup fulfillment rollup, and deduplicated `OrderShipmentEvent` audit log.

![Shipment Tracking Timeline & Zero Journal Entries Badge](images/omnibus/shipping-tracking-timeline.png)

### 6.7 Carrier Exceptions, `LabelFailed`, `AlreadyTendered` & Linked Tasks (`orders-shipping-queue-widget`)
Failed labels (`AddressInvalid`), `AlreadyTendered` cancellations, and `ManualReviewRequired` rows surface in the red Action Required lane with linked **`ORDERS_SHIPMENT_EXCEPTION`** Tasks (`Task Links`), safe bulk `Retry failed` (excluding manual-review rows), and the `Verify & resolve` operator attestation panel.

![Shipping Exceptions — LabelFailed, AlreadyTendered & Linked Exception Task](images/omnibus/shipping-exceptions-label-failed.png)

### 6.8 Automated Verification
- **Unit tests:** `packages/CoreEntitiesServer/src/__tests__/ShippingEngine.test.ts` (all 6 drivers, HMAC, resolver, pure rules) & `packages/Angular/src/__tests__/shipping-and-standing-orders-ui.test.ts`.
- **Playwright UX regression suite:** `pnpm run test:ux` (`e2e/omnibus-ux.spec.mjs`) & `pnpm run screenshots:omnibus` (`scripts/capture-omnibus-screenshots.mjs`).
- **Dual-DB Integration checks (SQL Server 2022 + PostgreSQL 16):** `packages/IntegrationTests/src/checks/shipping.checks.ts` (`SH1`–`SH9`), backed by `ORD-WORLD` seeded `ShippingProviderAccount` fixtures (`Manual` & `FedExSandbox`).
- **Live sandbox harness (opt-in, never in CI):** `test-harnesses/shipping-live.mjs`.
