// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Component, provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const PERSON = '5d1f3b0a-7c2e-4e9b-a1d4-6f8e0c2b9a37';

vi.mock('@mj-biz-apps/tasks-ng', () => import('./__tests__/approval-inbox.stub'));

import {
    MJOConsequenceChipComponent,
    MJOPriceSourceBadgeComponent,
    MJOStatedValueComponent,
} from './chips.component';
import { MJOOrderReviewQueueComponent } from './order-review-queue.component';
import { InboxSeen as seen, ResolveCurrentPersonID as resolvePerson } from './__tests__/approval-inbox.stub';

const PANELS_DIR = import.meta.dirname;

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
    imports: [MJOConsequenceChipComponent, MJOPriceSourceBadgeComponent, MJOStatedValueComponent],
    template: `
        <mjo-consequence-chip [Kind]="kind()" [Tooltip]="tooltip()">
            Extends SUB-1001
        </mjo-consequence-chip>
        <mjo-price-source-badge
            [Source]="source()"
            [Overridden]="overridden()"
            [Settled]="settled()" />
        <mjo-stated-value [Label]="label()" [From]="from()">
            Oct 14 – Oct 16, 2026
        </mjo-stated-value>
    `,
})
class ChipsHostComponent {
    public readonly kind = signal<'subscription' | 'deferred' | 'promotion' | 'note'>('subscription');
    public readonly tooltip = signal<string | null>('Renews annually');
    public readonly source = signal<string | null>('Standard · tier 10+');
    public readonly overridden = signal(false);
    public readonly settled = signal(false);
    public readonly label = signal<string | null>('Service period');
    public readonly from = signal<string | null>('event dates');
}

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

beforeEach(() => {
    for (const key of Object.keys(seen)) delete seen[key as keyof typeof seen];
    resolvePerson.mockReset();
});

afterEach(() => {
    TestBed.resetTestingModule();
});

describe('Orders panels UI primitives composition', () => {
    it('renders MJOConsequenceChipComponent with mj-badge and FA6 solid icon', () => {
        TestBed.configureTestingModule({
            imports: [ChipsHostComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(ChipsHostComponent);
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        const chipBadge = el.querySelector('mjo-consequence-chip mj-badge');
        expect(chipBadge).not.toBeNull();
        expect(chipBadge?.classList.contains('mj-badge')).toBe(true);
        expect(chipBadge?.classList.contains('mj-consequence')).toBe(true);
        expect(chipBadge?.classList.contains('is-sub')).toBe(true);
        expect(chipBadge?.querySelector('i.fa-solid.fa-rotate')).not.toBeNull();
        expect(chipBadge?.textContent).toContain('Extends SUB-1001');
    });

    it('renders MJOPriceSourceBadgeComponent across resolved, overridden, settled-missing, and resolving states', () => {
        TestBed.configureTestingModule({
            imports: [ChipsHostComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(ChipsHostComponent);
        fixture.detectChanges();
        const host = fixture.componentInstance;
        const el = fixture.nativeElement as HTMLElement;

        expect(el.querySelector('mjo-price-source-badge mj-badge')?.textContent).toContain('Standard · tier 10+');

        host.overridden.set(true);
        fixture.detectChanges();
        expect(el.querySelector('mjo-price-source-badge mj-badge')?.textContent).toContain('overridden');
        expect(el.querySelector('mjo-price-source-badge i.fa-solid.fa-pen')).not.toBeNull();

        host.overridden.set(false);
        host.source.set(null);
        host.settled.set(true);
        fixture.detectChanges();
        const missing = el.querySelector('mjo-price-source-badge mj-badge') as HTMLElement | null;
        expect(missing?.classList.contains('mjo-price-badge--missing')).toBe(true);
        expect(missing?.classList.contains('mj-badge-outline')).toBe(true);
        expect(missing?.classList.contains('mj-badge-xs')).toBe(true);
        expect(missing?.style.getPropertyValue('--_mj-tone-text')).toContain('warning');
        expect(missing?.querySelector('i.fa-solid.fa-triangle-exclamation')).not.toBeNull();
        expect(missing?.textContent).toContain('no price rule');

        host.settled.set(false);
        fixture.detectChanges();
        expect(el.querySelector('mjo-price-source-badge mj-badge')?.textContent).toContain('resolving…');
    });

    it('renders MJOStatedValueComponent with mj-row slots and mj-badge provenance, including empty Label/From', () => {
        TestBed.configureTestingModule({
            imports: [ChipsHostComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(ChipsHostComponent);
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        const row = el.querySelector('mjo-stated-value mj-row');
        expect(row).not.toBeNull();
        expect(row?.classList.contains('mj-row')).toBe(true);
        expect(row?.querySelector('.mj-row-leading')?.textContent).toContain('Service period');
        expect(row?.querySelector('.mj-row-content')?.textContent).toContain('Oct 14 – Oct 16, 2026');
        expect(row?.querySelector('.mj-row-trailing mj-badge')?.textContent).toContain('event dates');

        fixture.componentInstance.label.set(null);
        fixture.componentInstance.from.set(null);
        fixture.detectChanges();
        expect(row?.querySelector('.mj-row-leading')).toBeNull();
        expect(row?.querySelector('.mj-row-trailing')).toBeNull();
    });

    it('renders MJOOrderReviewQueueComponent with mj-surface, mj-row, mj-icon, and mj-badge when PersonID exists', async () => {
        resolvePerson.mockResolvedValue(PERSON);
        TestBed.configureTestingModule({
            imports: [MJOOrderReviewQueueComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(MJOOrderReviewQueueComponent);
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        expect(seen.person).toBe(PERSON);
        expect(el.querySelector('mj-surface.mjo-review-queue')).not.toBeNull();
        expect(el.querySelector('mj-surface .mj-surface-body bizapps-approval-inbox')).not.toBeNull();
        expect(el.querySelector('mj-surface .mj-surface-footer mj-row')).not.toBeNull();
        expect(el.querySelector('mj-surface .mj-surface-footer mj-icon')).not.toBeNull();
        expect(el.querySelector('mj-surface .mj-surface-footer mj-badge')?.textContent).toContain('Order Review');
    });

    it('renders nothing for MJOOrderReviewQueueComponent when PersonID is null', async () => {
        resolvePerson.mockResolvedValue(null);
        TestBed.configureTestingModule({
            imports: [MJOOrderReviewQueueComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(MJOOrderReviewQueueComponent);
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        expect(el.querySelector('mj-surface')).toBeNull();
        expect(el.querySelector('bizapps-approval-inbox')).toBeNull();
    });

    it('enforces strict TypeScript, semantic tokens, and FA6 Solid hygiene on modified panel files', () => {
        for (const file of ['chips.component.ts', 'order-review-queue.component.ts']) {
            const raw = readFileSync(join(PANELS_DIR, file), 'utf8');
            const code = stripComments(raw);
            const css = extractCssBlocks(raw);
            expect(raw).toContain("from '@memberjunction/ui-primitives-core/angular'");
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
    });
});
