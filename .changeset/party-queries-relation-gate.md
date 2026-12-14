---
"@mj-biz-apps/orders-ng": patch
---

Person and Organization forms show real order figures again for users who are not Owner or System
on MJ 6.3 (#1225). `Party Orders Overview` and `Party Order Lifetime` read the business day from the
table function `fnBusinessToday()`, which MJ 6.3's saved-query relation gate refuses; they now use the
scalar `fnBusinessDayOf(SYSDATETIMEOFFSET())`. The header strip and overview panel log a refused query
before falling back, and a fallback count that fails shows "—" instead of "0". The query SQL reaches a
host through the release's `*__Metadata_Sync.sql` migration.
