---
'@mj-biz-apps/orders-entities': minor
'@mj-biz-apps/orders-core-entities-server': minor
'@mj-biz-apps/orders-ng': minor
---

A payment provider's invoice reference on an order now links to the invoice in the provider's own site, in a new tab. The address comes from an Orders application setting per provider type, named from the type's code: `BillComInvoiceUrlPattern` ships as `https://app02.us.bill.com/neo/invoice/{ref}`. A provider type with no setting, or an empty one, shows the reference as plain text. The invoice-ready task and webhook carry the same address (`ExternalInvoiceUrl`). `BillComPaymentUrlPattern` (`https://app02.us.bill.com/neo/advanced-payments-in/{ref}`) does the same for a payment's reference in the external invoicing queue.
