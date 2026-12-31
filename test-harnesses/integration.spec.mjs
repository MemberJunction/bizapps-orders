import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const HARNESS = join(HERE, 'integration.mjs');

test('bizapps-orders integration.mjs: --world-only selects catalog-world', () => {
    const res = spawnSync(process.execPath, [HARNESS, '--list', '--world-only'], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
    const plan = JSON.parse(res.stdout);
    assert.deepEqual(plan.selected, ['catalog-world']);
    assert.equal(plan.domainBundles.length, 47);
});

test('bizapps-orders integration.mjs: --shard=1/3..3/3 partition all 47 domain bundles disjointly and evenly', () => {
    const plans = [1, 2, 3].map((k) => {
        const res = spawnSync(process.execPath, [HARNESS, '--list', `--shard=${k}/3`], { encoding: 'utf8' });
        assert.equal(res.status, 0, res.stderr);
        return JSON.parse(res.stdout);
    });
    for (const p of plans) {
        assert.ok(p.selected.length >= 15 && p.selected.length <= 16, `expected balanced shard (15-16), got ${p.selected.length}`);
        assert.ok(!p.selected.includes('catalog-world'));
    }
    const all = plans.flatMap((p) => p.selected);
    assert.equal(new Set(all).size, 47);
    assert.deepEqual(all.sort(), [...plans[0].domainBundles].sort());
});

test('bizapps-orders integration.mjs: invalid --shard args exit 2 cleanly', () => {
    for (const args of [['--shard'], ['--shard=0/3'], ['--shard=4/3'], ['--world-only', '--shard=1/3']]) {
        const res = spawnSync(process.execPath, [HARNESS, ...args], { encoding: 'utf8' });
        assert.equal(res.status, 2, `expected exit 2 for ${args.join(' ')}, got ${res.status}`);
        assert.doesNotMatch(res.stderr, /\n\s+at /);
    }
});

test('integration.yml: preserves 4-layer DAG (MJ -> common -> tasks -> accounting -> orders) and world-before-shards', () => {
    const yml = readFileSync(join(HERE, '..', '.github', 'workflows', 'integration.yml'), 'utf8');
    const mjIdx = yml.indexOf('Apply MJ Core migrations');
    const commonIdx = yml.indexOf('Apply BizApps Common migrations');
    const tasksIdx = yml.indexOf('Apply BizApps Tasks migrations');
    const acctIdx = yml.indexOf('Apply BizApps Accounting migrations');
    const ordersIdx = yml.indexOf('Apply BizApps Orders migrations');
    const worldIdx = yml.indexOf('node test-harnesses/integration.mjs --world-only');
    const shardIdx = yml.indexOf('--shard="${n}/3"');
    assert.ok(
        mjIdx > 0 && commonIdx > mjIdx && tasksIdx > commonIdx && acctIdx > tasksIdx &&
        ordersIdx > acctIdx && worldIdx > ordersIdx && shardIdx > worldIdx
    );
});
