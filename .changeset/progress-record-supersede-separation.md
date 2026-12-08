---
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-ng": minor
"@mj-biz-apps/orders-entities": minor
---

One person may no longer both record and replace progress on the same order. `Orders.RecordProgress` refuses a supersede from a user who signed an ordinary posted observation on any line of the order, and an ordinary observation from a user who signed a replacement there. `Orders.GetProgressWorklist` returns the reason per row (`RecordBlockedReason`, `SupersedeBlockedReason`), and the progress page hides Replace and disables posting with that reason shown. The worklist output type is a metadata change, so this is a minor.
