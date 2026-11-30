// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { CommonModule } from '@angular/common';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJMetricComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { MJODocHeroComponent, type MJODocHeroChip, type MJODocHeroMeta, type MJODocHeroStat } from './document-hero.component';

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

function configureDocHeroModule(): void {
    TestBed.configureTestingModule({
        declarations: [MJODocHeroComponent],
        imports: [
            CommonModule,
            MJSurfaceComponent,
            MJSurfaceBodyDirective,
            MJCardComponent,
            MJCardHeaderDirective,
            MJCardBodyDirective,
            MJMetricComponent,
            MJBadgeComponent,
        ],
        providers: [provideZonelessChangeDetection()],
    });
}

describe('MJODocHeroComponent (ui-primitives-core migration)', () => {
    it('renders header identity, mj-badge chips, meta items, and mj-metric stats inside bare mj-surface + mj-card', () => {
        configureDocHeroModule();

        const fixture = TestBed.createComponent(MJODocHeroComponent);
        const chips: MJODocHeroChip[] = [
            { Text: 'Active', Kind: 'ok' },
            { Text: 'Trialing', Kind: 'info' },
            { Text: 'Paused', Kind: 'warn' },
            { Text: 'Failed', Kind: 'error' },
            { Text: 'Draft', Kind: 'draft' },
            { Text: 'Archived', Kind: 'muted' },
        ];
        const meta: MJODocHeroMeta[] = [
            { Label: 'Coverage', Value: 'Jan 1, 2026 – Dec 31, 2026' },
            { Label: 'Company', Value: 'International Cheese Federation' },
        ];
        const stats: MJODocHeroStat[] = [
            { Label: 'List price', Value: '$4,800.00' },
            { Label: 'Open balance', Value: '$0.00', Sub: 'Settled in full' },
            { Label: 'Active seats', Value: '0' },
        ];

        fixture.componentRef.setInput('Title', 'Federation Enterprise Membership');
        fixture.componentRef.setInput('Icon', 'fa-solid fa-arrows-rotate');
        fixture.componentRef.setInput('ReverseAvatar', true);
        fixture.componentRef.setInput('Chips', chips);
        fixture.componentRef.setInput('Meta', meta);
        fixture.componentRef.setInput('Stats', stats);
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        const surface = el.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);

        const card = el.querySelector('mj-card.mjo-doc-hero');
        expect(card).not.toBeNull();
        expect(card?.querySelector('.mjo-doc-hero__avatar')?.classList.contains('mjo-doc-hero__avatar--reverse')).toBe(true);
        expect(card?.querySelector('.mjo-doc-hero__avatar i.fa-solid.fa-arrows-rotate')).not.toBeNull();
        expect(card?.querySelector('h1.mjo-doc-hero__title')?.textContent?.trim()).toBe('Federation Enterprise Membership');

        const badges = Array.from(el.querySelectorAll('mj-badge'));
        expect(badges.map((b) => b.textContent?.trim())).toEqual([
            'Active',
            'Trialing',
            'Paused',
            'Failed',
            'Draft',
            'Archived',
        ]);

        const metaTexts = Array.from(el.querySelectorAll('.mjo-doc-hero__meta span')).map((s) => s.textContent?.trim());
        expect(metaTexts).toEqual([
            'Coverage: Jan 1, 2026 – Dec 31, 2026',
            'Company: International Cheese Federation',
        ]);

        const metrics = Array.from(el.querySelectorAll('.mjo-doc-hero__stats mj-metric'));
        expect(metrics).toHaveLength(3);
        expect(metrics.map((m) => m.querySelector('.mj-metric-label')?.textContent?.trim())).toEqual([
            'List price',
            'Open balance',
            'Active seats',
        ]);
        expect(metrics.map((m) => m.querySelector('.mj-metric-value')?.textContent?.trim())).toEqual([
            '$4,800.00',
            '$0.00',
            '0',
        ]);
        expect(el.querySelector('.mjo-doc-stat__sub')?.textContent?.trim()).toBe('Settled in full');

        expect(el.querySelector('.mjo-doc-chip')).toBeNull();
        expect(el.querySelector('.mjo-doc-stat__label')).toBeNull();
    });

    it('omits meta and stats sections when arrays are empty', () => {
        configureDocHeroModule();

        const fixture = TestBed.createComponent(MJODocHeroComponent);
        fixture.componentRef.setInput('Title', 'New record');
        fixture.componentRef.setInput('Chips', []);
        fixture.componentRef.setInput('Meta', []);
        fixture.componentRef.setInput('Stats', []);
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('.mjo-doc-hero__meta')).toBeNull();
        expect(el.querySelector('.mjo-doc-hero__stats')).toBeNull();
        expect(el.querySelectorAll('mj-badge')).toHaveLength(0);
        expect(el.querySelectorAll('mj-metric')).toHaveLength(0);
    });

    it('enforces strict TypeScript, semantic --mj-* tokens, and zero bespoke chip/stat markup in source', () => {
        const raw = readFileSync(join(FORM_PANELS_DIR, 'document-hero.component.ts'), 'utf8');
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
