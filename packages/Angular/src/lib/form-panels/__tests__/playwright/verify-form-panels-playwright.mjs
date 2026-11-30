#!/usr/bin/env node
/**
 * Standalone Headless Playwright Chromium Verification Harness for
 * `@mj-biz-apps/orders-ng` Migrated Read-Only Overview & Header Form Panels:
 *   - Organization form: OrdersOrganizationHeaderPanel + OrganizationOrdersOverviewPanel
 *   - Person form: OrdersPersonHeaderPanel + PersonOrdersOverviewPanel
 *   - Document forms: MJODocHeroComponent + MJOOverviewCardsComponent across
 *     PaymentOverviewPanel, SubscriptionOverviewPanel, PriceListOverviewPanel,
 *     PromotionOverviewPanel, StoredValueOverviewPanel, ChargeTypeOverviewPanel,
 *     SalesAuthorityOverviewPanel
 *
 * Supports `--mode before|after` and `--dist-dir <path>` so the exact same harness
 * renders both the base (`origin/next`) build and the migrated (`HEAD`) build for
 * visual before/after screenshot regression and zero-layout-drift verification.
 */
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import { createRequire } from 'node:module';
import { dirname, extname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(__dirname, '../../../../../../../');
const DEFAULT_DIST_DIR = join(REPO_ROOT, 'packages', 'Angular', 'dist');
const DEFAULT_OUT_DIR = join(__dirname, 'screenshots');

function parseArgs(argv) {
    const opts = {
        mode: 'after',
        distDir: DEFAULT_DIST_DIR,
        outDir: DEFAULT_OUT_DIR,
        compareReport: null,
        reportPath: null,
    };
    for (let i = 0; i < argv.length; i++) {
        const arg = argv[i];
        if (arg === '--mode' && argv[i + 1]) {
            opts.mode = argv[++i];
        } else if (arg === '--dist-dir' && argv[i + 1]) {
            opts.distDir = resolve(argv[++i]);
        } else if (arg === '--out-dir' && argv[i + 1]) {
            opts.outDir = resolve(argv[++i]);
        } else if (arg === '--compare' && argv[i + 1]) {
            opts.compareReport = resolve(argv[++i]);
        } else if (arg === '--report-out' && argv[i + 1]) {
            opts.reportPath = resolve(argv[++i]);
        }
    }
    if (opts.mode !== 'before' && opts.mode !== 'after') {
        throw new Error(`Invalid --mode '${opts.mode}'; expected 'before' or 'after'.`);
    }
    return opts;
}

function searchRoots() {
    return [
        REPO_ROOT,
        resolve(REPO_ROOT, '..'),
        resolve(REPO_ROOT, '../..'),
        resolve(REPO_ROOT, '../../..'),
    ];
}

function resolvePackageDir(pkgName) {
    const req = createRequire(import.meta.url);
    try {
        return dirname(req.resolve(`${pkgName}/package.json`));
    } catch {
        // Fallback across joined workspace / pnpm store
    }
    const parts = pkgName.split('/');
    for (const root of searchRoots()) {
        const direct = join(root, 'node_modules', ...parts);
        if (existsSync(join(direct, 'package.json'))) return direct;
        const pnpmDir = join(root, 'node_modules', '.pnpm');
        if (existsSync(pnpmDir)) {
            const prefix = `${pkgName.replace('/', '+')}@`;
            for (const entry of readdirSync(pnpmDir)) {
                if (entry.startsWith(prefix)) {
                    const candidate = join(pnpmDir, entry, 'node_modules', ...parts);
                    if (existsSync(join(candidate, 'package.json'))) return candidate;
                }
            }
        }
    }
    if (pkgName === '@memberjunction/ui-primitives-core') {
        for (const root of searchRoots()) {
            const direct = join(root, 'MJ', 'packages', 'UI', 'primitives-core');
            if (existsSync(join(direct, 'package.json'))) return direct;
        }
    }
    throw new Error(`[verify-form-panels-playwright] Unable to resolve package '${pkgName}'.`);
}

function resolvePlaywright() {
    const req = createRequire(import.meta.url);
    for (const pkgName of ['playwright', '@playwright/test', 'playwright-core']) {
        try {
            const dir = resolvePackageDir(pkgName);
            const mod = req(dir);
            if (mod?.chromium) return mod;
        } catch {
            // Try next candidate
        }
    }
    throw new Error('[verify-form-panels-playwright] Unable to resolve Playwright.');
}

function loadPackageFromDir(pkgName) {
    const dir = resolvePackageDir(pkgName);
    const req = createRequire(join(dir, 'package.json'));
    return req(dir);
}

async function resolveLinkerPlugin() {
    const dir = resolvePackageDir('@angular/compiler-cli');
    const linkerUrl = new URL(`file://${join(dir, 'bundles/linker/babel/index.js')}`).href;
    const mod = await import(linkerUrl);
    return mod.default ?? mod.createEs2015LinkerPlugin;
}

function buildEntrySource(distDir) {
    const publicApiJs = join(distDir, 'public-api.js');
    const partyHeadersJs = join(distDir, 'lib', 'form-panels', 'party-headers.module.js');
    const documentFormsJs = join(distDir, 'lib', 'form-panels', 'document-forms.module.js');

    return `
import 'zone.js';
import '@angular/compiler';
import { CommonModule } from '@angular/common';
import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    NgModule,
    ViewEncapsulation,
    inject,
} from '@angular/core';
import { BrowserModule, bootstrapApplication } from '@angular/platform-browser';
import { provideNoopAnimations } from '@angular/platform-browser/animations';
import {
    EntityInfo,
    Metadata,
    RunQuery,
    RunView,
    SetProductionStatus,
    UserInfo,
} from '@memberjunction/core';
import { NavigationService } from '@memberjunction/ng-shared';
import {
    LoadBizAppsOrdersClient,
    MJO_ENTITIES,
} from ${JSON.stringify(publicApiJs)};
import { OrdersPartyHeadersModule } from ${JSON.stringify(partyHeadersJs)};
import { OrdersDocumentFormsModule } from ${JSON.stringify(documentFormsJs)};

SetProductionStatus(false);
LoadBizAppsOrdersClient();

const ORG_ID = '22222222-2222-4222-8222-222222222001';
const PERSON_ID = '44444444-4444-4444-8444-444444444001';
const PAYMENT_ID = '55555555-5555-4555-8555-555555555001';
const SUB_ID = '55555555-5555-4555-8555-555555555002';
const PRICELIST_ID = '55555555-5555-4555-8555-555555555003';
const PROMO_ID = '55555555-5555-4555-8555-555555555004';
const STORED_VAL_ID = '55555555-5555-4555-8555-555555555005';
const CHARGE_TYPE_ID = '55555555-5555-4555-8555-555555555006';
const AUTHORITY_ID = '55555555-5555-4555-8555-555555555007';

const user = new UserInfo(undefined, { ID: 'u-orders-1', Name: 'Claire Dubois' });
const orderHeaderEntity = new EntityInfo({
    ID: 'e-oh',
    Name: MJO_ENTITIES.OrderHeader,
    SchemaName: '__mj_BizAppsOrders',
    BaseTable: 'OrderHeader',
    BaseView: 'vwOrderHeaders',
});
Object.defineProperty(orderHeaderEntity, 'GetUserPermisions', {
    value: () => ({ CanRead: true, CanCreate: false, CanUpdate: false, CanDelete: false }),
});

const mockProvider = {
    CurrentUser: user,
    Entities: [orderHeaderEntity],
    EntityByName: (name) => (name === MJO_ENTITIES.OrderHeader ? orderHeaderEntity : undefined),
    GetEntityObject: async () => null,
};

Object.defineProperty(Metadata, 'Provider', {
    configurable: true,
    get: () => mockProvider,
});

const LIFETIME_BY_PARTY = {
    [ORG_ID]: {
        OrderCount: 14,
        OpenCount: 2,
        OverdueCount: 1,
        ActiveSubCount: 3,
        LifetimeValue: 84250,
        FirstOrderDate: '2022-03-14',
        YearsAsCustomer: 4,
    },
    [PERSON_ID]: {
        OrderCount: 5,
        OpenCount: 1,
        OverdueCount: 0,
        ActiveSubCount: 1,
        LifetimeValue: 12450,
        FirstOrderDate: '2024-06-01',
        YearsAsCustomer: 2,
    },
};

const OVERVIEW_BY_PARTY = {
    [ORG_ID]: {
        LifetimeValue: 84250,
        AvgOrderValue: 6017.86,
        RecentOrdersJson: JSON.stringify([
            { ID: 'o-1', OrderNumber: 'ORD-2026-410', OrderDate: '2026-11-18', Status: 'Confirmed', FulfillmentStatus: 'Fulfilled', IsOverdue: false, TotalGross: 18400, AmountPaid: 18400, Balance: 0 },
            { ID: 'o-2', OrderNumber: 'ORD-2026-418', OrderDate: '2026-11-24', Status: 'Confirmed', FulfillmentStatus: 'Pending', IsOverdue: true, TotalGross: 9600, AmountPaid: 3200, Balance: 6400 },
            { ID: 'o-3', OrderNumber: 'ORD-2026-421', OrderDate: '2026-11-28', Status: 'Quoted', FulfillmentStatus: 'NotApplicable', IsOverdue: false, TotalGross: 4800, AmountPaid: 0, Balance: 4800 },
        ]),
        ActiveSubscriptionsJson: JSON.stringify([
            { ID: 's-1', SubscriptionNumber: 'SUB-2026-0842', Product: 'Federation Enterprise Membership', SubscriptionType: 'Annual Enterprise', Status: 'Active', StartDate: '2026-01-01', EndDate: '2026-12-31', AutoRenew: true },
            { ID: 's-2', SubscriptionNumber: 'SUB-2026-0911', Product: 'Cold-Chain Telemetry Pro', SubscriptionType: 'Annual Add-On', Status: 'Active', StartDate: '2026-03-01', EndDate: '2027-02-28', AutoRenew: true },
        ]),
        MonthlyTrajectoryJson: JSON.stringify([
            { MonthShort: 'Jun', Amount: 9400 },
            { MonthShort: 'Jul', Amount: 12200 },
            { MonthShort: 'Aug', Amount: 10800 },
            { MonthShort: 'Sep', Amount: 15600 },
            { MonthShort: 'Oct', Amount: 14800 },
            { MonthShort: 'Nov', Amount: 21450 },
        ]),
    },
    [PERSON_ID]: {
        LifetimeValue: 12450,
        AvgOrderValue: 2490,
        RecentOrdersJson: JSON.stringify([
            { ID: 'o-10', OrderNumber: 'ORD-2026-399', OrderDate: '2026-11-10', Status: 'Confirmed', FulfillmentStatus: 'Fulfilled', IsOverdue: false, TotalGross: 4200, AmountPaid: 4200, Balance: 0 },
            { ID: 'o-11', OrderNumber: 'ORD-2026-415', OrderDate: '2026-11-25', Status: 'Confirmed', FulfillmentStatus: 'Pending', IsOverdue: false, TotalGross: 1850, AmountPaid: 0, Balance: 1850 },
        ]),
        ActiveSubscriptionsJson: JSON.stringify([
            { ID: 's-10', SubscriptionNumber: 'SUB-2026-0412', Product: 'Individual Affineur Guild', SubscriptionType: 'Annual Member', Status: 'Active', StartDate: '2026-06-01', EndDate: '2027-05-31', AutoRenew: true },
        ]),
        MonthlyTrajectoryJson: JSON.stringify([
            { MonthShort: 'Jun', Amount: 1200 },
            { MonthShort: 'Jul', Amount: 0 },
            { MonthShort: 'Aug', Amount: 3200 },
            { MonthShort: 'Sep', Amount: 2000 },
            { MonthShort: 'Oct', Amount: 0 },
            { MonthShort: 'Nov', Amount: 6050 },
        ]),
    },
};

RunQuery.prototype.RunQuery = async function (params) {
    const partyId = params?.Parameters?.PartyID;
    if (params?.QueryName === 'Party Order Lifetime') {
        const row = LIFETIME_BY_PARTY[partyId];
        return { Success: true, Results: row ? [row] : [], ErrorMessage: '' };
    }
    if (params?.QueryName === 'Party Orders Overview') {
        const row = OVERVIEW_BY_PARTY[partyId];
        return { Success: true, Results: row ? [row] : [], ErrorMessage: '' };
    }
    return { Success: true, Results: [], ErrorMessage: '' };
};

function resolveViewResult(params) {
    const entity = params?.EntityName || '';
    const filter = String(params?.ExtraFilter || '');
    if (entity === MJO_ENTITIES.PaymentLine) {
        return {
            Success: true,
            Results: [
                { OrderHeader: 'ORD-2026-410', Amount: 12400 },
                { OrderHeader: 'ORD-2026-418', Amount: 6000 },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.SubscriptionTerm) {
        return {
            Success: true,
            Results: [
                { TermNumber: 2, StartDate: '2026-01-01', EndDate: '2026-12-31', Amount: 18000, Status: 'Active', IsProrated: false },
            ],
            RowCount: 1,
            TotalRowCount: 1,
        };
    }
    if (entity === MJO_ENTITIES.EntitlementGrant) {
        return {
            Success: true,
            Results: [
                { Status: 'Active', BeneficiaryPerson: 'Claire Dubois', ValidTo: '2026-12-31T23:59:59Z' },
                { Status: 'Expired', BeneficiaryPerson: 'Henri Beaumont', ValidTo: '2025-12-31T23:59:59Z' },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.SubscriptionEvent) {
        return {
            Success: true,
            Results: [
                { EventType: 'TermRenewed', OccurredAt: '2026-01-01T00:05:00Z' },
                { EventType: 'EntitlementGranted', OccurredAt: '2026-01-01T00:05:02Z' },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.ProductPrice) {
        return {
            Success: true,
            Results: [
                { Product: 'Aged Gruyere Crate', PricingModel: 'Unit', Amount: 480, Status: 'Active' },
                { Product: 'Cold-Chain Sampler', PricingModel: 'Tiered', Amount: 320, Status: 'Active' },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.PriceListAssignment) {
        return {
            Success: true,
            Results: [
                { Organization: 'Alpine Dairy Cooperative', Person: null, Priority: 10, Status: 'Active' },
                { Organization: null, Person: 'Claire Dubois', Priority: 20, Status: 'Active' },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.PromotionCode) {
        return {
            Success: true,
            Results: [
                { Code: 'CHEESE2026', Status: 'Active', MaxRedemptions: 250 },
                { Code: 'WINTERVIP', Status: 'Active', MaxRedemptions: null },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.PromotionTarget) {
        return {
            Success: true,
            Results: [
                { Product: null, ProductCategory: 'Exhibition Crates', IncludeDescendants: true },
                { Product: 'Federation Certification Starter Kit', ProductCategory: null, IncludeDescendants: false },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    if (entity === MJO_ENTITIES.OrderAdjustment) {
        return { Success: true, Results: [], RowCount: 0, TotalRowCount: filter.includes(PROMO_ID) ? 42 : 7 };
    }
    if (entity === MJO_ENTITIES.OrderCharge) {
        return { Success: true, Results: [], RowCount: 0, TotalRowCount: 19 };
    }
    if (entity === MJO_ENTITIES.StoredValueTransaction) {
        return {
            Success: true,
            Results: [
                { TransactionType: 'Credit', Amount: 500, BalanceAfter: 500, OccurredAt: '2026-10-01T12:00:00Z' },
                { TransactionType: 'Redemption', Amount: -150, BalanceAfter: 350, OccurredAt: '2026-11-12T15:30:00Z' },
            ],
            RowCount: 2,
            TotalRowCount: 2,
        };
    }
    return { Success: true, Results: [], RowCount: 0, TotalRowCount: 0 };
}

RunView.prototype.RunView = async function (params) {
    return resolveViewResult(params);
};

RunView.prototype.RunViews = async function (paramsList) {
    return paramsList.map((params) => resolveViewResult(params));
};

function makeFormHost(onDetectChanges) {
    return {
        ProviderToUse: mockProvider,
        RunQueryToUse: mockProvider,
        EditMode: false,
        IsSectionExpanded: () => true,
        RegisterSection: () => undefined,
        GetSectionRowCount: () => 0,
        SetSectionRowCount: () => undefined,
        OnFormNavigate: () => undefined,
        BuildRelationshipViewParamsForJoinFields: () => ({ EntityName: MJO_ENTITIES.OrderHeader }),
        NewRecordValuesForJoinFields: () => ({}),
        cdr: {
            detectChanges: () => onDetectChanges(),
            markForCheck: () => onDetectChanges(),
        },
    };
}

@Component({
    standalone: false,
    selector: 'mjo-form-panels-harness-app',
    template: \`
        <main class="fp-harness">
            <header class="fp-harness__bar">
                <div class="fp-harness__title">
                    <h1>BizApps Orders Form Panels Visual Harness</h1>
                    <span class="fp-harness__sub">Organization, Person &amp; Document Form Overviews / Headers</span>
                </div>
                <nav class="fp-harness__tabs" aria-label="Form view switcher">
                    <button type="button" class="fp-tab" [class.is-active]="ActiveView === 'organization'" (click)="SetView('organization')">Organization Form</button>
                    <button type="button" class="fp-tab" [class.is-active]="ActiveView === 'person'" (click)="SetView('person')">Person Form</button>
                    <button type="button" class="fp-tab" [class.is-active]="ActiveView === 'documents'" (click)="SetView('documents')">Document Forms</button>
                </nav>
            </header>

            @if (ActiveView === 'organization') {
                <section class="fp-form-sheet" data-view="organization">
                    <mjo-organization-header-panel
                        [Record]="OrgRecord"
                        [FormComponent]="FormHost"
                        [FormContext]="FormContext">
                    </mjo-organization-header-panel>
                    <mjo-organization-orders-overview-panel
                        [Record]="OrgRecord"
                        [FormComponent]="FormHost"
                        [FormContext]="FormContext">
                    </mjo-organization-orders-overview-panel>
                </section>
            }

            @if (ActiveView === 'person') {
                <section class="fp-form-sheet" data-view="person">
                    <mjo-person-header-panel
                        [Record]="PersonRecord"
                        [FormComponent]="FormHost"
                        [FormContext]="FormContext">
                    </mjo-person-header-panel>
                    <mjo-person-orders-overview-panel
                        [Record]="PersonRecord"
                        [FormComponent]="FormHost"
                        [FormContext]="FormContext">
                    </mjo-person-orders-overview-panel>
                </section>
            }

            @if (ActiveView === 'documents') {
                <section class="fp-form-sheet fp-form-sheet--stack" data-view="documents">
                    <div class="fp-doc-block" data-panel="doc-hero-and-payment">
                        <mjo-doc-hero
                            Title="PMT-2026-0842"
                            Icon="fa-solid fa-receipt"
                            [Chips]="PaymentHeroChips"
                            [Meta]="PaymentHeroMeta"
                            [Stats]="PaymentHeroStats">
                        </mjo-doc-hero>
                        <mjo-payment-overview-panel
                            [Record]="PaymentRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-payment-overview-panel>
                    </div>

                    <div class="fp-doc-block" data-panel="subscription">
                        <mjo-doc-hero
                            Title="SUB-2026-0842"
                            Icon="fa-solid fa-rotate"
                            [Chips]="SubHeroChips"
                            [Stats]="SubHeroStats">
                        </mjo-doc-hero>
                        <mjo-subscription-overview-panel
                            [Record]="SubRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-subscription-overview-panel>
                    </div>

                    <div class="fp-doc-block" data-panel="price-list">
                        <mjo-price-list-overview-panel
                            [Record]="PriceListRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-price-list-overview-panel>
                    </div>

                    <div class="fp-doc-block" data-panel="promotion">
                        <mjo-promotion-overview-panel
                            [Record]="PromotionRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-promotion-overview-panel>
                    </div>

                    <div class="fp-doc-block" data-panel="stored-value-and-commercial">
                        <mjo-stored-value-overview-panel
                            [Record]="StoredValueRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-stored-value-overview-panel>
                        <mjo-charge-type-overview-panel
                            [Record]="ChargeTypeRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-charge-type-overview-panel>
                        <mjo-sales-authority-overview-panel
                            [Record]="AuthorityRecord"
                            [FormComponent]="FormHost"
                            [FormContext]="FormContext">
                        </mjo-sales-authority-overview-panel>
                    </div>
                </section>
            }
        </main>
    \`,
    styles: [\`
        body {
            margin: 0;
            background: var(--mj-bg-canvas);
            color: var(--mj-text-primary);
            font-family: var(--mj-font-sans, system-ui, -apple-system, sans-serif);
        }
        .fp-harness {
            max-width: 1280px;
            margin: 0 auto;
            padding: var(--mj-space-5);
            box-sizing: border-box;
        }
        .fp-harness__bar {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-4);
            flex-wrap: wrap;
            margin-bottom: var(--mj-space-4);
            padding-bottom: var(--mj-space-3);
            border-bottom: 1px solid var(--mj-border-default);
        }
        .fp-harness__title h1 {
            margin: 0;
            font-size: var(--mj-text-lg);
            font-weight: var(--mj-font-bold);
        }
        .fp-harness__sub {
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }
        .fp-harness__tabs {
            display: inline-flex;
            gap: var(--mj-space-2);
        }
        .fp-tab {
            padding: var(--mj-space-1-5) var(--mj-space-3);
            border-radius: var(--mj-radius-md);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-secondary);
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-semibold);
            cursor: pointer;
        }
        .fp-tab.is-active {
            background: var(--mj-brand-primary);
            color: var(--mj-text-inverse);
            border-color: var(--mj-brand-primary);
        }
        .fp-form-sheet {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-4);
            min-width: 0;
        }
        .fp-form-sheet--stack {
            gap: var(--mj-space-5);
        }
        .fp-doc-block {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-3);
            min-width: 0;
        }
    \`],
})
class FormPanelsHarnessAppComponent {
    private readonly cdr = inject(ChangeDetectorRef);
    public ActiveView = 'organization';
    public FormHost = makeFormHost(() => {
        try {
            this.cdr.markForCheck();
        } catch {
            // View destroyed
        }
    });
    public FormContext = { sectionFilter: '', showEmptyFields: true };

    public OrgRecord = {
        ID: ORG_ID,
        IsSaved: true,
        Name: 'Alpine Dairy Cooperative',
        LegalName: 'Alpine Dairy Cooperative Inc.',
        Status: 'Active',
        PrimaryEmail: 'billing@alpinedairy.coop',
        Email: 'billing@alpinedairy.coop',
        Website: 'https://alpinedairy.coop',
        LogoURL: null,
        Parent: 'International Cheese Federation',
        ParentID: null,
        City: 'Madison',
        StateProvince: 'WI',
        Country: 'US',
        RunViewProviderToUse: mockProvider,
    };

    public PersonRecord = {
        ID: PERSON_ID,
        IsSaved: true,
        DisplayName: 'Claire Dubois',
        FirstName: 'Claire',
        LastName: 'Dubois',
        PreferredName: null,
        Status: 'Active',
        PrimaryJobFunction: 'Chief Affineur',
        SeniorityLevel: 'Director',
        CurrentOrganizationName: 'Alpine Dairy Cooperative',
        CurrentOrganizationID: ORG_ID,
        PrimaryEmail: 'claire.dubois@alpinedairy.coop',
        Email: 'claire.dubois@alpinedairy.coop',
        PhotoURL: null,
        City: 'Madison',
        StateProvince: 'WI',
        Country: 'US',
        RunViewProviderToUse: mockProvider,
    };

    public PaymentHeroChips = [
        { Text: 'Posted', Kind: 'ok' },
        { Text: 'ACH Transfer', Kind: 'info' },
    ];
    public PaymentHeroMeta = [
        { Label: 'Payer', Value: 'Alpine Dairy Cooperative' },
        { Label: 'Receiving Company', Value: 'International Cheese Federation' },
    ];
    public PaymentHeroStats = [
        { Label: 'Amount', Value: '$18,400.00', Sub: 'USD' },
        { Label: 'Applied', Value: '$18,400.00', Sub: '2 orders' },
        { Label: 'Unapplied', Value: '$0.00' },
        { Label: 'Date', Value: '2026-11-18' },
    ];

    public SubHeroChips = [
        { Text: 'Active', Kind: 'ok' },
        { Text: 'Auto-Renew', Kind: 'info' },
    ];
    public SubHeroStats = [
        { Label: 'Term', Value: '#2', Sub: 'Annual' },
        { Label: 'Amount', Value: '$18,000.00' },
        { Label: 'Holder', Value: 'Alpine Dairy Cooperative' },
        { Label: 'Renewal', Value: '2026-12-31' },
    ];

    public PaymentRecord = {
        ID: PAYMENT_ID,
        IsSaved: true,
        PaymentType: 'ACH Transfer',
        BillToOrganization: 'Alpine Dairy Cooperative',
        BillToPerson: null,
        ReceivingCompany: 'International Cheese Federation',
        PaymentDate: '2026-11-18',
        PaymentProvider: 'Stripe ACH',
        Status: 'Posted',
    };

    public SubRecord = {
        ID: SUB_ID,
        IsSaved: true,
        HolderOrganization: 'Alpine Dairy Cooperative',
        BeneficiaryPerson: 'Claire Dubois',
        Product: 'Federation Enterprise Membership',
        StartDate: '2025-01-01',
        EndDate: '2026-12-31',
        AutoRenew: true,
        Status: 'Active',
    };

    public PriceListRecord = {
        ID: PRICELIST_ID,
        IsSaved: true,
        EffectiveFrom: '2026-01-01',
        EffectiveTo: '2026-12-31',
        Status: 'Active',
    };

    public PromotionRecord = {
        ID: PROMO_ID,
        IsSaved: true,
        Value: 15,
        PromotionType: 'Percent',
        AppliesAt: 'OrderLine',
        MinimumOrderAmount: 1000,
        MinimumQuantity: 2,
        AllowsStacking: false,
        EffectiveFrom: '2026-10-01T00:00:00Z',
        EffectiveTo: '2026-12-31T23:59:59Z',
        MaxRedemptions: 500,
        MaxRedemptionsPerCustomer: 3,
    };

    public StoredValueRecord = {
        ID: STORED_VAL_ID,
        IsSaved: true,
        IssuingCompany: 'International Cheese Federation',
        BeneficiaryPerson: 'Claire Dubois',
        BeneficiaryOrganization: null,
        ExpiresAt: '2027-12-31',
        Status: 'Active',
    };

    public ChargeTypeRecord = {
        ID: CHARGE_TYPE_ID,
        IsSaved: true,
        Category: 'Cold-Chain Freight',
        Basis: 'FlatPerOrder',
        AllowsOverride: true,
        Sequence: 10,
        Description: 'Insulated cold-chain shipping surcharge for temperature-sensitive lots.',
    };

    public AuthorityRecord = {
        ID: AUTHORITY_ID,
        IsSaved: true,
        MaxDiscountPct: 0.25,
        MaxOrderValue: 50000,
        AllowedPaymentTermsTypeIDs: null,
        AllowedProductCategoryIDs: 'cat-1,cat-2',
        IsActive: true,
    };

    public SetView(view) {
        this.ActiveView = view;
        this.cdr.markForCheck();
    }
}

@NgModule({
    declarations: [FormPanelsHarnessAppComponent],
    imports: [
        BrowserModule,
        CommonModule,
        OrdersPartyHeadersModule,
        OrdersDocumentFormsModule,
    ],
    bootstrap: [FormPanelsHarnessAppComponent],
})
class FormPanelsHarnessModule {}

import { platformBrowserDynamic } from '@angular/platform-browser-dynamic';
platformBrowserDynamic()
    .bootstrapModule(FormPanelsHarnessModule, { providers: [provideNoopAnimations(), { provide: NavigationService, useValue: { OpenEntityRecord: () => undefined, OpenNavItemByName: async () => true } }] })
    .catch((err) => {
        console.error(err);
        window.__HARNESS_BOOT_ERROR__ = String(err);
    });
`;
}

async function compileHarnessBundle(distDir) {
    const esbuild = loadPackageFromDir('esbuild');
    const babel = loadPackageFromDir('@babel/core');
    const linkerPlugin = await resolveLinkerPlugin();

    const angularLinkerPlugin = {
        name: 'angular-linker',
        setup(build) {
            build.onLoad({ filter: /[\\/](@angular|@memberjunction|@mj-biz-apps)[\\/].*\.[cm]?js$/ }, async (args) => {
                const source = readFileSync(args.path, 'utf8');
                if (!source.includes('ngDeclare')) return null;
                const result = await babel.transformAsync(source, {
                    filename: args.path,
                    configFile: false,
                    babelrc: false,
                    compact: false,
                    plugins: [linkerPlugin],
                });
                return result?.code ? { contents: result.code, loader: 'js' } : null;
            });
        },
    };

    const workspaceAliasPlugin = {
        name: 'orders-worktree-resolver',
        setup(build) {
            build.onResolve({ filter: /^@mj-biz-apps\/orders-entities$/ }, () => ({
                path: join(REPO_ROOT, 'packages', 'Entities', 'dist', 'index.js'),
            }));
        },
    };

    const result = await esbuild.build({
        stdin: {
            contents: buildEntrySource(distDir),
            resolveDir: REPO_ROOT,
            sourcefile: 'form-panels-harness-entry.ts',
            loader: 'ts',
        },
        bundle: true,
        write: false,
        format: 'esm',
        platform: 'browser',
        target: 'es2022',
        nodePaths: [
            join(REPO_ROOT, 'node_modules'),
            join(REPO_ROOT, '..', '..', 'node_modules'),
            join(REPO_ROOT, 'packages', 'Angular', 'node_modules'),
            join(REPO_ROOT, '..', '..', 'bizapps-orders', 'packages', 'Angular', 'node_modules'),
        ],
        plugins: [workspaceAliasPlugin, angularLinkerPlugin],
        logOverride: { 'empty-import-meta': 'silent' },
    });

    return result.outputFiles[0].text;
}

function contentTypeFor(filePath) {
    switch (extname(filePath).toLowerCase()) {
        case '.css':
            return 'text/css; charset=utf-8';
        case '.woff2':
            return 'font/woff2';
        case '.woff':
            return 'font/woff';
        case '.ttf':
            return 'font/ttf';
        case '.svg':
            return 'image/svg+xml';
        default:
            return 'application/octet-stream';
    }
}

async function startServer(distDir) {
    const bundleJs = await compileHarnessBundle(distDir);
    const faDir = resolvePackageDir('@fortawesome/fontawesome-free');
    const primitivesDir = resolvePackageDir('@memberjunction/ui-primitives-core');
    const ordersKitCss = join(distDir, 'lib', 'styles', 'orders-kit.css');

    const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>BizApps Orders Form Panels Harness</title>
  <link rel="stylesheet" href="/vendor/fontawesome/css/all.min.css" />
  <link rel="stylesheet" href="/vendor/mj-primitives/tokens.css" />
  <link rel="stylesheet" href="/vendor/mj-primitives/primitives.css" />
  <link rel="stylesheet" href="/vendor/orders-kit.css" />
</head>
<body>
  <mjo-form-panels-harness-app></mjo-form-panels-harness-app>
  <script type="module" src="/app.js"></script>
</body>
</html>`;

    const server = http.createServer((req, res) => {
        const reqPath = (req.url || '/').split('?')[0];
        if (reqPath === '/' || reqPath === '/index.html') {
            res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
            res.end(html);
            return;
        }
        if (reqPath === '/app.js') {
            res.writeHead(200, { 'content-type': 'application/javascript; charset=utf-8' });
            res.end(bundleJs);
            return;
        }
        if (reqPath === '/vendor/orders-kit.css' && existsSync(ordersKitCss)) {
            res.writeHead(200, { 'content-type': 'text/css; charset=utf-8' });
            res.end(readFileSync(ordersKitCss));
            return;
        }
        if (reqPath.startsWith('/vendor/fontawesome/')) {
            const rel = reqPath.slice('/vendor/fontawesome/'.length);
            const target = resolve(faDir, rel);
            if (target.startsWith(faDir) && existsSync(target)) {
                res.writeHead(200, { 'content-type': contentTypeFor(target) });
                res.end(readFileSync(target));
                return;
            }
        }
        if (reqPath === '/vendor/mj-primitives/tokens.css' || reqPath === '/vendor/mj-primitives/primitives.css') {
            const fileName = reqPath.endsWith('tokens.css') ? 'tokens.css' : 'primitives.css';
            const target = join(primitivesDir, 'styles', fileName);
            if (existsSync(target)) {
                res.writeHead(200, { 'content-type': 'text/css; charset=utf-8' });
                res.end(readFileSync(target));
                return;
            }
        }
        res.writeHead(404);
        res.end('Not found');
    });

    await new Promise((resolveListen) => server.listen(0, '127.0.0.1', resolveListen));
    const addr = server.address();
    return {
        url: `http://127.0.0.1:${addr.port}/`,
        close: () => new Promise((resolveClose) => server.close(resolveClose)),
    };
}

async function measureView(page, viewName) {
    return page.evaluate((view) => {
        const docEl = document.documentElement;
        const bodyText = document.body?.innerText ?? '';
        const isVisible = (el) => {
            const st = window.getComputedStyle(el);
            return st.display !== 'none' && st.visibility !== 'hidden' && st.opacity !== '0';
        };
        const blankIcons = Array.from(document.querySelectorAll('i[class*="fa-"], mj-icon'))
            .filter((ic) => {
                if (!isVisible(ic)) return false;
                const r = ic.getBoundingClientRect();
                const isFa = typeof ic.className === 'string' && ic.className.includes('fa-');
                const bc = window.getComputedStyle(ic, '::before')?.content ?? '';
                return r.width <= 0 || r.height <= 0 || (isFa && (!bc || bc === 'none'));
            })
            .map((ic) => ic.className || ic.tagName);

        const decorativeBorders = Array.from(
            document.querySelectorAll('mj-card, mj-stat-tile, mj-row, .mjo-doc-hero, .mjo-ov-card'),
        )
            .filter((el) => {
                const st = window.getComputedStyle(el);
                const bl = Number.parseFloat(st.borderLeftWidth || '0');
                const ol = Number.parseFloat(st.outlineWidth || '0');
                return bl >= 3 || ol >= 3;
            })
            .map((el) => el.tagName);

        const bespokeLegacySelectors = [
            '.mjo-stat-chip',
            '.mjo-doc-chip',
            '.mjo-doc-stat__label',
            '.mjo-doc-stat__val',
            '.mjo-ov-fact__k',
            '.mjo-ov-fact__v',
            '.mjo-ov-chip',
            '.mjo-ov-row__badge',
        ];
        const bespokeHits = bespokeLegacySelectors.filter((sel) => document.querySelectorAll(sel).length > 0);

        const rootSheet = document.querySelector(`[data-view="${view}"]`);
        const rect = rootSheet ? rootSheet.getBoundingClientRect() : null;

        const panelSelectors = [
            'mjo-organization-header-panel',
            'mjo-organization-orders-overview-panel',
            'mjo-person-header-panel',
            'mjo-person-orders-overview-panel',
            'mjo-doc-hero',
            'mjo-overview-cards',
            'mjo-payment-overview-panel',
            'mjo-subscription-overview-panel',
            'mjo-price-list-overview-panel',
            'mjo-promotion-overview-panel',
            'mjo-stored-value-overview-panel',
            'mjo-charge-type-overview-panel',
            'mjo-sales-authority-overview-panel',
        ];
        const panelBoxes = {};
        for (const sel of panelSelectors) {
            const nodes = Array.from(document.querySelectorAll(sel));
            if (nodes.length > 0) {
                panelBoxes[sel] = nodes.map((n) => {
                    const r = n.getBoundingClientRect();
                    return { width: Math.round(r.width), height: Math.round(r.height) };
                });
            }
        }

        const headerLabels = Array.from(
            document.querySelectorAll(
                'mj-stat-tile .mj-metric-label, mj-stat-tile .mj-stat-tile-label, .mjo-strip__label',
            ),
        ).map((el) => (el.textContent?.trim() ?? '').toUpperCase());

        const cardHeadings = Array.from(
            document.querySelectorAll(
                '.mjo-ov-card__h h3, .mjo-doc-hero__title, mjo-party-orders-overview .mj-card-title, mjo-party-orders-overview h3',
            ),
        ).map((el) => el.textContent?.trim() ?? '');

        return {
            view,
            scrollWidth: docEl.scrollWidth,
            clientWidth: docEl.clientWidth,
            overflow: docEl.scrollWidth > docEl.clientWidth,
            sheetWidth: rect ? Math.round(rect.width) : 0,
            sheetHeight: rect ? Math.round(rect.height) : 0,
            mjSurfaceCount: document.querySelectorAll('mj-surface.mj-surface-bare.mj-surface-frameless').length,
            mjStatTileCount: document.querySelectorAll('mj-stat-tile').length,
            mjMetricCount: document.querySelectorAll('mj-metric').length,
            mjBadgeCount: document.querySelectorAll('mj-badge').length,
            mjRowCount: document.querySelectorAll('mj-row').length,
            mjCardCount: document.querySelectorAll('mj-card').length,
            mjIconCount: document.querySelectorAll('mj-icon').length,
            faIconCount: document.querySelectorAll('i.fa-solid').length,
            blankIcons,
            decorativeBorders,
            bespokeHits,
            hasRawMarkdownLeak: /(?:^|\n)\s*#{2,6}\s+\S|\*\*[^*\n]{2,80}\*\*/.test(bodyText),
            panelBoxes,
            headerLabels,
            cardHeadings,
        };
    }, viewName);
}

function compareReports(beforeReport, afterReport) {
    const diffs = [];
    for (const afterView of afterReport.views) {
        const beforeView = beforeReport.views.find(
            (v) => v.view === afterView.view && v.width === afterView.width,
        );
        if (!beforeView) {
            continue;
        }
        if (Math.abs(afterView.sheetWidth - beforeView.sheetWidth) > 2) {
            diffs.push(`${afterView.view}@${afterView.width}: sheetWidth drifted ${beforeView.sheetWidth} -> ${afterView.sheetWidth}`);
        }
        if (JSON.stringify(afterView.cardHeadings) !== JSON.stringify(beforeView.cardHeadings)) {
            diffs.push(`${afterView.view}@${afterView.width}: cardHeadings changed ${JSON.stringify(beforeView.cardHeadings)} -> ${JSON.stringify(afterView.cardHeadings)}`);
        }
        if (JSON.stringify(afterView.headerLabels) !== JSON.stringify(beforeView.headerLabels)) {
            diffs.push(`${afterView.view}@${afterView.width}: headerLabels changed ${JSON.stringify(beforeView.headerLabels)} -> ${JSON.stringify(afterView.headerLabels)}`);
        }
    }
    return diffs;
}

const opts = parseArgs(process.argv.slice(2));
mkdirSync(opts.outDir, { recursive: true });

const server = await startServer(opts.distDir);
const { chromium } = resolvePlaywright();
const pageErrors = [];
const consoleErrors = [];
const httpErrors = [];

const browser = await chromium.launch({ headless: true, timeout: 30_000 });
try {
    const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
    const page = await context.newPage();
    page.on('pageerror', (err) => pageErrors.push(String(err)));
    page.on('console', (msg) => {
        if (msg.type() === 'error') consoleErrors.push(msg.text());
    });
    page.on('response', (res) => {
        if (res.status() >= 400) httpErrors.push(`${res.status()} ${res.url()}`);
    });

    await page.goto(server.url, { waitUntil: 'networkidle', timeout: 30_000 });
    await page.waitForSelector('mjo-organization-header-panel', { timeout: 15_000 });
    await page.waitForSelector('mjo-organization-orders-overview-panel', { timeout: 15_000 });
    await page.waitForTimeout(400);

    const captureTab = async (tabLabel, viewKey, waitSelector, width, height, shotName) => {
        await page.getByRole('button', { name: tabLabel }).click();
        await page.setViewportSize({ width, height });
        await page.waitForSelector(waitSelector, { timeout: 15_000 });
        await page.waitForTimeout(450);

        const metrics = await measureView(page, viewKey);
        const shotPath = join(opts.outDir, `${shotName}-${opts.mode}.png`);
        const png = await page.screenshot({ fullPage: true, path: shotPath });
        return {
            ...metrics,
            width,
            height,
            screenshotPath: shotPath,
            screenshotBytes: png.length,
            screenshotSha256: createHash('sha256').update(png).digest('hex'),
        };
    };

    const orgWait =
        opts.mode === 'after'
            ? 'mjo-organization-header-panel .mjo-header-figures'
            : 'mjo-organization-header-panel mjo-summary-strip';
    const personWait =
        opts.mode === 'after'
            ? 'mjo-person-header-panel .mjo-header-figures'
            : 'mjo-person-header-panel mjo-summary-strip';

    const views = [
        await captureTab('Organization Form', 'organization', orgWait, 1440, 900, 'organization-form'),
        await captureTab('Person Form', 'person', personWait, 1440, 900, 'person-form'),
        await captureTab('Document Forms', 'documents', 'mjo-sales-authority-overview-panel mjo-overview-cards', 1440, 900, 'document-forms'),
        await captureTab('Document Forms', 'documents', 'mjo-sales-authority-overview-panel mjo-overview-cards', 390, 844, 'document-forms-mobile'),
    ];

    const report = {
        mode: opts.mode,
        distDir: opts.distDir,
        pageErrors,
        consoleErrors,
        httpErrors,
        views,
    };

    if (opts.compareReport) {
        const beforeReport = JSON.parse(readFileSync(opts.compareReport, 'utf8'));
        report.comparisonDiffs = compareReports(beforeReport, report);
    }

    if (opts.reportPath) {
        writeFileSync(opts.reportPath, `${JSON.stringify(report, null, 2)}\n`);
    }

    console.log(JSON.stringify(report, null, 2));

    const afterFailures =
        opts.mode === 'after'
            ? views.some(
                  (v) =>
                      v.mjSurfaceCount === 0 ||
                      v.bespokeHits.length > 0 ||
                      v.decorativeBorders.length > 0 ||
                      (v.view !== 'documents' && v.mjStatTileCount !== 6) ||
                      (v.view === 'documents' && (v.mjMetricCount === 0 || v.mjBadgeCount === 0 || v.mjRowCount === 0)),
              )
            : false;

    const failed =
        pageErrors.length > 0 ||
        consoleErrors.length > 0 ||
        httpErrors.length > 0 ||
        views.some((v) => v.overflow || v.blankIcons.length > 0 || v.hasRawMarkdownLeak || v.sheetHeight === 0) ||
        afterFailures ||
        (report.comparisonDiffs && report.comparisonDiffs.length > 0);

    if (failed) {
        process.exitCode = 1;
    }
} finally {
    await browser.close();
    await server.close();
}
