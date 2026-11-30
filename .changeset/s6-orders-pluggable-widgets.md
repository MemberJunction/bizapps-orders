---
"@mj-biz-apps/orders-ng": minor
---

Add two pluggable compiled Angular dashboard widgets (`OrdersRevenuePipelineWidget` for `home`, `dashboard`, and `desktop-widget` surfaces; `OrdersFulfillmentExceptionsWidget` for `home`, `dashboard`, `mobile`, and `tray` surfaces) registered under `BaseDashboardPart` with `WidgetDiscoveryMetadata` (`sourceApp: 'Orders'`), `WidgetHostProps` support, `@memberjunction/ui-primitives-core/angular` composition on bare frameless `<mj-surface>` shells, and batched `RunViews` (`ResultType: 'simple'`) reads.
