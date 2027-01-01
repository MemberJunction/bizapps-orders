#!/usr/bin/env node
/**
 * Deterministic HiDPI Screenshot Capture for the Omnibus Feature Suite
 * (Free Orders, Shipping Engine, Standing Orders — 15 real Angular Playwright PNGs).
 *
 * Delegates directly to `e2e/omnibus-ux.spec.mjs --rebuild --capture` so every
 * captured screenshot is simultaneously validated by the UX regression assertions
 * (0 console errors, 0 page errors, 0 horizontal overflow, < 500 KB).
 */
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(here, '..');

execFileSync(
    process.execPath,
    [path.join(repoRoot, 'e2e/omnibus-ux.spec.mjs'), '--rebuild', '--capture', ...process.argv.slice(2)],
    { cwd: repoRoot, stdio: 'inherit' },
);
