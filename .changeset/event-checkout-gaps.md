---
"@mj-biz-apps/orders-entities": minor
"@mj-biz-apps/orders-core-entities-server": minor
"@mj-biz-apps/orders-server": minor
"@mj-biz-apps/orders-ng": minor
---

Event registration checkout widget improvements:

- Allow 100% comp promotion codes (where `totalGross <= 0`) to complete checkout without requiring Stripe card entry while keeping the Stripe Element mounted.
- Add configurable `unitLabel` (defaulting to `Attendee` for Event Order Lines) and `allowDifferentBuyer` so a billing contact can register on behalf of attendees with separate payer and attendee `Person` records.
- Wire `ProductTypeConfiguration.fieldOverrides` (`hidden`, `label`, `placeholder`, `required`, `options`, `order`) into checkout auto-discovery and write allowlisting, and preserve auto-discovered `company`/`title` values onto `EventOrderLine.BadgeCompany`/`BadgeTitle`.
