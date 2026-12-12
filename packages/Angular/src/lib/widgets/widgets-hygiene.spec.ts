import '@angular/compiler';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseDashboardPart, DiscoverCompiledWidgets } from '@memberjunction/ng-dashboard-viewer';
import {
    LoadBizAppsOrdersClient,
    ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA,
    ORDERS_REVENUE_PIPELINE_WIDGET_METADATA,
    OrdersFulfillmentExceptionsWidgetComponent,
    OrdersRevenuePipelineWidgetComponent,
} from '../../public-api';

const WIDGETS_DIR = fileURLToPath(new URL('.', import.meta.url));
const ANGULAR_PKG_DIR = fileURLToPath(new URL('../../..', import.meta.url));
const PUBLIC_API_PATH = join(ANGULAR_PKG_DIR, 'src/public-api.ts');
const PACKAGE_JSON_PATH = join(ANGULAR_PKG_DIR, 'package.json');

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
    ];
    const sourceFiles = allFiles.filter(
        (f) => !f.endsWith('.spec.ts') && !f.endsWith('.test.ts'),
    );
    const filesToLint = allFiles.filter((f) => !f.endsWith('widgets-hygiene.spec.ts'));

    it('AC-1 & AC-2: exports both widgets from public-api.ts and retains ClassFactory registrations via LoadBizAppsOrdersClient()', () => {
        LoadBizAppsOrdersClient();

        const revReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            'OrdersRevenuePipelineWidget',
        );
        expect(revReg).toBeDefined();
        expect(revReg?.SubClass).toBe(OrdersRevenuePipelineWidgetComponent);

        const fulReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            'OrdersFulfillmentExceptionsWidget',
        );
        expect(fulReg).toBeDefined();
        expect(fulReg?.SubClass).toBe(OrdersFulfillmentExceptionsWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const revMeta = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersRevenuePipelineWidget',
        );
        const fulMeta = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersFulfillmentExceptionsWidget',
        );
        expect(revMeta).toBeDefined();
        expect(fulMeta).toBeDefined();
        expect(ORDERS_REVENUE_PIPELINE_WIDGET_METADATA.sourceApp).toBe('Orders');
        expect(ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA.sourceApp).toBe('Orders');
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
