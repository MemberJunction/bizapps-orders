import '@angular/compiler';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseDashboardPart, DiscoverCompiledWidgets } from '@memberjunction/ng-dashboard-viewer';
import {
    LoadBizAppsOrdersClient,
    ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA,
    ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA,
    ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA,
    ORDERS_RECENT_ORDERS_WIDGET_METADATA,
    ORDERS_REVENUE_PIPELINE_WIDGET_METADATA,
    ORDERS_REVIEW_QUEUE_WIDGET_METADATA,
    ORDERS_SHIPPING_QUEUE_WIDGET_METADATA,
    OrdersExternalInvoicingQueueWidgetComponent,
    OrdersFulfillmentExceptionsWidgetComponent,
    OrdersPaymentsSummaryWidgetComponent,
    OrdersRecentOrdersWidgetComponent,
    OrdersRevenuePipelineWidgetComponent,
    OrdersReviewQueueWidgetComponent,
    OrdersShippingQueueWidgetComponent,
} from '../../public-api';

const WIDGETS_DIR = fileURLToPath(new URL('.', import.meta.url));
const ANGULAR_PKG_DIR = fileURLToPath(new URL('../../..', import.meta.url));
const REPO_ROOT = fileURLToPath(new URL('../../../../..', import.meta.url));
const PUBLIC_API_PATH = join(ANGULAR_PKG_DIR, 'src/public-api.ts');
const PACKAGE_JSON_PATH = join(ANGULAR_PKG_DIR, 'package.json');
const APP_METADATA_PATH = join(REPO_ROOT, 'metadata/applications/.orders-application.json');

function walkWidgetFiles(dir: string): string[] {
    const files: string[] = [];
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
        const full = join(dir, entry.name);
        if (entry.isDirectory()) {
            if (entry.name === '__tests__') continue;
            files.push(...walkWidgetFiles(full));
        } else if (/\.(ts|html|css)$/.test(entry.name)) {
            files.push(full);
        }
    }
    return files;
}

function stripComments(source: string): string {
    return source
        .replace(/\/\*[\s\S]*?\*\//g, '')
        .replace(/<!--[\s\S]*?-->/g, '')
        .replace(/^\s*\/\/.*$/gm, '');
}

function extractStylesAndTemplates(source: string): string {
    const blocks: string[] = [];
    for (const match of source.matchAll(/styles\s*:\s*\[([\s\S]*?)\]/g)) {
        blocks.push(match[1] ?? '');
    }
    for (const match of source.matchAll(/template\s*:\s*`([\s\S]*?)`/g)) {
        blocks.push(match[1] ?? '');
    }
    return stripComments(blocks.join('\n'));
}

describe('Orders Pluggable Widgets Hygiene & Package Guard', () => {
    const allFiles = walkWidgetFiles(WIDGETS_DIR);
    const componentFiles = [
        join(WIDGETS_DIR, 'orders-revenue-pipeline-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-fulfillment-exceptions-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-review-queue-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-payments-summary-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-external-invoicing-queue-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-recent-orders-widget.component.ts'),
        join(WIDGETS_DIR, 'orders-shipping-queue-widget.component.ts'),
    ];
    const sourceFiles = allFiles.filter(
        (f) => !f.endsWith('.spec.ts') && !f.endsWith('.test.ts'),
    );
    const filesToLint = allFiles.filter((f) => !f.endsWith('widgets-hygiene.spec.ts'));

    it('AC-1 & AC-2: exports all widgets from public-api.ts and retains ClassFactory registrations via LoadBizAppsOrdersClient()', () => {
        LoadBizAppsOrdersClient();

        const expectedWidgets = [
            {
                key: 'OrdersRevenuePipelineWidget',
                name: 'OrdersRevenuePipeline',
                subClass: OrdersRevenuePipelineWidgetComponent,
                meta: ORDERS_REVENUE_PIPELINE_WIDGET_METADATA,
            },
            {
                key: 'OrdersFulfillmentExceptionsWidget',
                name: 'OrdersFulfillmentExceptions',
                subClass: OrdersFulfillmentExceptionsWidgetComponent,
                meta: ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA,
            },
            {
                key: 'OrdersReviewQueueWidget',
                name: 'OrdersReviewQueue',
                subClass: OrdersReviewQueueWidgetComponent,
                meta: ORDERS_REVIEW_QUEUE_WIDGET_METADATA,
            },
            {
                key: 'OrdersPaymentsSummaryWidget',
                name: 'OrdersPaymentsSummary',
                subClass: OrdersPaymentsSummaryWidgetComponent,
                meta: ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA,
            },
            {
                key: 'OrdersExternalInvoicingQueueWidget',
                name: 'OrdersExternalInvoicingQueue',
                subClass: OrdersExternalInvoicingQueueWidgetComponent,
                meta: ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA,
            },
            {
                key: 'OrdersRecentOrdersWidget',
                name: 'OrdersRecentOrders',
                subClass: OrdersRecentOrdersWidgetComponent,
                meta: ORDERS_RECENT_ORDERS_WIDGET_METADATA,
            },
            {
                key: 'OrdersShippingQueueWidget',
                name: 'OrdersShippingQueue',
                subClass: OrdersShippingQueueWidgetComponent,
                meta: ORDERS_SHIPPING_QUEUE_WIDGET_METADATA,
            },
        ];

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const appMetadata = JSON.parse(readFileSync(APP_METADATA_PATH, 'utf8')) as Array<{
            relatedEntities?: {
                'MJ: Components'?: Array<{
                    fields: {
                        Name: string;
                        Type: string;
                        Status: string;
                        ApprovalStatus: string;
                        ExecutionMode: string;
                        DriverClass: string;
                        SupportedSurfaces: string;
                        Specification: { driverClass: string; supportedSurfaces: string[] };
                    };
                    primaryKey: { ID: string };
                }>;
            };
        }>;
        const componentRecords = appMetadata[0]?.relatedEntities?.['MJ: Components'] ?? [];
        const seenIds = new Set<string>();

        for (const w of expectedWidgets) {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseDashboardPart, w.key);
            expect(reg, `${w.key} must be registered`).toBeDefined();
            expect(reg?.SubClass).toBe(w.subClass);

            const found = discovered.find((d) => d.CompiledWidgetClassName === w.key);
            expect(found, `${w.key} must be discoverable`).toBeDefined();
            expect(w.meta.sourceApp).toBe('Orders');

            const metaRow = componentRecords.find((r) => r.fields.DriverClass === w.key);
            expect(metaRow, `${w.key} must be registered in .orders-application.json`).toBeDefined();
            expect(metaRow?.fields.Name).toBe(w.name);
            expect(metaRow?.fields.Type).toBe('Widget');
            expect(metaRow?.fields.Status).toBe('Published');
            expect(metaRow?.fields.ApprovalStatus).toBe('Approved');
            expect(metaRow?.fields.ExecutionMode).toBe('Compiled');
            expect(metaRow?.fields.Specification.driverClass).toBe(w.key);
            expect(metaRow?.fields.SupportedSurfaces).toBe(w.meta.supportedSurfaces.join(','));
            expect(metaRow?.fields.Specification.supportedSurfaces).toEqual([
                ...w.meta.supportedSurfaces,
            ]);
            expect(metaRow?.primaryKey.ID).toBeTruthy();
            expect(seenIds.has(metaRow!.primaryKey.ID)).toBe(false);
            seenIds.add(metaRow!.primaryKey.ID);
        }
    });

    it('AC-3: renders widget templates with ui-primitives-core/angular and bare frameless padding-none mj-surface', () => {
        for (const file of componentFiles) {
            const raw = readFileSync(file, 'utf8');
            expect(raw, `${file} must import ui-primitives-core/angular`).toContain(
                "from '@memberjunction/ui-primitives-core/angular'",
            );
            expect(raw, `${file} must use mj-surface`).toContain('<mj-surface');
            expect(raw, `${file} must use Level="bare"`).toContain('Level="bare"');
            expect(raw, `${file} must use [Frameless]="true"`).toContain('[Frameless]="true"');
            expect(raw, `${file} must use Padding="none"`).toContain('Padding="none"');
            expect(raw, `${file} must use mj-card`).toContain('<mj-card');
            expect(raw, `${file} must use mj-stat-tile`).toContain('<mj-stat-tile');
            expect(raw, `${file} must use mj-metric`).toContain('<mj-metric');
            expect(raw, `${file} must use mj-badge`).toContain('<mj-badge');
            expect(raw, `${file} must use mj-row`).toContain('<mj-row');
            expect(raw, `${file} must use mj-icon`).toContain('<mj-icon');
        }
    });

    it('AC-3: enforces --mj-* tokens only with zero color literals, decorative left-borders, or heavy outlines', () => {
        const rawColorPattern = /#[0-9a-fA-F]{3,8}\b|\brgba?\s*\(|\bhsla?\s*\(/;
        for (const file of componentFiles) {
            const raw = readFileSync(file, 'utf8');
            const templateAndStyles = extractStylesAndTemplates(raw);
            expect(templateAndStyles, `${file} must use --mj-* tokens`).toContain('var(--mj-');
            expect(templateAndStyles, `${file} must have zero color literals`).not.toMatch(
                rawColorPattern,
            );
            expect(templateAndStyles, `${file} must have no decorative left-borders`).not.toMatch(
                /border-left/i,
            );
            expect(templateAndStyles, `${file} must have no heavy outlines`).not.toMatch(
                /\boutline\s*:/i,
            );
        }
    });

    it('AC-4: enforces zero any, zero lazy unknown, zero .Get()/.Set(), zero localStorage, fa-solid only, and zero prohibited trademark words', () => {
        const prohibitedWordRegex = new RegExp(['le', 'go'].join(''), 'i');
        const storageWordRegex = new RegExp(['local', 'Storage'].join(''));
        const sessionWordRegex = new RegExp(['session', 'Storage'].join(''));
        const anyTypeRegex = new RegExp(
            [':\\s*an', 'y\\b|\\bas\\s+an', 'y\\b|<an', 'y>'].join(''),
        );
        const lazyUnknownRegex = new RegExp(['\\bunk', 'nown\\b'].join(''));
        const entityGetSetRegex = new RegExp(['\\.\\s*(Ge', 't|Se', 't)\\s*\\('].join(''));

        for (const file of filesToLint) {
            const raw = readFileSync(file, 'utf8');
            const code = stripComments(raw);
            expect(code, `${file} must not use any`).not.toMatch(anyTypeRegex);
            expect(code, `${file} must not use lazy unknown`).not.toMatch(lazyUnknownRegex);
            expect(code, `${file} must not call .Get()/.Set()`).not.toMatch(entityGetSetRegex);
            expect(code, `${file} must not access browser storage`).not.toMatch(storageWordRegex);
            expect(code, `${file} must not access session storage`).not.toMatch(sessionWordRegex);
            expect(code, `${file} must not call window.print()`).not.toMatch(/\bwindow\.print\s*\(/);
            expect(code, `${file} must use fa-solid fa-* icons only`).not.toMatch(
                /\bfa-(regular|brands|light|thin|duotone|sharp)\b|\bfak\b|\bfa-pro\b/,
            );
            expect(raw, `${file} must not contain prohibited trademark word`).not.toMatch(
                prohibitedWordRegex,
            );
        }
    });

    it('AC-4 & AC-5: enforces zero cross-package re-exports and ^21.1.3 @angular/* devDependencies', () => {
        const widgetsBarrel = stripComments(readFileSync(join(WIDGETS_DIR, 'index.ts'), 'utf8'));
        expect(widgetsBarrel).not.toMatch(/from\s+['"]@memberjunction\//);
        expect(widgetsBarrel).not.toMatch(/from\s+['"]@mj-biz-apps\//);

        const publicApi = stripComments(readFileSync(PUBLIC_API_PATH, 'utf8'));
        expect(publicApi).toContain("export * from './lib/widgets';");
        expect(publicApi).toContain('LoadOrdersRevenuePipelineWidget()');
        expect(publicApi).toContain('LoadOrdersFulfillmentExceptionsWidget()');
        expect(publicApi).toContain('LoadOrdersReviewQueueWidget()');
        expect(publicApi).toContain('LoadOrdersPaymentsSummaryWidget()');
        expect(publicApi).toContain('LoadOrdersExternalInvoicingQueueWidget()');
        expect(publicApi).toContain('LoadOrdersRecentOrdersWidget()');
        expect(publicApi).toContain('LoadOrdersShippingQueueWidget()');
        for (const file of sourceFiles) {
            const raw = readFileSync(file, 'utf8');
            expect(raw).not.toMatch(/export\s+\*\s+from\s+['"]@/);
        }

        const pkgJson = JSON.parse(readFileSync(PACKAGE_JSON_PATH, 'utf8')) as {
            dependencies?: Record<string, string>;
            peerDependencies?: Record<string, string>;
            devDependencies?: Record<string, string>;
        };
        expect(pkgJson.dependencies?.['@memberjunction/ui-primitives-core']).toBeUndefined();
        expect(pkgJson.dependencies?.['@memberjunction/ng-dashboard-viewer']).toBeUndefined();
        expect(pkgJson.peerDependencies?.['@memberjunction/ui-primitives-core']).toBe(
            '>=6.3.0-edge.4 <6.4.0',
        );
        expect(pkgJson.peerDependencies?.['@memberjunction/ng-dashboard-viewer']).toBe(
            '>=6.3.0-edge.4 <6.4.0',
        );
        for (const [dep, version] of Object.entries(pkgJson.devDependencies ?? {})) {
            if (dep.startsWith('@angular/')) {
                expect(version, `${dep} devDependency must be ^21.1.3`).toBe('^21.1.3');
            }
        }
    });
});
