---
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-ng": patch
---

Cancelling a subscription whose type does not refund now reverses the canceled term's undelivered part when nothing has been invoiced for it yet (all of it when the term has not started), and refuses a partly invoiced one, as later terms already did. A canceled subscription's coverage now ends where its terms' cancellations cut them, so a later purchase of the same product neither reopens it over the canceled term nor waits for the term's original end. An order's Subscriptions tab also lists the subscriptions its lines added a term to.
