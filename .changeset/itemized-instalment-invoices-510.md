---
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-entities": minor
"@mj-biz-apps/orders-ng": minor
"@mj-biz-apps/orders-server": minor
---

Send and print one invoice row per allocated order line when an installment has `InstalmentLineAllocation` rows (golive #510). Rows are ordered by `OrderLine.LineNumber` ascending at quantity 1 and each allocation's gross amount, tying to the installment total. Adds optional `InstalmentLineAllocation.InvoiceText` (editable in the payment schedule editor and carried through `Orders.ReplacePaymentSchedule`) with fallback chain `allocation.InvoiceText` → `orderLine.InvoiceText` → product name (with service period); the installment's own `InvoiceText` is sent as the invoice-level `Memo` when itemized. Unallocated installments keep their existing single-row behavior.
