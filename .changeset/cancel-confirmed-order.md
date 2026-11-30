---
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-ng": patch
---

A booked order gets a Cancel order action that asks what happened. "Booked in error" opens a return of the whole order under the new "Booked in error" reason; "Ended going forward" opens each of the order's subscriptions' Cancel, starting on Immediately. When a cancellation keeps the term's money (a no-refund type that was invoiced), the term's recognition entries still to come move to the end of coverage, so the kept revenue is recognised then instead of over months with no coverage.
