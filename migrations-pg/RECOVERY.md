# PostgreSQL Migration Recovery Note

No production PostgreSQL host ran `@mj-biz-apps/orders` prior to PostgreSQL 17 migration parity (PR #1212). Pre-parity releases (`v5.56.0` and earlier) did not ship a complete PostgreSQL migration chain and could only leave a partial schema/history on a dev or test database.

## Recovering a dev/test host with a partial pre-parity (`v5.56.0`) install

Because parity backfills earlier versioned migrations (starting at `B202607061431` / `V202607061432`), Skyway's default strict ordering will refuse a host that already recorded a later pre-parity version (for example, `Detected resolved migration not applied to database: 202607061432`).

If you have a dev/test PostgreSQL database in that state, recover with one of the following options:

1. **Recommended (clean reset):** Drop the `__mj_bizappsorders` schema (including its `flyway_schema_history` table) and re-run migrations cleanly:
   ```sql
   DROP SCHEMA IF EXISTS __mj_bizappsorders CASCADE;
   ```
2. **One-time out-of-order apply:** Set `outOfOrder: true` in your Skyway configuration once so Skyway applies the backfilled earlier migrations, then restore `outOfOrder: false` for subsequent runs.
