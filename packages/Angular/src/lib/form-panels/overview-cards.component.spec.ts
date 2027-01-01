// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { CommonModule } from '@angular/common';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { MJEmptyStateComponent } from '@memberjunction/ng-ui-components';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJMetricComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowTrailingDirective,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { MJOOverviewCardsComponent, type MJOOverviewCard } from './overview-cards.component';

const FORM_PANELS_DIR = import.meta.dirname;

function stripComments(source: string): string {
    return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
}

function extractStylesAndTemplate(source: string): string {
    const blocks: string[] = [];
    for (const match of source.matchAll(/styles\s*:\s*\[([\s\S]*?)\]/g)) {
        blocks.push(match[1] ?? '');
    }
    for (const match of source.matchAll(/template\s*:\s*`([\s\S]*?)`/g)) {
        blocks.push(match[1] ?? '');
    }
    return stripComments(blocks.join('\n'));
}

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

afterEach(() => {
    TestBed.resetTestingModule();
});

function configureOverviewCardsModule(): void {
    TestBed.configureTestingModule({
        declarations: [MJOOverviewCardsComponent],
        imports: [
            CommonModule,
            MJEmptyStateComponent,
            MJSurfaceComponent,
            MJSurfaceBodyDirective,
            MJCardComponent,
            MJCardHeaderDirective,
            MJCardBodyDirective,
            MJMetricComponent,
            MJBadgeComponent,
            MJRowComponent,
            MJRowContentDirective,
            MJRowTrailingDirective,
        ],
        providers: [provideZonelessChangeDetection()],
    });
}

describe('MJOOverviewCardsComponent (ui-primitives-core migration)', () => {
    it('renders cards with mj-surface wrapper, mj-card, mj-metric facts, tables, and mj-row + mj-badge items', () => {
        configureOverviewCardsModule();

        const fixture = TestBed.createComponent(MJOOverviewCardsComponent);
        const cards: MJOOverviewCard[] = [
            {
                Title: 'Current term',
                Icon: 'fa-solid fa-clock-rotate-left',
                Facts: [
                    { Label: 'Term', Value: '#4' },
                    { Label: 'Amount', Value: '$4,800.00' },
                    { Label: 'Prorated', Value: 'No' },
                    { Label: 'Status', Value: 'Active' },
                ],
            },
            {
                Title: 'Applied to',
                Icon: 'fa-solid fa-diagram-next',
                Headers: ['Order', 'Amount'],
                NumericColumns: [1],
                Rows: [
                    ['ORD-2026-410', '$18,400.00'],
                    ['ORD-2026-419', '$0.00'],
                ],
            },
            {
                Title: 'Entitlement grants',
                Icon: 'fa-solid fa-key',
                Span: 2,
                Note: 'Grants follow the active term window.',
                Items: [
                    { Title: 'Claire Dubois', Detail: 'Valid through Dec 31, 2026', Badge: 'Active', BadgeKind: 'ok' },
                    { Title: 'Marcus Vance', Detail: 'Pending seat activation', Badge: 'Pending', BadgeKind: 'warn' },
                    { Title: 'Elena Rostova', Detail: 'Legacy seat', Badge: 'Expired', BadgeKind: 'muted' },
                    { Title: 'Samira Patel', Detail: 'Trial seat', Badge: 'Trialing', BadgeKind: 'info' },
                ],
            },
        ];
        fixture.componentRef.setInput('Cards', cards);
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        const surface = el.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);

        const renderedCards = Array.from(el.querySelectorAll('mj-card'));
        expect(renderedCards).toHaveLength(3);
        expect(renderedCards[0]?.querySelector('header h3')?.textContent).toContain('Current term');
        expect(renderedCards[0]?.querySelector('header h3 i.fa-solid.fa-clock-rotate-left')).not.toBeNull();
        expect(renderedCards[2]?.classList.contains('mjo-ov-card--wide')).toBe(true);
        expect(renderedCards[2]?.querySelector('.mjo-ov-note')?.textContent).toContain('Grants follow the active term window.');

        const metrics = Array.from(renderedCards[0]?.querySelectorAll('mj-metric') ?? []);
        expect(metrics).toHaveLength(4);
        expect(metrics.map((m) => m.querySelector('.mj-metric-label')?.textContent?.trim())).toEqual([
            'Term',
            'Amount',
            'Prorated',
            'Status',
        ]);
        expect(metrics.map((m) => m.querySelector('.mj-metric-value')?.textContent?.trim())).toEqual([
            '#4',
            '$4,800.00',
            'No',
            'Active',
        ]);

        const headers = Array.from(renderedCards[1]?.querySelectorAll('table.mjo-ov-table thead th') ?? []);
        expect(headers.map((h) => h.textContent?.trim())).toEqual(['Order', 'Amount']);
        expect(headers[1]?.classList.contains('num')).toBe(true);
        const cells = Array.from(renderedCards[1]?.querySelectorAll('table.mjo-ov-table tbody tr:last-child td') ?? []);
        expect(cells.map((c) => c.textContent?.trim())).toEqual(['ORD-2026-419', '$0.00']);
        expect(cells[1]?.classList.contains('num')).toBe(true);

        const rows = Array.from(renderedCards[2]?.querySelectorAll('mj-row.mjo-ov-row') ?? []);
        expect(rows).toHaveLength(4);
        const badges = Array.from(renderedCards[2]?.querySelectorAll('mj-row mj-badge') ?? []);
        expect(badges.map((b) => b.textContent?.trim())).toEqual(['Active', 'Pending', 'Expired', 'Trialing']);
        expect(badges[0]?.classList.contains('mj-badge-pill')).toBe(true);

        expect(el.querySelector('.mjo-doc-chip')).toBeNull();
        expect(el.querySelector('.mjo-ov-fact__l')).toBeNull();
    });

    it('handles empty tables, empty item lists, and empty card arrays cleanly', () => {
        configureOverviewCardsModule();

        const fixture = TestBed.createComponent(MJOOverviewCardsComponent);
        fixture.componentRef.setInput('Cards', [
            { Title: 'Empty table', Icon: 'fa-solid fa-list', Headers: ['Item', 'Amount'], Rows: [] },
            { Title: 'Empty list', Icon: 'fa-solid fa-key', Items: [] },
        ]);
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelectorAll('mj-empty-state')).toHaveLength(2);
        expect(el.querySelector('table.mjo-ov-table')).toBeNull();
        expect(el.querySelector('mj-row')).toBeNull();

        fixture.componentRef.setInput('Cards', []);
        fixture.detectChanges();
        expect(el.querySelector('mj-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-card')).toHaveLength(0);
    });

    it('enforces strict TypeScript, semantic --mj-* tokens, and zero bespoke chip/KPI markup in source', () => {
        const raw = readFileSync(join(FORM_PANELS_DIR, 'overview-cards.component.ts'), 'utf8');
        const code = stripComments(raw);
        const stylesAndTemplate = extractStylesAndTemplate(raw);

        expect(raw).not.toContain('document-hero.css');
        expect(code).not.toMatch(/:\s*any\b|\bas\s+any\b|<any>/);
        expect(code).not.toMatch(/\bunknown\b/);
        expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
        expect(code).not.toMatch(/\bfa-(regular|brands|light|thin|duotone|sharp)\b/);
        expect(stylesAndTemplate).toContain('var(--mj-');
        expect(stylesAndTemplate).not.toMatch(/#[0-9a-fA-F]{3,8}\b|\brgba?\s*\(|\bhsla?\s*\(/);
        expect(stylesAndTemplate).not.toMatch(/border-left/i);
        expect(stylesAndTemplate).not.toMatch(/\boutline\s*:/i);
        expect(stylesAndTemplate).not.toContain('mjo-doc-chip');
    });
});
