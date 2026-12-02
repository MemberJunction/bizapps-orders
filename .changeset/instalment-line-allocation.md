---
'@mj-biz-apps/orders-entities': minor
'@mj-biz-apps/orders-core-entities-server': minor
'@mj-biz-apps/orders-server': minor
'@mj-biz-apps/orders-ng': minor
---

An instalment can be tied to specific order lines. `Orders.ReplacePaymentSchedule` takes line allocations on each row (a dollar amount, or a percent of the line), and an allocated instalment bills exactly those lines; the others share what is left, as before. The split between product companies, the billing entry and how a payment on an instalment is applied all follow the allocation, where they used to assume every instalment bills every line pro rata. Adds the `InstalmentLineAllocation` table and a payment schedule editor on the order form. On a draft or quoted order a schedule that does not yet add up to the lines is saved with a warning and refused at confirm. A partial return or amount change is refused while an uninvoiced instalment is allocated; clear the allocations, record the change, and re-enter them. Adds `InvoiceText` to an instalment: when filled, the instalment's invoice prints it exactly, in place of "Installment 2 of 4", on our document and on the line sent to the external invoicing rail; when empty the standard wording prints. `Description` stays an internal note. Adds `InvoiceText` to an order line as well, for an order billed as a whole: when filled, the line's invoice row prints it exactly, in place of the product name, SKU, description and service period, on our document (`invoice-standard` template) and on the line sent to the rail.
