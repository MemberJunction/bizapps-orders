---
"@mj-biz-apps/orders-entities": minor
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-ng": minor
"@mj-biz-apps/orders-server": minor
"@mj-biz-apps/orders-actions": minor
---

Add nullable `GiftMessage` (`NVARCHAR(1000)`) and `GiftCardSignature` (`NVARCHAR(250)`) columns across `OrderHeader`, `OrderLine`, `StandingOrder`, and `StandingOrderLine` (SQL Server + PostgreSQL parity):

- Shared L0 `ResolveEffectiveGiftNote(line, header)` and `PropagateStandingOrderGiftNotes(items)` helpers for clean order-level default + per-line override semantics without cross-standing-order leakage on combined runs.
- Automatic propagation in `Orders.RunStandingOrders` from `StandingOrder` → `OrderHeader` and `StandingOrderLine` → `OrderLine`.
- HTML-escaped, single-pass `RenderPackingSlipTemplate` and `'Orders: Standard Packing Slip'` template support for order-level gift notes and per-line gift note overrides.
- Angular UI controls on Order Header (Details tab), Order Line Details panel, Standing Order (Overview tab), and Standing Order Line inline override drawer.
