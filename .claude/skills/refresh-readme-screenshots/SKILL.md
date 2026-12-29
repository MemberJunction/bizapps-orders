---
name: refresh-readme-screenshots
description: Deterministically re-seed the International Cheese Federation (More Cheese) order-to-cash world, capture 7 HiDPI marketing screenshots for README.md and docs/SHOWCASE_GUIDE.md, optimize them under 500 KB, and verify the visual QA checklist.
---

# Refresh README Screenshots (`bizapps-orders`)

Use this skill whenever Orders, Payments, Receivables, Subscriptions, Catalog UI sections, custom forms, or Chief of Staff billing briefings change in `MemberJunction/bizapps-orders` and the flagship screenshots in `docs/images/readme/` + root `README.md` + `docs/SHOWCASE_GUIDE.md` need a fresh capture.

This skill implements the reusable **BizApps More Cheese README Showcase** pattern documented in [`docs/README_SCREENSHOTS_PLAYBOOK.md`](../../../docs/README_SCREENSHOTS_PLAYBOOK.md).

---

## Prerequisites

1. **Isolated workspace & database** with MJ core, `bizapps-common`, `bizapps-tasks`, `bizapps-accounting`, and `bizapps-orders` migrations applied + `metadata/` synced from an isolated staging copy.
2. **Live servers running** with `MJ_DEV_AUTH_ENABLED=true`, `MJ_DEV_AUTH_DEFAULT_EMAIL=claire.dubois@morecheese.org`, active LLM keys for Shot 07, and `MJExplorer` (`AUTH_TYPE: 'local'`, e.g. `http://localhost:4208`).
3. **Playwright CLI** (`playwright-cli`) on PATH or `~/.nvm/versions/node/*/bin/playwright-cli`, plus `sharp` or macOS `sips` for `< 500 KB` PNG optimization.

---

## Step-by-Step Procedure

### Step 1 — Seed (or Re-Seed) the More Cheese (ICF) Orders World

```bash
pnpm run seed:showcase
```

Seeds 6 ICF member creameries & corporate sponsors, 4 product categories, `ICF-2026-STD` price list, 7 active products, 7 representative orders (`Confirmed/Paid`, `Confirmed/Partial AR`, `Confirmed/Open AR`, `Quoted`, `Draft` — auto-booking 15 balanced Accounting JEs & 5 active Subscriptions), 4 captured payments (`Wire`, `ACH`, `CreditCard`), and 1 active `$2,500` Stored Value Account (`ICF-CREDIT-VERHOEVEN`).

### Step 2 — Run the Automated HiDPI Capture Script

```bash
pnpm run screenshots:refresh -- \
  --url http://localhost:4208 \
  --out docs/images/readme
```

Canonical 7-shot manifest (`1440×900 @2x`, `0` console errors, `< 500 KB` each):

| File | Surface |
|---|---|
| `01-orders-workspace.png` | Orders Workspace — Confirmed Receivables, Quotes & Drafts |
| `02-order-detail-form.png` | Order Detail Form (`ORD-000001` Alpine Heritage Co-op) |
| `03-payments-ledger.png` | Payments Ledger (`Wire`, `ACH`, `CreditCard` Settlements) |
| `04-receivables-aging.png` | Receivables & Open AR Aging (`$22,800` Open Balance) |
| `05-subscriptions-lifecycle.png` | Active Recurring Creamery & Associate Subscriptions |
| `06-product-catalog-pricing.png` | Product Catalog & `ICF-2026-STD` Price Schedule |
| `07-chief-of-staff-orders-copilot.png` | Chief of Staff AI Orders & AR Briefing (`/app/chat`) |

### Step 3 — Mandatory Visual QA Inspection (NEVER Skip!)

Inspect **every single PNG** (`docs/images/readme/01..07.png`) against all 7 gates:
1. Zero console errors, toast errors, empty tables, or spinners.
2. Zero raw UUIDs or unrounded currency floats.
3. Zero clipped headers or overflowing action bars inside `1440×900`.
4. 100% public-safe More Cheese / ICF data (`@morecheese.org` personas only).
5. Order balances match `TotalGross - AmountPaid` across Orders, Payments & Receivables.
6. Grounded live AI briefing (Shot 07) citing real ICF open AR, payments, subscriptions & stored value credit.
7. Crisp HiDPI PNGs all `< 500 KB`.
