---
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-ng": minor
---

Wave 4 Unified Inbox notifications integration for BizApps Orders:
- Enriched `Payment Needs Review` metadata (`DefaultPriority: "High"`, `DefaultNeedsAction: true`, `WrapInBrandKit: true`) and updated `PaymentReviewNotification` to pass forward-compatible Edge 10 fields (`priority`, `needsAction`, `sourceApplicationId`, `resourceEntityName`).
- Added `Orders: Approval Outcome` notification type metadata and wired requester-only delivery when an Order Concession, Refund Request, or Entitlement Access Override approval is approved or rejected (zero approver duplication; self-decisions skipped).
- Registered `OrdersApprovalDetailPlugin` in `@mj-biz-apps/orders-ng` against the `BaseTaskApprovalDetailPlugin` `StampClassName` anchor for Order Concessions, Refund Requests, and Entitlement Access Overrides with synchronous `BuildSummary` and `RunView`-backed `LoadEnrichedSummary`.
