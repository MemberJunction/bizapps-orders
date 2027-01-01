# BizApps Orders — README & Showcase Screenshot Playbook

Repeatable, zero-hand-cropping pipeline keeping `README.md`, `docs/SHOWCASE_GUIDE.md`, and `docs/images/readme/*.png` synchronized with `MemberJunction/bizapps-orders`.

## 1. Quick Refresh Commands

```bash
# 1. Seed or re-seed the ICF Orders showcase (idempotent)
pnpm run seed:showcase

# 2. Verify live Order=Receivable invariants, Subscriptions, CRUD, wire auth & CoS AI
pnpm run test:integration:live

# 3. Capture & optimize all 7 HiDPI marketing screenshots (0 console errors, < 500 KB)
pnpm run screenshots:refresh -- --url http://localhost:4208 --out docs/images/readme

# 4. Run the 15-scenario compiled Angular Playwright UX regression suite & refresh docs/images/omnibus/*.png
pnpm run test:ux
pnpm run screenshots:omnibus
```

## 2. Canonical Shot Manifest

| # | Filename | Section / Route | Key Visual Proof Points |
|---|---|---|---|
| 01 | `01-orders-workspace.png` | `/app/orders` (`Orders`) | 7 ICF orders across Confirmed/Paid, Partial AR, Open AR, Quoted & Draft |
| 02 | `02-order-detail-form.png` | `Orders` -> `ORD-000001` | Confirmed Order-as-Receivable with lines, payments & Accounting links |
| 03 | `03-payments-ledger.png` | `Payments` | Wire, ACH & CreditCard settlements allocated to confirmed orders |
| 04 | `04-receivables-aging.png` | `Receivables` | Open AR balances (`$12,450` Hokkaido deposit balance, `$10,350` Vermont) |
| 05 | `05-subscriptions-lifecycle.png` | `Subscriptions` | 5 auto-spawned active Creamery & Associate memberships + terms |
| 06 | `06-product-catalog-pricing.png` | `Catalog` | 7 active ICF products across 4 categories & `ICF-2026-STD` price list |
| 07 | `07-chief-of-staff-orders-copilot.png` | `/app/chat` | Grounded live Chief of Staff Orders, Receivables & Subscriptions briefing |

## 3. Pre-Commit Verification Gate

```bash
# Verify every email in docs, scripts, skills, and tests uses the public @morecheese.org showcase domain
grep -rnE "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}" README.md docs/ scripts/ .claude/ .agents/ test-harnesses/ | grep -v "@morecheese.org" || echo "Clean"

ls -lh docs/images/readme/*.png
pnpm run test:unit
```
