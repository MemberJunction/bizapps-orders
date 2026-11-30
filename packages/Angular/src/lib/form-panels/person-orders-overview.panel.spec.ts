// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { Metadata, RunView } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormPanel, type FormPanelRegistrationMetadata } from '@memberjunction/ng-base-forms';
import { NavigationService } from '@memberjunction/ng-shared';
import { OrdersPartyHeadersModule } from './party-headers.module';
import { PersonOrdersOverviewPanel } from './person-orders-overview.panel';

const PERSON_ID = '44444444-4444-4444-8444-444444444001';
const FORM_PANELS_DIR = import.meta.dirname;
const originalProviderDescriptor = Object.getOwnPropertyDescriptor(Metadata, 'Provider');

interface MockFormHost {
    ProviderToUse: object;
    RunQueryToUse: object;
    IsSectionExpanded: ReturnType<typeof vi.fn>;
    RegisterSection: ReturnType<typeof vi.fn>;
    OnFormNavigate: ReturnType<typeof vi.fn>;
    cdr: { detectChanges: ReturnType<typeof vi.fn> };
}

function stripComments(source: string): string {
    return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
}

function makeFormHost(): MockFormHost {
    return {
        ProviderToUse: {
            RunQuery: vi.fn(async () => ({ Success: true, Results: [] })),
        },
        RunQueryToUse: {
            RunQuery: vi.fn(async () => ({ Success: true, Results: [] })),
        },
        IsSectionExpanded: vi.fn(() => true),
        RegisterSection: vi.fn(),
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
    Object.defineProperty(Metadata, 'Provider', {
        configurable: true,
        get: () => ({ Entities: [] }),
    });
    vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
        {
            Success: true,
            Results: [],
            RowCount: 0,
            TotalRowCount: 0,
            ExecutionTime: 1,
            ErrorMessage: '',
        },
        {
            Success: true,
            Results: [],
            RowCount: 0,
            TotalRowCount: 0,
            ExecutionTime: 1,
            ErrorMessage: '',
        },
    ]);
});

afterEach(() => {
    vi.restoreAllMocks();
    TestBed.resetTestingModule();
    if (originalProviderDescriptor) {
        Object.defineProperty(Metadata, 'Provider', originalProviderDescriptor);
    }
});

describe('PersonOrdersOverviewPanel (ui-primitives-core migration)', () => {
    it('wraps mj-collapsible-panel and mjo-party-orders-overview inside bare frameless mj-surface when saved', async () => {
        TestBed.configureTestingModule({
            imports: [OrdersPartyHeadersModule],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: { OpenEntityRecord: vi.fn() } },
            ],
        });

        const fixture = TestBed.createComponent(PersonOrdersOverviewPanel);
        fixture.componentRef.setInput('Record', { ID: PERSON_ID, IsSaved: true });
        fixture.componentRef.setInput('FormComponent', makeFormHost());
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        const surface = el.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);
        expect(surface?.querySelector('mj-collapsible-panel')).not.toBeNull();
        expect(surface?.querySelector('mjo-party-orders-overview[Mode="person"]')).not.toBeNull();
    });

    it('renders nothing when the person record is unsaved', () => {
        TestBed.configureTestingModule({
            imports: [OrdersPartyHeadersModule],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: { OpenEntityRecord: vi.fn() } },
            ],
        });

        const fixture = TestBed.createComponent(PersonOrdersOverviewPanel);
        fixture.componentRef.setInput('Record', { ID: PERSON_ID, IsSaved: false });
        fixture.componentRef.setInput('FormComponent', makeFormHost());
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface')).toBeNull();
        expect(el.querySelector('mj-collapsible-panel')).toBeNull();
    });

    it('preserves ClassFactory registration, slot, sortKey, contributionKey, inclusion, and source hygiene', () => {
        const reg = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseFormPanel).find(
            (r) => r.SubClass === PersonOrdersOverviewPanel,
        );
        expect(reg).toBeDefined();
        expect(reg?.Key).toBe('form-panel:People:overview');
        expect(reg?.Priority).toBe(20);
        const meta = reg?.Metadata as FormPanelRegistrationMetadata | undefined;
        expect(meta?.entity).toBe('MJ_BizApps_Common: People');
        expect(meta?.slot).toBe('before-fields');
        expect(meta?.sortKey).toBe(90);
        expect(meta?.contributionKey).toBe('overview');
        expect(meta?.inclusion).toBe('Primary');

        const raw = readFileSync(join(FORM_PANELS_DIR, 'person-orders-overview.panel.ts'), 'utf8');
        const code = stripComments(raw);
        expect(raw).toContain('<mj-surface Level="bare" [Frameless]="true" Padding="none">');
        expect(code).not.toMatch(/:\s*any\b|\bas\s+any\b|<any>/);
        expect(code).not.toMatch(/\bunknown\b/);
        expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
        expect(code).not.toMatch(/\bfa-(regular|brands|light|thin|duotone|sharp)\b/);
    });
});
