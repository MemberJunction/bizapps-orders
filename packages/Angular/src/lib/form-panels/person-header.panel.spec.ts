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

const PERSON_ID_A = '44444444-4444-4444-8444-444444444001';
const PERSON_ID_B = '44444444-4444-4444-8444-444444444002';

const mocks = vi.hoisted(() => ({
    figuresByPerson: new Map<string, MJOSummaryFigure[]>(),
    loadCalls: [] as Array<{ kind: string; partyId: string }>,
}));

vi.mock('./party-order-stats', async (importOriginal) => {
    const actual = await importOriginal<typeof import('./party-order-stats')>();
    return {
        ...actual,
        LoadPartyOrderFigures: vi.fn(async (kind: string, partyId: string) => {
            mocks.loadCalls.push({ kind, partyId });
            return mocks.figuresByPerson.get(partyId) ?? [];
        }),
    };
});

import { OrdersPartyHeadersModule } from './party-headers.module';
import { OrdersPersonHeaderPanel } from './person-header.panel';

interface MockPersonRecord {
    ID: string;
    IsSaved: boolean;
    DisplayName: string;
    FirstName: string;
    LastName: string;
    PreferredName: string | null;
    Status: string;
    PhotoURL: string | null;
    PrimaryJobFunction: string | null;
    SeniorityLevel: string | null;
    CurrentOrganizationName: string | null;
    CurrentOrganizationID: string | null;
    PrimaryEmail: string | null;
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

function makePersonRecord(over: Partial<MockPersonRecord> = {}): MockPersonRecord {
    return {
        ID: PERSON_ID_A,
        IsSaved: true,
        DisplayName: 'Claire Dubois',
        FirstName: 'Claire',
        LastName: 'Dubois',
        PreferredName: null,
        Status: 'Active',
        PhotoURL: null,
        PrimaryJobFunction: 'VP Operations',
        SeniorityLevel: 'Executive',
        CurrentOrganizationName: 'Alpine Dairy Cooperative',
        CurrentOrganizationID: null,
        PrimaryEmail: 'claire.dubois@alpinedairy.coop',
        Email: null,
        City: 'Montreal',
        StateProvince: 'QC',
        Country: 'CA',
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
    mocks.figuresByPerson.clear();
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

describe('OrdersPersonHeaderPanel (ui-primitives-core migration)', () => {
    it('renders bare mj-surface, bizapps-person-identity, mj-stat-tile KPIs, and mj-row info note in order', async () => {
        mocks.figuresByPerson.set(PERSON_ID_A, [
            { Label: 'Orders', Value: '4' },
            { Label: 'Open', Value: '1' },
            { Label: 'Overdue', Value: '0', Tone: 'muted' },
            { Label: 'Active subs', Value: '1' },
            { Label: 'LTV', Value: '$9,600', Tone: 'credit' },
            { Label: 'Customer', Value: '4 yr' },
        ]);

        TestBed.configureTestingModule({
            imports: [OrdersPartyHeadersModule],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: { OpenEntityRecord: vi.fn() } },
            ],
        });

        const fixture = TestBed.createComponent(OrdersPersonHeaderPanel);
        const formHost = makeFormHost();
        fixture.componentRef.setInput('Record', makePersonRecord());
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        expect(mocks.loadCalls).toEqual([{ kind: 'person', partyId: PERSON_ID_A }]);
        expect(formHost.cdr.detectChanges).toHaveBeenCalled();

        const el = fixture.nativeElement as HTMLElement;
        const surface = el.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);
        expect(el.querySelector('bizapps-person-identity')).not.toBeNull();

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
            '4',
            '1',
            '0',
            '1',
            '$9,600',
            '4 yr',
        ]);

        const noteRow = el.querySelector('mj-row.mjo-header-figures__note');
        expect(noteRow).not.toBeNull();
        expect(noteRow?.querySelector('mj-icon[data-icon-name="info"]')).not.toBeNull();
        expect(noteRow?.textContent).toContain('Lifetime for this person as bill-to / beneficiary.');

        expect(el.querySelector('mjo-summary-strip')).toBeNull();
        expect(el.querySelector('.mjo-strip')).toBeNull();
    });

    it('renders zero-value person KPIs cleanly and skips loading for unsaved records', async () => {
        mocks.figuresByPerson.set(PERSON_ID_B, [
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
        const zeroFixture = TestBed.createComponent(OrdersPersonHeaderPanel);
        zeroFixture.componentRef.setInput('Record', makePersonRecord({ ID: PERSON_ID_B, DisplayName: 'Marcus Vance' }));
        zeroFixture.componentRef.setInput('FormComponent', zeroForm);
        zeroFixture.detectChanges();
        await vi.waitFor(() => expect(zeroForm.cdr.detectChanges).toHaveBeenCalled());
        zeroFixture.componentRef.changeDetectorRef.markForCheck();
        zeroFixture.detectChanges();

        const zeroValues = Array.from(
            (zeroFixture.nativeElement as HTMLElement).querySelectorAll('mj-stat-tile .mj-metric-value'),
        ).map((v) => v.textContent?.trim());
        expect(zeroValues).toEqual(['0', '0', '0', '0', '$0', '—']);

        const unsavedFixture = TestBed.createComponent(OrdersPersonHeaderPanel);
        unsavedFixture.componentRef.setInput('Record', makePersonRecord({ IsSaved: false }));
        unsavedFixture.componentRef.setInput('FormComponent', makeFormHost());
        unsavedFixture.detectChanges();
        await Promise.resolve();
        unsavedFixture.detectChanges();

        expect(mocks.loadCalls).toHaveLength(1);
        expect((unsavedFixture.nativeElement as HTMLElement).querySelector('.mjo-header-figures')).toBeNull();
    });

    it('preserves ClassFactory registration, slot, sortKey, contributionKey, replacesSectionKey, and token hygiene', () => {
        const reg = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseFormPanel).find(
            (r) => r.SubClass === OrdersPersonHeaderPanel,
        );
        expect(reg).toBeDefined();
        expect(reg?.Key).toBe('form-panel:People:header');
        expect(reg?.Priority).toBe(10);
        const meta = reg?.Metadata as FormPanelRegistrationMetadata | undefined;
        expect(meta?.entity).toBe('MJ_BizApps_Common: People');
        expect(meta?.slot).toBe('before-fields');
        expect(meta?.sortKey).toBe(100);
        expect(meta?.contributionKey).toBe('header');
        expect(meta?.replacesSectionKey).toBe('personalIdentity');

        const raw = readFileSync(join(FORM_PANELS_DIR, 'person-header.panel.ts'), 'utf8');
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
