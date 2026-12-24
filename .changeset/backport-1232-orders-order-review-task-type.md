---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
---

Backport `ORDERS_ORDER_REVIEW` distinct display name (`Order Confirm Review`) migration and metadata fix to `lts/6.2` so confirming Direct orders with review triggers succeeds on hosts that also install `bizapps-sales` (#1232).
