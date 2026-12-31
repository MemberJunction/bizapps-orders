import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = join(HERE, '..');
const HARNESS = join(HERE, 'integration.mjs');

function parseExpectedBundlesFromParityTest() {
    const src = readFileSync(
        join(REPO_ROOT, 'packages', 'IntegrationTests', 'src', '__tests__', 'registry-parity.test.ts'),
        'utf8',
    );
    const block = src.match(/EXPECTED[^=]*=\s*\{([\s\S]*?)\}\s*;/);
    assert.ok(block, 'could not locate EXPECTED map in registry-parity.test.ts');
    const counts = new Map();
    for (const [, name, n] of block[1].matchAll(/'?([a-zA-Z-]+)'?\s*:\s*(\d+)/g)) {
        counts.set(name, Number(n));
    }
    return counts;
}

test('bizapps-orders integration.mjs: --world-only selects catalog-world and ALL_BUNDLES matches registry-parity EXPECTED map', () => {
    const res = spawnSync(process.execPath, [HARNESS, '--list', '--world-only'], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
    const plan = JSON.parse(res.stdout);
    assert.deepEqual(plan.selected, ['catalog-world']);

    const expectedMap = parseExpectedBundlesFromParityTest();
    const harnessAll = [...plan.worldBundles, ...plan.domainBundles].sort();
    const parityKeys = [...expectedMap.keys()].sort();
    assert.deepEqual(harnessAll, parityKeys, 'integration.mjs bundle lists must exactly match registry-parity.test.ts EXPECTED');
});

test('bizapps-orders integration.mjs: --shard=1/3..3/3 partition all domain bundles disjointly and spread slowest bundles across distinct shards', () => {
    const plans = [1, 2, 3].map((k) => {
        const res = spawnSync(process.execPath, [HARNESS, '--list', `--shard=${k}/3`], { encoding: 'utf8' });
        assert.equal(res.status, 0, res.stderr);
        return JSON.parse(res.stdout);
    });
    for (const p of plans) {
        assert.ok(p.selected.length >= 15 && p.selected.length <= 16, `expected balanced shard (15-16), got ${p.selected.length}`);
        assert.ok(!p.selected.includes('catalog-world'));
    }
    const shardOf = new Map();
    plans.forEach((p, idx) => p.selected.forEach((b) => shardOf.set(b, idx)));
    const heavyShards = new Set(['entitlements', 'volume', 'subscription-renewal'].map((b) => shardOf.get(b)));
    assert.equal(heavyShards.size, 3, 'entitlements, volume, and subscription-renewal must land in 3 distinct shards');

    const all = plans.flatMap((p) => p.selected);
    assert.equal(new Set(all).size, all.length);
    assert.deepEqual(all.sort(), [...plans[0].domainBundles].sort());
});

test('bizapps-orders integration.mjs: invalid --shard args exit 2 cleanly', () => {
    for (const args of [['--shard'], ['--shard=0/3'], ['--shard=4/3'], ['--world-only', '--shard=1/3']]) {
        const res = spawnSync(process.execPath, [HARNESS, ...args], { encoding: 'utf8' });
        assert.equal(res.status, 2, `expected exit 2 for ${args.join(' ')}, got ${res.status}`);
        assert.doesNotMatch(res.stderr, /\n\s+at /);
    }
});

test('scripts/assert-check-count.mjs: aggregates tallies across merged multi-shard logs and fails when any bundle is missing', () => {
    const expectedMap = parseExpectedBundlesFromParityTest();
    const dir = mkdtempSync(join(tmpdir(), 'orders-assert-count-'));
    try {
        const entries = [...expectedMap.entries()];
        const chunks = [[], [], [], []];
        entries.forEach((entry, i) => chunks[i === 0 ? 0 : (i % 3) + 1].push(entry));
        const combined = chunks
            .map((chunk) => {
                let count = 0;
                const lines = [];
                for (const [bundle, n] of chunk) {
                    lines.push(`=== ${bundle} (${n} check${n === 1 ? '' : 's'}) ===`);
                    for (let i = 0; i < n; i++) lines.push(`  ✔ ${bundle}.${i} (1ms)`);
                    count += n;
                }
                lines.push(`✅ ${count} passed, 0 failed`);
                return lines.join('\n');
            })
            .join('\n');
        const goodLog = join(dir, 'combined.log');
        writeFileSync(goodLog, combined);
        const passRes = spawnSync(process.execPath, [join(REPO_ROOT, 'scripts', 'assert-check-count.mjs'), goodLog], {
            encoding: 'utf8',
        });
        assert.equal(passRes.status, 0, passRes.stderr);

        // Missing one bundle must fail closed
        const badLog = join(dir, 'missing.log');
        writeFileSync(badLog, combined.replace('=== volume ', '=== omitted-volume '));
        const failRes = spawnSync(process.execPath, [join(REPO_ROOT, 'scripts', 'assert-check-count.mjs'), badLog], {
            encoding: 'utf8',
        });
        assert.equal(failRes.status, 1, 'missing bundle must fail assert-check-count');
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
});

test('integration.yml: preserves 4-layer DAG, world-before-shards, and assert-check-count gate', () => {
    const yml = readFileSync(join(REPO_ROOT, '.github', 'workflows', 'integration.yml'), 'utf8');
    const mjIdx = yml.indexOf('Apply MJ Core migrations');
    const commonIdx = yml.indexOf('Apply BizApps Common migrations');
    const tasksIdx = yml.indexOf('Apply BizApps Tasks migrations');
    const acctIdx = yml.indexOf('Apply BizApps Accounting migrations');
    const ordersIdx = yml.indexOf('Apply BizApps Orders migrations');
    const worldIdx = yml.indexOf('node test-harnesses/integration.mjs --world-only');
    const shardIdx = yml.indexOf('--shard="${n}/3"');
    const assertIdx = yml.indexOf('node scripts/assert-check-count.mjs /tmp/orders-sql-combined.log');
    assert.ok(
        mjIdx > 0 && commonIdx > mjIdx && tasksIdx > commonIdx && acctIdx > tasksIdx &&
        ordersIdx > acctIdx && worldIdx > ordersIdx && shardIdx > worldIdx && assertIdx > shardIdx,
    );
});
