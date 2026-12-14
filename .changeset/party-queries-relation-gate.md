---
"@mj-biz-apps/orders-ng": minor
---

Person and Organization forms show real order figures again on MJ 6.3 (#1225), and only to users who
may see every company's orders. `Party Orders Overview` and `Party Order Lifetime` read the business
day from the table function `fnBusinessToday()`, which MJ 6.3's saved-query relation gate refuses;
they now use the scalar `fnBusinessDayOf(SYSDATETIMEOFFSET())`. MJ applies no Record Access filter to
a saved query, so both queries now carry `MJ: Query Permissions` for Developer and Integration, the
roles the Orders 7 migrations exempt from the Order Headers and Subscriptions read filters. The header
strip and overview panel run the queries only for a user who reads both entities unfiltered; everyone
else gets the RunView figures, which apply Record Access. A refused query is logged before the
fallback, and a fallback count that fails shows "—" instead of "0". The query SQL and its permissions
reach a host through the release's `*__Metadata_Sync.sql` migration.
