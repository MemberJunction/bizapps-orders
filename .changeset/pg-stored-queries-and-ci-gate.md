---
"@mj-biz-apps/orders-entities": minor
---

Port and fix all PostgreSQL stored query variants, wire MJ: Query SQLs metadata, update pg-migrations.yml default MJ tag, and add CI query/filter parity guard. The Overlapping Subscriptions query now orders two subscriptions created at the same instant by SubscriptionNumber on SQL Server and PostgreSQL, so both platforms name the same later subscription.
