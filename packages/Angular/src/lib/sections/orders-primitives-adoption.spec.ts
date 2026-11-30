// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { basename, join } from 'node:path';
import { Component, provideZonelessChangeDetection, ɵresolveComponentResources as resolveComponentResources } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseResourceComponent } from '@memberjunction/ng-shared';
import type { MJLeftNavSection } from '@memberjunction/ng-ui-components';

import { MJOSectionShellComponent } from './section-shell.component';
import {
    CatalogSectionResource,
    OrdersSectionResource,
    PaymentsSectionResource,
    ReceivablesSectionResource,
    SubscriptionsSectionResource,
} from './orders-sections.component';

const ANGULAR_SRC = join(import.meta.dirname, '..', '..');

function stripComments(source: string): string {
    return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
}

function extractCssBlocks(source: string): string {
    const blocks: string[] = [];
    for (const match of source.matchAll(/styles:\s*\[([\s\S]*?)\]\s*,?\s*\}\)/g)) {
        blocks.push(match[1]);
    }
    return blocks.join('\n').replace(/\/\*[\s\S]*?\*\//g, '');
}

@Component({
    standalone: true,
    imports: [MJOSectionShellComponent],
    template: `
        <mjo-section-shell
            Title="Orders"
            Icon="fa-solid fa-file-invoice-dollar"
            Subtitle="Orders, fulfillment and returns"
            [NavSections]="sections"
            [ActivePageId]="activeId"
            (PageSelected)="selected.push($event)">
            <div meta data-testid="test-meta">as of 12:00 PM</div>
            <div data-testid="test-body">Section body content</div>
        </mjo-section-shell>
    `,
})
class ShellHostComponent {
    public sections: MJLeftNavSection[] = [
        {
            id: 'main',
            items: [
                { id: 'dashboard', label: 'Dashboard', icon: 'fa-solid fa-chart-pie' },
                { id: 'list', label: 'All orders', icon: 'fa-solid fa-table-list' },
                { id: 'locked', label: 'Locked', icon: 'fa-solid fa-lock', disabled: true },
            ],
        },
    ];
    public activeId = 'dashboard';
    public selected: string[] = [];
}

function findAssetText(dir: string, targetName: string): string | null {
    for (const entry of readdirSync(dir)) {
        const full = join(dir, entry);
        if (statSync(full).isDirectory()) {
            const nested = findAssetText(full, targetName);
            if (nested != null) return nested;
        } else if (entry === targetName) {
            return readFileSync(full, 'utf8');
        }
    }
    return null;
}

beforeAll(async () => {
    await resolveComponentResources(async (url) => {
        if (url.endsWith('.css')) return '';
        return findAssetText(join(ANGULAR_SRC, 'lib'), basename(url)) ?? '';
    });
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

afterEach(() => {
    TestBed.resetTestingModule();
});

describe('Orders sections & shell UI primitives adoption', () => {
    it('renders MJOSectionShellComponent with mj-page-layout and mj-surface body composition', () => {
        TestBed.configureTestingModule({
            imports: [ShellHostComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(ShellHostComponent);
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        expect(el.querySelector('mj-page-layout')).not.toBeNull();
        expect(el.querySelector('mj-page-header')).not.toBeNull();
        expect(el.querySelector('mj-left-nav')).not.toBeNull();
        expect(el.querySelector('mj-page-body-interior')).not.toBeNull();

        const surface = el.querySelector('mj-surface.mjo-section-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);
        expect(surface?.querySelector('.mj-surface-body')?.textContent).toContain('Section body content');
    });

    it('ignores re-selecting active or disabled nav items and emits new page ids', () => {
        TestBed.configureTestingModule({
            imports: [ShellHostComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(ShellHostComponent);
        fixture.detectChanges();
        const shellDebug = fixture.debugElement.children[0];
        const shell = shellDebug.componentInstance as MJOSectionShellComponent & {
            onItemClicked: (item: { id: string; label: string; disabled?: boolean }) => void;
        };

        shell.onItemClicked({ id: 'dashboard', label: 'Dashboard' });
        shell.onItemClicked({ id: 'locked', label: 'Locked', disabled: true });
        shell.onItemClicked({ id: 'list', label: 'All orders' });

        expect(fixture.componentInstance.selected).toEqual(['list']);
    });

    it('retains ClassFactory BaseResourceComponent registrations and startupExport retention for all five Orders sections', () => {
        const expected = [
            ['OrdersSectionResource', OrdersSectionResource],
            ['PaymentsSectionResource', PaymentsSectionResource],
            ['ReceivablesSectionResource', ReceivablesSectionResource],
            ['SubscriptionsSectionResource', SubscriptionsSectionResource],
            ['CatalogSectionResource', CatalogSectionResource],
        ] as const;

        for (const [driverClass, ctor] of expected) {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseResourceComponent, driverClass);
            expect(reg, `Missing ClassFactory registration for ${driverClass}`).toBeDefined();
            expect(reg?.SubClass).toBe(ctor);
        }

        const publicApiSrc = readFileSync(join(ANGULAR_SRC, 'public-api.ts'), 'utf8');
        expect(publicApiSrc).toContain('export function LoadBizAppsOrdersClient(): void');
        for (const [driverClass] of expected) {
            expect(publicApiSrc).toContain(driverClass);
        }
    });

    it('uses UserInfoEngine, mj-badge, FA6 Free Solid icons, and avoids any/unknown/localStorage/re-exports', () => {
        const shellSrc = readFileSync(join(ANGULAR_SRC, 'lib/sections/section-shell.component.ts'), 'utf8');
        const sectionsSrc = readFileSync(join(ANGULAR_SRC, 'lib/sections/orders-sections.component.ts'), 'utf8');
        const publicApiSrc = readFileSync(join(ANGULAR_SRC, 'public-api.ts'), 'utf8');

        expect(shellSrc).toContain("from '@memberjunction/ui-primitives-core/angular'");
        expect(shellSrc).toContain('<mj-surface');
        expect(shellSrc).toContain('mjSurfaceBody');

        expect(sectionsSrc).toContain("from '@memberjunction/ui-primitives-core/angular'");
        expect(sectionsSrc).toContain('<mj-badge');
        expect(sectionsSrc).toContain('UserInfoEngine.Instance');
        expect(sectionsSrc).toContain('this.NotifyLoadComplete()');
        expect(sectionsSrc).toContain('@RegisterClass(BaseResourceComponent,');

        for (const src of [shellSrc, sectionsSrc]) {
            const code = stripComments(src);
            const css = extractCssBlocks(src);
            expect(code).not.toMatch(/:\s*any\b/);
            expect(code).not.toMatch(/\bas\s+any\b/);
            expect(code).not.toMatch(/<any>/);
            expect(code).not.toMatch(/\bunknown\b/);
            expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
            expect(code).not.toMatch(/\blocalStorage\b/);
            expect(code).not.toMatch(/\bfa-(regular|brands|light|thin|duotone)\b/);
            expect(css).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
            expect(css).not.toMatch(/\brgba?\s*\(/i);
        }

        expect(publicApiSrc).not.toMatch(/@memberjunction\/ui-primitives-core/);
    });
});
