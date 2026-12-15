---
"@mj-biz-apps/orders-entities": minor
---

Orders 7.1 ships its metadata to hosts. A new `V202612170300__v7.1.x__Metadata_Sync` migration carries the `metadata/` changes since 7.0.0 that no migration wrote: the new SQL, query fields and Developer/Integration permissions of the `Party Orders Overview` and `Party Order Lifetime` queries (#1225), the hierarchy opt-out on six self-referencing foreign keys (#1226), and the corrected `RefundApproverRole` setting description. Both 7.1 migrations now have PostgreSQL counterparts in `migrations-pg/`.
