/**
 * Real Angular Omnibus UX Harness Entry Point.
 *
 * Mounts the ACTUAL compiled Angular components from `packages/Angular/dist/`:
 *   - `BizAppsOrderHeaderFormComponent`
 *   - `BizAppsShippingProviderAccountFormComponent`
 *   - `OrdersShippingQueueWidgetComponent`
 *   - `BizAppsStandingOrderFormComponent`
 *   - `BizAppsShippingSetupComponent`
 *   - `BizAppsShipmentTrackingTimelineComponent`
 *   - `BizAppsProductEditionChainComponent`
 *
 * Driven by `?scenario=<slug>` for Playwright E2E regression tests & real HiDPI PNG capture.
 */
import 'zone.js';
import {
    AfterViewInit,
    ChangeDetectorRef,
    Component,
    Directive,
    EventEmitter,
    Input,
    NgModule,
    NO_ERRORS_SCHEMA,
    OnInit,
    Output,
    ViewChild,
    inject,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { BrowserModule } from '@angular/platform-browser';
import { platformBrowser } from '@angular/platform-browser';

// Real Angular components from @mj-biz-apps/orders-ng
import { BizAppsOrderHeaderFormComponent } from '../../packages/Angular/src/lib/custom/OrderHeader/order-header-form.component';
import { mjBizAppsOrdersOrderHeaderFormComponent } from '../../packages/Angular/src/lib/generated/Entities/mjBizAppsOrdersOrderHeader/mjbizappsordersorderheader.form.component';
import { BizAppsShippingProviderAccountFormComponent } from '../../packages/Angular/src/lib/custom/ShippingProviderAccount/shipping-provider-account-form.component';
import { BizAppsStandingOrderFormComponent } from '../../packages/Angular/src/lib/custom/StandingOrder/standing-order-form.component';
import { OrdersShippingQueueWidgetComponent } from '../../packages/Angular/src/lib/widgets/orders-shipping-queue-widget.component';
import { BizAppsShippingSetupComponent } from '../../packages/Angular/src/lib/panels/shipping-setup.component';
import { BizAppsShipmentTrackingTimelineComponent } from '../../packages/Angular/src/lib/panels/shipment-tracking-timeline.component';
import { BizAppsProductEditionChainComponent } from '../../packages/Angular/src/lib/panels/product-edition-chain.component';

import {
    EDITION_PRICES,
    EDITION_PRODUCTS,
    IDS,
    LOOKUP_LABELS,
    OOTB_SHIPPING_PROVIDERS,
    SHIPPING_PROVIDER_ACCOUNTS,
    TRACKING_TIMELINE_DATA,
    buildFreeOrderRecord,
    installOmnibusRuntime,
    makeEntityRecord,
} from './seed-data';

// ── Minimal MJ Explorer L4 host-chrome wrappers for form-container & field tags ──

@Component({
    standalone: false,
    selector: 'mj-record-form-container',
    template: `
        <div class="mje-form-shell">
            <div class="mje-form-toolbar">
                <div class="mje-form-toolbar-left">
                    <span>{{ Record?.EntityInfo?.DisplayName || 'Record Form' }}</span>
                    @if (FormComponent?.EditMode) {
                        <span class="mjo-oh-chip mjo-oh-chip--free">Editing</span>
                    } @else {
                        <span class="mjo-oh-chip">Read Only</span>
                    }
                </div>
                <div class="mje-form-toolbar-right">
                    <button type="button" class="mje-tbtn">History</button>
                    @if (FormComponent?.EditMode) {
                        <button type="button" class="mje-tbtn mje-tbtn--primary">Save</button>
                    } @else {
                        <button type="button" class="mje-tbtn">Edit</button>
                    }
                </div>
            </div>
            <div style="padding: 16px 20px;">
                <ng-content></ng-content>
            </div>
        </div>
    `,
})
export class HarnessRecordFormContainerComponent {
    @Input() Record: { EntityInfo?: { DisplayName?: string } } | null = null;
    @Input() FormComponent: { EditMode?: boolean } | null = null;
}

@Component({
    standalone: false,
    selector: 'mj-form-field, bizapps-selling-company-field, bizapps-party-field',
    template: `
        <div class="mje-field-wrap" [attr.data-field]="FieldName">
            @if (ShowLabel) {
                <span class="mje-field-label">{{ PrettyLabel }}</span>
            }
            @if (LinkType === 'Record' || isLookup) {
                <div class="mje-field-link">{{ DisplayValue }}</div>
            } @else if (Type === 'datepicker') {
                <input type="date" class="mje-field-control" [value]="DateString" [disabled]="!EditMode" />
            } @else {
                <input type="text" class="mje-field-control" [value]="DisplayValue" [disabled]="!EditMode" />
            }
        </div>
    `,
})
export class HarnessFormFieldComponent {
    @Input() Record: Record<string, unknown> | null = null;
    @Input() FieldName = '';
    @Input() ShowLabel = true;
    @Input() Type = 'textbox';
    @Input() EditMode = false;
    @Input() LinkType: string | null = null;
    @Input() FormContext: unknown = null;
    @Input() Kind: string | null = null;

    get isLookup(): boolean {
        return this.FieldName.endsWith('ID');
    }

    get PrettyLabel(): string {
        return this.FieldName
            .replace(/ID$/, '')
            .replace(/([a-z])([A-Z])/g, '$1 $2');
    }

    get rawValue(): unknown {
        return this.Record ? this.Record[this.FieldName] : null;
    }

    get DateString(): string {
        const v = this.rawValue;
        if (!v) return '';
        const d = v instanceof Date ? v : new Date(String(v));
        return Number.isNaN(d.getTime()) ? '' : d.toISOString().slice(0, 10);
    }

    get DisplayValue(): string {
        const v = this.rawValue;
        if (v == null || v === '') return '—';
        const s = String(v);
        if (LOOKUP_LABELS[s]) return LOOKUP_LABELS[s];
        const base = this.FieldName.replace(/ID$/, '');
        if (this.Record && this.Record[base]) return String(this.Record[base]);
        return s;
    }
}

@Component({
    standalone: false,
    selector: 'mj-tab-nav',
    template: `
        <div class="mje-tabs">
            @for (tab of Tabs; track tab.key) {
                <button
                    type="button"
                    class="mje-tab"
                    [class.is-active]="ActiveKey === tab.key"
                    (click)="TabChange.emit(tab.key)">
                    {{ tab.label }}
                </button>
            }
        </div>
    `,
})
export class HarnessTabNavComponent {
    @Input() Tabs: Array<{ key: string; label: string; icon?: string }> = [];
    @Input() ActiveKey = '';
    @Output() TabChange = new EventEmitter<string>();
}

@Component({
    standalone: false,
    selector: 'mj-collapsible-panel',
    template: `
        <div class="mje-lines-card">
            <div class="mje-lines-head">
                <span>{{ SectionName }}</span>
            </div>
            <div style="padding: 12px 16px;">
                <ng-content></ng-content>
            </div>
        </div>
    `,
})
export class HarnessCollapsiblePanelComponent {
    @Input() SectionName = '';
    @Input() SectionKey = '';
}

@Component({
    standalone: false,
    selector: 'mjo-order-lines-editor',
    template: `
        <table class="mje-lines-table" data-testid="order-lines-table">
            <thead>
                <tr>
                    <th>#</th>
                    <th>Product</th>
                    <th class="num">Qty</th>
                    <th class="num">Engine Unit Price</th>
                    <th class="num">Discount</th>
                    <th class="num">Giveaway Discount</th>
                    <th class="num">Net / Billed</th>
                </tr>
            </thead>
            <tbody>
                @for (l of Lines; track l.ID) {
                    <tr>
                        <td>{{ l.LineNumber }}</td>
                        <td><strong>{{ l.Product }}</strong></td>
                        <td class="num">{{ l.Quantity }}</td>
                        <td class="num">{{ Money(l.UnitPrice) }}</td>
                        <td class="num">{{ Math.round((l.DiscountPct || 0) * 100) }}%</td>
                        <td class="num">{{ Money((l.UnitPrice || 0) * (l.Quantity || 0) * (l.DiscountPct || 0)) }}</td>
                        <td class="num"><strong>{{ Money(l.LineTotalNet || 0) }}</strong></td>
                    </tr>
                }
            </tbody>
        </table>
    `,
})
export class HarnessOrderLinesEditorComponent {
    @Input() Order: { Lines?: { Items?: Array<Record<string, unknown>> } } | null = null;
    @Input() EditMode = false;
    public readonly Math = Math;

    get Lines(): Array<Record<string, unknown>> {
        return this.Order?.Lines?.Items ?? [];
    }

    Money(v: unknown): string {
        return `$${Number(v ?? 0).toFixed(2)}`;
    }
}

@Directive({ standalone: false, selector: '[mjRecordLink]' })
export class HarnessRecordLinkDirective {
    @Input() mjRecordLink: unknown;
    @Input() FieldName = '';
    @Input() HandleClick = false;
    @Input() EntityName = '';
    @Input() RecordID = '';
    @Input() DisplayName = '';
}

@Directive({ standalone: false, selector: '[mjButton]' })
export class HarnessButtonDirective {
    @Input() variant = 'secondary';
    @Input() size = 'md';
}

// ── Root Harness Component mounting every REAL compiled Angular component by `?scenario=` ──

interface ScenarioMeta {
    Crumb: string;
    Title: string;
}

const SCENARIOS: Record<string, ScenarioMeta> = {
    'free-order-entry': { Crumb: 'Orders · Order Entry (Free Order)', Title: 'Free Order Entry & Reason Gate' },
    'free-order-confirmed-giveaway-gl': { Crumb: 'Orders · Confirmed Free Order + GL', Title: 'Confirmed Free Order — 100% Giveaway Discount GL' },
    'shipping-provider-catalog': { Crumb: 'Shipping · OOTB Providers', Title: 'Shipping Provider Catalog (6 Carriers)' },
    'shipping-provider-account-form': { Crumb: 'Shipping · Provider Account Form', Title: 'Shipping Provider Account Setup' },
    'shipping-multi-account-priority': { Crumb: 'Shipping · Multi-Account Priority', Title: 'Multi-Account Priority & Schedule Windows' },
    'shipping-queue-batch-throttle': { Crumb: 'Fulfillment · Shipping Queue Widget', Title: 'Shipping Queue — Batch Labels & Weekly Throttle' },
    'shipping-box-split-drawer': { Crumb: 'Fulfillment · Multi-Box Split', Title: 'Multi-Box Partial-Fulfillment Split Drawer' },
    'shipping-tracking-timeline': { Crumb: 'Shipping · Tracking Timeline', Title: 'Shipment Tracking Timeline & Zero JEs (D15)' },
    'shipping-exceptions-label-failed': { Crumb: 'Fulfillment · Carrier Exceptions', Title: 'LabelFailed & AlreadyTendered Exception Lane' },
    'product-edition-chain': { Crumb: 'Catalog · Edition Series', Title: 'Product EditionNumber & SuccessorProductID Chain' },
    'standing-order-payment-modes': { Crumb: 'Standing Orders · Payment Modes', Title: 'Standing Order — 3 Mutually Exclusive Payment Modes' },
    'standing-order-line-overrides': { Crumb: 'Standing Orders · Line Overrides', Title: 'Standing Order Line Overrides Inline Editor' },
    'standing-order-dry-run-preview': { Crumb: 'Standing Orders · Dry-Run Preview', Title: 'Standing Orders Dry-Run Preview (0 Writes)' },
    'standing-order-holds-lane': { Crumb: 'Standing Orders · Holds Lane', Title: 'Standing Order Holds — Price Cap & Declined Card' },
    'standing-order-fulfillment-history': { Crumb: 'Standing Orders · Audit Trail', Title: 'StandingOrderFulfillment Zero-Duplicate History' },
};

@Component({
    standalone: false,
    selector: 'omnibus-harness-root',
    template: `
        <div class="mje-shell" [attr.data-scenario]="Scenario">
            <header class="mje-topbar">
                <div class="mje-brand">
                    <span class="mje-logo">MJ</span>
                    <span>BizApps Orders</span>
                    <span class="mje-crumb">{{ Meta.Crumb }}</span>
                </div>
                <div class="mje-user">
                    <span>International Cheese Federation</span>
                    <span class="mje-avatar">CD</span>
                    <span>Claire Dubois</span>
                </div>
            </header>

            <main class="mje-stage" data-testid="omnibus-stage">
                @switch (Scenario) {
                    @case ('free-order-entry') {
                        <bizapps-order-header-form #orderEntryForm [record]="FreeOrderDraftRecord"></bizapps-order-header-form>
                    }
                    @case ('free-order-confirmed-giveaway-gl') {
                        <bizapps-order-header-form #orderConfirmedForm [record]="FreeOrderConfirmedRecord"></bizapps-order-header-form>
                    }
                    @case ('shipping-provider-catalog') {
                        <orders-shipping-setup-panel
                            Mode="catalog"
                            [ProvidersInput]="ShippingProviders"
                            [AccountsInput]="ShippingAccounts">
                        </orders-shipping-setup-panel>
                    }
                    @case ('shipping-provider-account-form') {
                        <bizapps-shipping-provider-account-form #spaForm [record]="ShippingAccountRecord"></bizapps-shipping-provider-account-form>
                    }
                    @case ('shipping-multi-account-priority') {
                        <orders-shipping-setup-panel
                            Mode="accounts"
                            [AsOfDate]="'2026-06-15T12:00:00Z'"
                            [ProvidersInput]="ShippingProviders"
                            [AccountsInput]="ShippingAccounts"
                            [CompaniesByID]="LookupLabels"
                            [CredentialsByID]="LookupLabels">
                        </orders-shipping-setup-panel>
                    }
                    @case ('shipping-queue-batch-throttle') {
                        <orders-shipping-queue-widget #shipQueueWidget [surface]="'dashboard'"></orders-shipping-queue-widget>
                    }
                    @case ('shipping-box-split-drawer') {
                        <orders-shipping-queue-widget #shipSplitWidget [surface]="'dashboard'"></orders-shipping-queue-widget>
                    }
                    @case ('shipping-tracking-timeline') {
                        <orders-shipment-tracking-timeline
                            [Shipment]="TrackingData.Shipment"
                            [Events]="TrackingData.Events"
                            [Lines]="TrackingData.Lines"
                            [OutboundEventsCount]="TrackingData.OutboundEventsCount">
                        </orders-shipment-tracking-timeline>
                    }
                    @case ('shipping-exceptions-label-failed') {
                        <orders-shipping-queue-widget #shipExWidget [surface]="'dashboard'"></orders-shipping-queue-widget>
                    }
                    @case ('product-edition-chain') {
                        <orders-product-edition-chain
                            [RootProductID]="Ids.prodManualEd1"
                            SeriesTitle="Artisan Cheese Standards Manual — Edition Series"
                            [ProductsInput]="EditionProducts"
                            [PricesInput]="EditionPrices">
                        </orders-product-edition-chain>
                    }
                    @case ('standing-order-payment-modes') {
                        <bizapps-standing-order-form #soPaymentForm [record]="StandingOrderPaymentRecord"></bizapps-standing-order-form>
                    }
                    @case ('standing-order-line-overrides') {
                        <bizapps-standing-order-form #soLinesForm [record]="StandingOrderRecord"></bizapps-standing-order-form>
                    }
                    @case ('standing-order-dry-run-preview') {
                        <bizapps-standing-order-form #soPreviewForm [record]="StandingOrderRecord"></bizapps-standing-order-form>
                    }
                    @case ('standing-order-holds-lane') {
                        <bizapps-standing-order-form #soHoldsForm [record]="StandingOrderHoldsRecord"></bizapps-standing-order-form>
                    }
                    @case ('standing-order-fulfillment-history') {
                        <bizapps-standing-order-form #soHistoryForm [record]="StandingOrderRecord"></bizapps-standing-order-form>
                    }
                }
            </main>
        </div>
    `,
})
export class OmnibusHarnessRootComponent implements OnInit, AfterViewInit {
    private readonly cdr = inject(ChangeDetectorRef);

    @ViewChild('orderEntryForm') orderEntryForm?: BizAppsOrderHeaderFormComponent;
    @ViewChild('orderConfirmedForm') orderConfirmedForm?: BizAppsOrderHeaderFormComponent;
    @ViewChild('spaForm') spaForm?: BizAppsShippingProviderAccountFormComponent;
    @ViewChild('shipQueueWidget') shipQueueWidget?: OrdersShippingQueueWidgetComponent;
    @ViewChild('shipSplitWidget') shipSplitWidget?: OrdersShippingQueueWidgetComponent;
    @ViewChild('shipExWidget') shipExWidget?: OrdersShippingQueueWidgetComponent;
    @ViewChild('soPaymentForm') soPaymentForm?: BizAppsStandingOrderFormComponent;
    @ViewChild('soLinesForm') soLinesForm?: BizAppsStandingOrderFormComponent;
    @ViewChild('soPreviewForm') soPreviewForm?: BizAppsStandingOrderFormComponent;
    @ViewChild('soHoldsForm') soHoldsForm?: BizAppsStandingOrderFormComponent;
    @ViewChild('soHistoryForm') soHistoryForm?: BizAppsStandingOrderFormComponent;

    public readonly Scenario: string =
        new URLSearchParams(window.location.search).get('scenario') || 'free-order-entry';
    public readonly Meta = SCENARIOS[this.Scenario] ?? SCENARIOS['free-order-entry'];
    public readonly Ids = IDS;
    public readonly LookupLabels = LOOKUP_LABELS;
    public readonly ShippingProviders = OOTB_SHIPPING_PROVIDERS;
    public readonly ShippingAccounts = SHIPPING_PROVIDER_ACCOUNTS;
    public readonly EditionProducts = EDITION_PRODUCTS;
    public readonly EditionPrices = EDITION_PRICES;
    public readonly TrackingData = TRACKING_TIMELINE_DATA;

    public readonly FreeOrderDraftRecord = buildFreeOrderRecord(false);
    public readonly FreeOrderConfirmedRecord = buildFreeOrderRecord(true);
    public readonly ShippingAccountRecord = makeEntityRecord(
        'MJ_BizApps_Orders: Shipping Provider Accounts',
        { ...SHIPPING_PROVIDER_ACCOUNTS[0] },
        { isSaved: true },
    );
    public readonly StandingOrderPaymentRecord = makeEntityRecord(
        'MJ_BizApps_Orders: Standing Orders',
        {
            ID: IDS.standingOrder1,
            StandingOrderNumber: 'SO-2026-0118',
            CompanyID: IDS.companyICF,
            Company: LOOKUP_LABELS[IDS.companyICF],
            BillToOrganizationID: IDS.orgWCI,
            BillToOrganization: LOOKUP_LABELS[IDS.orgWCI],
            BillToPersonID: IDS.personClaire,
            BillToPerson: LOOKUP_LABELS[IDS.personClaire],
            ShipToAddressID: IDS.addrCustomer,
            ShipToAddress: LOOKUP_LABELS[IDS.addrCustomer],
            IsFreeOrder: false,
            FreeOrderReason: null,
            CustomerPaymentMethodID: IDS.cpmVisa4242,
            PaymentTermsTypeID: null,
            Status: 'Active',
            StartDate: new Date('2026-01-01T00:00:00Z'),
            EndDate: new Date('2028-12-31T00:00:00Z'),
            MaxEditions: 6,
            PauseReason: null,
            PauseSource: null,
        },
        { isSaved: true },
    );
    public readonly StandingOrderRecord = makeEntityRecord(
        'MJ_BizApps_Orders: Standing Orders',
        {
            ID: IDS.standingOrder1,
            StandingOrderNumber: 'SO-2026-0118',
            CompanyID: IDS.companyICF,
            BillToOrganizationID: IDS.orgWCI,
            BillToPersonID: IDS.personClaire,
            ShipToAddressID: IDS.addrCustomer,
            IsFreeOrder: false,
            FreeOrderReason: null,
            CustomerPaymentMethodID: null,
            PaymentTermsTypeID: IDS.termsNet30,
            Status: 'Active',
            StartDate: new Date('2026-01-01T00:00:00Z'),
            EndDate: new Date('2028-12-31T00:00:00Z'),
            MaxEditions: 6,
            PauseReason: null,
            PauseSource: null,
        },
        { isSaved: true },
    );
    public readonly StandingOrderHoldsRecord = makeEntityRecord(
        'MJ_BizApps_Orders: Standing Orders',
        {
            ID: IDS.standingOrder1,
            StandingOrderNumber: 'SO-2026-0118',
            CompanyID: IDS.companyICF,
            BillToOrganizationID: IDS.orgWCI,
            BillToPersonID: IDS.personClaire,
            ShipToAddressID: IDS.addrCustomer,
            IsFreeOrder: false,
            FreeOrderReason: null,
            CustomerPaymentMethodID: IDS.cpmVisa4242,
            PaymentTermsTypeID: null,
            Status: 'Paused',
            StartDate: new Date('2026-01-01T00:00:00Z'),
            EndDate: new Date('2028-12-31T00:00:00Z'),
            MaxEditions: 6,
            PauseReason: 'Saved card Visa •••• 4242 declined during Edition #3 run — Draft ORD-2026-1104 held',
            PauseSource: 'PaymentFailure',
            PausedAt: new Date('2026-06-15T14:12:00Z'),
        },
        { isSaved: true },
    );

    ngOnInit(): void {
        installOmnibusRuntime(this.Scenario);
    }

    async ngAfterViewInit(): Promise<void> {
        // Give child components one macrotask for their ngOnInit async loads, then configure exact scenario state
        await new Promise((r) => setTimeout(r, 80));

        if (this.orderEntryForm) {
            this.orderEntryForm.record = this.FreeOrderDraftRecord as never;
            this.orderEntryForm.EditMode = true;
            await this.orderEntryForm.ngOnInit();
            this.orderEntryForm.EditMode = true;
            this.orderEntryForm.CanCreateFreeOrder = true;
            this.orderEntryForm.ExpandedParty = null;
            this.orderEntryForm.Pricing = {
                Loading: false,
                Error: null,
                Result: {
                    Totals: { ListSubtotal: 240, DiscountTotal: 240, NetTotal: 0, GrossTotal: 0 },
                    Lines: [],
                    HasUnpricedLines: false,
                } as never,
            };
            this.orderEntryForm.cdr.detectChanges();
        }

        if (this.orderConfirmedForm) {
            this.orderConfirmedForm.record = this.FreeOrderConfirmedRecord as never;
            this.orderConfirmedForm.EditMode = false;
            await this.orderConfirmedForm.ngOnInit();
            this.orderConfirmedForm.EditMode = false;
            this.orderConfirmedForm.CanCreateFreeOrder = true;
            this.orderConfirmedForm.ExpandedParty = null;
            this.orderConfirmedForm.ActiveTab = 'accounting';
            this.orderConfirmedForm.AccountingView = 'summary';
            this.orderConfirmedForm.RollupLoading = false;
            this.orderConfirmedForm.RollupJournalCount = 1;
            this.orderConfirmedForm.RollupCards = [
                {
                    CompanyID: IDS.companyICF,
                    Company: 'International Cheese Federation (ICF)',
                    TotalDebit: 240,
                    TotalCredit: 240,
                    Rows: [
                        {
                            Key: '4900',
                            AccountCode: '4900',
                            AccountName: 'Sales Discounts & Giveaways (100% Free Order Giveaway)',
                            Debit: 240,
                            Credit: 0,
                            SourceLineCount: 2,
                            Dimensions: [{ Name: 'Program', Value: 'World Championship 2026' }],
                        },
                        {
                            Key: '4000',
                            AccountCode: '4000',
                            AccountName: 'Publication & Guide Sales (Gross Catalog Value)',
                            Debit: 0,
                            Credit: 240,
                            SourceLineCount: 2,
                            Dimensions: [{ Name: 'Program', Value: 'World Championship 2026' }],
                        },
                    ],
                } as never,
            ];
            this.orderConfirmedForm.RollupSharedNotes = [
                'Confirmed Free Order ($0.00 AR · 0 PaymentHeaders · ConcessionGate exempt). Inventory & COGS accounting deferred until BizApps Inventory exists.',
            ];
            this.orderConfirmedForm.cdr.detectChanges();
        }

        if (this.spaForm) {
            this.spaForm.record = this.ShippingAccountRecord as never;
            this.spaForm.EditMode = true;
            await this.spaForm.ngOnInit();
            this.spaForm.EditMode = true;
            this.spaForm.cdr.detectChanges();
        }

        if (this.shipQueueWidget) {
            this.shipQueueWidget.WeeklyLimitDisplay = 250;
            this.shipQueueWidget.RemainingWeeklyQuota = 88;
            await this.shipQueueWidget.loadContent();
            this.shipQueueWidget.ToggleSelect(IDS.shipPending1);
            this.shipQueueWidget.ToggleSelect(IDS.shipPending2);
            this.shipQueueWidget.ToggleSelect(IDS.shipPending3);
            this.shipQueueWidget.LastDocuments = [
                {
                    OrderShipmentID: 'ORD-2026-1050 · Box #1',
                    Format: 'PDF',
                    LabelURL: null,
                    LabelFileID: 'file-lbl-1050',
                    LabelContentBase64: btoa('%PDF-1.4'),
                    LabelContentType: 'application/pdf',
                    PackingSlipFileID: 'file-slip-1050',
                    PackingSlipHTML: '<html><body>Packing Slip</body></html>',
                    RawZPL: null,
                },
            ];
            this.cdr.detectChanges();
        }

        if (this.shipSplitWidget) {
            this.shipSplitWidget.WeeklyLimitDisplay = 250;
            this.shipSplitWidget.RemainingWeeklyQuota = 88;
            await this.shipSplitWidget.loadContent();
            const firstRow = this.shipSplitWidget.Summary.ReadyRows[0];
            if (firstRow) {
                this.shipSplitWidget.OpenSplitDrawer(firstRow);
                await new Promise((r) => setTimeout(r, 60));
                if (this.shipSplitWidget.SplitLines.length >= 2) {
                    this.shipSplitWidget.SplitLines[0].Box1Quantity = 3;
                    this.shipSplitWidget.SplitLines[0].Box2Quantity = 2;
                    this.shipSplitWidget.SplitLines[1].Box1Quantity = 2;
                    this.shipSplitWidget.SplitLines[1].Box2Quantity = 2;
                }
                this.shipSplitWidget.SplitWeightValue = 3.5;
            }
            this.cdr.detectChanges();
        }

        if (this.shipExWidget) {
            this.shipExWidget.WeeklyLimitDisplay = 250;
            this.shipExWidget.RemainingWeeklyQuota = 88;
            await this.shipExWidget.loadContent();
            this.shipExWidget.OpenManualReviewConfirm(IDS.shipAlreadyTendered);
            this.shipExWidget.ManualReviewNote = 'Checked UPS portal 14:30 UTC — driver scan confirmed at 13:55 UTC';
            this.cdr.detectChanges();
        }

        if (this.soPaymentForm) {
            this.soPaymentForm.record = this.StandingOrderPaymentRecord as never;
            this.soPaymentForm.EditMode = true;
            await this.soPaymentForm.ngOnInit();
            this.soPaymentForm.EditMode = true;
            this.soPaymentForm.HeldFulfillments = [];
            this.soPaymentForm.FulfillmentHistory = [];
            this.soPaymentForm.cdr.detectChanges();
        }

        if (this.soLinesForm) {
            this.soLinesForm.record = this.StandingOrderRecord as never;
            this.soLinesForm.EditMode = true;
            await this.soLinesForm.ngOnInit();
            this.soLinesForm.EditMode = true;
            this.soLinesForm.HeldFulfillments = [];
            this.soLinesForm.FulfillmentHistory = [];
            if (this.soLinesForm.Lines[1]) {
                this.soLinesForm.StartEditLine(this.soLinesForm.Lines[1]);
            }
            this.soLinesForm.cdr.detectChanges();
        }

        if (this.soPreviewForm) {
            this.soPreviewForm.record = this.StandingOrderRecord as never;
            this.soPreviewForm.EditMode = false;
            await this.soPreviewForm.ngOnInit();
            this.soPreviewForm.EditMode = false;
            this.soPreviewForm.HeldFulfillments = [];
            this.soPreviewForm.FulfillmentHistory = [];
            await this.soPreviewForm.RunDryRunPreview();
            this.soPreviewForm.cdr.detectChanges();
        }

        if (this.soHoldsForm) {
            this.soHoldsForm.record = this.StandingOrderHoldsRecord as never;
            this.soHoldsForm.EditMode = true;
            await this.soHoldsForm.ngOnInit();
            this.soHoldsForm.EditMode = true;
            this.soHoldsForm.RetryPaymentMethodID = IDS.cpmVisa9012;
            this.soHoldsForm.FulfillmentHistory = [];
            this.soHoldsForm.cdr.detectChanges();
        }

        if (this.soHistoryForm) {
            this.soHistoryForm.record = this.StandingOrderRecord as never;
            this.soHistoryForm.EditMode = false;
            await this.soHistoryForm.ngOnInit();
            this.soHistoryForm.EditMode = false;
            this.soHistoryForm.HeldFulfillments = [];
            this.soHistoryForm.cdr.detectChanges();
        }

        this.cdr.detectChanges();
        (window as unknown as { __OMNIBUS_READY__?: boolean }).__OMNIBUS_READY__ = true;
    }
}

@NgModule({
    declarations: [
        OmnibusHarnessRootComponent,
        HarnessRecordFormContainerComponent,
        HarnessFormFieldComponent,
        HarnessTabNavComponent,
        HarnessCollapsiblePanelComponent,
        HarnessOrderLinesEditorComponent,
        HarnessRecordLinkDirective,
        HarnessButtonDirective,
        // REAL compiled Angular components from @mj-biz-apps/orders-ng
        mjBizAppsOrdersOrderHeaderFormComponent,
        BizAppsOrderHeaderFormComponent,
        BizAppsShippingProviderAccountFormComponent,
        BizAppsStandingOrderFormComponent,
    ],
    imports: [
        BrowserModule,
        CommonModule,
        FormsModule,
        // REAL compiled standalone Angular components from @mj-biz-apps/orders-ng
        OrdersShippingQueueWidgetComponent,
        BizAppsShippingSetupComponent,
        BizAppsShipmentTrackingTimelineComponent,
        BizAppsProductEditionChainComponent,
    ],
    schemas: [NO_ERRORS_SCHEMA],
    bootstrap: [OmnibusHarnessRootComponent],
})
export class OmnibusHarnessModule {}

void platformBrowser()
    .bootstrapModule(OmnibusHarnessModule)
    .catch((err: unknown) => {
        console.error('[omnibus-harness] bootstrap failed', err);
    });
