---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-ng": patch
---

Request and decide concessions directly from the order form without selecting line GUIDs (golive #511):

- Adds a "Request concession" action beside each line-level concession blocker under "Before this can be confirmed", opening a pre-filled dialog that shows the line summary, delivery form, computed value, and whether the user's authority covers it or who must approve it before saving.
- Shows a compact Concessions list directly on the order form with status, approver details, Approve / Decline buttons for eligible approvers, and Withdraw for the requester.
- Replaces the raw GUID `OrderLineID` field on the Order Concessions form with a human-readable line dropdown limited to the chosen order's lines.
- Auto-withdraws stale Pending/Approved Price or Scope concessions (and closes their open tasks) whenever an unconfirmed order line's price, quantity, discount, or product changes so the concession is larger, reduced, or eliminated.
