#!/usr/bin/env node
/**
 * Standalone Headless Playwright Chromium Verification Harness for
 * `@mj-biz-apps/orders-ng` Pluggable Widgets:
 *   - OrdersRevenuePipelineWidgetComponent (`home`, `dashboard`, `desktop-widget`)
 *   - OrdersFulfillmentExceptionsWidgetComponent (`home`, `dashboard`, `mobile`, `tray`)
 *
 * Compiles the real ngc-built `packages/Angular/dist/public-api.js` bundle with esbuild +
 * `@angular/compiler-cli/linker/babel`, serves FontAwesome 6 Free CSS/webfonts + MJ UI Primitives
 * `tokens.css` and `primitives.css`, renders multi-view/multi-surface layouts in headless Chromium,
 * checks runtime errors, FA icon glyph loading, overflow/layout drift, raw Markdown leaks, and
 * captures PNG screenshots for visual inspection.
 */
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, readFileSync } from 'node:fs';
import http from 'node:http';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, extname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(__dirname, '../../../../../../../');

function searchRoots() {
    return [
        REPO_ROOT,
        resolve(REPO_ROOT, '..'),
        resolve(REPO_ROOT, '../..'),
        resolve(REPO_ROOT, '../../..'),
    ];
}

function resolvePackageDir(pkgName) {
    const req = createRequire(import.meta.url);
    try {
        return dirname(req.resolve(`${pkgName}/package.json`));
    } catch {
        // Fallback across joined workspace / pnpm store
    }
    const parts = pkgName.split('/');
    for (const root of searchRoots()) {
        const direct = join(root, 'node_modules', ...parts);
        if (existsSync(join(direct, 'package.json'))) return direct;
        const pnpmDir = join(root, 'node_modules', '.pnpm');
        if (existsSync(pnpmDir)) {
            const prefix = `${pkgName.replace('/', '+')}@`;
            for (const entry of readdirSync(pnpmDir)) {
                if (entry.startsWith(prefix)) {
                    const candidate = join(pnpmDir, entry, 'node_modules', ...parts);
                    if (existsSync(join(candidate, 'package.json'))) return candidate;
                }
            }
        }
    }
    if (pkgName === '@memberjunction/ui-primitives-core') {
        for (const root of searchRoots()) {
            const direct = join(root, 'MJ', 'packages', 'UI', 'primitives-core');
            if (existsSync(join(direct, 'package.json'))) return direct;
        }
    }
    throw new Error(`[verify-widgets-playwright] Unable to resolve package '${pkgName}'.`);
}

function resolvePlaywright() {
    const req = createRequire(import.meta.url);
    for (const pkgName of ['playwright', '@playwright/test', 'playwright-core']) {
        try {
            const dir = resolvePackageDir(pkgName);
            const mod = req(dir);
            if (mod?.chromium) return mod;
        } catch {
            // Try next candidate
        }
    }
    throw new Error('[verify-widgets-playwright] Unable to resolve Playwright.');
}

function loadPackageFromDir(pkgName) {
    const dir = resolvePackageDir(pkgName);
    const req = createRequire(join(dir, 'package.json'));
    return req(dir);
}

async function resolveLinkerPlugin() {
    const dir = resolvePackageDir('@angular/compiler-cli');
    const linkerUrl = new URL(`file://${join(dir, 'bundles/linker/babel/index.js')}`).href;
    const mod = await import(linkerUrl);
    return mod.default ?? mod.createEs2015LinkerPlugin;
}

function buildEntrySource() {
    const angularPublicApi = join(REPO_ROOT, 'packages', 'Angular', 'dist', 'public-api.js');
    return `
import 'zone.js';
import '@angular/compiler';
import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ViewEncapsulation,
    inject,
} from '@angular/core';
import { bootstrapApplication } from '@angular/platform-browser';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import {
    EntityInfo,
    Metadata,
    RunView,
    SetProductionStatus,
    UserInfo,
} from '@memberjunction/core';
import { NavigationService } from '@memberjunction/ng-shared';
import {
    LoadBizAppsOrdersClient,
    MJO_ENTITIES,
    OrdersFulfillmentExceptionsWidgetComponent,
    OrdersRevenuePipelineWidgetComponent,
} from ${JSON.stringify(angularPublicApi)};

SetProductionStatus(false);
LoadBizAppsOrdersClient();

const TODAY = new Date().toISOString().slice(0, 10);
function daysAgo(days) {
    const d = new Date();
    d.setUTCDate(d.getUTCDate() - days);
    return d.toISOString().slice(0, 10);
}
function daysAhead(days) {
    const d = new Date();
    d.setUTCDate(d.getUTCDate() + days);
    return d.toISOString().slice(0, 10);
}

const ORDER_HEADERS = [
    {
        ID: '11111111-1111-4111-8111-111111111001',
        OrderNumber: 'ORD-2026-410',
        Status: 'Confirmed',
        FulfillmentStatus: 'Pending',
        OrderDate: daysAgo(11),
        DueDate: daysAgo(4),
        NextDueDate: daysAgo(4),
        RequestedDeliveryDate: daysAgo(2),
        TotalGross: 18400,
        Balance: 12400,
        BillToOrganizationID: '22222222-2222-4222-8222-222222222001',
        BillToOrganization: 'Alpine Dairy Cooperative',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '33333333-3333-4333-8333-333333333001',
        Company: 'International Cheese Federation',
    },
    {
        ID: '11111111-1111-4111-8111-111111111002',
        OrderNumber: 'ORD-2026-411',
        Status: 'Quoted',
        FulfillmentStatus: 'NotApplicable',
        OrderDate: daysAgo(3),
        DueDate: null,
        NextDueDate: null,
        RequestedDeliveryDate: null,
        TotalGross: 9600,
        Balance: 9600,
        BillToOrganizationID: '22222222-2222-4222-8222-222222222002',
        BillToOrganization: 'Cascadia Cold Chain Partners',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '33333333-3333-4333-8333-333333333001',
        Company: 'International Cheese Federation',
    },
    {
        ID: '11111111-1111-4111-8111-111111111003',
        OrderNumber: 'ORD-2026-412',
        Status: 'Confirmed',
        FulfillmentStatus: 'PartiallyFulfilled',
        OrderDate: daysAgo(2),
        DueDate: daysAhead(28),
        NextDueDate: daysAhead(28),
        RequestedDeliveryDate: daysAhead(3),
        TotalGross: 14250,
        Balance: 14250,
        BillToOrganizationID: null,
        BillToOrganization: null,
        BillToPersonID: '44444444-4444-4444-8444-444444444001',
        BillToPerson: 'Claire Dubois',
        CompanyID: '33333333-3333-4333-8333-333333333001',
        Company: 'International Cheese Federation',
    },
    {
        ID: '11111111-1111-4111-8111-111111111004',
        OrderNumber: 'ORD-2026-413',
        Status: 'Draft',
        FulfillmentStatus: 'Pending',
        OrderDate: TODAY,
        DueDate: null,
        NextDueDate: null,
        RequestedDeliveryDate: null,
        TotalGross: 4800,
        Balance: 4800,
        BillToOrganizationID: '22222222-2222-4222-8222-222222222003',
        BillToOrganization: 'Northwind Culinary Guild',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '33333333-3333-4333-8333-333333333001',
        Company: 'International Cheese Federation',
    },
    {
        ID: '11111111-1111-4111-8111-111111111005',
        OrderNumber: 'ORD-2026-414',
        Status: 'Confirmed',
        FulfillmentStatus: 'Returned',
        OrderDate: daysAgo(6),
        DueDate: daysAhead(14),
        NextDueDate: daysAhead(14),
        RequestedDeliveryDate: null,
        TotalGross: 3200,
        Balance: 0,
        BillToOrganizationID: '22222222-2222-4222-8222-222222222004',
        BillToOrganization: 'Meridian Artisan Markets',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '33333333-3333-4333-8333-333333333001',
        Company: 'International Cheese Federation',
    },
];

const ORDER_LINES = [
    {
        ID: 'l-1',
        OrderHeaderID: '11111111-1111-4111-8111-111111111001',
        LineNumber: 1,
        Product: 'Aged Gruyere Exhibition Crate',
        Quantity: 6,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'l-2',
        OrderHeaderID: '11111111-1111-4111-8111-111111111001',
        LineNumber: 2,
        Product: 'Cold-Chain Insulated Sampler',
        Quantity: 3,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'l-3',
        OrderHeaderID: '11111111-1111-4111-8111-111111111003',
        LineNumber: 1,
        Product: 'Federation Certification Starter Kit',
        Quantity: 2,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'l-4',
        OrderHeaderID: '11111111-1111-4111-8111-111111111005',
        LineNumber: 1,
        Product: 'Tasting Room Hardware Bundle',
        Quantity: 1,
        FulfillmentStatus: 'Returned',
    },
];

const user = new UserInfo(undefined, { ID: 'u-orders-1', Name: 'Claire Dubois' });
const orderHeaderEntity = new EntityInfo({
    ID: 'e-oh',
    Name: MJO_ENTITIES.OrderHeader,
    SchemaName: '__mj_BizAppsOrders',
    BaseTable: 'OrderHeader',
    BaseView: 'vwOrderHeaders',
});
Object.defineProperty(orderHeaderEntity, 'GetUserPermisions', {
    value: () => ({ CanRead: true, CanCreate: false, CanUpdate: false, CanDelete: false }),
});
const orderLineEntity = new EntityInfo({
    ID: 'e-ol',
    Name: MJO_ENTITIES.OrderLine,
    SchemaName: '__mj_BizAppsOrders',
    BaseTable: 'OrderLine',
    BaseView: 'vwOrderLines',
});
Object.defineProperty(orderLineEntity, 'GetUserPermisions', {
    value: () => ({ CanRead: true, CanCreate: false, CanUpdate: false, CanDelete: false }),
});

const mockProvider = {
    CurrentUser: user,
    Entities: [orderHeaderEntity, orderLineEntity],
    EntityByName: (name) => [orderHeaderEntity, orderLineEntity].find((e) => e.Name === name),
    GetEntityObject: async () => null,
};

Object.defineProperty(Metadata, 'Provider', {
    configurable: true,
    get: () => mockProvider,
});

RunView.prototype.RunViews = async function (paramsList) {
    return paramsList.map((params) => {
        if (params.EntityName === MJO_ENTITIES.OrderLine) {
            return {
                Success: true,
                Results: ORDER_LINES,
                RowCount: ORDER_LINES.length,
                TotalRowCount: ORDER_LINES.length,
                ExecutionTime: 1,
                ErrorMessage: '',
            };
        }
        if (String(params.ExtraFilter || '').includes('FulfillmentStatus IN')) {
            const filtered = ORDER_HEADERS.filter(
                (o) =>
                    o.Status === 'Confirmed' &&
                    ['Pending', 'PartiallyFulfilled', 'Returned'].includes(o.FulfillmentStatus),
            );
            return {
                Success: true,
                Results: filtered,
                RowCount: filtered.length,
                TotalRowCount: filtered.length,
                ExecutionTime: 1,
                ErrorMessage: '',
            };
        }
        return {
            Success: true,
            Results: ORDER_HEADERS,
            RowCount: ORDER_HEADERS.length,
            TotalRowCount: ORDER_HEADERS.length,
            ExecutionTime: 1,
            ErrorMessage: '',
        };
    });
};

@Component({
    standalone: true,
    selector: 'mjo-widgets-harness-app',
    imports: [OrdersRevenuePipelineWidgetComponent, OrdersFulfillmentExceptionsWidgetComponent],
    encapsulation: ViewEncapsulation.None,
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: \`
        <main class="harness-page">
            <header class="harness-banner">
                <h1 class="harness-heading">BizApps Orders Pluggable Widgets</h1>
                <div class="harness-surface-switcher" role="group" aria-label="Surface mode switcher">
                    <button type="button" class="harness-btn" (click)="SetSurface('dashboard')">Dashboard</button>
                    <button type="button" class="harness-btn" (click)="SetSurface('compact')">Compact / Tray</button>
                </div>
            </header>
            <section class="harness-grid" [class.harness-grid--compact]="Mode === 'compact'">
                <div class="harness-slot harness-slot--wide">
                    <mjo-orders-revenue-pipeline-widget [WidgetHostProps]="PipelineHostProps" />
                </div>
                <div class="harness-slot harness-slot--narrow">
                    <mjo-orders-fulfillment-exceptions-widget [WidgetHostProps]="ExceptionsHostProps" />
                </div>
            </section>
        </main>
    \`,
    styles: [\`
        .harness-page {
            min-height: 100vh;
            padding: var(--mj-space-5);
            background: var(--mj-bg-canvas);
            color: var(--mj-text-primary);
            font-family: var(--mj-font-sans, system-ui, -apple-system, sans-serif);
            box-sizing: border-box;
        }
        .harness-banner {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-3);
            margin-bottom: var(--mj-space-4);
            flex-wrap: wrap;
        }
        .harness-heading {
            margin: 0;
            font-size: var(--mj-text-lg);
            font-weight: var(--mj-font-semibold);
        }
        .harness-surface-switcher {
            display: inline-flex;
            gap: var(--mj-space-2);
        }
        .harness-btn {
            padding: var(--mj-space-1-5) var(--mj-space-3);
            border-radius: var(--mj-radius-md);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            cursor: pointer;
            font-size: var(--mj-text-xs);
        }
        .harness-grid {
            display: grid;
            grid-template-columns: minmax(0, 6fr) minmax(0, 4fr);
            gap: var(--mj-space-4);
            align-items: start;
        }
        .harness-grid--compact {
            grid-template-columns: repeat(auto-fit, minmax(18rem, 22rem));
        }
        .harness-slot {
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-lg);
            padding: var(--mj-space-4);
            min-width: 0;
            box-sizing: border-box;
        }
        @media (max-width: 900px) {
            .harness-grid {
                grid-template-columns: 1fr;
            }
        }
    \`],
})
class WidgetsHarnessAppComponent {
    private readonly cdr = inject(ChangeDetectorRef);
    public Mode = 'dashboard';

    public PipelineHostProps = this.buildPipelineProps('dashboard', 'md', false);
    public ExceptionsHostProps = this.buildExceptionsProps('dashboard', 'md', false);

    public SetSurface(mode) {
        this.Mode = mode;
        if (mode === 'compact') {
            this.PipelineHostProps = this.buildPipelineProps('desktop-widget', 'sm', true);
            this.ExceptionsHostProps = this.buildExceptionsProps('tray', 'sm', true);
        } else {
            this.PipelineHostProps = this.buildPipelineProps('dashboard', 'md', false);
            this.ExceptionsHostProps = this.buildExceptionsProps('dashboard', 'md', false);
        }
        this.cdr.markForCheck();
    }

    private buildPipelineProps(surface, sizeClass, isCompact) {
        return {
            componentRole: 'widget',
            surface,
            placementId: 'harness-orders-pipeline',
            sizeClass,
            hostContext: { applicationName: 'Orders', isCompact },
            userSettings: { maxItems: 5 },
            onOpenRecord: () => undefined,
            onInvokeAction: async () => ({ success: true }),
            onNotify: () => undefined,
            onSaveUserSettings: async () => undefined,
        };
    }

    private buildExceptionsProps(surface, sizeClass, isCompact) {
        return {
            componentRole: 'widget',
            surface,
            placementId: 'harness-orders-exceptions',
            sizeClass,
            hostContext: { applicationName: 'Orders', isCompact },
            userSettings: { maxItems: 5, slaDays: 5 },
            onOpenRecord: () => undefined,
            onInvokeAction: async () => ({ success: true }),
            onNotify: () => undefined,
            onSaveUserSettings: async () => undefined,
        };
    }
}

await bootstrapApplication(WidgetsHarnessAppComponent, {
    providers: [
        provideNoopAnimations(),
        {
            provide: NavigationService,
            useValue: {
                OpenEntityRecord: () => undefined,
                OpenNavItemByName: async () => true,
            },
        },
    ],
});
`;
}

async function compileHarnessBundle() {
    const esbuild = loadPackageFromDir('esbuild');
    const babel = loadPackageFromDir('@babel/core');
    const linkerPlugin = await resolveLinkerPlugin();

    const angularLinkerPlugin = {
        name: 'angular-linker',
        setup(build) {
            build.onLoad({ filter: /[\\/]@angular[\\/].*\.[cm]?js$/ }, async (args) => {
                const source = readFileSync(args.path, 'utf8');
                if (!source.includes('ngDeclare')) return null;
                const result = await babel.transformAsync(source, {
                    filename: args.path,
                    configFile: false,
                    babelrc: false,
                    compact: false,
                    plugins: [linkerPlugin],
                });
                return result?.code ? { contents: result.code, loader: 'js' } : null;
            });
        },
    };

    const workspaceAliasPlugin = {
        name: 'orders-worktree-resolver',
        setup(build) {
            build.onResolve({ filter: /^@mj-biz-apps\/orders-entities$/ }, () => ({
                path: join(REPO_ROOT, 'packages', 'Entities', 'dist', 'index.js'),
            }));
        },
    };

    const result = await esbuild.build({
        stdin: {
            contents: buildEntrySource(),
            resolveDir: REPO_ROOT,
            sourcefile: 'widgets-harness-entry.ts',
            loader: 'ts',
        },
        bundle: true,
        write: false,
        format: 'esm',
        platform: 'browser',
        target: 'es2022',
        nodePaths: [
            join(REPO_ROOT, 'node_modules'),
            join(REPO_ROOT, '..', '..', 'node_modules'),
            join(REPO_ROOT, '..', '..', 'bizapps-orders', 'packages', 'Angular', 'node_modules'),
        ],
        plugins: [workspaceAliasPlugin, angularLinkerPlugin],
        logOverride: { 'empty-import-meta': 'silent' },
    });

    return result.outputFiles[0].text;
}

function contentTypeFor(filePath) {
    switch (extname(filePath).toLowerCase()) {
        case '.css':
            return 'text/css; charset=utf-8';
        case '.woff2':
            return 'font/woff2';
        case '.woff':
            return 'font/woff';
        case '.ttf':
            return 'font/ttf';
        case '.svg':
            return 'image/svg+xml';
        default:
            return 'application/octet-stream';
    }
}

async function startServer() {
    const bundleJs = await compileHarnessBundle();
    const faDir = resolvePackageDir('@fortawesome/fontawesome-free');
    const primitivesDir = resolvePackageDir('@memberjunction/ui-primitives-core');

    const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>BizApps Orders Pluggable Widgets Harness</title>
  <link rel="stylesheet" href="/vendor/fontawesome/css/all.min.css" />
  <link rel="stylesheet" href="/vendor/mj-primitives/tokens.css" />
  <link rel="stylesheet" href="/vendor/mj-primitives/primitives.css" />
</head>
<body>
  <mjo-widgets-harness-app></mjo-widgets-harness-app>
  <script type="module" src="/app.js"></script>
</body>
</html>`;

    const server = http.createServer((req, res) => {
        const reqPath = (req.url || '/').split('?')[0];
        if (reqPath === '/' || reqPath === '/index.html') {
            res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
            res.end(html);
            return;
        }
        if (reqPath === '/app.js') {
            res.writeHead(200, { 'content-type': 'application/javascript; charset=utf-8' });
            res.end(bundleJs);
            return;
        }
        if (reqPath.startsWith('/vendor/fontawesome/')) {
            const rel = reqPath.slice('/vendor/fontawesome/'.length);
            const target = resolve(faDir, rel);
            if (target.startsWith(faDir) && existsSync(target)) {
                res.writeHead(200, { 'content-type': contentTypeFor(target) });
                res.end(readFileSync(target));
                return;
            }
        }
        if (reqPath === '/vendor/mj-primitives/tokens.css' || reqPath === '/vendor/mj-primitives/primitives.css') {
            const fileName = reqPath.endsWith('tokens.css') ? 'tokens.css' : 'primitives.css';
            const target = join(primitivesDir, 'styles', fileName);
            if (existsSync(target)) {
                res.writeHead(200, { 'content-type': 'text/css; charset=utf-8' });
                res.end(readFileSync(target));
                return;
            }
        }
        res.writeHead(404);
        res.end('Not found');
    });

    await new Promise((resolveListen) => server.listen(0, '127.0.0.1', resolveListen));
    const addr = server.address();
    return {
        url: `http://127.0.0.1:${addr.port}/`,
        close: () => new Promise((resolveClose) => server.close(resolveClose)),
    };
}

const outDir = join(tmpdir(), 'orders-widgets-playwright');
mkdirSync(outDir, { recursive: true });

const server = await startServer();
const { chromium } = resolvePlaywright();
const pageErrors = [];
const consoleErrors = [];
const httpErrors = [];

const browser = await chromium.launch({ headless: true, timeout: 25_000 });
try {
    const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
    const page = await context.newPage();
    page.on('pageerror', (err) => pageErrors.push(String(err)));
    page.on('console', (msg) => {
        if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    page.on('response', (res) => {
        if (res.status() >= 400) httpErrors.push(`${res.status()} ${res.url()}`);
    });

    await page.goto(server.url, { waitUntil: 'networkidle', timeout: 30_000 });
    await page.waitForSelector('mjo-orders-revenue-pipeline-widget mj-stat-tile', { timeout: 15_000 });
    await page.waitForSelector('mjo-orders-fulfillment-exceptions-widget mj-stat-tile', { timeout: 15_000 });
    await page.waitForTimeout(500);

    const probeViewport = async (name, width, height, compactMode) => {
        if (compactMode) {
            await page.getByRole('button', { name: 'Compact / Tray' }).click();
        } else {
            await page.getByRole('button', { name: 'Dashboard' }).click();
        }
        await page.setViewportSize({ width, height });
        await page.waitForTimeout(350);

        const metrics = await page.evaluate(() => {
            const docEl = document.documentElement;
            const bodyText = document.body?.innerText ?? '';
            const isVisible = (el) => {
                const st = window.getComputedStyle(el);
                return st.display !== 'none' && st.visibility !== 'hidden' && st.opacity !== '0';
            };
            const blankIcons = Array.from(document.querySelectorAll('i[class*="fa-"], mj-icon'))
                .filter((ic) => {
                    if (!isVisible(ic)) return false;
                    const r = ic.getBoundingClientRect();
                    const isFa = typeof ic.className === 'string' && ic.className.includes('fa-');
                    const bc = window.getComputedStyle(ic, '::before')?.content ?? '';
                    return r.width <= 0 || r.height <= 0 || (isFa && (!bc || bc === 'none'));
                })
                .map((ic) => ic.className || ic.tagName);

            const hasRawMarkdownLeak = /(?:^|\n)\s*#{2,6}\s+\S|\*\*[^*\n]{2,80}\*\*/.test(bodyText);
            return {
                scrollWidth: docEl.scrollWidth,
                clientWidth: docEl.clientWidth,
                overflow: docEl.scrollWidth > docEl.clientWidth,
                pipelineTiles: document.querySelectorAll('mjo-orders-revenue-pipeline-widget mj-stat-tile').length,
                pipelineMetrics: document.querySelectorAll('mjo-orders-revenue-pipeline-widget mj-metric').length,
                pipelineRows: document.querySelectorAll('mjo-orders-revenue-pipeline-widget mj-row.orpw-order-row').length,
                exceptionTiles: document.querySelectorAll('mjo-orders-fulfillment-exceptions-widget mj-stat-tile').length,
                exceptionMetrics: document.querySelectorAll('mjo-orders-fulfillment-exceptions-widget mj-metric').length,
                exceptionRows: document.querySelectorAll('mjo-orders-fulfillment-exceptions-widget mj-row.ofew-exception-row').length,
                faIconCount: document.querySelectorAll('i.fa-solid').length,
                blankIcons,
                hasRawMarkdownLeak,
            };
        });

        const shotPath = join(outDir, `orders-widgets-${name}.png`);
        const png = await page.screenshot({ fullPage: true, path: shotPath });
        return {
            viewport: name,
            width,
            height,
            compactMode,
            ...metrics,
            screenshotPath: shotPath,
            screenshotBytes: png.length,
            screenshotSha256: createHash('sha256').update(png).digest('hex'),
        };
    };

    const views = [
        await probeViewport('desktop', 1440, 900, false),
        await probeViewport('tablet-compact', 768, 1024, true),
        await probeViewport('mobile', 390, 844, true),
    ];

    // Interactive filter verification on desktop
    await page.getByRole('button', { name: 'Dashboard' }).click();
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.waitForTimeout(200);
    await page.locator('mjo-orders-revenue-pipeline-widget mj-stat-tile', { hasText: 'Overdue' }).click();
    await page.locator('mjo-orders-fulfillment-exceptions-widget mj-stat-tile', { hasText: 'Delayed' }).click();
    await page.waitForTimeout(250);
    const filteredShotPath = join(outDir, 'orders-widgets-filtered.png');
    const filteredPng = await page.screenshot({ fullPage: true, path: filteredShotPath });
    const filteredCounts = await page.evaluate(() => ({
        pipelineRows: document.querySelectorAll('mjo-orders-revenue-pipeline-widget mj-row.orpw-order-row').length,
        exceptionRows: document.querySelectorAll('mjo-orders-fulfillment-exceptions-widget mj-row.ofew-exception-row').length,
    }));

    const report = {
        pageErrors,
        consoleErrors,
        httpErrors,
        views,
        filtered: {
            ...filteredCounts,
            screenshotPath: filteredShotPath,
            screenshotBytes: filteredPng.length,
            screenshotSha256: createHash('sha256').update(filteredPng).digest('hex'),
        },
    };
    console.log(JSON.stringify(report, null, 2));

    const failed =
        pageErrors.length > 0 ||
        consoleErrors.length > 0 ||
        httpErrors.length > 0 ||
        views.some((v) => v.overflow || v.blankIcons.length > 0 || v.hasRawMarkdownLeak) ||
        filteredCounts.pipelineRows !== 1 ||
        filteredCounts.exceptionRows !== 1;

    if (failed) {
        process.exitCode = 1;
    }
} finally {
    await browser.close();
    await server.close();
}
