# BizApps Orders — More Cheese (ICF) Public Showcase Guide

Welcome to the live functional and architectural walkthrough of **`MemberJunction/bizapps-orders`**, demonstrated through the **International Cheese Federation (ICF)** — our 100% synthetic, public-safe global trade association showcase.

Every order, payment allocation, open receivable, auto-spawned subscription, balanced Accounting journal entry, and Chief of Staff briefing below is reproducibly seeded by `pnpm run seed:showcase` and verified live by `pnpm run test:integration:live`.

---

## 1. The International Cheese Federation (ICF) Order-to-Cash World

BizApps Orders operates on **`ICF-HQ`** (*International Cheese Federation HQ*, Madison, WI) across 6 member creameries and corporate sponsors:

| Order | Customer Organization | Status | Total Gross | Paid | Open AR Balance | Highlights |
|---|---|---|---|---|---|---|
| `ORD-000001` | **Alpine Heritage Cheese Co-op** | `Confirmed` | `$22,900` | `$22,900` (`PAY-ICF-2026-001`, Wire) | `$0` | Platinum Pavilion (`20x20`), Annual Creamery Membership, 4 Delegate Passes |
| `ORD-000002` | **Verhoeven & Daughters Creamery** | `Confirmed` | `$8,900` | `$8,900` (`PAY-ICF-2026-002`, ACH) | `$0` | Annual Creamery Membership, Artisan Booth, 2 Lab Calibration Kits |
| `ORD-000003` | **Womack Farmstead Dairy** | `Confirmed` | `$4,310` | `$4,310` (`PAY-ICF-2026-003`, Card) | `$0` | Annual Membership, 3 Delegate Passes, 2 Appellation Guides (`$125` processing fee) |
| `ORD-000004` | **Hokkaido Artisan Dairy Guild** | `Confirmed` | `$24,900` | `$12,450` (`PAY-ICF-2026-004`, Wire) | **`$12,450`** | 50% Pavilion wire deposit settled; remaining `$12,450` open AR |
| `ORD-000005` | **Vermont Cave Affineurs Collective** | `Confirmed` | `$10,350` | `$0` | **`$10,350`** | Net 30 current receivable (Artisan Booth, Membership, 3 Lab Kits) |
| `ORD-000006` | **Novacek Starter Cultures GmbH** | `Quoted` | `$23,600` | `$0` | — | FY2027 Platinum Pavilion & Associate Renewal Quote (Net 45) |
| `ORD-000007` | **Verhoeven & Daughters Creamery** | `Draft` | `$5,470` | `$0` | — | Q1 Additional Calibration Kits & Guides Draft |

Plus **5 auto-spawned Active Subscriptions** (4 Creamery + 1 Associate) and **`ICF-CREDIT-VERHOEVEN`** (`$2,500` active Stored Value member credit).

### Personas & Wire Authorization

| Persona | Email | Roles | Orders Access |
|---|---|---|---|
| **Claire Dubois** *(Presenter)* | `claire.dubois@morecheese.org` | `Owner`, `Finance`, `CFO`, `Senior Finance (AR)` | Full read/write across Orders, Payments, Receivables, Subscriptions & Catalog |
| **Marco Bellini** | `marco.bellini@morecheese.org` | `Developer`, `Finance`, `Senior Finance (AR)` | Reads open AR orders, payments & subledger linkages |
| **Astrid Lindqvist** | `astrid.lindqvist@morecheese.org` | `UI` (non-finance member) | Hard-blocked from creating or mutating `Order Headers` over GraphQL |

---

## 2. Executive Visual Walkthrough

### Orders Workspace (`/app/orders`)

Unified order intake and lifecycle tracking across `Confirmed`, `Quoted`, and `Draft` ICF orders — where every confirmed order IS the receivable (`Balance = TotalGross - AmountPaid`).

![Orders Workspace](./images/readme/01-orders-workspace.png)

### Order Detail Form (`ORD-000001`)

Inspect multi-line pricing, service periods, payment allocation status, and automatic Accounting journal-entry booking on Alpine Heritage Cheese Co-op's `$22,900` Platinum Pavilion & Membership order.

![Order Detail Form](./images/readme/02-order-detail-form.png)

### Payments Ledger (`Payments`)

Review captured Wire, ACH, and Credit Card settlements (`PAY-ICF-2026-001` through `004`), gateway processing fees, and exact order allocations.

![Payments Ledger](./images/readme/03-payments-ledger.png)

### Receivables & Open AR Aging (`Receivables`)

Monitor `$22,800` in open receivables across Hokkaido Artisan Dairy Guild (`$12,450` post-deposit balance) and Vermont Cave Affineurs Collective (`$10,350` Net 30 current balance) without any separate Invoice table.

![Receivables & AR Aging](./images/readme/04-receivables-aging.png)

### Subscriptions & Renewals (`Subscriptions`)

Inspect all 5 automatically spawned annual `Active` Creamery and Associate Memberships with straight-line revenue recognition (`EvenOverTime`) and renewal schedules.

![Subscriptions & Renewals](./images/readme/05-subscriptions-lifecycle.png)

### Product Catalog & Price Lists (`Catalog`)

Browse 7 active ICF products across 4 categories (`ICF-MEM`, `ICF-WCC`, `ICF-LAB`, `ICF-PUB`) governed by the `ICF-2026-STD` price schedule and role-based GL account resolution (zero GL columns on products!).

![Product Catalog & Pricing](./images/readme/06-product-catalog-pricing.png)

---

## 3. Chief of Staff AI Orders & AR Copilot

BizApps Orders ships the **`Orders, Billing & Subscriptions`** Chief of Staff skill bound with `Get Records`, `Get Record`, and `Generate Invoice`:

> **Sample Executive Prompt:**
> *"Give me an executive Orders, Receivables, and Subscriptions briefing for the International Cheese Federation (ICF) right now without asking follow-up questions. List our confirmed orders with open AR balances, recent captured payments, active creamery/associate subscriptions, and any open quotes or stored value member credits."*

![Chief of Staff AI Orders Copilot](./images/readme/07-chief-of-staff-orders-copilot.png)

---

## 4. Live Integration Test Matrix (`pnpm run test:integration:live`)

| Check | Category | What It Proves |
|---|---|---|
| `L1` | Order = Receivable & GL Booking | All 5 confirmed orders satisfy `Balance = TotalGross - AmountPaid` (`$22,800` open AR) and `15/15` confirmed lines auto-booked balanced Accounting JEs |
| `L2` | Subscription Auto-Spawn | All 5 active ICF membership subscriptions & terms spawned automatically on order confirm |
| `L3` | Live GraphQL CRUD & Stored Value | Ephemeral Draft order create/delete round-trip over GraphQL + `$2,500` `ICF-CREDIT-VERHOEVEN` verification |
| `R1`–`R3` | Multi-Persona Wire Auth | Claire (CFO) & Marco (Controller) read orders/AR/payments; Astrid (`UI`-only) is blocked from creating `OrderHeader` |
| `AI1` | Live-LLM Chief of Staff | Grounds live ICF open AR, captured payments, active subscriptions & member credit with real tokens and `0` mutations |

---

## 5. Reproducing Locally

```bash
pnpm run seed:showcase
pnpm run test:integration:live
pnpm run screenshots:refresh -- --url http://localhost:4208 --out docs/images/readme
```
