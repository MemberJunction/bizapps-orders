---
"@mj-biz-apps/orders-ng": patch
---

Rename the Orders kit's global `.hidden` utility to `.mjo-hidden`. The kit stylesheet is global once any Orders section renders, and its `display: none !important` overrode MJ Explorer's own `.shell-container.hidden` loading state (collapsing the tab area to 0x0 so a record opened next could stay empty) and hid the available-field rows in MJ's view-config panel (MemberJunction/MJ#7515). A guard test now rejects `!important` on any kit rule that host markup can match.
