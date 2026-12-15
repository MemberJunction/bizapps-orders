---
"@mj-biz-apps/orders-ng": patch
---

A confirmed renewal line shows its own term start again (bc-aidp-next-golive#528). The Order form read a
renewal line's start as "the day after the subscription's current term ends" whatever the order's status.
Confirm creates the term the line bought, so on a booked order that date was the start of the next
renewal, one whole term late and after the term end shown beside it. A booked renewal line now shows the
period confirm wrote on it, still read-only, with a hint in the past tense. Draft and quoted orders are
unchanged, and nothing stored changes.
