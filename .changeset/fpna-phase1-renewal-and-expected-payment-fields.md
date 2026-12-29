---
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-entities": minor
---

Adds additive schema columns and server behavior supporting subscription cancel-at-period-end, renewal payment schedule retention, and expected payment dates on orders and installments (golive #547, #554, #565):
- Adds `Subscription.CancelAtPeriodEnd`, `CancelNoticeDate`, and `CancelNoticeReason`, and excludes subscriptions marked `CancelAtPeriodEnd` from automated and manual renewal spawning.
- Adds `Subscription.RetainPaymentScheduleOnRenewal` and `OrderCompanyPolicy.DefaultRetainPaymentScheduleOnRenewal`, defaulting new subscriptions from company policy.
- Adds `ExpectedPaymentDate`, `ExpectedPaymentSource`, and `ExpectedPaymentNote` on `OrderHeader` and `OrderHeaderPaymentSchedule`, clearing them automatically on payment capture when the remaining balance reaches zero.
