---
"@mj-biz-apps/orders-ng": patch
---

Migrate 8 read-only Orders form overview and header panels (`overview-cards.component.ts`, `document-hero.component.ts`, `organization-header.panel.ts`, `person-header.panel.ts`, `organization-orders-overview.panel.ts`, `person-orders-overview.panel.ts`, `document-overviews.panels.ts`, and `commercial-overviews.panels.ts`) to `@memberjunction/ui-primitives-core/angular` (`<mj-surface>`, `<mj-card>`, `<mj-stat-tile>`, `<mj-metric>`, `<mj-badge>`, `<mj-row>`, `<mj-icon>`) with semantic `--mj-*` tokens and zero layout drift, deferring `catalog-overviews.panels.ts` and `lookup-headers.panels.ts` to a follow-up wave.
