---
"@mj-biz-apps/orders-core-entities-server": minor
---

A booked order's invoice is marked revised when a free extension, a moved or shortened term, or new payment terms is approved: it keeps its number, gains a "Revised" date and a section listing each change, and says the amount due has not changed. The `invoice-standard` template shows it (metadata). Accounting's acknowledgment task for such an approval says to send the revised invoice when the original already went out through the invoicing rail, naming what was sent.
