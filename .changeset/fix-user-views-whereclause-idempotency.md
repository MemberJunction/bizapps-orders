---
"@mj-biz-apps/orders-entities": minor
---

Omit empty `WhereClause` on filtered built-in User Views so `UserViewEntityExtended.Save()`-generated `WhereClause` values remain idempotent across `mj sync push` replays.
