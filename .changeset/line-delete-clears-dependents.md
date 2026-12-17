---
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-entities": patch
---

Deleting an order line on its own now deletes the rows that point at it first, in one transaction, so it no longer fails on `FK_OrderLineDimension_OrderLine`. Deleting an order from the Orders form now sends one delete for the order: the server deletes its lines, adjustments, charges and checkout answers with it, all or none, instead of the browser deleting each child separately. A line on a booked order is refused before anything is touched. The order-line and order-confirm edit checks now receive the provider the edit runs on (`Provider`), so a check registered by another app can read inside the caller's transaction instead of blocking on it.
