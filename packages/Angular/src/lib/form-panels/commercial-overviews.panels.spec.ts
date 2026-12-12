// @vitest-environment jsdom
import '@angular/compiler';
import { existsSync, readFileSync } from 'node:fs';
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
    ChargeTypeOverviewPanel,
    PriceListOverviewPanel,
    PromotionOverviewPanel,
    SalesAuthorityOverviewPanel,
} from './commercial-overviews.panels';
import { MJOOverviewCardsComponent } from './overview-cards.component';

const FORM_PANELS_DIR = import.meta.dirname;
const REPO_ROOT = join(FORM_PANELS_DIR, '..', '..', '..', '..', '..');
const RECORD_ID = '66666666-6666-4666-8666-666666666001';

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

function configureCommercialPanelsModule(): void {
    TestBed.configureTestingModule({
        declarations: [
            MJOOverviewCardsComponent,
            PriceListOverviewPanel,
            PromotionOverviewPanel,
            ChargeTypeOverviewPanel,
            SalesAuthorityOverviewPanel,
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

describe('commercial-overviews.panels (ui-primitives-core migration)', () => {
    it('renders PriceListOverviewPanel with bare mj-surface, mj-card tables, and resolution facts', async () => {
        mocks.rows.set(MJO_ENTITIES.ProductPrice, [
            { Product: 'Federation Enterprise Membership', PricingModel: 'Flat', Amount: 4800, Status: 'Active' },
        ]);
        mocks.rows.set(MJO_ENTITIES.PriceListAssignment, [
            { Organization: 'Alpine Dairy Cooperative', Person: null, Priority: 10, Status: 'Active' },
        ]);
        configureCommercialPanelsModule();

        const formHost = makeFormHost();
        const fixture = TestBed.createComponent(PriceListOverviewPanel);
        fixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            EffectiveFrom: '2026-01-01',
            EffectiveTo: '2026-12-31',
            Status: 'Active',
        });
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface')?.classList.contains('mj-surface-bare')).toBe(true);
        expect(Array.from(el.querySelectorAll('mj-card header h3')).map((h) => h.textContent?.trim())).toEqual([
            'Who sees this list',
            'Sample prices',
            'Resolution reminder',
        ]);
        expect(Array.from(el.querySelectorAll('mj-metric .mj-metric-label')).map((l) => l.textContent?.trim())).toEqual([
            'Validity',
            'Status',
            'Prices',
            'Assignments',
        ]);
    });

    it('renders PromotionOverviewPanel with mj-metric qualifiers, mj-row + mj-badge targets, and codes table', async () => {
        mocks.rows.set(MJO_ENTITIES.PromotionCode, [{ Code: 'CHEESE20', Status: 'Active', MaxRedemptions: 100 }]);
        mocks.rows.set(MJO_ENTITIES.PromotionTarget, [
            { Product: null, ProductCategory: 'Annual Memberships', IncludeDescendants: true },
        ]);
        mocks.counts.set(MJO_ENTITIES.OrderAdjustment, 12);
        configureCommercialPanelsModule();

        const formHost = makeFormHost();
        const fixture = TestBed.createComponent(PromotionOverviewPanel);
        fixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            Value: 20,
            PromotionType: 'Percentage Discount',
            AppliesAt: 'OrderLine',
            MinimumOrderAmount: 250,
            MinimumQuantity: 2,
            AllowsStacking: true,
            EffectiveFrom: '2026-01-01T00:00:00Z',
            EffectiveTo: '2026-12-31T23:59:59Z',
            MaxRedemptions: 500,
            MaxRedemptionsPerCustomer: 2,
        });
        fixture.componentRef.setInput('FormComponent', formHost);
        fixture.detectChanges();
        await vi.waitFor(() => expect(formHost.cdr.detectChanges).toHaveBeenCalled());
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.mj-surface-frameless')).not.toBeNull();
        expect(el.querySelectorAll('mj-card')).toHaveLength(4);
        expect(el.querySelector('mj-row.mjo-ov-row mj-badge')?.textContent?.trim()).toBe('Descendants');
    });

    it('renders ChargeTypeOverviewPanel and SalesAuthorityOverviewPanel including zero boundaries', async () => {
        mocks.counts.set(MJO_ENTITIES.OrderCharge, 0);
        mocks.counts.set(MJO_ENTITIES.OrderAdjustment, 0);
        configureCommercialPanelsModule();

        const ctForm = makeFormHost();
        const ctFixture = TestBed.createComponent(ChargeTypeOverviewPanel);
        ctFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            Category: 'Shipping',
            Basis: 'Fixed',
            AllowsOverride: false,
            Sequence: 10,
            Description: 'Standard cold-chain freight',
        });
        ctFixture.componentRef.setInput('FormComponent', ctForm);
        ctFixture.detectChanges();
        await vi.waitFor(() => expect(ctForm.cdr.detectChanges).toHaveBeenCalled());
        ctFixture.componentRef.changeDetectorRef.markForCheck();
        ctFixture.detectChanges();
        const ctEl = ctFixture.nativeElement as HTMLElement;
        expect(ctEl.querySelector('mj-surface.mj-surface-bare')).not.toBeNull();
        expect(
            Array.from(ctEl.querySelectorAll('mj-metric .mj-metric-value')).some((v) => v.textContent?.trim() === '0'),
        ).toBe(true);

        const saForm = makeFormHost();
        const saFixture = TestBed.createComponent(SalesAuthorityOverviewPanel);
        saFixture.componentRef.setInput('Record', {
            ID: RECORD_ID,
            IsSaved: true,
            MaxDiscountPct: 0.2,
            MaxOrderValue: 25000,
            AllowedPaymentTermsTypeIDs: null,
            AllowedProductCategoryIDs: null,
            IsActive: true,
        });
        saFixture.componentRef.setInput('FormComponent', saForm);
        saFixture.detectChanges();
        await vi.waitFor(() => expect(saForm.cdr.detectChanges).toHaveBeenCalled());
        saFixture.componentRef.changeDetectorRef.markForCheck();
        saFixture.detectChanges();
        const saEl = saFixture.nativeElement as HTMLElement;
        expect(saEl.querySelector('mj-surface.mj-surface-bare')).not.toBeNull();
        expect(
            Array.from(saEl.querySelectorAll('mj-metric .mj-metric-value')).some((v) => v.textContent?.trim() === '20%'),
        ).toBe(true);
    });

    it('preserves ClassFactory registrations, NgModule isolation, dependency hygiene, and CI workflow presence', () => {
        const expected: Array<[object, string, string]> = [
            [PriceListOverviewPanel, 'form-panel:PriceLists:overview', 'MJ_BizApps_Orders: Price Lists'],
            [PromotionOverviewPanel, 'form-panel:Promotions:overview', 'MJ_BizApps_Orders: Promotions'],
            [ChargeTypeOverviewPanel, 'form-panel:ChargeTypes:overview', 'MJ_BizApps_Orders: Charge Types'],
            [SalesAuthorityOverviewPanel, 'form-panel:SalesAuthorities:overview', 'MJ_BizApps_Orders: Sales Authorities'],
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

        const raw = readFileSync(join(FORM_PANELS_DIR, 'commercial-overviews.panels.ts'), 'utf8');
        const code = stripComments(raw);
        expect(raw).not.toContain('document-hero.css');
        expect(raw).toContain('<mj-surface Level="bare" [Frameless]="true" Padding="none">');
        expect(code).not.toMatch(/:\s*any\b|\bas\s+any\b|<any>/);
        expect(code).not.toMatch(/\bunknown\b/);
        expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
        expect(code).not.toMatch(/\bfa-(regular|brands|light|thin|duotone|sharp)\b/);

        // AC-5: No standalone primitive component in NgModule declarations/exports
        for (const modFile of ['document-forms.module.ts', 'party-headers.module.ts']) {
            const modSrc = readFileSync(join(FORM_PANELS_DIR, modFile), 'utf8');
            const panelsArr = modSrc.slice(modSrc.indexOf('const PANELS ='), modSrc.indexOf('@NgModule'));
            const declMatch = modSrc.match(/declarations\s*:\s*\[([^\]]*)\]/)?.[1] ?? '';
            const expMatch = modSrc.match(/exports\s*:\s*\[([^\]]*)\]/)?.[1] ?? '';
            for (const segment of [panelsArr, declMatch, expMatch]) {
                expect(segment).not.toMatch(/\bMJ(Surface|Card|StatTile|Metric|Badge|Row|Icon)/);
            }
        }

        const pkgJson = JSON.parse(readFileSync(join(REPO_ROOT, 'packages', 'Angular', 'package.json'), 'utf8')) as {
            dependencies?: Record<string, string>;
            peerDependencies?: Record<string, string>;
            devDependencies?: Record<string, string>;
        };
        expect(pkgJson.dependencies?.['@memberjunction/ui-primitives-core']).toBeUndefined();
        expect(pkgJson.peerDependencies?.['@memberjunction/ui-primitives-core']).toBe('>=6.3.0-edge.4 <6.4.0');
        expect(pkgJson.devDependencies?.['@memberjunction/ui-primitives-core']).toBe('6.3.0-edge.4');

        // AC-8: PR CI workflows exist under .github/workflows
        expect(existsSync(join(REPO_ROOT, '.github', 'workflows', 'ci.yml'))).toBe(true);
        expect(existsSync(join(REPO_ROOT, '.github', 'workflows', 'build.yml'))).toBe(true);
    });
});
