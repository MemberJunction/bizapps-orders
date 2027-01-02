---
"@mj-biz-apps/orders-core-entities-server": patch
---

Align `OrdersNotificationPriority` with `MJUserNotificationEntity['Priority']` (`'Low' | 'Normal' | 'High'`) so `ExtendedSendNotificationParams` compiles cleanly against MJ `next`.
