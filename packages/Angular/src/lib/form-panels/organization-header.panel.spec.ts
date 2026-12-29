// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { Metadata } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormPanel, type FormPanelRegistrationMetadata } from '@memberjunction/ng-base-forms';
import { NavigationService } from '@memberjunction/ng-shared';
import type { MJOSummaryFigure } from '../panels/summary-strip.component';

const ORG_ID_A = '22222222-2222-4222-8222-222222222001';
const ORG_ID_B = '22222222-2222-4222-8222-222222222002';

const mocks = vi.hoisted(() => ({
    figuresByOrg: new Map<string, MJOSummaryFigure[]>(),
    loadCalls: [] as Array<{ kind: string; partyId: string }>,
}));

vi.mock('./party-order-stats', async (importOriginal) => {
    const actual = await importOriginal<typeof import('./party-order-stats')>();
    return {
        ...actual,
        LoadPartyOrderFigures: vi.fn(async (kind: string, partyId: string) => {
            mocks.loadCalls.push({ kind, partyId });
            return mocks.figuresByOrg.get(partyId) ?? [];
        }),
    };
});

import { OrdersPartyHeadersModule } from './party-headers.module';
import { OrdersOrganizationHeaderPanel } from './organization-header.panel';

interface MockOrgRecord {
    ID: string;
    IsSaved: boolean;
    Name: string;
    LegalName: string;
    Status: string;
    PrimaryEmail: string;
    Website: string;
    LogoURL: string | null;
    Parent: string | null;
    ParentID: string | null;
    Email: string | null;
    City: string | null;
    StateProvince: string | null;
    Country: string | null;
}

interface MockFormHost {
    ProviderToUse: object;
    RunQueryToUse: object;
    EditMode: boolean;
    OnFormNavigate: ReturnType<typeof vi.fn>;
    cdr: { detectChanges: ReturnType<typeof vi.fn> };
}

const FORM_PANELS_DIR = import.meta.dirname;
const originalProviderDescriptor = Object.getOwnPropertyDescriptor(Metadata, 'Provider');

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

function makeOrgRecord(over: Partial<MockOrgRecord> = {}): MockOrgRecord {
    return {
        ID: ORG_ID_A,
        IsSaved: true,
        Name: 'Alpine Dairy Cooperative',
        LegalName: 'Alpine Dairy Cooperative Inc.',
        Status: 'Active',
        PrimaryEmail: 'billing@alpinedairy.coop',
        Website: 'https://alpinedairy.coop',
        LogoURL: null,
        Parent: null,
        ParentID: null,
        Email: null,
        City: 'Madison',
        StateProvince: 'WI',
        Country: 'US',
        ...over,
    };
}

function makeFormHost(): MockFormHost {
    return {
        ProviderToUse: {},
        RunQueryToUse: {},
        EditMode: false,
        OnFormNavigate: vi.fn(),
        cdr: { detectChanges: vi.fn() },
    };
}

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

beforeEach(() => {
    mocks.figuresByOrg.clear();
    mocks.loadCalls.length = 0;
    Object.defineProperty(Metadata, 'Provider', {
        configurable: true,
        get: () => ({ Entities: [] }),
    });
});

afterEach(() => {
    TestBed.resetTestingModule();
    if (originalProviderDescriptor) {
        Object.defineProperty(Metadata, 'Provider', originalProviderDescriptor);
    }
});

describe('OrdersOrganizationHeaderPanel (ui-primitives-core migration)', () => {
    it('renders bare mj-surface, bizapps-organization-identity, mj-stat-tile KPIs, and mj-row info note in order', async () => {
        mocks.figuresByOrg.set(ORG_ID_A, [
            { Label: 'Orders', Value: '14' },
            { Label: 'Open', Value: '2' },
            { Label: 'Overdue', Value: '1', Tone: 'muted' },
            { Label: 'Active subs', Value: '3' },
            { Label: 'LTV', Value: '$84,250', Tone: 'credit' },
            { Label: 'Customer', Value: '4 yr' },
        ]);

        TestBed.configureTestingModule({
            imports: [OrdersPartyHeadersModule],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: { OpenEntityRecord: vi.fn() } },
            ],
        });

        const fixture = TestBed.createComponent(OrdersOrganizationHeaderPanel);
        const formHost = makeFormHost();
        fixture.componentRef.setInput('Record', makeOrgRecord());
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        expect(mocks.loadCalls).toEqual([{ kind: 'organization', partyId: ORG_ID_A }]);
        expect(formHost.cdr.detectChanges).toHaveBeenCalled();

        const el = fixture.nativeElement as HTMLElement;
        const surface = el.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);
        expect(el.querySelector('bizapps-organization-identity')).not.toBeNull();

        const tiles = Array.from(el.querySelectorAll('mj-stat-tile.mjo-header-figures__tile'));
        expect(tiles).toHaveLength(6);
        expect(tiles.map((t) => t.querySelector('.mj-metric-label')?.textContent?.trim())).toEqual([
            'Orders',
            'Open',
            'Overdue',
            'Active subs',
            'LTV',
            'Customer',
        ]);
        expect(tiles.map((t) => t.querySelector('.mj-metric-value')?.textContent?.trim())).toEqual([
            '14',
            '2',
            '1',
            '3',
            '$84,250',
            '4 yr',
        ]);
        expect(tiles[2]?.classList.contains('mjo-header-figures__tile--muted')).toBe(true);

        const noteRow = el.querySelector('mj-row.mjo-header-figures__note');
        expect(noteRow).not.toBeNull();
        expect(noteRow?.querySelector('mj-icon[data-icon-name="info"]')).not.toBeNull();
        expect(noteRow?.textContent).toContain('Lifetime for this organization as bill-to / holder.');

        expect(el.querySelector('mjo-summary-strip')).toBeNull();
        expect(el.querySelector('.mjo-strip')).toBeNull();
    });

    it('renders zero-value organization KPIs cleanly and skips loading for unsaved records', async () => {
        mocks.figuresByOrg.set(ORG_ID_B, [
            { Label: 'Orders', Value: '0' },
            { Label: 'Open', Value: '0' },
            { Label: 'Overdue', Value: '0', Tone: 'muted' },
            { Label: 'Active subs', Value: '0' },
            { Label: 'LTV', Value: '$0' },
            { Label: 'Customer', Value: '—' },
        ]);

        TestBed.configureTestingModule({
            imports: [OrdersPartyHeadersModule],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: { OpenEntityRecord: vi.fn() } },
            ],
        });

        const zeroForm = makeFormHost();
        const zeroFixture = TestBed.createComponent(OrdersOrganizationHeaderPanel);
        zeroFixture.componentRef.setInput('Record', makeOrgRecord({ ID: ORG_ID_B, Name: 'Northwind Culinary Guild' }));
        zeroFixture.componentRef.setInput('FormComponent', zeroForm);
        zeroFixture.detectChanges();
        await vi.waitFor(() => expect(zeroForm.cdr.detectChanges).toHaveBeenCalled());
        zeroFixture.componentRef.changeDetectorRef.markForCheck();
        zeroFixture.detectChanges();

        const zeroEl = zeroFixture.nativeElement as HTMLElement;
        const zeroValues = Array.from(zeroEl.querySelectorAll('mj-stat-tile .mj-metric-value')).map((v) =>
            v.textContent?.trim(),
        );
        expect(zeroValues).toEqual(['0', '0', '0', '0', '$0', '—']);

        const unsavedFixture = TestBed.createComponent(OrdersOrganizationHeaderPanel);
        unsavedFixture.componentRef.setInput('Record', makeOrgRecord({ IsSaved: false }));
        unsavedFixture.componentRef.setInput('FormComponent', makeFormHost());
        unsavedFixture.detectChanges();
        await Promise.resolve();
        unsavedFixture.detectChanges();

        expect(mocks.loadCalls).toHaveLength(1);
        expect((unsavedFixture.nativeElement as HTMLElement).querySelector('.mjo-header-figures')).toBeNull();
    });

    it('preserves ClassFactory registration, slot, sortKey, contributionKey, replacesSectionKey, and token hygiene', () => {
        const reg = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseFormPanel).find(
            (r) => r.SubClass === OrdersOrganizationHeaderPanel,
        );
        expect(reg).toBeDefined();
        expect(reg?.Key).toBe('form-panel:Organizations:header');
        expect(reg?.Priority).toBe(10);
        const meta = reg?.Metadata as FormPanelRegistrationMetadata | undefined;
        expect(meta?.entity).toBe('MJ_BizApps_Common: Organizations');
        expect(meta?.slot).toBe('before-fields');
        expect(meta?.sortKey).toBe(100);
        expect(meta?.contributionKey).toBe('header');
        expect(meta?.replacesSectionKey).toBe('organizationIdentity');

        const raw = readFileSync(join(FORM_PANELS_DIR, 'organization-header.panel.ts'), 'utf8');
        const code = stripComments(raw);
        const stylesAndTemplate = extractStylesAndTemplate(raw);
        expect(code).not.toMatch(/:\s*any\b|\bas\s+any\b|<any>/);
        expect(code).not.toMatch(/\bunknown\b/);
        expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
        expect(stylesAndTemplate).toContain('var(--mj-');
        expect(stylesAndTemplate).not.toMatch(/#[0-9a-fA-F]{3,8}\b|\brgba?\s*\(|\bhsla?\s*\(/);
        expect(stylesAndTemplate).not.toMatch(/border-left/i);
        expect(stylesAndTemplate).not.toMatch(/\boutline\s*:/i);
        expect(stylesAndTemplate).not.toContain('mjo-summary-strip');
    });
});
