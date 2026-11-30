import { existsSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vitest/config';

const fromRoot = (rel: string): string => fileURLToPath(new URL(rel, import.meta.url));

function resolveUnhoistedPkg(pkgName: string): string | undefined {
    const req = createRequire(import.meta.url);
    try {
        return dirname(req.resolve(`${pkgName}/package.json`));
    } catch {
        // Git worktrees inside a joined workspace lack member-level node_modules.
    }
    const parts = pkgName.split('/');
    const prefix = `${pkgName.replace('/', '+')}@`;
    let dir = fromRoot('.');
    for (let i = 0; i < 6; i++) {
        const serverCandidate = join(dir, 'bizapps-orders', 'packages', 'Server', 'node_modules', ...parts);
        if (existsSync(join(serverCandidate, 'package.json'))) {
            return serverCandidate;
        }
        const pnpmDir = join(dir, 'node_modules', '.pnpm');
        if (existsSync(pnpmDir)) {
            for (const entry of readdirSync(pnpmDir)) {
                if (entry.startsWith(prefix)) {
                    const candidate = join(pnpmDir, entry, 'node_modules', ...parts);
                    if (existsSync(join(candidate, 'package.json'))) {
                        return candidate;
                    }
                }
            }
        }
        const parent = resolve(dir, '..');
        if (parent === dir) break;
        dir = parent;
    }
    return undefined;
}

const bodyParserDir = resolveUnhoistedPkg('body-parser');

/**
 * Root vitest config, so `npx vitest run` means the same thing everywhere — locally and in CI.
 *
 * This file used to alias `@mj-biz-apps/accounting-engine-base` to a hand-written stub, because the
 * package was unpublished and lived in a sibling repository — present through a symlink in a
 * developer's checkout, absent on a CI runner. That made `registry-parity.test.ts` unrunnable in CI,
 * which is the wrong test to lose: it is the anti-vacuity floor that catches a check bundle silently
 * dropping out of the integration suite, and it has caught exactly that twice.
 *
 * `@mj-biz-apps/accounting-engine-base@0.1.0` is now published, so the premise is gone. The suite
 * runs against the real engine and passes, which also confirms what the stub's design implied: the
 * stub threw on every call rather than no-oping, so nothing was ever quietly running against it.
 */
export default defineConfig({
    resolve: {
        // Resolve intra-repo packages to this checkout's own built dist outputs so git
        // worktrees inside a joined workspace never read stale artifacts from the main checkout.
        alias: [
            {
                find: /^@mj-biz-apps\/orders-entities$/,
                replacement: fromRoot('./packages/Entities/dist/index.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-actions$/,
                replacement: fromRoot('./packages/Actions/dist/index.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-core-entities-server\/testing$/,
                replacement: fromRoot('./packages/CoreEntitiesServer/dist/testing.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-core-entities-server$/,
                replacement: fromRoot('./packages/CoreEntitiesServer/dist/index.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-server$/,
                replacement: fromRoot('./packages/Server/dist/index.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-ng\/styles\/orders-kit\.css$/,
                replacement: fromRoot('./packages/Angular/dist/lib/styles/orders-kit.css'),
            },
            {
                find: /^@mj-biz-apps\/orders-ng\/checkout-element$/,
                replacement: fromRoot('./packages/Angular/dist/checkout-element/main.js'),
            },
            {
                find: /^@mj-biz-apps\/orders-ng$/,
                replacement: fromRoot('./packages/Angular/dist/public-api.js'),
            },
            ...(bodyParserDir
                ? [{ find: /^body-parser$/, replacement: bodyParserDir }]
                : []),
        ],
    },
    test: {
        // Relative to the repo root, so a package's own `test` script passes `--root ../..` and a
        // `packages/<Name>/` filter; a bare `vitest run` from a package directory finds nothing (#892).
        include: ['packages/*/src/**/*.test.ts', 'packages/*/src/**/*.spec.ts'],
        // Cold dynamic imports (e.g. OrderJournalEntryFactory or dual-instance ?copy= module loads)
        // can exceed the 5s default under full-suite parallel worker contention.
        testTimeout: 30_000,
        // Each package's tests are independent and none of them touch a database, so there is no
        // ordering requirement to preserve here.
        passWithNoTests: false,
        server: {
            deps: {
                // Every BizApps `*-ng` package is `"type": "module"` but ngc emits extensionless
                // relative specifiers (`./lib/generated/generated-forms.module`), which Node's ESM
                // resolver rejects. Bundlers resolve them, which is why the Angular build is fine
                // and only the Node-side test runner trips. Inlining these routes them through
                // Vite's resolver instead of externalizing them to Node, so the real modules stay
                // in the graph -- nothing is stubbed or mocked away.
                inline: [/@mj-biz-apps[\\/][^\\/]+-ng[\\/]/],
            },
        },
    },
});
