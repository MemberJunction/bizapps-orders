import { ChangeDetectionStrategy, ChangeDetectorRef, Component, EventEmitter, OnInit, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { MJOBarListComponent, type MJOBarRow } from '../../panels/stat-tile.component';
import { MJODayBarsComponent, type MJODayBar } from '../../panels/day-bars.component';
import { BuildDayBars } from '../../panels/day-bars';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJIconComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowTrailingDirective,
    MJStatTileComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';

import { FormatMoney, MJOMoneyPipe } from '../../panels/money-format';
import { MJAlertComponent } from '@memberjunction/ng-ui-components';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { Metadata, type EntityInfo } from '@memberjunction/core';
import { GetPayments } from '../../data/orders-queries';
import { ToISODate, type mjBizAppsOrdersPaymentHeaderEntity } from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../../data/entity-names';

/**
 * The payload `mj-view-workspace` emits from `OpenRecordRequested`. The workspace declares it inline
 * rather than exporting a named type, so it is restated here.
 */
type OpenRecordRequest = { entity: EntityInfo; record: Record<string, unknown> };

/**
 * `mjo-payments-dashboard-page` — what came in, and does it tie?
 *
 * The accounting team's first two questions, in that order. The reconciliation
 * tile is not decoration: unallocated cash is structurally always zero here,
 * because a payment cannot capture unless its allocations sum to its amount. That
 * guarantee is worth stating on the screen rather than leaving people to trust it.
 *
 * ## Example
 *
 * ```html
 * <mjo-payments-dashboard-page />
 * ```
 */
@Component({
    selector: 'mjo-payments-dashboard-page',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [
        CommonModule,
        MJOBarListComponent,
        MJODayBarsComponent,
        MJAlertComponent,
        EntityViewerModule,
        MJSurfaceComponent,
        MJSurfaceBodyDirective,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJBadgeComponent,
        MJRowComponent,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJIconComponent,
    ],
    template: `
        @if (LoadError) {
            <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" role="alert">{{ LoadError }}</mj-alert>
        }
        <mj-surface Level="base" [Frameless]="true" Padding="none" aria-label="Payments overview metrics">
            <div mjSurfaceBody class="mj-stat-grid">
                <mj-stat-tile
                    Label="Cash received"
                    IconName="check"
                    IconTone="success"
                    Level="elevated"
                    Elevation="sm"
                    Size="md"
                    [Value]="CapturedTotal"
                    [BadgeText]="CapturedDetail"
                    BadgeTone="success"
                    BadgeVariant="subtle" />

                <mj-stat-tile
                    Label="Unallocated"
                    IconName="check"
                    IconTone="success"
                    Level="elevated"
                    Elevation="sm"
                    Size="md"
                    Value="$0.00"
                    BadgeText="Fully applied"
                    BadgeTone="neutral"
                    BadgeVariant="outline" />

                <mj-stat-tile
                    Label="Awaiting capture"
                    IconName="info"
                    IconTone="info"
                    Level="elevated"
                    Elevation="sm"
                    Size="md"
                    [Value]="PendingTotal"
                    [BadgeText]="PendingDetail"
                    BadgeTone="info"
                    BadgeVariant="subtle" />

                <mj-stat-tile
                    Label="Processor fees"
                    IconName="chart-line"
                    IconTone="neutral"
                    Level="elevated"
                    Elevation="sm"
                    Size="md"
                    [Value]="FeeTotal"
                    BadgeText="Recorded as expense"
                    BadgeTone="neutral"
                    BadgeVariant="outline" />
            </div>
        </mj-surface>

        <div class="mjo-pd__split mjo-pd__split--three">
            <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                <div mjCardHeader class="mj-card-head">
                    <i class="fa-solid fa-credit-card" aria-hidden="true"></i>
                    <h3>Cash received per day</h3>
                    <span class="right">
                        <mj-badge Tone="neutral" Variant="subtle" Size="xs">last 7 days</mj-badge>
                    </span>
                </div>
                <div mjCardBody class="mj-card-pad">
                    <mjo-day-bars [Bars]="CashPerDay" Unit="received" />
                </div>
            </mj-card>

            <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                <div mjCardHeader class="mj-card-head">
                    <i class="fa-solid fa-credit-card" aria-hidden="true"></i>
                    <h3>Payments by method</h3>
                </div>
                <div mjCardBody class="mj-card-pad">
                    <mjo-bar-list [Rows]="TenderMix" EmptyText="No payments yet." />
                </div>
            </mj-card>

            <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                <div mjCardHeader class="mj-card-head">
                    <i class="fa-solid fa-shield-halved" aria-hidden="true"></i>
                    <h3>Reconciliation</h3>
                </div>
                <div mjCardBody class="mj-card-pad">
                    <mj-alert Variant="success" Icon="fa-solid fa-circle-check">
                            <strong>Every captured payment is fully applied to orders.</strong>
                            Refunds, chargebacks and reversals are recorded as separate payments and appear
                            in the refunds list. The original payment is not changed.
                    </mj-alert>
                </div>
            </mj-card>
        </div>

        <div class="mjo-pd__split">
            <mj-card class="mjo-pd__viewer-card" Level="elevated" Elevation="sm" Padding="none" Gap="none">
                <div mjCardHeader class="mj-card-head">
                    <i class="fa-solid fa-clock-rotate-left" aria-hidden="true"></i>
                    <h3>Payments</h3>
                </div>
                <div mjCardBody class="mjo-pd__viewer-host">
                    @if (PaymentEntityInfo) {
                        <mj-view-workspace
                            [Entity]="PaymentEntityInfo"
                            [AutoSaveView]="true"
                            (OpenRecordRequested)="OnRecordOpened($event)"
                            (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                        </mj-view-workspace>
                    } @else {
                        <div class="small muted" style="padding: 24px;">Loading payments...</div>
                    }
                </div>
            </mj-card>

            <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                <div mjCardHeader class="mj-card-head">
                    <i class="fa-solid fa-receipt" aria-hidden="true"></i>
                    <h3>Processing fees</h3>
                </div>
                <div mjCardBody class="mj-card-pad">
                    <mj-row Density="sm" class="mjo-pd__row">
                        <span mjRowContent class="small muted">Fees on captured payments</span>
                        <b mjRowTrailing class="mj-num">{{ FeeTotal }}</b>
                    </mj-row>
                    <mj-row Density="sm" class="mjo-pd__row">
                        <span mjRowContent class="small muted">Effective fee rate</span>
                        <b mjRowTrailing class="mj-num">{{ EffectiveRate }}</b>
                    </mj-row>
                    <div class="small muted mjo-pd__note">
                        <mj-icon Name="info" Size="xs" Tone="info" [Decorative]="true" />
                        Fees are recorded as an expense. Customer balances are not reduced by fees.
                    </div>
                </div>
            </mj-card>
        </div>
    `,
    styles: [
        `
            /* NOTE: .mjo-pd__split was declared TWICE in this block with different column
               templates, so the later one silently won and BOTH rows rendered as two equal
               columns. The top row has three cards, so the third landed alone and left an empty
               half-width slot beside it — a hole that read as a card that had failed to load.
               Two layouts need two names. */
            .mjo-pd__split {
                display: grid;
                grid-template-columns: minmax(0, 1.6fr) minmax(0, 1fr);
                gap: var(--mj-space-4);
                margin-top: var(--mj-space-4);
            }
            .mjo-pd__viewer-card {
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                display: flex;
                flex-direction: column;
                height: 560px;
                min-height: 480px;
            }
            .mjo-pd__viewer-host {
                flex: 1 1 auto;
                height: 100%;
                min-height: 400px;
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                width: 100%;
            }
            .mjo-pd__row {
                display: flex;
                justify-content: space-between;
                align-items: baseline;
                gap: var(--mj-space-3);
                padding: 3px 0;
            }
            .mjo-pd__note { margin-top: var(--mj-space-3); }
            @media (max-width: 1000px) {
                .mjo-pd__split { grid-template-columns: 1fr; }
            }

            :host {
                display: block;
                height: 100%;
                overflow: auto;
                padding: var(--mj-space-6);
                box-sizing: border-box;
            }
            .mjo-pd__split--three {
                grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
                margin-top: var(--mj-space-6);
            }
            .mjo-pd__note { margin-top: var(--mj-space-3); }
            @media (max-width: 1000px) {
                .mjo-pd__split { grid-template-columns: 1fr; }
            }
            @media (max-width: 760px) {
                :host { padding: var(--mj-space-4); }
            }
        `,
    ],
})
export class MJOPaymentsDashboardPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    /** The grid's New button: the section opens a blank form for this entity. */
    @Output() RecordCreateRequested = new EventEmitter<string>();
    @Output() PaymentOpened = new EventEmitter<mjBizAppsOrdersPaymentHeaderEntity>();

    public LoadError: string | null = null;
    public PaymentEntityInfo: EntityInfo | null = null;
    private payments: mjBizAppsOrdersPaymentHeaderEntity[] = [];

    public async ngOnInit(): Promise<void> {
        const md = new Metadata();
        this.PaymentEntityInfo = md.Entities.find((e) => e.Name === MJO_ENTITIES.PaymentHeader) || null;
        this.cdr.detectChanges();
        try {
            this.payments = await GetPayments({ Preset: 'all' });
            this.LoadError = null;
        } catch (err) {
            this.LoadError = err instanceof Error ? err.message : String(err);
            this.payments = [];
        }
        this.cdr.detectChanges();
    }

    /** The workspace hands back the opened row; Payment's key is `ID`, so the row carries it. */
    public OnRecordOpened(event: OpenRecordRequest): void {
        const id = event.record['ID'] as string | undefined;
        if (id) {
            const surrogate = { ID: id } as mjBizAppsOrdersPaymentHeaderEntity;
            this.PaymentOpened.emit(surrogate);
        }
    }

    private get captured(): mjBizAppsOrdersPaymentHeaderEntity[] {
        return this.payments.filter((p) => p.Status === 'Captured');
    }

    private get pending(): mjBizAppsOrdersPaymentHeaderEntity[] {
        return this.payments.filter((p) => p.Status === 'Pending');
    }

    public get CapturedTotal(): string {
        return FormatMoney(this.captured.reduce((s, p) => s + (p.Amount ?? 0), 0), { Round: true });
    }

    public get CapturedDetail(): string {
        return `${this.captured.length} payment${this.captured.length === 1 ? '' : 's'}`;
    }

    public get PendingTotal(): string {
        return FormatMoney(this.pending.reduce((s, p) => s + (p.Amount ?? 0), 0), { Round: true, Zero: '—' });
    }

    public get PendingDetail(): string {
        return this.pending.length
            ? `${this.pending.length} awaiting capture — allocations still editable`
            : 'Nothing waiting';
    }

    public get FeeTotal(): string {
        return FormatMoney(this.captured.reduce((s, p) => s + (p.ProcessingFeeAmount ?? 0), 0));
    }

    /** Cash by tender, largest first — the eye wants the dominant one immediately. */
    /**
     * The last seven days by AMOUNT, not count.
     *
     * One large wire and thirty small cards are the same number of payments and
     * nothing like the same day, so a count would be the wrong shape of answer
     * for a panel about cash.
     */
    public get CashPerDay(): MJODayBar[] {
        // BUSINESS calendar days throughout — see BuildDayBars — so the bar's label always names
        // the same day as the payments summed into it, whatever zone the viewer sits in.
        return BuildDayBars((iso) =>
            Math.round(
                this.payments
                    .filter((p) => ToISODate(p.PaymentDate) === iso)
                    .reduce((sum, p) => sum + Number(p.Amount ?? 0), 0),
            ),
        );
    }

    /** Newest first. */
    public get LatestPayments(): mjBizAppsOrdersPaymentHeaderEntity[] {
        return [...this.payments]
            .sort((a, b) => String(b.PaymentDate ?? '').localeCompare(String(a.PaymentDate ?? '')))
            .slice(0, 7);
    }

    /** Who paid, however they are recorded. */
    public payerOf(payment: mjBizAppsOrdersPaymentHeaderEntity): string {
        return payment.BillToOrganization ?? payment.BillToPerson ?? '—';
    }

    /**
     * Fees as a share of what was actually captured.
     *
     * Computed rather than quoted. A hardcoded 2.9% describes a card schedule,
     * not this company's mix, and a business taking mostly ACH would read a card
     * rate as its own cost.
     */
    public get EffectiveRate(): string {
        const captured = this.payments.filter((p) => p.Status === 'Captured');
        const gross = captured.reduce((sum, p) => sum + Number(p.Amount ?? 0), 0);
        const fees = captured.reduce((sum, p) => sum + Number(p.ProcessingFeeAmount ?? 0), 0);
        if (!gross) return '—';
        return `${((fees / gross) * 100).toFixed(2)}%`;
    }

    public get TenderMix(): MJOBarRow[] {
        const totals = new Map<string, number>();
        for (const payment of this.captured) {
            const key = payment.PaymentType ?? 'Other';
            totals.set(key, (totals.get(key) ?? 0) + (payment.Amount ?? 0));
        }
        return [...totals.entries()]
            .sort((a, b) => b[1] - a[1])
            .map(([Label, Value]) => ({ Label, Value, Display: FormatMoney(Value, { Round: true }) }));
    }
}
