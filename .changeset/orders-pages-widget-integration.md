---
"@mj-biz-apps/orders-ng": minor
"@mj-biz-apps/orders-server": minor
---

MJ Pages / Web Studio checkout widget. A new `mj-orders-checkout` Page Widget Type (seeded under `metadata/page-widget-types/`) embeds a published Checkout Widget in an MJ Pages block through the island adapter at `GET {RootPath}/page-island.js`, which mounts `<mj-orders-checkout>` or frames the host page with `?embed=1`, reports `Checkout Start` / `Checkout Complete` to Web Studio, and passes the block's `ButtonLabel` and `CompactMode` to the checkout. The Page Composer config picker (`MJOrdersCheckoutPageWidgetConfig`) lists published checkouts with product names from the `OrdersEngine` catalog, and shows widgets with malformed or productless configuration but does not let them be selected. `account`, `access-status` and `element` are now reserved and can no longer be distribution slugs.
