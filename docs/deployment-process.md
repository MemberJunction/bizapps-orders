# Deployment & Release Process

This repository follows the canonical BizApps deployment standard documented in
[`bizapps-common/docs/deployment-process.md`](https://github.com/MemberJunction/bizapps-common/blob/next/docs/deployment-process.md).

## Departures from the Standard

1. **PostgreSQL Dependency Install Order (`pg-migrations.yml`)**:
   - Orders tables reference **BizApps Common** and **BizApps Accounting** (which in turn references **BizApps Tasks**). When running `pg-migrations.yml` at release time, the fresh Postgres database is built in dependency order: MJ core → `bizapps-common` → `bizapps-tasks` → `bizapps-accounting` → `bizapps-orders` (configurable via `mj_tag`, `common_ref`, `tasks_ref`, `accounting_ref` inputs).
2. **Checkout Custom Element Bundle Build (`@mj-biz-apps/orders-ng`)**:
   - `@mj-biz-apps/orders-ng`'s `build` script runs `ngc && tsc-alias -f && npm run build:styles && npm run build:checkout-element`, emitting the standalone `<mj-orders-checkout>` custom-element bundle (`dist/checkout-element/main.js`) served by `@mj-biz-apps/orders-server`.
3. **Additional Workflow Reference**:
   - See [docs/workflows.md](workflows.md) for Orders-specific CI guardrails and check details.
