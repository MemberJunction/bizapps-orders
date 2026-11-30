// @vitest-environment jsdom
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { CommonModule } from '@angular/common';
import { CUSTOM_ELEMENTS_SCHEMA, provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormPanel, type FormPanelRegistrationMetadata } from '@memberjunction/ng-base-forms';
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
import { MJO_ENTITIES } from '../data/entity-names';
import type { OverviewBatchSpec } from './overview-load';

const mocks = vi.hoisted(() => ({
    rows: new Map<string, object[]>(),
    counts: new Map<string, number>(),
}));

vi.mock('./overview-load', async (importOriginal) => {
    const actual = await importOriginal<typeof import('./overview-load')>();
    return {
        ...actual,
        LoadOverviewRows: vi.fn(async (_p: object, entity: string) => mocks.rows.get(entity) ?? []),
        CountOverviewRows: vi.fn(async (_p: object, entity: string) => mocks.counts.get(entity) ?? 0),
        LoadOverviewBatch: vi.fn(
            async (_p: object, specs: ReadonlyArray<OverviewBatchSpec<object[] | number>>) =>
                specs.map((s) =>
                    s.Params.ResultType === 'count_only'
                        ? (mocks.counts.get(s.Params.EntityName ?? '') ?? 0)
                        : (mocks.rows.get(s.Params.EntityName ?? '') ?? []),
                ),
        ),
    };
});

import {
    PaymentOverviewPanel,
    PaymentProviderOverviewPanel,
    PaymentTypeOverviewPanel,
    StoredValueOverviewPanel,
    SubscriptionOverviewPanel,
    SubscriptionTermOverviewPanel,
} from './document-overviews.panels';
import { MJOOverviewCardsComponent } from './overview-cards.component';

const FORM_PANELS_DIR = import.meta.dirname;
const RECORD_ID = '55555555-5555-4555-8555-555555555001';

interface MockFormHost {
    ProviderToUse: object;
    cdr: { detectChanges: ReturnType<typeof vi.fn> };
}

function stripComments(source: string): string {
    return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
}

function makeFormHost(): MockFormHost {
    return {
        ProviderToUse: {},
        cdr: { detectChanges: vi.fn() },
    };
}

function configurePanelsModule(): void {
    TestBed.configureTestingModule({
        declarations: [
            MJOOverviewCardsComponent,
            PaymentOverviewPanel,
            SubscriptionOverviewPanel,
            SubscriptionTermOverviewPanel,
            StoredValueOverviewPanel,
            PaymentProviderOverviewPanel,
            PaymentTypeOverviewPanel,
        ],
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
        schemas: [CUSTOM_ELEMENTS_SCHEMA],
    });
}

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

beforeEach(() => {
    mocks.rows.clear();
    mocks.counts.clear();
});

afterEach(() => {
    TestBed.resetTestingModule();
});

describe('document-overviews.panels (ui-primitives-core migration)', () => {
    it('renders PaymentOverviewPanel with bare mj-surface, mj-card, mj-metric, and applied orders table', async () => {
        mocks.rows.set(MJO_ENTITIES.PaymentLine, [
            { OrderHeader: 'ORD-2026-410', Amount: 18400 },
            { OrderHeader: 'ORD-2026-419', Amount: 2000 },
        ]);
        configurePanelsModule();

        const formHost = makeFormHost();
        const fixture = TestBed.createComponent(PaymentOverviewPanel);
        fixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            PaymentType: 'ACH Transfer',
            BillToOrganization: 'Alpine Dairy Cooperative',
            BillToPerson: null,
            ReceivingCompany: 'International Cheese Federation',
            PaymentDate: '2026-10-12',
            PaymentProvider: 'Stripe Treasury',
            Status: 'Captured',
        });
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface')?.classList.contains('mj-surface-bare')).toBe(true);
        expect(el.querySelector('mj-collapsible-panel')).not.toBeNull();
        expect(Array.from(el.querySelectorAll('mj-card header h3')).map((h) => h.textContent?.trim())).toEqual([
            'Applied to',
            'Receipt',
            'Why header ≠ application',
        ]);
        const labels = Array.from(el.querySelectorAll('mj-metric .mj-metric-label')).map((l) => l.textContent?.trim());
        expect(labels).toEqual(['Type', 'Payer', 'Company', 'Date', 'Provider', 'Status']);
        expect(el.querySelector('table.mjo-ov-table tbody tr td')?.textContent?.trim()).toBe('ORD-2026-410');
    });

    it('renders SubscriptionOverviewPanel across active terms, grants (mj-badge), and events (mj-row)', async () => {
        mocks.rows.set(MJO_ENTITIES.SubscriptionTerm, [
            { TermNumber: 2, StartDate: '2026-01-01', EndDate: '2026-12-31', Amount: 4800, Status: 'Active', IsProrated: false },
        ]);
        mocks.rows.set(MJO_ENTITIES.EntitlementGrant, [
            { Status: 'Active', BeneficiaryPerson: 'Claire Dubois', ValidTo: '2026-12-31T23:59:59Z' },
        ]);
        mocks.rows.set(MJO_ENTITIES.SubscriptionEvent, [
            { EventType: 'Renewed', OccurredAt: '2026-01-01T09:00:00Z' },
        ]);
        configurePanelsModule();

        const formHost = makeFormHost();
        const fixture = TestBed.createComponent(SubscriptionOverviewPanel);
        fixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            HolderOrganization: 'Alpine Dairy Cooperative',
            BeneficiaryPerson: 'Claire Dubois',
            Product: 'Federation Enterprise Membership',
            StartDate: '2026-01-01',
            EndDate: '2026-12-31',
            AutoRenew: true,
            Status: 'Active',
        });
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.mj-surface-frameless')).not.toBeNull();
        expect(el.querySelectorAll('mj-card')).toHaveLength(4);
        expect(el.querySelectorAll('mj-row.mjo-ov-row')).toHaveLength(2);
        expect(el.querySelector('mj-row mj-badge')?.textContent?.trim()).toBe('Active');
    });

    it('renders SubscriptionTermOverviewPanel, StoredValueOverviewPanel, PaymentProviderOverviewPanel, and PaymentTypeOverviewPanel with mj-surface', async () => {
        mocks.rows.set(MJO_ENTITIES.EntitlementGrant, []);
        mocks.rows.set(MJO_ENTITIES.StoredValueTransaction, []);
        mocks.rows.set(MJO_ENTITIES.PaymentHeader, []);
        mocks.counts.set(MJO_ENTITIES.PaymentIntent, 0);
        mocks.counts.set(MJO_ENTITIES.PaymentHeader, 0);
        configurePanelsModule();

        const termForm = makeFormHost();
        const termFixture = TestBed.createComponent(SubscriptionTermOverviewPanel);
        termFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            StartDate: '2026-01-01',
            EndDate: '2026-12-31',
            Amount: 0,
            IsProrated: false,
            RevenueRecognitionType: 'Ratable',
            Subscription: 'SUB-2026-0842',
        });
        termFixture.componentRef.setInput('FormComponent', termForm);
        termFixture.detectChanges();
        await vi.waitFor(() => expect(termForm.cdr.detectChanges).toHaveBeenCalled());
        termFixture.componentRef.changeDetectorRef.markForCheck();
        termFixture.detectChanges();
        expect((termFixture.nativeElement as HTMLElement).querySelector('mj-surface.mj-surface-bare')).not.toBeNull();

        const svForm = makeFormHost();
        const svFixture = TestBed.createComponent(StoredValueOverviewPanel);
        svFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            IssuingCompany: 'International Cheese Federation',
            BeneficiaryPerson: 'Claire Dubois',
            BeneficiaryOrganization: null,
            ExpiresAt: null,
            Status: 'Active',
        });
        svFixture.componentRef.setInput('FormComponent', svForm);
        svFixture.detectChanges();
        await vi.waitFor(() => expect(svForm.cdr.detectChanges).toHaveBeenCalled());
        svFixture.componentRef.changeDetectorRef.markForCheck();
        svFixture.detectChanges();
        expect((svFixture.nativeElement as HTMLElement).querySelector('mj-surface.mj-surface-bare')).not.toBeNull();

        const provForm = makeFormHost();
        const provFixture = TestBed.createComponent(PaymentProviderOverviewPanel);
        provFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            PaymentProviderType: 'Stripe',
            IsLiveMode: false,
            Company: 'International Cheese Federation',
            IsActive: true,
        });
        provFixture.componentRef.setInput('FormComponent', provForm);
        provFixture.detectChanges();
        await vi.waitFor(() => expect(provForm.cdr.detectChanges).toHaveBeenCalled());
        provFixture.componentRef.changeDetectorRef.markForCheck();
        provFixture.detectChanges();
        const provEl = provFixture.nativeElement as HTMLElement;
        expect(provEl.querySelector('mj-surface.mj-surface-bare')).not.toBeNull();
        expect(
            Array.from(provEl.querySelectorAll('mj-metric .mj-metric-value')).some((v) => v.textContent?.trim() === '0'),
        ).toBe(true);

        const typeForm = makeFormHost();
        const typeFixture = TestBed.createComponent(PaymentTypeOverviewPanel);
        typeFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            IsReversal: false,
            RequiresProvider: true,
            RequiresInstrument: true,
            RequiresReference: false,
            BookProcessingFeeInline: true,
            DetailExtensionEntity: null,
            Description: 'Card payment',
        });
        typeFixture.componentRef.setInput('FormComponent', typeForm);
        typeFixture.detectChanges();
        await vi.waitFor(() => expect(typeForm.cdr.detectChanges).toHaveBeenCalled());
        typeFixture.componentRef.changeDetectorRef.markForCheck();
        typeFixture.detectChanges();
        expect((typeFixture.nativeElement as HTMLElement).querySelector('mj-surface.mj-surface-bare')).not.toBeNull();
    });

    it('preserves ClassFactory registrations, slot, sortKey, contributionKey, inclusion, and source hygiene', () => {
        const expected: Array<[object, string, string]> = [
            [PaymentOverviewPanel, 'form-panel:PaymentHeaders:overview', 'MJ_BizApps_Orders: Payment Headers'],
            [SubscriptionOverviewPanel, 'form-panel:Subscriptions:overview', 'MJ_BizApps_Orders: Subscriptions'],
            [SubscriptionTermOverviewPanel, 'form-panel:SubscriptionTerms:overview', 'MJ_BizApps_Orders: Subscription Terms'],
            [StoredValueOverviewPanel, 'form-panel:StoredValueAccounts:overview', 'MJ_BizApps_Orders: Stored Value Accounts'],
            [PaymentProviderOverviewPanel, 'form-panel:PaymentProviders:overview', 'MJ_BizApps_Orders: Payment Providers'],
            [PaymentTypeOverviewPanel, 'form-panel:PaymentTypes:overview', 'MJ_BizApps_Orders: Payment Types'],
        ];
        const regs = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseFormPanel);
        for (const [cls, key, entity] of expected) {
            const reg = regs.find((r) => r.SubClass === cls);
            expect(reg, `Missing registration for ${key}`).toBeDefined();
            expect(reg?.Key).toBe(key);
            const meta = reg?.Metadata as FormPanelRegistrationMetadata | undefined;
            expect(meta?.entity).toBe(entity);
            expect(meta?.slot).toBe('after-fields');
            expect(meta?.sortKey).toBe(200);
            expect(meta?.contributionKey).toBe('overview');
            expect(meta?.inclusion).toBe('Primary');
        }

        const raw = readFileSync(join(FORM_PANELS_DIR, 'document-overviews.panels.ts'), 'utf8');
        const code = stripComments(raw);
        expect(raw).not.toContain('document-hero.css');
        expect(raw).toContain('<mj-surface Level="bare" [Frameless]="true" Padding="none">');
        expect(code).not.toMatch(/:\s*any\b|\bas\s+any\b|<any>/);
        expect(code).not.toMatch(/\bunknown\b/);
        expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
        expect(code).not.toMatch(/\bfa-(regular|brands|light|thin|duotone|sharp)\b/);
    });
});
