---
"@mj-biz-apps/orders-server": patch
---

Fail closed with HTTP 503 and zero database reads/writes on public checkout routes when `Settings.ServiceUserEmail` is missing, unresolved, or inactive instead of falling back to the system user (ORD-01).
