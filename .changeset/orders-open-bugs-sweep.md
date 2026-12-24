---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-ng": patch
"@mj-biz-apps/orders-integration-tests": patch
---

Fix open bugs across pricing, concessions, payments, webhooks, metadata permissions, and integration tests:
- Read both `AsOf` and `EffectiveFrom`/`EffectiveTo` as UTC calendar days in `IsRuleApplicable` (#1114).
- Allow client-side `Status = 'Withdrawn'` saves on `OrderConcessionEntity` without caller-supplied withdrawal stamps (#1139).
- Tag both `Dr Processing Fee` and `Cr Cash` lines pro rata with the payment's cash-debit dimensions (#1184).
- Restrict `Party Customer Roster` and `Overlapping Subscriptions` queries with `MJ: Query Permissions` (#1228).
- Remove unsupported `Role` field from `.chief-of-staff-orders-skill.json` (#1186).
- Move closed-period unmatched card charges to the first open day while preserving the charge date (#881).
- Run the entire payment webhook delivery inside `WithIsolatedProvider` (#944) and serialize concurrent `PaymentIntent` updates with row locking (#943).
- Isolate the killed connection in `CP13-OT` (#1166) and record committed IDs early in `SR46-OT`/`SR92-OT`/`SR98-OT` cleanup (#1071).
