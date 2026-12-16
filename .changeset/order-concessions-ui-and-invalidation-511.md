---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-ng": patch
---

Request and decide concessions directly from the order form without selecting line GUIDs (golive #511):

- Adds a "Request concession" action beside each line-level concession blocker under "Before this can be confirmed", opening a pre-filled dialog that shows the line summary, delivery form, computed value, and whether the user's authority covers it, who must approve it, or that nobody else could, before saving.
- Shows a compact Concessions list directly on the order form with status, approver details, Approve / Decline buttons for the people who decide each one (the escalated approver when `ConcessionSelfApprovalEscalation` applies), and Withdraw for the requester, an approved one included while the order is a draft or quote, after a confirmation. Says so when the list cannot be read.
- Replaces the raw GUID `OrderLineID` field on the Order Concessions form with a human-readable line dropdown limited to the chosen order's lines.
- Withdraws a Pending or Approved Price or Scope concession (and closes its open tasks) when an edit to an unconfirmed order line leaves the line giving away more than was approved, in a different form, or nothing at all. The concession and the closed task say why. A concession that shrinks keeps its approval. Confirming an order never withdraws one, and a read that fails refuses the save instead.
