<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://github.com/MemberJunction/MJ/raw/main/MJ_logo_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="https://github.com/MemberJunction/MJ/raw/main/MJ_logo.webp">
    <img alt="MemberJunction" src="https://github.com/MemberJunction/MJ/raw/main/MJ_logo.webp" width="220">
  </picture>
</p>

<h1 align="center">BizApps Orders</h1>

<p align="center">
  <strong>Unified order-to-cash substrate — products, pricing, orders-as-receivables, payments, subscriptions &amp; automated subledger booking for <a href="https://github.com/MemberJunction/MJ">MemberJunction</a></strong>
</p>

<p align="center">
  <a href="#visual-tour-international-cheese-federation-showcase">Visual Tour</a> &middot;
  <a href="docs/BUILT_IN_VIEWS.md">Built-In Views</a> &middot;
  <a href="docs/SHOWCASE_GUIDE.md">Showcase Guide</a> &middot;
  <a href="#architecture">Architecture</a> &middot;
  <a href="#what-this-is--and-is-not">Scope</a> &middot;
  <a href="#installation">Install</a> &middot;
  <a href="#testing--showcase-quickstart">Testing</a> &middot;
  <a href="docs/HOW_THE_SYSTEM_WORKS.md">How It Works</a>
</p>

<p align="center">
  <img alt="Status" src="https://img.shields.io/badge/Status-Engine%20shipped-green?style=flat-square" />
  <img alt="MJ Version" src="https://img.shields.io/badge/MemberJunction-6.3%2B-blue?style=flat-square" />
  <img alt="Angular" src="https://img.shields.io/badge/Angular-21-DD0031?style=flat-square&logo=angular&logoColor=white" />
  <img alt="TypeScript" src="https://img.shields.io/badge/TypeScript-5.9-3178C6?style=flat-square&logo=typescript&logoColor=white" />
  <img alt="SQL Server" src="https://img.shields.io/badge/SQL%20Server-2019%2B-CC2927?style=flat-square&logo=microsoftsqlserver&logoColor=white" />
  <a href="./LICENSE"><img alt="License: BUSL-1.1" src="https://img.shields.io/badge/License-BUSL--1.1-green?style=flat-square" /></a>
</p>

<p align="center">
  <a href="docs/SHOWCASE_GUIDE.md">
    <img src="docs/images/readme/01-orders-workspace.png" alt="BizApps Orders — Executive Order-to-Cash Overview, Open Balances, Overdue AR & Work Queues" width="100%" />
  </a>
</p>

---

**BizApps Orders** treats products, pricing, customer orders, payments, receivables, and recurring subscriptions as aspects of **one unified business event** — shipping them together as a single **MemberJunction Open App**.

The architecture is deliberately lean: **a confirmed `OrderHeader` IS the receivable (`Balance = TotalGross - AmountPaid`)** — there is no redundant Invoice entity to drift out of sync. Confirming an order atomically resolves role-based GL accounts, books balanced journal entries into [BizApps Accounting](https://github.com/MemberJunction/bizapps-accounting), spawns active recurring `Subscriptions` and `SubscriptionTerms`, and provisions `EntitlementGrants`.

> **Explore the full interactive walkthrough:** Read the public **[International Cheese Federation (More Cheese) Showcase Guide (`docs/SHOWCASE_GUIDE.md`)](docs/SHOWCASE_GUIDE.md)** walking through ICF creamery memberships, World Cheese Congress pavilion booths, wire/ACH/card settlements, open AR aging, and live Chief of Staff AI billing briefings.
>
> **Deep technical reference:** [`docs/HOW_THE_SYSTEM_WORKS.md`](docs/HOW_THE_SYSTEM_WORKS.md) and [`docs/ERD.md`](docs/ERD.md).

---

## Visual Tour: International Cheese Federation Showcase

All screenshots below are captured live at HiDPI (`1440x900 @2x`, zero console errors) from our self-contained **More Cheese / International Cheese Federation (ICF)** showcase seed (`pnpm run seed:showcase`). See [`docs/README_SCREENSHOTS_PLAYBOOK.md`](docs/README_SCREENSHOTS_PLAYBOOK.md) to refresh visuals anytime.

### 1. Confirmed Order Detail (`Order = Receivable`)
Inspect multi-line pricing, service periods, payment settlement progress, and direct drill-through to auto-booked balanced Accounting journal entries on Alpine Heritage Cheese Co-op's `$22,900` Platinum Pavilion & Membership order.

![Order Detail Form — Confirmed Order-as-Receivable](docs/images/readme/02-order-detail-form.png)

### 2. Payments Ledger & Reconciliation
Track Wire Transfer, ACH, and Credit Card collections (`$48,560` received across 4 payments), separate gateway processing fees (`$125.00`, `0.26%` effective rate — recorded as expense without distorting customer balances), and confirm 100% allocation.

![Payments Ledger — Wire, ACH & Card Settlements](docs/images/readme/03-payments-ledger.png)

### 3. Receivables & Open AR Aging
Monitor real-time customer balances and aging buckets (`Current` vs. `1–30` / `31–60` / `61+` days) directly off confirmed orders — surfacing `$22,800.00` open AR (`$12,450.00` past due on Hokkaido Artisan Dairy Guild's pavilion deposit balance and `$10,350.00` current on Vermont Cave Affineurs Collective).

![Receivables & AR Aging](docs/images/readme/04-receivables-aging.png)

### 4. Subscriptions, Terms & Renewals
Automatically spawn `Active` recurring creamery and associate memberships with straight-line revenue recognition schedules (`EvenOverTime`), auto-renewal settings, and term history whenever a membership order confirms.

![Subscriptions & Terms Lifecycle](docs/images/readme/05-subscriptions-lifecycle.png)

### 5. Product Catalog & Price Lists
Manage multi-type catalogs (`Membership`, `Event`, `PhysicalGood`, `DigitalGood`, `Bundle`, `Subscription`, `Service`) with date-effective `PriceLists`, tiered pricing, and zero hardcoded GL account columns.

![Product Catalog & Price Schedule](docs/images/readme/06-product-catalog-pricing.png)

### 6. Chief of Staff AI Orders & AR Copilot
Ask MemberJunction's Chief of Staff (bound with `Get Records`, `Get Record`, and `Generate Invoice`) for instant, grounded briefings across open receivables, captured payments, active subscriptions, pending quotes, and stored-value member credits.

![Chief of Staff AI Orders Copilot](docs/images/readme/07-chief-of-staff-orders-copilot.png)

---

## Architecture

```mermaid
flowchart LR
    CAT["Catalog & PriceLists (Products, Tiers, Promotions)"] --> ORD["OrderHeader & OrderLine (Confirmed Order = Receivable)"]
    ORD -->|Atomic Confirm Hook| ACCT["BizApps Accounting (Balanced Subledger JEs)"]
    ORD -->|Membership Lines| SUB["Subscriptions, Terms & Entitlement Grants"]
    PAY["PaymentHeader & PaymentLine (Wire, ACH, Stripe, Stored Value)"] -->|Balance = Gross - Paid| ORD
    PAY -->|Captured Settlement| ACCT
    ORD -->|Open AR & Renewal Feed| FPNA["BizApps FP&A (13-Week Cash & Empirical DSO)"]
    ORD -->|Live Read Tools & Generate Invoice| COS["Chief of Staff AI Orders Skill"]
```

---

## What This Is — and Is Not

| This IS | This is NOT |
|---|---|
| Unified transactional substrate: products, pricing, orders, payments, subscriptions & entitlements | A general ledger (emits balanced JEs into BizApps Accounting) |
| **Order as the A/R primitive** — confirmed order *is* the receivable & bill | A separate Invoice table (customer invoices & statements are rendered reports) |
| Multi-company native — each order line books its own single-company JE | A tax rate authority (consumes Accounting's tax snapshots + pluggable `BaseTaxJurisdictionResolver`) |
| Payment-provider agnostic (Stripe, Bill.com, Manual/Wire/ACH via `RegisterClass`) | A contract clause lifecycle engine (see [BizApps Contracts](https://github.com/MemberJunction/bizapps-contracts)) |
| Reversal-disciplined — returns, refunds, bank returns & credit memos emit linked reversals | A CRM (party master lives in [BizApps Common](https://github.com/MemberJunction/bizapps-common)) |

---

## Installation

Install into any MemberJunction environment via the [MJ CLI](https://github.com/MemberJunction/MJ/tree/main/packages/MJCLI):

```bash
mj app install https://github.com/MemberJunction/bizapps-orders
```

The CLI automatically resolves [BizApps Common](https://github.com/MemberJunction/bizapps-common), [BizApps Tasks](https://github.com/MemberJunction/bizapps-tasks), and [BizApps Accounting](https://github.com/MemberJunction/bizapps-accounting).

---

## Packages

| Package | Role |
|---|---|
| **`@mj-biz-apps/orders-entities`** | Strongly-typed entity subclasses (`OrderHeaderEntity`, `PaymentHeaderEntity`), pricing engine, `OrdersEngine` lookup cache, and typed Remote Operation contracts |
| **`@mj-biz-apps/orders-actions`** | Generated MemberJunction Action subclasses |
| **`@mj-biz-apps/orders-core-entities-server`** | Server `Save()` hooks (confirm-to-book, numbering, totals, balance/fulfillment maintenance), `OrderJournalEntryFactory`, Remote Operations & payment drivers |
| **`@mj-biz-apps/orders-server`** | Server bootstrap (`LoadBizAppsOrdersServer`), GraphQL resolvers, checkout edge & webhook extensions, and `Generate Invoice` / renewal actions |
| **`@mj-biz-apps/orders-ng`** | 5-section Explorer application (`Orders`, `Payments`, `Receivables`, `Subscriptions`, `Catalog`) built on `@memberjunction/ui-primitives-core/angular` & `@memberjunction/ng-dashboard-viewer` with `UserInfoEngine`-backed view preferences, custom forms, party overview panels & embeddable Checkout Widget |

---

## Testing & Showcase Quickstart

```bash
# 1. Install & build
pnpm install
pnpm run build

# 2. Run Vitest unit suite (CI test gate)
pnpm run test:unit

# 3. Seed the self-contained More Cheese (ICF) Orders showcase (idempotent)
pnpm run seed:showcase

# 4. Run live end-to-end Order=Receivable, Subscriptions, GraphQL CRUD, wire auth & CoS AI tests
pnpm run test:integration:live

# 5. Refresh all 7 HiDPI marketing screenshots (0 console errors, < 500 KB PNGs)
pnpm run screenshots:refresh -- --url http://localhost:4208 --out docs/images/readme
```

---

## Documentation

| Document | Description |
|---|---|
| **[More Cheese Showcase Guide](docs/SHOWCASE_GUIDE.md)** | Complete public ICF order-to-cash walkthrough, security matrix & Chief of Staff AI prompts |
| [README Screenshots Playbook](docs/README_SCREENSHOTS_PLAYBOOK.md) | Repeatable HiDPI screenshot capture & visual QA workflow |
| [How the System Works](docs/HOW_THE_SYSTEM_WORKS.md) | Current architecture, invariants & scope |
| [Notifications Guide](docs/NOTIFICATIONS.md) | Unified Inbox notification types (`Payment Needs Review`, `Orders: Approval Outcome`), `OrdersApprovalDetailPlugin`, deduplication & internal vs. external boundary |
| [Entity-Relationship Diagram](docs/ERD.md) | Complete `__mj_BizAppsOrders` schema reference |
| [Checkout Widget & Session Architecture](docs/checkout-widget-and-session-architecture.md) | Embeddable web-component checkout & server edge routes |
| [UI Architecture](docs/ui-architecture.md) | Binding Angular rules (no data-access service layer) |
| [CLAUDE.md](CLAUDE.md) | Contributor commands, 5-rule caching standard & migration locks |

---

## License

Business Source License 1.1 — see [LICENSE](./LICENSE) for details.

<p align="center">
  Built on <a href="https://github.com/MemberJunction/MJ">MemberJunction</a> — the metadata-driven application platform.
</p>
