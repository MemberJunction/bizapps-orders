---
"@mj-biz-apps/orders-server": patch
---

Fail closed with HTTP 503 and zero database reads/writes on public checkout routes when `Settings.ServiceUserEmail` is missing, blank, unresolved, or inactive instead of falling back to the system/owner user (`ORD-01`).

**Operator action required:** Host deployments enabling `OrdersCheckoutEdge` must configure `Settings.ServiceUserEmail` (for example via `ORDERS_CHECKOUT_SERVICE_USER_EMAIL` in `mj.config.cjs`) to a dedicated, active checkout service principal; leaving it unset now intentionally returns HTTP 503 on all public checkout routes.
