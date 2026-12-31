import { ChangeDetectorRef, Component, EventEmitter, OnInit, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { Metadata, type EntityInfo } from '@memberjunction/core';
import { FormatDate, FormatMoney } from '../../panels/money-format';
import { MJAlertComponent } from '@memberjunction/ng-ui-components';
import { GetPriceLists, GetPriceTiers, GetProductPrices, GetPromotions, RunOrdersPageLoad } from '../../data/orders-queries';
import { MJO_ENTITIES } from '../../data/entity-names';
import { ToRecordOpenRequest, type RecordOpenRequest, type WorkspaceOpenEvent } from '../workspace-requests';
import type { mjBizAppsOrdersPriceListEntity, mjBizAppsOrdersPriceTierEntity, mjBizAppsOrdersProductPriceEntity, mjBizAppsOrdersPromotionEntity } from '@mj-biz-apps/orders-entities';

/**
 * `mjo-pricing-page` — price rules, and the dates that switch them over.
 *
 * ONE ROW IS ONE PRICE RULE. Bands, seasons and time-of-day windows are several
 * rows rather than one row with more columns, and `Priority` disambiguates when
 * two of them match. That shape is what keeps a rule readable: "10% off
 * publications in March" is a row, not a clause inside a row.
 *
 * TIES ARE REFUSED AT WRITE TIME, not resolved at read time. A price that depends
 * on which of two equal-priority rules the database returned first is a price
 * nobody can explain, and the person who created the ambiguity is the one who
 * should resolve it — while they still remember what they meant.
 *
 * Direct entry on an order line always wins over every rule here. Pricing layers
 * suggestion on top of that rather than replacing it, so it can never block a
 * baseline flow.
 *
 * ## Example
 *
 * ```html
 * <mjo-pricing-page />
 * ```
 */
@Component({
    selector: 'mjo-pricing-page',
    standalone: true,
    imports: [CommonModule, EntityViewerModule, MJAlertComponent],
    template: `
        @if (LoadError) {
            <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" class="mjo-pr__note" role="alert">
                {{ LoadError }}
            </mj-alert>
        }
        <mj-alert Variant="info" Icon="fa-solid fa-tags" class="mjo-pr__note">
                <strong>Each row is one price rule.</strong>
                Quantity bands and seasonal prices are separate rules. Priority decides which rule
                applies. Overlapping rules with the same priority are rejected on save.
        </mj-alert>

        <div class="mjo-pr__viewer-host">
            @if (ProductPriceEntityInfo) {
                <mj-view-workspace
                    [Entity]="ProductPriceEntityInfo"
                    [AutoSaveView]="true"
                    (OpenRecordRequested)="OnRecordOpened($event)"
                    (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                </mj-view-workspace>
            } @else {
                <div class="small muted" style="padding: 24px;">Loading price rules...</div>
            }
        </div>

        <div class="mjo-pr__grid">
            <div class="mj-card">
                <div class="mj-card-head">
                    <i class="fa-solid fa-tags" aria-hidden="true"></i>
                    <h3>Price lists</h3>
                    <span class="right small muted">{{ PriceLists.length }}</span>
                </div>
                <div class="mj-table-wrap">
                    <table class="mj-table mj-table--compact">
                        <thead>
                            <tr><th>List</th><th>Window</th><th>Status</th></tr>
                        </thead>
                        <tbody>
                            @for (list of PriceLists; track list['ID']) {
                                <tr>
                                    <td>
                                        {{ list['Name'] }}
                                        <div class="secondary mono">{{ list['Code'] }}</div>
                                    </td>
                                    <td class="small">{{ windowOf(list) }}</td>
                                    <td>
                                        <span class="mjo-chip" [class]="statusChip(list['Status'])">
                                            {{ list['Status'] ?? '—' }}
                                        </span>
                                    </td>
                                </tr>
                            } @empty {
                                <tr>
                                    <td colspan="3" class="small muted">
                                        No price lists. Products use their default price.
                                    </td>
                                </tr>
                            }
                        </tbody>
                    </table>
                </div>
            </div>

            <div class="mj-card">
                <div class="mj-card-head">
                    <i class="fa-solid fa-sitemap" aria-hidden="true"></i>
                    <h3>How a price is determined</h3>
                </div>
                <div class="mj-card-pad">
                    <ol class="mjo-pr__walk">
                        <li>
                            <b>A price entered on the line</b> is used first.
                        </li>
                        <li>
                            <b>A rule on the customer's price list</b>, highest priority first,
                            within its effective window and recurrence.
                        </li>
                        <li>
                            <b>A rule on the standard list</b>, same ordering.
                        </li>
                        <li>
                            <b>The product's standalone selling price</b> is used when no rule matches.
                        </li>
                    </ol>
                    <div class="small muted mjo-pr__note">
                        The first match is used.
                    </div>
                </div>
            </div>
        </div>

        <div class="mjo-pr__grid mjo-pr__block">
            <div class="mj-card">
                <div class="mj-card-head">
                    <i class="fa-solid fa-layer-group" aria-hidden="true"></i>
                    <h3>Tiered bands</h3>
                </div>
                <div class="mj-table-wrap">
                    <table class="mj-table mj-table--compact">
                        <thead>
                            <tr><th>Quantity</th><th class="num">Unit</th></tr>
                        </thead>
                        <tbody>
                            @for (tier of Tiers; track tier['ID']) {
                                <tr>
                                    <td class="small">{{ bandOf(tier) }}</td>
                                    <td class="num">{{ money(tier['Amount']) }}</td>
                                </tr>
                            } @empty {
                                <tr>
                                    <td colspan="2" class="small muted">
                                        No quantity bands.
                                    </td>
                                </tr>
                            }
                        </tbody>
                    </table>
                </div>
                <div class="mj-card-pad small muted">
                    The matching band sets the unit price for all units on the line, not only the units
                    above the threshold.
                </div>
            </div>

            <div class="mj-card">
                <div class="mj-card-head">
                    <i class="fa-solid fa-clock" aria-hidden="true"></i>
                    <h3>Recurrence windows</h3>
                </div>
                <div class="mj-table-wrap">
                    <table class="mj-table mj-table--compact">
                        <thead>
                            <tr><th>Rule</th><th>When it applies</th></tr>
                        </thead>
                        <tbody>
                            @for (row of Recurring; track row.Key) {
                                <tr>
                                    <td class="small">{{ row.Product }}</td>
                                    <td class="small">{{ row.When }}</td>
                                </tr>
                            } @empty {
                                <tr>
                                    <td colspan="2" class="small muted">
                                        No recurrence restrictions.
                                    </td>
                                </tr>
                            }
                        </tbody>
                    </table>
                </div>
                <div class="mj-card-pad small muted">
                    Recurrence limits when a rule applies (for example, weekdays only). Priority still
                    decides between eligible rules.
                </div>
            </div>
        </div>
    `,
    styles: [
        `
            :host {
                display: block;
                height: 100%;
                overflow: auto;
                padding: var(--mj-space-6);
            }
            .mjo-pr__note { margin-bottom: var(--mj-space-4); }
            .mjo-pr__viewer-host {
                height: 520px;
                min-height: 450px;
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                margin-bottom: var(--mj-space-4);
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                width: 100%;
                min-height: 0;
            }
            .mjo-pr__grid {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-4);
                margin-top: var(--mj-space-4);
            }
            .mjo-pr__block { margin-top: var(--mj-space-4); }
            .mjo-pr__walk { margin: 0; padding-left: var(--mj-space-5); }
            .mjo-pr__walk li { margin-bottom: var(--mj-space-2); }
            @media (max-width: 1000px) {
                .mjo-pr__grid { grid-template-columns: 1fr; }
            }
            @media (max-width: 760px) {
                :host { padding: var(--mj-space-4); }
            }
        `,
    ],
})
export class MJOPricingPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    public LoadError: string | null = null;
    /** The grid's New button: the section opens a blank form for this entity. */
    @Output() RecordCreateRequested = new EventEmitter<string>();
    /** A grid row double-click: the section opens that record's form. */
    @Output() RecordOpenRequested = new EventEmitter<RecordOpenRequest>();
    public ProductPriceEntityInfo: EntityInfo | null = null;
    public Rows: mjBizAppsOrdersProductPriceEntity[] = [];

    public PriceLists: mjBizAppsOrdersPriceListEntity[] = [];
    public Tiers: mjBizAppsOrdersPriceTierEntity[] = [];

    public async ngOnInit(): Promise<void> {
        const md = new Metadata();
        this.ProductPriceEntityInfo = md.Entities.find((e) => e.Name === MJO_ENTITIES.ProductPrice) || null;
        let rows: mjBizAppsOrdersProductPriceEntity[] = [];
        let lists: mjBizAppsOrdersPriceListEntity[] = [];
        let tiers: mjBizAppsOrdersPriceTierEntity[] = [];
        this.LoadError = await RunOrdersPageLoad(async () => {
            [rows, lists, tiers] = await Promise.all([
                GetProductPrices(),
                GetPriceLists(),
                GetPriceTiers(),
            ]);
        });
        this.Rows = this.LoadError ? [] : rows;
        this.PriceLists = this.LoadError ? [] : lists;
        this.Tiers = this.LoadError ? [] : tiers;
        this.cdr.detectChanges();
    }

    /** Relay a row double-click to the section, which owns navigation. */
    public OnRecordOpened(event: WorkspaceOpenEvent): void {
        const request = ToRecordOpenRequest(event);
        if (request) this.RecordOpenRequested.emit(request);
    }

    /**
     * Rules that only apply at certain times.
     *
     * Derived from the price rows already loaded rather than queried again — a
     * recurrence is a narrowing ON a rule, not a separate record, which is the
     * whole reason a happy hour is not a second pricing system.
     */
    public get Recurring(): Array<{ Key: string; Product: string; When: string }> {
        const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
        const MONTHS = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
        const list = (csv: unknown, names: string[]): string | null => {
            const raw = String(csv ?? '').trim();
            if (!raw) return null;
            return raw
                .split(',')
                .map((n) => names[Number(n.trim()) % names.length] ?? n.trim())
                .join(', ');
        };

        return this.Rows.flatMap((row) => {
            const days = list(row['RecurrenceDaysOfWeek'], DAYS);
            const months = list(row['RecurrenceMonths'], MONTHS);
            const from = row['TimeOfDayStart'] ? String(row['TimeOfDayStart']).slice(0, 5) : null;
            const to = row['TimeOfDayEnd'] ? String(row['TimeOfDayEnd']).slice(0, 5) : null;
            const time = from || to ? `${from ?? 'open'}–${to ?? 'close'}` : null;

            const parts = [days, months, time].filter(Boolean);
            if (!parts.length) return [];
            return [{
                Key: String(row['ID']),
                Product: `${row['Product'] ?? ''} · ${row['PriceList'] ?? 'standard'}`,
                When: parts.join(' · '),
            }];
        });
    }

    /** "5–9" or "10+" — a band with no ceiling is the last one. */
    protected bandOf(tier: mjBizAppsOrdersPriceTierEntity): string {
        const min = tier.MinQuantity ?? 0;
        const max = tier.MaxQuantity;
        // `max === ''` was also tested here. `MaxQuantity` is a number, so that arm was unreachable
        // — a leftover from when this read an untyped row and nobody could tell.
        return max == null ? `${min}+` : `${min}–${max}`;
    }

    protected windowOf(row: mjBizAppsOrdersPriceListEntity): string {
        // `date` columns, passed as they are: `String()` of a `Date` is the long human form, and the
        // window read "— → —".
        const from = row.EffectiveFrom ? FormatDate(row.EffectiveFrom, { Short: true }) : '—';
        const to = row.EffectiveTo ? FormatDate(row.EffectiveTo, { Short: true }) : 'open';
        return `${from} → ${to}`;
    }

    protected statusChip(status: unknown): string {
        return status === 'Active' ? 'mjo-chip--success' : 'mjo-chip--outline';
    }

    protected money(value: unknown): string {
        return FormatMoney(Number(value ?? 0));
    }
}

/**
 * `mjo-promotions-page` — offers, and the codes that redeem them.
 *
 * A PROMOTION IS THE OFFER; A CODE IS A REDEEMABLE STRING POINTING AT IT. Keeping
 * them separate is what lets one offer carry several codes — a partner code, a
 * conference code, a win-back code — all reporting into the same offer rather than
 * into three offers whose numbers have to be added up by hand.
 *
 * STACKING IS CONFIGURED PER COMPANY and defaults to sequential, because
 * sequential discounts LESS. When two configurations are both defensible, the
 * safer one should be what happens when nobody chose.
 *
 * ## Example
 *
 * ```html
 * <mjo-promotions-page />
 * ```
 */
@Component({
    selector: 'mjo-promotions-page',
    standalone: true,
    imports: [CommonModule, EntityViewerModule, MJAlertComponent],
    template: `
        @if (LoadError) {
            <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" class="mjo-pr__note" role="alert">
                {{ LoadError }}
            </mj-alert>
        }
        <mj-alert Variant="info" Icon="fa-solid fa-percent" class="mjo-pr__note">
                <strong>A promotion is the offer; a code is a string pointing at it.</strong>
                One offer can carry several codes — partner, conference, win-back — all reporting into the
                same promotion rather than into three whose numbers have to be added up by hand.
        </mj-alert>

        <div class="mjo-pr__viewer-host">
            @if (PromotionEntityInfo) {
                <mj-view-workspace
                    [Entity]="PromotionEntityInfo"
                    [AutoSaveView]="true"
                    (OpenRecordRequested)="OnRecordOpened($event)"
                    (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                </mj-view-workspace>
            } @else {
                <div class="small muted" style="padding: 24px;">Loading promotions...</div>
            }
        </div>
    `,
    styles: [
        `
            :host {
                display: block;
                height: 100%;
                overflow: auto;
                padding: var(--mj-space-6);
            }
            .mjo-pr__note { margin-bottom: var(--mj-space-4); }
            .mjo-pr__viewer-host {
                height: 600px;
                min-height: 500px;
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                width: 100%;
                min-height: 0;
            }
            @media (max-width: 760px) {
                :host { padding: var(--mj-space-4); }
            }
        `,
    ],
})
export class MJOPromotionsPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    public LoadError: string | null = null;
    /** The grid's New button: the section opens a blank form for this entity. */
    @Output() RecordCreateRequested = new EventEmitter<string>();
    /** A grid row double-click: the section opens that record's form. */
    @Output() RecordOpenRequested = new EventEmitter<RecordOpenRequest>();
    public PromotionEntityInfo: EntityInfo | null = null;
    public Rows: mjBizAppsOrdersPromotionEntity[] = [];

    public async ngOnInit(): Promise<void> {
        const md = new Metadata();
        this.PromotionEntityInfo = md.Entities.find((e) => e.Name === MJO_ENTITIES.Promotion) || null;
        let rows: mjBizAppsOrdersPromotionEntity[] = [];
        this.LoadError = await RunOrdersPageLoad(async () => {
            rows = await GetPromotions();
        });
        this.Rows = this.LoadError ? [] : rows;
        this.cdr.detectChanges();
    }

    /** Relay a row double-click to the section, which owns navigation. */
    public OnRecordOpened(event: WorkspaceOpenEvent): void {
        const request = ToRecordOpenRequest(event);
        if (request) this.RecordOpenRequested.emit(request);
    }
}
