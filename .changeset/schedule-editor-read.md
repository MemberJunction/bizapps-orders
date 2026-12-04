---
"@mj-biz-apps/orders-entities": minor
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-ng": minor
---

Payment schedule editor: fix it failing to open, and rework it after first use in a host.

- **Fix:** the editor could not open for any order ("Invalid ExtraFilter: subquery must use an entity base view"). Its read sent the API two filters whose subqueries named tables; it now reads the installments and lines first and the rows that hang off them by ID.
- **Fix:** an order billed by installment showed no Accounts Receivable on its Accounting tab. The tab now includes the billing entries posted on the order's installments.
- **Fix:** a new order's Payment tab stayed on "Loading payment schedule…" until the page was reloaded, and the schedule editor kept the old line totals after the order was saved.
- **Fix:** Confirm, Void and Reopen stay on the order toolbar when a read fails while the form loads; before, a failed read of the lines removed all three with no message. The form now says the order did not load completely, offers "Try again", and holds Confirm until it has.
- **Editor:** redesigned as a grid with a per-installment panel for the line split, internal note and invoice text; one "Fix before saving" list with the fix offered beside each item; percent of line always restated from the amount; amounts update as they are typed.
- **Order form:** a payment schedule that does not add up to the order is listed under "Before this can be confirmed" and disables Confirm, as does a line that needs a revenue band (one sentence naming the line, in place of two differently worded messages).
- **Behavior change:** an order line's `Description` is an internal note and is no longer printed on the invoice document or sent on the invoicing rail line. `InvoiceText` is the wording the customer reads. The line's Invoice text box is locked when the order has more than one installment, where each installment carries its own.
- **Accounting tab:** a Net column; an Entries view whose rows expand to show each entry's lines and whose columns sort; plainer labels.
- **Money and dates on the order form:** money boxes show and accept `$12,500.00`; read-only dates print mm/dd/yyyy.
- **Wording:** user-facing messages spell "installment" with two l's. Names in code, entity names and operation keys are unchanged.
