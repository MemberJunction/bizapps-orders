---
"@mj-biz-apps/orders-ng": patch
---

Remove the global `.hidden` utility from the Orders kit stylesheet. The kit is global once any Orders section renders, and its `display: none !important` overrode MJ Explorer's own `.shell-container.hidden` loading state (collapsing the tab area to 0x0 so a record opened next could stay empty) and hid the available-field rows in MJ's view-config panel (MemberJunction/MJ#7515). No Orders template used it; the mockups keep their copy in `mockups/assets/app.css`. A guard test now scans the kit and every `ViewEncapsulation.None` component's styles and rejects `!important` on any rule whose selector does not name an `mjo-` class or element, and any rule on the bare `.hidden` class.
