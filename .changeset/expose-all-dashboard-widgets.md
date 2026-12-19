---
"@mj-biz-apps/orders-ng": minor
---

Expose four additional compiled Angular Home / dashboard widgets for Orders and register them as `MJ: Components` records in `metadata/applications/.orders-application.json`:

- `OrdersReviewQueueWidget` (`OrdersReviewQueue`) — pending review orders and embedded approval inbox
- `OrdersPaymentsSummaryWidget` (`OrdersPaymentsSummary`) — cash received, pending capture, fees, tender mix, and recent payments
- `OrdersExternalInvoicingQueueWidget` (`OrdersExternalInvoicingQueue`) — failed/in-flight external invoices and external payment exceptions
- `OrdersRecentOrdersWidget` (`OrdersRecentOrders`) — latest commercial orders with status filters and open balances

Adds `ExternalInvoice` and `ExternalPayment` entries to `MJO_ENTITIES`, exports all widget retention helpers from `public-api.ts`, and adds unit/DOM/hygiene coverage.
