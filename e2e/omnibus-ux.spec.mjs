#!/usr/bin/env node
/**
 * Real Angular Playwright UX Regression & HiDPI Screenshot Suite (15 Omnibus Scenarios).
 *
 * Launches real headless Chromium via Playwright against the AOT-compiled Angular harness
 * (`e2e/omnibus-harness/dist/`), executes interactive UX regression assertions for every
 * Free Orders, Shipping Engine, and Standing Orders surface, verifies 0 console/page errors
 * and 0 horizontal overflow, and optionally captures all 15 HiDPI PNGs to `docs/images/omnibus/`.
 *
 * Usage:
 *   node e2e/omnibus-ux.spec.mjs                # Run all 15 interactive UX regression tests
 *   node e2e/omnibus-ux.spec.mjs --capture      # Run all tests AND capture 15 PNGs under docs/images/omnibus/
 */
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync, spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(here, '..');
const harnessDist = path.join(here, 'omnibus-harness/dist');
const args = process.argv.slice(2);
const CAPTURE = args.includes('--capture') || process.env.CAPTURE_SCREENSHOTS === '1';
const REBUILD = args.includes('--rebuild') || !fs.existsSync(path.join(harnessDist, 'main.js'));
const outIdx = args.indexOf('--out');
const OUT_DIR = path.resolve(
    repoRoot,
    outIdx >= 0 && args[outIdx + 1] ? args[outIdx + 1] : 'docs/images/omnibus',
);

if (REBUILD) {
    console.log('Building Real Angular Omnibus UX Harness...');
    execFileSync(process.execPath, [path.join(here, 'omnibus-harness/build-harness.mjs')], {
        cwd: repoRoot,
        stdio: 'inherit',
    });
}

if (CAPTURE) {
    fs.mkdirSync(OUT_DIR, { recursive: true });
}

const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'application/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.png': 'image/png',
    '.svg': 'image/svg+xml',
};

function startStaticServer(rootDir) {
    return new Promise((resolve) => {
        const server = http.createServer((req, res) => {
            const urlPath = (req.url || '/').split('?')[0];
            const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
            const full = path.join(rootDir, rel);
            if (!full.startsWith(rootDir) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
                res.writeHead(404);
                res.end('Not found');
                return;
            }
            const ext = path.extname(full);
            res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream' });
            fs.createReadStream(full).pipe(res);
        });
        server.listen(0, '127.0.0.1', () => {
            const addr = server.address();
            resolve({ server, baseUrl: `http://127.0.0.1:${addr.port}` });
        });
    });
}

async function optimizePng(filePath) {
    const maxBytes = 490 * 1024;
    let size = fs.statSync(filePath).size;
    if (size <= maxBytes) return size;
    try {
        const req = createRequire(import.meta.url);
        const sharp = req('sharp');
        const buf = await sharp(filePath)
            .resize({ width: 2160, withoutEnlargement: true })
            .png({ compressionLevel: 9, palette: true, quality: 92, effort: 8 })
            .toBuffer();
        if (buf.length < size) {
            fs.writeFileSync(filePath, buf);
            size = buf.length;
        }
        if (size > maxBytes) {
            const buf2 = await sharp(filePath)
                .resize({ width: 1440, withoutEnlargement: true })
                .png({ compressionLevel: 9, palette: true, quality: 88, effort: 8 })
                .toBuffer();
            fs.writeFileSync(filePath, buf2);
            size = buf2.length;
        }
    } catch {
        if (process.platform === 'darwin') {
            spawnSync('sips', ['--resampleWidth', '1440', filePath], { stdio: 'ignore' });
            size = fs.statSync(filePath).size;
        }
    }
    return size;
}

function assert(cond, msg) {
    if (!cond) throw new Error(`Assertion failed: ${msg}`);
}

const SCENARIO_SPECS = [
    {
        id: 'free-order-entry',
        file: 'free-order-entry.png',
        title: 'Free Order Entry — Checkbox, Permission Gate & Reason Input',
        verify: async (page) => {
            const cb = page.locator('[data-testid="free-order-checkbox"]');
            const reason = page.locator('[data-testid="free-order-reason-input"]');
            assert(await cb.isChecked(), 'Free order checkbox should start checked');
            assert((await reason.inputValue()).includes('World Cheese Championship'), 'Reason pre-filled');
            const badge = page.locator('[data-testid="free-order-badge"]');
            assert(await badge.isVisible(), 'Free order badge visible');
            // Interactive regression: clear reason -> validation error appears, then restore
            await reason.fill('');
            await page.waitForTimeout(80);
            const errHint = page.locator('.mjo-oh-free__hint.is-error');
            assert(await errHint.isVisible(), 'Missing reason shows inline validation error');
            await reason.fill('Complimentary judge & press review kit — World Cheese Championship 2026');
            await page.waitForTimeout(80);
            assert(!(await errHint.isVisible()), 'Restoring reason clears validation error');
            // Verify lines table renders preserved catalog pricing
            const linesText = await page.locator('[data-testid="order-lines-table"]').innerText();
            assert(linesText.includes('$90.00') && linesText.includes('100%'), 'Catalog price & 100% giveaway shown');
        },
    },
    {
        id: 'free-order-confirmed-giveaway-gl',
        file: 'free-order-confirmed-giveaway-gl.png',
        fullPageAlias: 'free-order-giveaway-gl.png',
        title: 'Confirmed Free Order — Preserved Catalog Prices, 100% Giveaway Discount & Balanced GL',
        verify: async (page) => {
            const cb = page.locator('[data-testid="free-order-checkbox"]');
            assert(await cb.isDisabled(), 'Confirmed Free Order checkbox must be locked');
            const text = await page.locator('[data-testid="omnibus-stage"]').innerText();
            assert(text.includes('Confirmed'), 'Confirmed status chip visible');
            assert(text.includes('$0.00'), '$0.00 billed total shown');
            assert(text.includes('4900') && text.includes('Sales Discounts & Giveaways'), 'GL 4900 Sales Discounts row visible');
            assert(text.includes('4000') && text.includes('Publication & Guide Sales'), 'GL 4000 Sales row visible');
            assert(text.includes('Balanced'), 'Balanced GL chip visible');
            assert(text.includes('$240.00'), '$240.00 gross giveaway debit/credit shown');
        },
    },
    {
        id: 'shipping-provider-catalog',
        file: 'shipping-provider-catalog.png',
        title: 'Out-of-the-Box Shipping Providers Catalog (6 Carriers)',
        verify: async (page) => {
            const cards = page.locator('[data-testid="shipping-provider-card"]');
            assert((await cards.count()) === 6, `Expected 6 OOTB carriers, found ${await cards.count()}`);
            const text = await page.locator('[data-testid="shipping-provider-catalog"]').innerText();
            for (const carrier of ['FedEx', 'UPS', 'USPS', 'DHL Express', 'EasyPost', 'Manual']) {
                assert(text.includes(carrier), `Carrier '${carrier}' missing from catalog`);
            }
            assert(text.includes('No Credential Required'), 'Manual no-credential indicator visible');
        },
    },
    {
        id: 'shipping-provider-account-form',
        file: 'shipping-provider-account-form.png',
        title: 'Shipping Provider Account Setup Form (MJ: Credentials Pointer, Priority, Window, Weekly Limit)',
        verify: async (page) => {
            const form = page.locator('[data-testid="shipping-provider-account-form"]');
            assert(await form.isVisible(), 'ShippingProviderAccount form visible');
            const nameVal = await page.locator('[data-testid="spa-name-input"]').inputValue();
            assert(nameVal.includes('FedEx North America'), 'Account name populated');
            const text = await form.innerText();
            assert(text.includes('MJ: Credentials'), 'MJ: Credentials security banner visible');
            assert(text.includes('International Cheese Federation'), 'CompanyID lookup resolved');
            assert(text.includes('100 Dairy Way'), 'ShipFromAddressID lookup resolved');
            assert(await page.locator('[data-testid="spa-live-checkbox"]').isChecked(), 'Live Mode checked');
            assert(await page.locator('[data-testid="spa-default-checkbox"]').isChecked(), 'Default checked');
        },
    },
    {
        id: 'shipping-multi-account-priority',
        file: 'shipping-multi-account-priority.png',
        title: 'Multi-Account Priority & Effective Schedule Windows per Company/Carrier',
        verify: async (page) => {
            const rows = page.locator('[data-testid="shipping-account-row"]');
            assert((await rows.count()) === 7, `Expected 7 accounts, found ${await rows.count()}`);
            const winners = page.locator('[data-testid="shipping-winning-badge"]');
            assert((await winners.count()) === 4, `Expected 4 winning carrier accounts, found ${await winners.count()}`);
            const text = await page.locator('[data-testid="shipping-multi-account-priority"]').innerText();
            assert(text.includes('Fallback (#2)'), 'Fallback priority account shown');
            assert(text.includes('Expired'), 'Expired contract window shown');
            assert(text.includes('Scheduled'), 'Future scheduled contract window shown');
        },
    },
    {
        id: 'shipping-queue-batch-throttle',
        file: 'shipping-queue-batch-throttle.png',
        title: 'Shipping Queue Widget — Multi-Select Batch Labels, Packing Slips & Weekly Throttle Counter',
        verify: async (page) => {
            const printBtn = page.locator('[data-testid="shipping-print-batch-btn"]');
            const btnText = await printBtn.innerText();
            assert(
                btnText.includes('3 selected') && btnText.includes('88 of 250 remaining this week'),
                `Unexpected batch print button label: ${btnText}`,
            );
            assert(await page.locator('[data-testid="shipping-documents-ready"]').isVisible(), 'Ready to Print documents visible');
            assert(await page.locator('[data-testid="shipping-download-label-btn"]').isVisible(), 'Download Label (PDF) button visible');
            assert(await page.locator('[data-testid="shipping-reprint-btn"]').isVisible(), 'Reprint button visible');
        },
    },
    {
        id: 'shipping-box-split-drawer',
        file: 'shipping-box-split-drawer.png',
        fullPageAlias: 'shipping-queue-widget.png',
        title: 'Shipping Queue — Multi-Box / Partial-Fulfillment Split Drawer',
        verify: async (page) => {
            const drawer = page.locator('[data-testid="shipping-box-split-drawer"]');
            assert(await drawer.isVisible(), 'Split box drawer visible');
            const saveBtn = page.locator('[data-testid="shipping-save-split-btn"]');
            assert(await saveBtn.isEnabled(), 'Save box plan enabled for valid 3+2=5 split');
            // Interactive regression: introduce mismatch and assert validation blocks save
            const box2Input = drawer.locator('input[type="number"]').nth(2);
            await box2Input.fill('1');
            await box2Input.dispatchEvent('input');
            await page.waitForTimeout(80);
            assert(await page.locator('[data-testid="shipping-split-mismatch-error"]').isVisible(), 'Mismatch error banner appears');
            assert(await saveBtn.isDisabled(), 'Save disabled on quantity mismatch');
            // Restore valid split for crisp screenshot
            await box2Input.fill('2');
            await box2Input.dispatchEvent('input');
            await page.waitForTimeout(80);
            assert(await saveBtn.isEnabled(), 'Save re-enabled when Box 1 + Box 2 = Total');
        },
        scrollTarget: '[data-testid="shipping-box-split-drawer"]',
    },
    {
        id: 'shipping-tracking-timeline',
        file: 'shipping-tracking-timeline.png',
        title: 'Shipment Tracking Timeline (5 Milestones) + Zero Journal Entries Badge (D15)',
        verify: async (page) => {
            assert(await page.locator('[data-testid="tracking-zero-je-badge"]').isVisible(), 'Zero Accounting JEs (D15) badge visible');
            assert(await page.locator('[data-testid="tracking-outbound-badge"]').isVisible(), 'OutboundEvent badge visible');
            for (const stage of ['LabelCreated', 'DroppedOff', 'InTransit', 'OutForDelivery', 'Delivered']) {
                const el = page.locator(`[data-stage="${stage}"]`);
                assert((await el.getAttribute('data-state')) === 'completed', `Stage ${stage} should be completed`);
            }
            assert((await page.locator('[data-testid="tracking-event-row"]').count()) === 5, '5 tracking event rows');
        },
    },
    {
        id: 'shipping-exceptions-label-failed',
        file: 'shipping-exceptions-label-failed.png',
        title: 'Shipping Exceptions — LabelFailed, AlreadyTendered, Verify & Resolve & Linked Exception Task',
        verify: async (page) => {
            const lane = page.locator('[data-testid="shipping-label-failed-lane"]');
            assert(await lane.isVisible(), 'Label Failed exception lane visible');
            const retryBtn = page.locator('[data-testid="shipping-retry-failed-btn"]');
            assert((await retryBtn.innerText()).includes('Retry failed (1)'), 'Retry failed excludes ManualReview & CancelRequested');
            const taskLinks = page.locator('[data-testid="shipping-exception-task-link"]');
            assert((await taskLinks.count()) === 3, 'Linked ORDERS_SHIPMENT_EXCEPTION tasks displayed');
            const panel = page.locator('[data-testid="shipping-manual-review-panel"]');
            assert(await panel.isVisible(), 'Manual review attestation panel open');
            const closeBtn = page.locator('[data-testid="shipping-manual-review-close-btn"]');
            assert(await closeBtn.isDisabled(), 'Confirm & Close Cancel disabled before checkbox attestation');
            await page.locator('[data-testid="shipping-manual-review-checkbox"]').check();
            await page.waitForTimeout(60);
            assert(await closeBtn.isEnabled(), 'Confirm & Close Cancel enabled after operator attestation');
        },
    },
    {
        id: 'product-edition-chain',
        file: 'product-edition-chain.png',
        title: 'Product Edition Series — EditionNumber & SuccessorProductID Chain',
        verify: async (page) => {
            const cards = page.locator('[data-testid="edition-node-card"]');
            assert((await cards.count()) === 3, `Expected 3 editions in chain, found ${await cards.count()}`);
            const valText = await page.locator('[data-testid="edition-chain-validation"]').innerText();
            assert(valText.includes('Strictly increasing EditionNumber'), 'Chain validation pill visible');
            const text = await page.locator('[data-testid="product-edition-chain"]').innerText();
            assert(text.includes('$65.00') && text.includes('$75.00') && text.includes('$90.00'), 'Catalog prices shown');
            assert(text.includes('Latest Active'), 'Latest Active badge on Edition 3');
        },
    },
    {
        id: 'standing-order-payment-modes',
        file: 'standing-order-payment-modes.png',
        title: 'Standing Order Header — All 3 Mutually Exclusive Payment Modes',
        verify: async (page) => {
            const modes = page.locator('[data-testid="standing-order-payment-modes"]');
            assert(await modes.isVisible(), 'Payment modes selector visible');
            const initialCpm = await page.locator('[data-field="CustomerPaymentMethodID"]').innerText();
            assert(initialCpm.includes('Visa'), 'Saved card Visa •••• 4242 rendered initially');
            // Interactive regression: switch Free -> InvoiceTerms -> SavedCard
            await page.locator('[data-testid="so-mode-free"]').click();
            await page.waitForTimeout(60);
            assert(await page.locator('[data-testid="so-free-reason-input"]').isVisible(), 'Free mode shows FreeOrderReason');
            await page.locator('[data-testid="so-mode-terms"]').click();
            await page.waitForTimeout(60);
            assert(await page.locator('[data-testid="so-terms-select"]').isVisible(), 'InvoiceTerms mode shows PaymentTerms dropdown');
            // Reload clean SavedCard view so screenshot shows populated Visa •••• 4242
            await page.reload({ waitUntil: 'networkidle' });
            await page.waitForFunction(() => window.__OMNIBUS_READY__ === true, null, { timeout: 10_000 });
            await page.waitForTimeout(100);
            assert((await page.locator('[data-field="CustomerPaymentMethodID"]').innerText()).includes('Visa'), 'SavedCard mode shows Visa •••• 4242');
        },
    },
    {
        id: 'standing-order-line-overrides',
        file: 'standing-order-line-overrides.png',
        title: 'Standing Order Line Overrides — Inline Editor (Status, PauseReason, Window, MaxEditions, MaxUnitPrice)',
        verify: async (page) => {
            const editRow = page.locator('[data-testid="standing-order-edit-line-row"]');
            assert(await editRow.isVisible(), 'Inline line override editor row open');
            assert(await page.locator('[data-testid="standing-order-save-line-btn"]').isVisible(), 'Save button visible');
            const pauseInput = editRow.locator('input[aria-label="Line Pause Reason"]');
            assert((await pauseInput.inputValue()).includes('Seasonal dairy lab closure'), 'PauseReason populated');
        },
        scrollTarget: '[data-testid="standing-order-lines-section"]',
    },
    {
        id: 'standing-order-dry-run-preview',
        file: 'standing-order-dry-run-preview.png',
        title: 'Standing Orders Dry-Run Preview — Grouped Proposed Orders & Superseded Edition Skips',
        verify: async (page) => {
            const preview = page.locator('[data-testid="standing-order-dry-run-preview"]');
            assert(await preview.isVisible(), 'Dry-run preview section visible');
            const text = await preview.innerText();
            assert(text.includes('Dry-Run Only (0 Writes)'), 'Zero-writes banner visible');
            assert(text.includes('InvoiceTerms') && text.includes('$270.00'), 'Grouped proposed order & total visible');
            assert(text.includes('SupersededByNewerEdition'), 'Skipped superseded edition visible');
            assert(text.includes('PriceCapExceeded'), 'Projected hold visible');
        },
        scrollTarget: '[data-testid="standing-order-dry-run-preview"]',
    },
    {
        id: 'standing-order-holds-lane',
        file: 'standing-order-holds-lane.png',
        fullPageAlias: 'standing-order-form.png',
        title: 'Standing Order Holds Lane — Price Cap Exceeded & Declined Card + Linked Task + Retry/Skip/Cancel',
        verify: async (page) => {
            const holds = page.locator('[data-testid="standing-order-holds-lane"]');
            assert(await holds.isVisible(), 'Holds lane visible');
            const text = await holds.innerText();
            assert(text.includes('PaymentDeclined'), 'PaymentDeclined hold visible');
            assert(text.includes('PriceCapExceeded'), 'PriceCapExceeded hold visible');
            assert(text.includes('Draft order blocked from fulfillment queue'), 'Draft block notice visible');
            assert(text.includes('ORDERS_STANDING_ORDER_REVIEW'), 'Linked review task badge visible');
            assert(await page.locator('[data-testid="standing-order-retry-cpm-select"]').isVisible(), 'Replacement payment method picker visible');
        },
        scrollTarget: '[data-testid="standing-order-holds-lane"]',
    },
    {
        id: 'standing-order-fulfillment-history',
        file: 'standing-order-fulfillment-history.png',
        title: 'StandingOrderFulfillment Audit Trail — Zero-Duplicate Edition Tracking',
        verify: async (page) => {
            const history = page.locator('[data-testid="standing-order-fulfillment-history"]');
            assert(await history.isVisible(), 'Fulfillment history audit table visible');
            assert((await page.locator('[data-testid="standing-order-history-row"]').count()) === 5, '5 audit rows rendered');
            const text = await history.innerText();
            assert(text.includes('UQ_StandingOrderFulfillment_Line_Product'), 'Unique constraint badge visible');
            assert(text.includes('SupersededByNewerEdition'), 'Superseded skip reason visible');
            assert(text.includes('ORD-2025-0812'), 'Prior ordered edition linked');
        },
        scrollTarget: '[data-testid="standing-order-fulfillment-history"]',
    },
];

async function run() {
    const { server, baseUrl } = await startStaticServer(harnessDist);
    const browser = await chromium.launch({ headless: true });
    let passed = 0;
    let failed = 0;
    const captured = [];

    console.log(`\n=== BizApps Orders Real Angular Playwright UX Suite (${SCENARIO_SPECS.length} scenarios) ===`);
    if (CAPTURE) console.log(`Capturing HiDPI PNGs to: ${OUT_DIR}\n`);

    try {
        const context = await browser.newContext({
            viewport: { width: 1440, height: 900 },
            deviceScaleFactor: 2,
        });
        const page = await context.newPage();
        page.setDefaultTimeout(8_000);

        for (const spec of SCENARIO_SPECS) {
            const consoleErrors = [];
            const pageErrors = [];
            const onConsole = (msg) => {
                if (msg.type() === 'error') consoleErrors.push(msg.text());
            };
            const onPageError = (err) => pageErrors.push(String(err));
            page.on('console', onConsole);
            page.on('pageerror', onPageError);

            try {
                await page.goto(`${baseUrl}/?scenario=${encodeURIComponent(spec.id)}`, {
                    waitUntil: 'networkidle',
                });
                await page.waitForFunction(() => window.__OMNIBUS_READY__ === true, null, {
                    timeout: 15_000,
                });
                await page.waitForTimeout(120);

                // Run scenario-specific interactive DOM assertions
                await spec.verify(page);

                // Scroll target section into crisp centered view if needed
                if (spec.scrollTarget) {
                    await page.locator(spec.scrollTarget).first().scrollIntoViewIfNeeded();
                    await page.waitForTimeout(80);
                }

                // Zero horizontal clipping / overflow check
                const overflow = await page.evaluate(
                    () => document.documentElement.scrollWidth - window.innerWidth,
                );
                assert(overflow <= 2, `Horizontal overflow detected (${overflow}px)`);
                assert(consoleErrors.length === 0, `Console errors: ${consoleErrors.join('; ')}`);
                assert(pageErrors.length === 0, `Page errors: ${pageErrors.join('; ')}`);

                let sizeLabel = '';
                if (CAPTURE) {
                    const outPath = path.join(OUT_DIR, spec.file);
                    await page.screenshot({ path: outPath, type: 'png', fullPage: false });
                    const bytes = await optimizePng(outPath);
                    const kb = Math.round(bytes / 1024);
                    sizeLabel = ` [${kb} KB]`;
                    captured.push({ file: spec.file, kb, title: spec.title });

                    if (spec.fullPageAlias) {
                        const aliasPath = path.join(OUT_DIR, spec.fullPageAlias);
                        await page.evaluate(() => window.scrollTo(0, 0));
                        await page.waitForTimeout(60);
                        await page.screenshot({ path: aliasPath, type: 'png', fullPage: true });
                        const aliasBytes = await optimizePng(aliasPath);
                        const aliasKb = Math.round(aliasBytes / 1024);
                        sizeLabel += ` (+ ${spec.fullPageAlias} ${aliasKb} KB)`;
                        captured.push({ file: spec.fullPageAlias, kb: aliasKb, title: `${spec.title} (full surface)` });
                    }
                }

                passed++;
                console.log(`  ✔ ${spec.id}${sizeLabel} — ${spec.title}`);
            } catch (err) {
                failed++;
                console.error(`  ✖ ${spec.id} — ${err?.message ?? err}`);
            } finally {
                page.off('console', onConsole);
                page.off('pageerror', onPageError);
            }
        }

        await context.close();
    } finally {
        await browser.close();
        server.close();
    }

    console.log(`\n${failed === 0 ? '✅' : '❌'} Omnibus UX Regression: ${passed}/${SCENARIO_SPECS.length} passed, ${failed} failed\n`);
    if (failed > 0) process.exit(1);
}

run().catch((err) => {
    console.error('[omnibus-ux] Fatal error:', err);
    process.exit(1);
});
