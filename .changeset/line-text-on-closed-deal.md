---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-ng": patch
---

An order line's internal note and invoice text can be edited after the order is confirmed, including on the order of a closed deal. A save that changes only those two fields no longer meets the host's order-line edit veto, and the Order form keeps both boxes open in edit mode once money is locked. On an order billed in one installment, the line's invoice text cannot change once that installment is invoiced.
