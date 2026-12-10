---
'@mj-biz-apps/orders-entities': minor
---

Add shared PostgreSQL-only migration `V202612092325__v5.57.x__PG_CRUD_And_UpdatedAt_Triggers.pg-only.sql` carrying typed PostgreSQL CRUD functions and `__mj_UpdatedAt` triggers for all 73 `lts/6.2` Orders tables (with `spCreateOrderConcession`/`spUpdateOrderConcession` guarded on the absence of `TimingFacts` so `next`'s timing-aware signatures are preserved), and mark the v5.55.x `RefundRequest` and `OrderConcession_Timing` migrations edge-only in `release-lines.json`.
