# BizApps Orders — Unified Inbox Notifications

## 1. Overview & Architecture

BizApps Orders integrates with MemberJunction's **Unified Inbox** through `@memberjunction/notifications` (`NotificationEngine.Instance.SendNotification`) and plugs domain-native approval summaries into [`bizapps-tasks`](https://github.com/MemberJunction/bizapps-tasks)'s `TaskApprovalNotificationCard`.

The integration follows four architectural principles:

1. **Metadata-Driven Notification Types**: Orders ships its `MJ: User Notification Types` definitions in [`metadata/notification-types/.orders-notification-types.json`](../metadata/notification-types/.orders-notification-types.json), synced via [`metadata/notification-types/.mj-sync.json`](../metadata/notification-types/.mj-sync.json). Each type declares channel defaults (`DefaultInApp`, `DefaultEmail`, `DefaultSMS`), visual identity (`Icon`, `Color`), brand-kit wrapping (`WrapInBrandKit`), expiration (`AutoExpireDays`), and Unified Inbox semantics (`DefaultPriority`, `DefaultNeedsAction`).
2. **Forward-Compatible Unified Inbox Envelope**: Both server emitters use `ExtendedSendNotificationParams` (defined in `packages/CoreEntitiesServer/src/PaymentReviewNotices.ts`), which extends `@memberjunction/notifications`'s `SendNotificationParams` with Wave 4 Unified Inbox fields (`priority`, `needsAction`, `sourceApplicationId`, `resourceEntityName`) while compiling cleanly against MJ `6.3.0-edge.4` and illuminating full Unified Inbox grouping/filtering on MJ `6.3.0-edge.10+`. Every Orders notification stamps `sourceApplicationId` with the Orders OpenApp ID (`D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501`, constant `ORDERS_APPLICATION_ID`).
3. **Best-Effort, Post-Commit Delivery**: Notifications are dispatched *after* business state has persisted. A missing notification type, misconfigured email provider, or `NotificationEngine` error is logged via `LogError` and counted/returned — it never rolls back a payment poll, concession decision, refund decision, or access override decision.
4. **Strict Separation of Responsibilities Across Apps**:
   - **Approvers and operational alert owners** are notified exclusively by `bizapps-tasks` (`Task Approval Requested` / `Task Assignment`) when Orders creates and assigns Tasks. Orders *enriches* those approval cards in the Unified Inbox via `OrdersApprovalDetailPlugin`.
   - **Requesters** receive requester-only decision outcomes via `Orders: Approval Outcome`.
   - **External payment exception reviewers** receive state-transition notices via `Payment Needs Review`.
   - **External customers** (invoices, quotes, credit memos, renewal update-card links) stay strictly on `CommunicationEngine` via `EmailDeliveryChannel`.

```mermaid
flowchart LR
    POLL["Orders.PollExternalPayments"] -->|"Newly waiting disposition"| NE["MJ NotificationEngine"]
    DEC["OrderConcession / RefundRequest / AccessOverride Decisions"] -->|"Requester-only outcome"| NE
    NE --> INBOX["MJ Unified Inbox"]

    REQ["Pending Concession / Refund / Access Override"] -->|"TaskOrchestrationService / Task Links"| TASKS["bizapps-tasks (Task Approval Requested)"]
    TASKS --> CARD["TaskApprovalNotificationCard"]
    PLUGIN["OrdersApprovalDetailPlugin (@mj-biz-apps/orders-ng)"] -.->|"ClassFactory StampClassName"| CARD
    CARD --> INBOX

    CUST["Send Document / Renewal Payment Link"] -->|"EmailDeliveryChannel"| CE["MJ CommunicationEngine (External Email)"]
```

---

## 2. Notification Types

| Type Name | Trigger | Recipients | Priority | NeedsAction | Default Channels | Card Driver | Code Location |
|---|---|---|---|---|---|---|---|
| **Payment Needs Review** | Live `Orders.PollExternalPayments` pass moves an external payment *into* a waiting disposition (`Unmatched`, `Refused`, `Reapplied`, `ReversalNeeded`) or *from one waiting disposition to another* (excluding HubSpot rail-reported `Unmatched` payments). | Governing poll scheduled job's `NotifyUserID`, falling back to its `OwnerUserID` (`PollJobRecipients`), falling back to the `UserInfo` executing the poll. | `High` | `true` | In-App, Email (`DefaultInApp: true`, `DefaultEmail: true`, `DefaultSMS: false`) | Standard Unified Inbox card (deep-links to `MJ_BizApps_Orders: External Payments` via `resourceConfiguration`) | `packages/CoreEntitiesServer/src/PaymentReviewNotices.ts`, `packages/CoreEntitiesServer/src/PollExternalPaymentsOperation.ts` |
| **Orders: Approval Outcome** | An `OrderConcession`, `RefundRequest`, or `EntitlementAccessOverride` reaches a terminal `Approved` or `Rejected` decision (either directly in-app or via a `bizapps-tasks` approval decision). | Original requester only (`RequestedByUserID`), strictly excluding self-decisions (`RequestedByUserID === DecidedByUserID`). | `Normal` | `false` | In-App only (`DefaultInApp: true`, `DefaultEmail: false`, `DefaultSMS: false`) | Standard Unified Inbox card (deep-links to the decided Concession, Refund Request, or Access Override record) | `packages/CoreEntitiesServer/src/ApprovalOutcomeNotices.ts`, `packages/CoreEntitiesServer/src/OrderConcessionEntityServer.ts`, `packages/CoreEntitiesServer/src/ConcessionApprovalListener.ts`, `packages/CoreEntitiesServer/src/RefundRequest.ts`, `packages/CoreEntitiesServer/src/AccessOverride.ts` |

### Metadata Details (`metadata/notification-types/.orders-notification-types.json`)

| Type Name | Seeded Primary Key (`ID`) | `AllowUserPreference` | `AutoExpireDays` | `WrapInBrandKit` | `Icon` / `Color` | Sort `Priority` | `EmailTemplateID` |
|---|---|---|---|---|---|---|---|
| **Payment Needs Review** | `83DCA89D-9D61-4FB4-B2A6-E0940E690D0D` | `true` | `30` | `true` | `fa-money-check-dollar` / `#B45309` | `10` | `@lookup:MJ: Templates.Name=Orders: Payment Needs Review - Email` (`F33AE820-6566-41A0-B42D-F11FEC91C1C9`, template file `metadata/templates/payment-needs-review.html`) |
| **Orders: Approval Outcome** | `B4E2D9A1-6C7F-4E83-A195-3D8F2C4E7A10` | `true` | `30` | `true` | `fa-receipt` / `#1F5F99` | `20` | *(none — in-app default; uses MJ Brand Kit if user enables email)* |

> **Delegated Approval & Alert Notifications (Owned by `bizapps-tasks`)**
> Orders does **not** define its own notification types for approver assignments or operational alerts. Instead, Orders raises Tasks in `bizapps-tasks` (under task types `ORDERS_CONCESSION_APPROVAL`, `ORDERS_REFUND_APPROVAL`, `ORDERS_ACCESS_OVERRIDE`, `ORDERS_ORDER_REVIEW`, `ORDERS_SHIPMENT_EXCEPTION`, `ORDERS_STANDING_ORDER_REVIEW`, and `GENERAL` alert tasks), and `bizapps-tasks` emits `Task Approval Requested` / `Task Assignment`. For the three Orders approval entities, `OrdersApprovalDetailPlugin` enriches `TaskApprovalNotificationCard` inside the Unified Inbox (see §3.3).

---

## 3. App-Specific Deep Dives

### 3.1 `Payment Needs Review`

- **Emitter**: `SendPaymentReviewNotices` / `PaymentReviewNotification` in `packages/CoreEntitiesServer/src/PaymentReviewNotices.ts`, called by `PollExternalPaymentsOperation.announceNewlyWaiting` in `packages/CoreEntitiesServer/src/PollExternalPaymentsOperation.ts`.
- **Waiting Dispositions (`WaitingDisposition`)**: Only `Unmatched`, `Refused`, `Reapplied`, and `ReversalNeeded` trigger a notice. `Captured`, `Held`, and `Ignored` do not.
- **State-Transition Detection (`IsNewlyWaiting`)**:
  - `Orders.PollExternalPayments` re-evaluates non-final `ExternalPayment` rows on every hourly pass (scheduled job `Orders — Poll External Payments (hourly)`).
  - `IsNewlyWaiting(priorDisposition, outcome, railReportedUnmatched)` returns `true` **only** when `outcome.Disposition` is a `WaitingDisposition` and `priorDisposition !== outcome.Disposition` — i.e., the payment just entered a waiting state or shifted from one waiting state to another.
  - Payments where the rail itself reports `UnmatchedReason` (e.g., HubSpot payments without deal links) are excluded (`outcome.Disposition === 'Unmatched' && railReportedUnmatched` returns `false`), avoiding noisy false-positive alerts.
  - Runs in `Preview` mode never collect `newlyWaiting` items and send zero notifications.
  - Notices are dispatched *before* returning any provider fault from the poll, because already-written `ExternalPayment` rows would appear unchanged on the next pass and would otherwise never be announced.
- **Recipient Resolution**:
  1. `PollJobRecipients(jobs, providerID)` (`packages/Entities/src/external-payment-poll-job.ts`) finds the governing poll scheduled jobs for the provider and collects each job's `NotifyUserID`, or `OwnerUserID` when `NotifyUserID` is blank (deduplicated case-insensitively).
  2. If no governing job names a user (or jobs were not loaded), delivery falls back to `[user.ID]` (the user executing the poll).
- **Email Template & Payload**: Uses `Orders: Payment Needs Review - Email` (`metadata/templates/payment-needs-review.html`) with `templateData` keys `PaymentRef`, `Amount`, `RailName`, `Disposition`, `Why`, `Reason`, and `WhereToAct` (`Orders → Receivables → Invoicing queue → Payment exceptions (the External Payments list)`). `resourceEntityName` is `'MJ_BizApps_Orders: External Payments'` and `resourceConfiguration` carries `{ type: 'ExternalPayment', paymentProviderId, externalPaymentRef }`.

### 3.2 `Orders: Approval Outcome`

- **Emitter**: `SendApprovalOutcomeNotice` / `BuildApprovalOutcomeNotification` in `packages/CoreEntitiesServer/src/ApprovalOutcomeNotices.ts`.
- **Supported Domain Records (`ApprovalOutcomeKind`) & Call Sites**:

| `Kind` | Entity Name (`resourceEntityName`) | Trigger Call Sites |
|---|---|---|
| `OrderConcession` | `MJ_BizApps_Orders: Order Concessions` | 1. **Direct in-app decision**: `OrderConcessionEntityServer.Save()` (`packages/CoreEntitiesServer/src/OrderConcessionEntityServer.ts`) when `saved && closing` (`!this.DecidedThroughTask` and status transitions to `Approved` or `Rejected`).<br>2. **Tasks-inbox decision**: `ApplyTaskDecisionToConcessions()` (`packages/CoreEntitiesServer/src/ConcessionApprovalListener.ts`) after `concession.Save()` succeeds with `concession.DecidedThroughTask = true`. |
| `RefundRequest` | `MJ_BizApps_Orders: Refund Requests` | `ApplyRefundRequestDecision()` (`packages/CoreEntitiesServer/src/RefundRequest.ts`), shared by both in-app `RecordRefundRequestDecision()` and the `ORDERS_REFUND_APPROVAL` task hook action (`Apply Refund Request Decision`). |
| `EntitlementAccessOverride` | `MJ_BizApps_Orders: Entitlement Access Overrides` | `ApplyAccessOverrideDecision()` (`packages/CoreEntitiesServer/src/AccessOverride.ts`), shared by both in-app `RecordAccessOverrideDecision()` and the `ORDERS_ACCESS_OVERRIDE` task hook action (`Apply Access Override Decision`). |

- **Contextual Copy & Next Steps**:
  - **Order Concession**: includes `DeliveryForm`, formatted `Amount` (when `> 0`), and `OrderNumber`.
  - **Refund Request**: includes formatted `Amount` and `PaymentNumber`; when `Approved`, appends `"You can now issue the approved refund."` (because approval authorizes the requester to run `Orders.RefundPayment` without moving money itself).
  - **Entitlement Access Override**: humanizes `OverrideType` (`WaivePaymentHold` → `Waive payment hold`, `DeferCutoff` → `Defer renewal cutoff`), includes `OrderNumber`, and when `Approved` with `EffectiveThrough`, appends `"Effective through <YYYY-MM-DD>."`.
  - All three include `DecidedByName` and `DecisionNotes` when present, and carry `resourceRecordId`, `resourceEntityName`, and `resourceConfiguration` (`{ type: 'Record', entity, recordId, approvalKind, decision, orderHeaderId?, paymentHeaderId?, taskId? }`).

### 3.3 `OrdersApprovalDetailPlugin` (`TaskApprovalNotificationCard` Integration)

- **Source File**: `packages/Angular/src/lib/notifications/orders-approval-detail.plugin.ts` (exported from `@mj-biz-apps/orders-ng`).
- **Zero Build-Time Dependency via `StampClassName`**:
  - Defines a local abstract base class `BaseTaskApprovalDetailPluginAnchor` and stamps it with `StampClassName(BaseTaskApprovalDetailPluginAnchor, 'BaseTaskApprovalDetailPlugin')` (constant `TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS`).
  - Decorates `OrdersApprovalDetailPlugin` with three `@RegisterClass` registrations against `BaseTaskApprovalDetailPluginAnchor`:
    1. `'MJ_BizApps_Orders: Order Concessions'` (`ORDERS_CONCESSION_ENTITY`)
    2. `'MJ_BizApps_Orders: Refund Requests'` (`ORDERS_REFUND_REQUEST_ENTITY`)
    3. `'MJ_BizApps_Orders: Entitlement Access Overrides'` (`ORDERS_ACCESS_OVERRIDE_ENTITY`)
  - Declares `PluginKey = ORDERS_CONCESSION_ENTITY` and `AlternateKeys` covering the remaining entity names plus all three Orders approval task type codes: `ORDERS_CONCESSION_APPROVAL`, `ORDERS_REFUND_APPROVAL`, and `ORDERS_ACCESS_OVERRIDE`.
  - `StampClassName(OrdersApprovalDetailPlugin, 'OrdersApprovalDetailPlugin')` protects the subclass name under minification.
  - **Tree-Shaking Anchor**: `LoadOrdersApprovalDetailPlugin()` is imported and invoked inside `LoadBizAppsOrdersClient()` in `packages/Angular/src/public-api.ts` so MJ Explorer registers the plugin at startup.
- **Synchronous `BuildSummary` vs. `RunView`-Backed `LoadEnrichedSummary`**:
  - `CanHandle(context)` matches by `LinkedEntityName`, any entry in `context.Links`, or `TaskTypeCode`.
  - `BuildSummary(context)` synchronously renders domain-native card details from `context.DomainPayload` and link labels (zero network latency).
  - `LoadEnrichedSummary(context, provider, contextUser)` validates the linked record's UUID, queries the live entity row via `RunView` (`ResultType: 'simple'`, `MaxRows: 1`), merges live fields into `DomainPayload`, and delegates back to `BuildSummary`. Any RLS denial, missing record, or non-UUID identifier returns `null` gracefully so card rendering never breaks.
- **Rendered Summary by Approval Kind**:

| Kind | Category / Icon | Metrics & Badges | Metadata Rows | Card Actions & Navigation |
|---|---|---|---|---|
| **Order Concession** | `Order Concession` (`fa-solid fa-receipt`) | Metrics: `Concession Value`, `Order Share` (%), `Added Days`, `Added Seats`; Badge: `DeliveryForm` | `Order`, `Concession Type`, `Reason Category`, `Requested By`, `Assigned Role`, `Priority`, `Due` | `Open Order Concession` → `Order Concessions` record; `Approve Concession` / `Reject Concession` |
| **Refund Request** | `Refund Request` (`fa-solid fa-receipt`) | Metric: `Refund Amount`; Badge: `Refund` (`warning`) | `Payment`, `Order`, `Refund Amount`, `Requested By`, `Assigned Role`, `Priority`, `Due` | `Open Refund Request` → `Refund Requests` record; `Approve Refund` / `Reject Refund` |
| **Access Override** | `Access Override` (`fa-solid fa-receipt`) | Metrics: `Override Type` (`Waive Payment Hold` / `Defer Renewal Cutoff`), `Effective Through`; Badge: humanized override type | `Order`, `Override Type`, `Effective Through`, `Requested By`, `Assigned Role`, `Priority`, `Due` | `Open Access Override` → `Entitlement Access Overrides` record; `Approve Override` / `Reject Override` |

---

## 4. Deduplication Rules & Internal vs. External Boundary

### Deduplication & Idempotency Rules

| Mechanism | Rule / Invariant | Enforcement Point |
|---|---|---|
| **Payment review state-change dedup** | Each external payment is announced **once** per waiting-state transition (`priorDisposition !== outcome.Disposition`). Repeated hourly polls of an already-waiting row emit **zero** notices. | `IsNewlyWaiting()` in `packages/CoreEntitiesServer/src/PaymentReviewNotices.ts` |
| **Rail-unmatched noise suppression** | Payments whose rail cannot yet link deals/invoices (`railReportedUnmatched === true`, e.g., HubSpot) never emit `Payment Needs Review`. | `IsNewlyWaiting()` in `packages/CoreEntitiesServer/src/PaymentReviewNotices.ts` |
| **Poll recipient dedup** | Multiple governing jobs naming the same user ID are deduplicated case-insensitively (`UUIDsEqual`). | `PollJobRecipients()` in `packages/Entities/src/external-payment-poll-job.ts` |
| **Zero approver / alert-owner duplication** | `Orders: Approval Outcome` notifies **only** `RequestedByUserID`. Approvers and operational alert owners are notified solely by `bizapps-tasks` (`Task Approval Requested` / `Task Assignment`). | `BuildApprovalOutcomeNotification()` in `packages/CoreEntitiesServer/src/ApprovalOutcomeNotices.ts` |
| **Self-decision & null-requester suppression** | Returns `null` (skips silently) when `RequestedByUserID` is blank or `UUIDsEqual(RequestedByUserID, DecidedByUserID)`. | `BuildApprovalOutcomeNotification()` in `packages/CoreEntitiesServer/src/ApprovalOutcomeNotices.ts` |
| **Single-path Concession outcome emission** | `OrderConcessionEntityServer.Save()` emits `Orders: Approval Outcome` only when `!this.DecidedThroughTask`; task-driven decisions set `DecidedThroughTask = true` and emit once in `ConcessionApprovalListener.ApplyTaskDecisionToConcessions()`. | `OrderConcessionEntityServer.ts`, `ConcessionApprovalListener.ts` |
| **Idempotent Refund & Access Override hooks** | Both `ApplyRefundRequestDecision()` and `ApplyAccessOverrideDecision()` exit early when `Status !== 'Requested'`, so invoking them from both the in-app operation and the Tasks hook Action emits at most one outcome notice. | `RefundRequest.ts`, `AccessOverride.ts` |
| **Operational alert Task dedup** | Checkout capture alerts, dead-lettered outbound deliveries, and gateway subscription alerts raise deduplicated `GENERAL` Tasks (`OncePerName` or `OncePerOpenName`) assigned via `EnsureTaskAssignment` (idempotent per holder) to `AlertTaskRole` holders, with a 15-minute unassigned-alert sweep (`AssignUnassignedAlertTasks`). | `checkoutCaptureAlert.ts`, `AlertTaskAssignment.ts` |

### Internal (`NotificationEngine`) vs. External (`CommunicationEngine`) Boundary

| Flow | Audience | Engine / Transport | Audit Trail & Preferences |
|---|---|---|---|
| `Payment Needs Review` | Internal finance/ops staff (MJ Users) | `NotificationEngine` (`SendNotification`) | `MJ: User Notifications` + user notification preferences + optional email via `Orders: Payment Needs Review - Email` |
| `Orders: Approval Outcome` | Internal requester (MJ User) | `NotificationEngine` (`SendNotification`) | `MJ: User Notifications` + user notification preferences (In-App default) |
| Approval Requests (`ORDERS_CONCESSION_APPROVAL`, `ORDERS_REFUND_APPROVAL`, `ORDERS_ACCESS_OVERRIDE`, `ORDERS_ORDER_REVIEW`) & Operational Alert Tasks | Internal approvers / support role holders (MJ Users via `People`) | `bizapps-tasks` (`Task Approval Requested` / `Task Assignment`) + Teams `OnAssignActionID` webhooks | `MJ_BizApps_Tasks: Tasks` + `MJ: User Notifications` (rendered with `OrdersApprovalDetailPlugin`) |
| Customer Invoices, Quotes & Credit Memos (`send-document.action.ts`) | External customer billing contacts | `EmailDeliveryChannel` → `CommunicationEngine.SendSingleMessage` (one message per recipient; never exposes addresses across contacts) | `MJ: Communication Logs` (`SendGrid` default provider; overrideable via `@RegisterClass(BaseDeliveryChannel, 'Email')`) |
| Renewal Update-Card Email (`SendRenewalPaymentLink` in `packages/Server/src/services/renewal-payment-link.ts`) | External paying `Person` after first failed renewal card charge | `EmailDeliveryChannel` → `CommunicationEngine.SendSingleMessage` using MJ Templates `Orders: Renewal Payment Link` & `Orders: Renewal Payment Link Subject` | `MJ: Communication Logs` |

---

## 5. Testing & Verification in MJ Explorer

### 5.1 Sync & Verify Notification Type Metadata

Push the notification type and email template metadata to your MJ database:

```bash
mj sync push --dir metadata/notification-types
mj sync push --dir metadata/templates
```

In **MJ Explorer**, open **Admin → User Notification Types** (`MJ: User Notification Types`) and confirm both rows exist:
- **`Payment Needs Review`** (`83DCA89D-9D61-4FB4-B2A6-E0940E690D0D`): `DefaultPriority = High`, `DefaultNeedsAction = true`, `DefaultInApp = true`, `DefaultEmail = true`, `EmailTemplateID = Orders: Payment Needs Review - Email`, `WrapInBrandKit = true`.
- **`Orders: Approval Outcome`** (`B4E2D9A1-6C7F-4E83-A195-3D8F2C4E7A10`): `DefaultPriority = Normal`, `DefaultNeedsAction = false`, `DefaultInApp = true`, `DefaultEmail = false`, `WrapInBrandKit = true`.

### 5.2 Manual End-to-End Verification in MJ Explorer

1. **`Payment Needs Review`**:
   - Ensure the `Orders — Poll External Payments (hourly)` scheduled job has a `NotifyUserID` (or `OwnerUserID`) set and is active with `Preview = false`, or run `Orders.PollExternalPayments` live against a sandbox rail with a payment referencing an external invoice not issued by Orders.
   - Sign in as the recipient user and open the **Unified Inbox** (bell icon / Inbox view): verify a **High** priority, **Needs you** (`NeedsAction = true`) notification titled `Payment <ref> (<amount>) needs review` appears, and check email delivery if an email provider is configured.
   - Re-run the poll without changing the payment's disposition and confirm **no duplicate notification** is generated.
2. **`OrdersApprovalDetailPlugin` + `Orders: Approval Outcome` (Concession / Refund / Access Override)**:
   - As **User A** (requester), submit a Pending **Order Concession** (exceeding sales authority), a **Refund Request** (with `RefundApprovalThreshold` configured), or an **Entitlement Access Override** (`WaivePaymentHold` or `DeferCutoff`).
   - Sign in as **User B** (assigned approver) and open the **Unified Inbox**: verify the `Task Approval Requested` card renders via `TaskApprovalNotificationCard` enriched by `OrdersApprovalDetailPlugin` with domain category label (`Order Concession` / `Refund Request` / `Access Override`), KPI metrics (`Concession Value` / `Refund Amount` / `Override Type`), metadata rows, `Open …` deep-link button, and custom `Approve …` / `Reject …` buttons.
   - Approve or reject the request as **User B** (either inline from the Unified Inbox card or inside the Orders app).
   - Sign back in as **User A** and open the **Unified Inbox**: verify a **Normal** priority `Orders: Approval Outcome` notification appears linking directly to the decided record, with zero duplicate notices sent to **User B**.

### 5.3 Local Unit Test Commands

Run the Orders notification and approval-plugin unit suites directly from the repository root:

```bash
# Run all Orders notification & approval detail plugin specs (57 tests across 4 files)
npx vitest run \
  packages/CoreEntitiesServer/src/__tests__/PaymentReviewNotices.test.ts \
  packages/CoreEntitiesServer/src/__tests__/ApprovalOutcomeNotices.test.ts \
  packages/CoreEntitiesServer/src/__tests__/PollNotifyOnce.test.ts \
  packages/Angular/src/__tests__/orders-approval-detail-plugin.test.ts

# Or run the full repository unit suite
pnpm run test:unit
```
