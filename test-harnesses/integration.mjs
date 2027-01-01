/**
 * Standalone dispatcher for the integration suite.
 *
 * Resolves bundles from the SAME `IntegrationCheckRegistry` that `mj test` uses, so there is no
 * drift between the two execution paths — this script is the fast inner loop (no metadata push, no
 * driver, a stack trace on failure), and `mj test suite --name "BizApps Orders Integration"` is the
 * one that runs in CI and records results.
 *
 * Usage:
 *   node test-harnesses/integration.mjs                   # world + every domain bundle
 *   node test-harnesses/integration.mjs --world-only      # prerequisite catalog-world only
 *   node test-harnesses/integration.mjs --shard=1/3       # domain shard 1 of 3 (after --world-only)
 *   node test-harnesses/integration.mjs --list            # print JSON plan (no DB required)
 *   node test-harnesses/integration.mjs subscriptions     # one or more bundles
 *   node test-harnesses/integration.mjs subscriptions.SB5 # a single check
 */
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { openSync, closeSync, readFileSync, unlinkSync, writeFileSync } from 'node:fs';

const here = path.dirname(fileURLToPath(import.meta.url));

/** Prerequisite world bundle — must run before any sharded domain bundles. */
export const WORLD_BUNDLES = ['catalog-world'];

/**
 * Domain bundles in dependency-free order — each owns its own fixture and partitions cleanly across
 * shards. The three slowest bundles (`entitlements`, `volume`, `subscription-renewal`) occupy
 * indices 0, 1, 2 so 3-way round-robin sharding (`idx % 3`) spreads them onto 3 distinct workers.
 */
export const DOMAIN_BUNDLES = [
    'entitlements',
    'volume',
    'subscription-renewal',
    'order-booking',
    'revenue-recognition',
    'subscriptions',
    'subscription-cancellation',
    'payments-rollups',
    'payment-ledger',
    'intercompany',
    'account-credit',
    'pricing',
    'promotions',
    'charges',
    'tax',
    'composition',
    'returns',
    'gift-cards',
    'bundles',
    'fulfillment',
    'capture-payment',
    'advance-order-state',
    'invoicing',
    'order-status',
    'payment-terms',
    'arithmetic-edges',
    'concurrency',
    'events',
    'orders-isa',
    'line-subscriber',
    'entitlement-read',
    'payment-providers',
    'ach-settlement',
    'embedded-payment-detail',
    'payment-schedule',
    'schedule-replace',
    'payment-deposit',
    'contract-reversal',
    'concessions',
    'term-extension',
    'amount-change',
    'term-shift',
    'party-roster',
    'progress-measurement',
    'outbound-events',
    'billcom-rail',
    'service-period-lock',
    'free-orders',
    'shipping',
    'standing-orders',
];

export const ALL_BUNDLES = [...WORLD_BUNDLES, ...DOMAIN_BUNDLES];

export function ParseShardSpec(spec) {
    if (typeof spec !== 'string' || !/^\d+\/\d+$/.test(spec.trim())) {
        return { error: `Invalid --shard spec '${String(spec)}'. Expected K/N (1-indexed), e.g. 1/3.` };
    }
    const [idxStr, totalStr] = spec.trim().split('/');
    const index = Number(idxStr);
    const total = Number(totalStr);
    if (!Number.isInteger(index) || !Number.isInteger(total) || total < 1 || index < 1 || index > total) {
        return { error: `Invalid --shard bounds '${spec}': index must satisfy 1 <= index <= total.` };
    }
    return { index, total };
}

export function PartitionBundles(bundles, shard) {
    if (!shard) return [...bundles];
    return bundles.filter((_, idx) => idx % shard.total === shard.index - 1);
}

function parseCliArgs(argv) {
    const only = [];
    let listOnly = false;
    let worldOnly = false;
    let shard = null;

    for (let i = 0; i < argv.length; i++) {
        const arg = argv[i];
        if (arg === '--list') {
            listOnly = true;
        } else if (arg === '--world-only') {
            worldOnly = true;
        } else if (arg === '--shard') {
            const val = argv[i + 1];
            if (!val || val.startsWith('-')) {
                console.error('--shard requires a K/N value (e.g. --shard 1/3).');
                process.exit(2);
            }
            const parsed = ParseShardSpec(val);
            if (parsed.error) {
                console.error(parsed.error);
                process.exit(2);
            }
            shard = parsed;
            i++;
        } else if (arg.startsWith('--shard=')) {
            const parsed = ParseShardSpec(arg.slice('--shard='.length));
            if (parsed.error) {
                console.error(parsed.error);
                process.exit(2);
            }
            shard = parsed;
        } else if (arg.startsWith('-')) {
            console.error(`Unknown option: ${arg}`);
            process.exit(2);
        } else {
            only.push(arg);
        }
    }

    if (worldOnly && shard) {
        console.error('--world-only cannot be combined with --shard.');
        process.exit(2);
    }

    return { only, listOnly, worldOnly, shard };
}

const { only, listOnly, worldOnly, shard } = parseCliArgs(process.argv.slice(2));
const requested = only.length
    ? only
    : worldOnly
        ? WORLD_BUNDLES
        : shard
            ? PartitionBundles(DOMAIN_BUNDLES, shard)
            : ALL_BUNDLES;

if (listOnly) {
    console.log(JSON.stringify({
        worldBundles: WORLD_BUNDLES,
        domainBundles: DOMAIN_BUNDLES,
        shard: shard ? `${shard.index}/${shard.total}` : null,
        worldOnly,
        selected: requested,
    }, null, 2));
    process.exit(0);
}

const dotenv = await import('dotenv');
dotenv.default.config({ path: path.resolve(here, '..', '.env'), quiet: true });

const { importAccountingPackage, importServerPeer } = await import('./resolve-app-packages.mjs');

// Resolve `mssql` from `@memberjunction/sqlserver-dataprovider` so `pool` and
// `setupSQLServerClient(pool)` always share the exact same `mssql`/`tedious` major
// version (e.g. mssql@11 on MJ 6.1 vs mssql@12 on MJ 6.2+).
const requireFromSqlProvider = createRequire(import.meta.resolve('@memberjunction/sqlserver-dataprovider'));
const sql = requireFromSqlProvider('mssql');

/**
 * ONE RUN PER DATABASE AT A TIME, ENFORCED.
 *
 * Two concurrent runs against the SAME database fight over `OrderSequence`, which every confirm
 * takes under UPDLOCK/HOLDLOCK to mint a gap-free order number. Scoping the lock file by database
 * name keeps that protection intact locally while letting CI execute shards in parallel against
 * separate cloned databases (e.g. `orders_s1`, `orders_s2`, `orders_s3`).
 */
const lockDbSuffix = (process.env.DB_DATABASE || 'default').replace(/[^A-Za-z0-9_.-]/g, '_');
const LOCK = path.resolve(here, `.integration.${lockDbSuffix}.lock`);

function acquireLock() {
    try {
        // 'wx' fails if the file exists — the atomic part.
        closeSync(openSync(LOCK, 'wx'));
    } catch {
        let holder = null;
        try {
            holder = JSON.parse(readFileSync(LOCK, 'utf8'));
        } catch {
            // Unreadable lock: treat as stale rather than deadlocking on a corrupt file.
        }
        const alive = holder?.pid != null && isRunning(holder.pid);
        if (alive) {
            console.error(
                `\n  Another integration run is already going (pid ${holder.pid}, started ${holder.startedAt}).\n` +
                `  Refusing to start a second one.\n\n` +
                `  Two runs contend for the OrderSequence lock that every confirm takes, and the loser\n` +
                `  times out reporting 'Error executing SQL' — which looks like a broken engine rather\n` +
                `  than contention. Wait for the other run, or kill pid ${holder.pid}.\n`,
            );
            process.exit(2);
        }
        console.warn(`  Clearing a stale lock from pid ${holder?.pid ?? 'unknown'} (no longer running).`);
        try { unlinkSync(LOCK); } catch { /* raced with another cleanup; the write below settles it */ }
        closeSync(openSync(LOCK, 'w'));
    }
    writeFileSync(LOCK, JSON.stringify({ pid: process.pid, startedAt: new Date().toISOString() }));
}

function isRunning(pid) {
    try {
        // Signal 0 checks for existence without touching the process.
        process.kill(pid, 0);
        return true;
    } catch (e) {
        // EPERM means it exists but belongs to somebody else — still running.
        return e?.code === 'EPERM';
    }
}

function releaseLock() {
    try { unlinkSync(LOCK); } catch { /* already gone */ }
}

acquireLock();
// Released however this ends — a normal finish, a thrown error, or Ctrl-C.
process.on('exit', releaseLock);
for (const signal of ['SIGINT', 'SIGTERM']) {
    process.on(signal, () => { releaseLock(); process.exit(130); });
}

const { DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME, DB_PASSWORD, DB_PLATFORM } = process.env;
const isPostgres = (DB_PLATFORM ?? '').trim().toLowerCase() === 'postgresql';
const mjCoreSchema = process.env.MJ_CORE_SCHEMA || '__mj';

// UserCache moved packages in MJ #3734 (no re-export left behind).
const { UserCache } = await import('@memberjunction/generic-database-provider');
let pool = null;
let provider;
let closePool = async () => undefined;

if (isPostgres) {
    const requireFromCli = createRequire(import.meta.resolve('@memberjunction/cli'));
    const pgProvPath = requireFromCli.resolve('@memberjunction/postgresql-dataprovider');
    const { MJPostgresTypes, PostgreSQLDataProvider, PostgreSQLProviderConfigData } = await import(pgProvPath);
    const requireFromPgProv = createRequire(pgProvPath);
    const pg = requireFromPgProv('pg');
    const { SetProvider } = await import('@memberjunction/core');

    const pgPool = new pg.Pool({
        host: DB_HOST,
        port: Number(DB_PORT ?? 5432),
        database: DB_DATABASE,
        user: DB_USERNAME,
        password: DB_PASSWORD,
        ssl: false,
        max: 10,
        min: 1,
        types: MJPostgresTypes,
    });
    const pgConfigData = new PostgreSQLProviderConfigData(
        {
            Host: DB_HOST,
            Port: Number(DB_PORT ?? 5432),
            Database: DB_DATABASE,
            User: DB_USERNAME,
            Password: DB_PASSWORD,
            SSL: false,
            MaxConnections: 10,
            MinConnections: 1,
        },
        mjCoreSchema,
        1,
    );
    const pgProvider = new PostgreSQLDataProvider();
    if (!(await pgProvider.ConfigWithSharedPool(pgConfigData, pgPool))) {
        throw new Error('PostgreSQLDataProvider.ConfigWithSharedPool failed.');
    }
    SetProvider(pgProvider);
    provider = pgProvider;
    closePool = async () => {
        if (typeof pgProvider.Dispose === 'function') await pgProvider.Dispose();
        await pgPool.end();
    };
} else {
    pool = await new sql.ConnectionPool({
        server: DB_HOST,
        port: Number(DB_PORT ?? 1433),
        database: DB_DATABASE,
        user: DB_USERNAME,
        password: DB_PASSWORD,
        options: { trustServerCertificate: true, encrypt: false },
        pool: { max: 10, min: 1 },
        // GIVE A CONFIRM LONGER THAN THE LIBRARY DEFAULT.
        //
        // `mssql` defaults `requestTimeout` to 15s. Confirming an order writes one journal entry PER
        // LINE through accounting's remote operation, inside one transaction — and the volume bundle
        // runs eighty of those back to back. Under sustained load a single request occasionally crossed
        // 15s and the confirm failed with `Timeout: Request failed to complete in 15000ms`, surfacing as
        // "journal entry save failed (rolled back): unknown error" in a DIFFERENT check on every run.
        //
        // That reads exactly like a real intermittent defect, and it cost several full-suite runs to
        // characterise. The operations are not slow because anything is wrong; they are slow because
        // this is a laptop running SQL Server in Docker alongside everything else. 60s is a budget that
        // reflects what booking actually costs here, and it still fails loudly on anything genuinely
        // hung rather than waiting forever.
        requestTimeout: 60_000,
    }).connect();

    const { setupSQLServerClient, SQLServerProviderConfigData } = await import(
        '@memberjunction/sqlserver-dataprovider'
    );
    provider = await setupSQLServerClient(
        new SQLServerProviderConfigData(pool, mjCoreSchema),
    );
    closePool = async () => {
        await pool.close();
    };
}

await UserCache.Instance.Refresh(provider);
const user = UserCache.Users.find((u) => u?.Type?.trim().toLowerCase() === 'owner') ?? UserCache.Users[0];
if (!user) throw new Error('No context user in UserCache.');

// The apps' server classes: orders' entity subclasses do the booking, accounting's remote
// operation writes the ledger. Without both, the checks would exercise generated stubs. Common's
// registers the entity action its metadata binds to People and Organizations (#891).
await importServerPeer('@mj-biz-apps/common-server').then((m) => m.LoadBizAppsCommonServer?.());
await importAccountingPackage('@mj-biz-apps/accounting-server').then((m) => m.LoadBizAppsAccountingServer?.());
await import('@mj-biz-apps/orders-server').then((m) => m.LoadBizAppsOrdersServer?.());

const { IntegrationCheckRegistry } = await import('@memberjunction/testing-integration');
await import('@mj-biz-apps/orders-integration-tests'); // side effect: registers the bundles

const registry = IntegrationCheckRegistry.Instance;

/**
 * The context the checks receive. `Storage` is only read by MJ's own cache bundles, so a stub is
 * honest here — ours never touch it, and fabricating a real instrumented cache would mean claiming
 * to own the process for no benefit.
 */
const baseContext = {
    User: user,
    Provider: provider,
    Pool: pool,
    Schema: process.env.MJ_CORE_SCHEMA || '__mj',
    Storage: undefined,
};

let pass = 0;
let fail = 0;
const failures = [];

for (const request of requested) {
    const [bundle, localId] = request.includes('.') ? request.split('.') : [request, null];
    const checks = registry.GetBundle(bundle).filter((c) => !localId || c.Id === request);
    if (checks.length === 0) {
        console.error(`\n✖ no checks matched '${request}' — known bundles: ${registry.GetBundleNames().join(', ')}`);
        fail++;
        continue;
    }

    console.log(`\n=== ${bundle} (${checks.length} check${checks.length === 1 ? '' : 's'}) ===`);
    const ctx = { ...baseContext };
    const lifecycle = registry.GetLifecycle(bundle);

    try {
        if (lifecycle) await lifecycle.Setup(ctx);

        for (const check of checks) {
            const started = Date.now();
            try {
                await check.Fn(ctx);
                pass++;
                console.log(`  ✔ ${check.Name}  (${Date.now() - started}ms)`);
            } catch (e) {
                fail++;
                const message = String(e?.message ?? e).split('\n')[0];
                failures.push({ Id: check.Id, message, stack: e?.stack });
                console.log(`  ✖ ${check.Name}\n      ${message}`);
                // The nested part, for the same reason the bundle-setup path below prints it:
                // mssql puts the useful text ('Invalid column name X', 'The DELETE statement
                // conflicted with …') in `originalError`, and the first line of the outer message
                // is the useless 'Error executing SQL'. Without this a failing check says only
                // that SQL failed, which is indistinguishable from a broken engine and sends the
                // reader bisecting. The setup path already learned this; the check path had not.
                for (const key of ['originalError', 'precedingErrors']) {
                    const nested = e?.[key];
                    if (!nested) continue;
                    for (const n of Array.isArray(nested) ? nested : [nested]) {
                        console.log(`      ↳ ${n?.message ?? n}`);
                        if (n?.originalError?.message) console.log(`        ↳ ${n.originalError.message}`);
                    }
                }
            }
        }
    } catch (e) {
        // A Setup failure fails the bundle, not the run — the remaining bundles still get a chance.
        fail++;
        failures.push({ Id: `${bundle}.<setup>`, message: String(e?.message ?? e), stack: e?.stack });
        // Print the WHOLE thing. A setup failure kills every check in the bundle, and mssql puts
        // the useful part ('Invalid column name X') in nested properties rather than the first line
        // of the message — truncating it turns a two-minute fix into a bisect.
        console.log(`  ✖ bundle setup failed: ${String(e?.message ?? e)}`);
        for (const key of ['originalError', 'precedingErrors']) {
            const nested = e?.[key];
            if (!nested) continue;
            for (const n of Array.isArray(nested) ? nested : [nested]) {
                console.log(`      ↳ ${n?.message ?? n}`);
                if (n?.originalError?.message) console.log(`        ↳ ${n.originalError.message}`);
            }
        }
    } finally {
        // Guaranteed even on a mid-Setup crash, exactly as the driver does it.
        if (lifecycle) await lifecycle.Teardown(ctx).catch((e) => console.warn(`  teardown warn: ${e?.message}`));
    }
}

if (failures.length && process.env.IT_VERBOSE) {
    console.log('\n=== stacks ===');
    for (const f of failures) console.log(`\n--- ${f.Id} ---\n${f.stack}`);
}

console.log(`\n${fail === 0 && pass > 0 ? '✅' : '❌'} ${pass} passed, ${fail} failed\n`);
await closePool();
if (pass === 0 && fail === 0) {
    console.error('ERROR: 0 integration checks executed (vacuous pass prevented).');
    process.exit(1);
}
process.exit(fail === 0 ? 0 : 1);
