import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EventEmitter,
    Inject,
    Input,
    Output,
    inject,
} from '@angular/core';
import {
    CompositeKey,
    RunView,
    type IMetadataProvider,
    type RunViewParams,
} from '@memberjunction/core';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import {
    BaseDashboardPart,
    BuildWidgetDiscoveryFromCompiledClass,
    type CompiledWidgetComponentInstance,
    type WidgetDiscoveryMetadata,
} from '@memberjunction/ng-dashboard-viewer';
import { NavigationService } from '@memberjunction/ng-shared';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJIconComponent,
    MJMetricComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJRowTrailingDirective,
    MJStatTileComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
    MJSurfaceHeaderDirective,
} from '@memberjunction/ui-primitives-core/angular';
import {
    Today,
    type DateCell,
    type mjBizAppsOrdersPaymentHeaderEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import { FormatDate, FormatMoney } from '../panels/money-format';
import {
    CanReadOrdersEntity,
    ClampWidgetInteger,
    FiniteOrderNumber,
    FormatOrderCustomerName,
    ORDERS_WIDGET_SOURCE_APP,
    ResolveNumericWidgetSetting,
    ResolveStringWidgetSetting,
    type OrdersPrimitiveIcon,
    type OrdersPrimitiveTone,
    type OrdersWidgetHostContext,
    type OrdersWidgetHostProps,
    type OrdersWidgetInvokeActionRequest,
    type OrdersWidgetInvokeActionResult,
    type OrdersWidgetJsonObject,
    type OrdersWidgetNotifyRequest,
    type OrdersWidgetOpenRecordRequest,
    type OrdersWidgetSettingsSchema,
    type OrdersWidgetSizeClass,
    type OrdersWidgetSpan,
    type OrdersWidgetSurface,
} from './orders-widgets.types';

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersPaymentsSummaryWidgetComponent}. */
export const ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS = 'OrdersPaymentsSummaryWidget';

/** Default maximum payment rows rendered inside the widget list. */
export const DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS = 6;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_PAYMENTS_SUMMARY_ITEMS_CAP = 20;

/** Maximum rows fetched in the batched `RunViews` query (`ResultType: 'simple'`). */
export const PAYMENTS_SUMMARY_QUERY_LIMIT = 200;

/** Payment header status union derived from the generated entity class. */
export type PaymentSummaryStatus = mjBizAppsOrdersPaymentHeaderEntity['Status'];

/** Filter bucket identifiers displayed as interactive stat tiles. */
export type PaymentSummaryBucketId = 'captured' | 'pending' | 'attention' | 'refunded';

/** Narrow projection of `vwPaymentHeaders` requested with `ResultType: 'simple'`. */
export interface PaymentSummaryRow {
    ID: mjBizAppsOrdersPaymentHeaderEntity['ID'];
    PaymentNumber: mjBizAppsOrdersPaymentHeaderEntity['PaymentNumber'];
    PaymentDate: DateCell;
    Status: PaymentSummaryStatus;
    Amount: mjBizAppsOrdersPaymentHeaderEntity['Amount'];
    ProcessingFeeAmount: mjBizAppsOrdersPaymentHeaderEntity['ProcessingFeeAmount'];
    NetAmount: mjBizAppsOrdersPaymentHeaderEntity['NetAmount'];
    PaymentType: mjBizAppsOrdersPaymentHeaderEntity['PaymentType'];
    BillToOrganizationID: mjBizAppsOrdersPaymentHeaderEntity['BillToOrganizationID'];
    BillToOrganization: mjBizAppsOrdersPaymentHeaderEntity['BillToOrganization'];
    BillToPersonID: mjBizAppsOrdersPaymentHeaderEntity['BillToPersonID'];
    BillToPerson: mjBizAppsOrdersPaymentHeaderEntity['BillToPerson'];
    ReceivingCompanyID: mjBizAppsOrdersPaymentHeaderEntity['ReceivingCompanyID'];
    ReceivingCompany: mjBizAppsOrdersPaymentHeaderEntity['ReceivingCompany'];
}

/** View model for one payment bucket `<mj-stat-tile>`. */
export interface PaymentSummaryBucketViewModel {
    Id: PaymentSummaryBucketId;
    Label: string;
    Count: number;
    TotalAmount: number;
    FormattedAmount: string;
    Tone: OrdersPrimitiveTone;
    IconName: OrdersPrimitiveIcon;
    BadgeText: string;
    Hint: string;
}

/** Tender mix item summarizing captured payment volume per payment method. */
export interface PaymentTenderMixItem {
    Method: string;
    TotalAmount: number;
    FormattedAmount: string;
}

/** Single payment row rendered inside the widget list. */
export interface PaymentSummaryListItem {
    ID: string;
    PaymentNumber: string;
    PayerName: string;
    BucketId: PaymentSummaryBucketId;
    StatusLabel: string;
    StatusTone: OrdersPrimitiveTone;
    RowTone: OrdersPrimitiveTone;
    Amount: number;
    FormattedAmount: string;
    MetaLine: string;
    CompactMetaLine: string;
}

/** Computed rollup of captured cash, pending capture, fees, tender mix, and visible payment rows. */
export interface PaymentsSummaryResult {
    ReferenceDay: string;
    TotalPayments: number;
    CapturedTotal: number;
    FormattedCapturedTotal: string;
    PendingTotal: number;
    FormattedPendingTotal: string;
    FeeTotal: number;
    FormattedFeeTotal: string;
    EffectiveFeeRate: string;
    TopTenderSummary: string;
    OverallTone: OrdersPrimitiveTone;
    Buckets: readonly PaymentSummaryBucketViewModel[];
    TenderMix: readonly PaymentTenderMixItem[];
    AllItems: readonly PaymentSummaryListItem[];
    VisibleItems: readonly PaymentSummaryListItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersPaymentsSummaryWidgetDiscoveryMetadata extends WidgetDiscoveryMetadata {
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-money-check-dollar';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS;
    readonly supportedSurfaces: readonly OrdersWidgetSurface[];
    readonly defaultSizeClass: 'sm' | 'md' | 'lg' | 'wide' | 'tall';
    readonly defaultSpan: OrdersWidgetSpan;
    readonly sourceApp: typeof ORDERS_WIDGET_SOURCE_APP;
}

const SUPPORTED_SURFACES: readonly OrdersWidgetSurface[] = [
    'home',
    'dashboard',
    'desktop-widget',
];

const PAYMENTS_SUMMARY_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Payments Summary Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum payments shown',
            description: 'Caps the number of recent payments rendered in the list.',
            minimum: 1,
            maximum: MAX_PAYMENTS_SUMMARY_ITEMS_CAP,
            default: DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS,
        },
        companyId: {
            type: 'string',
            title: 'Receiving Company Filter',
            description: 'Optional receiving Company UUID filter for payments.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS,
    {
        Name: 'OrdersPaymentsSummary',
        Title: 'Payments Summary',
        Description:
            'Cash received, pending capture, processing fees, and payment method mix across recent payments.',
        Icon: 'fa-solid fa-money-check-dollar',
        SupportedSurfaces: SUPPORTED_SURFACES,
        DefaultSizeClass: 'md',
        DefaultColSpan: 6,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS,
                description: 'Maximum number of payment rows displayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional receiving Company UUID filter for payments.',
            },
        ],
        SettingsSchema: PAYMENTS_SUMMARY_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersPaymentsSummaryWidgetComponent}. */
export const ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA: OrdersPaymentsSummaryWidgetDiscoveryMetadata = {
    ...BASE_DISCOVERY_METADATA,
    id: ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS,
    title: 'Payments Summary',
    description:
        'Cash received, pending capture, processing fees, and payment method mix across recent payments.',
    category: 'Orders',
    icon: 'fa-solid fa-money-check-dollar',
    kind: 'compiled-angular',
    classRegistrationKey: ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS,
    supportedSurfaces: SUPPORTED_SURFACES,
    defaultSizeClass: 'md',
    defaultSpan: {
        colSpan: 6,
        rowSpan: 2,
    },
    sourceApp: ORDERS_WIDGET_SOURCE_APP,
};

/** Narrow field projection of `vwPaymentHeaders` requested with `ResultType: 'simple'`. */
export const PAYMENTS_SUMMARY_FIELDS: ReadonlyArray<keyof PaymentSummaryRow> = [
    'ID',
    'PaymentNumber',
    'PaymentDate',
    'Status',
    'Amount',
    'ProcessingFeeAmount',
    'NetAmount',
    'PaymentType',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
    'ReceivingCompanyID',
    'ReceivingCompany',
];

/** Default sort: newest payment date first, then payment number descending. */
export const PAYMENTS_SUMMARY_ORDER = 'PaymentDate DESC, PaymentNumber DESC';

/** Builds the `ExtraFilter` for `vwPaymentHeaders`, scoping by receiving company or billing org when valid UUIDs are provided. */
export function BuildPaymentsSummaryFilter(options?: {
    organizationId?: string | null;
    companyId?: string | null;
}): string {
    const clauses: string[] = [];
    const orgId = options?.organizationId?.trim() ?? '';
    if (orgId && IsValidUUID(orgId)) {
        clauses.push(`BillToOrganizationID = '${orgId}'`);
    }
    const companyId = options?.companyId?.trim() ?? '';
    if (companyId && IsValidUUID(companyId)) {
        clauses.push(`ReceivingCompanyID = '${companyId}'`);
    }
    return clauses.join(' AND ');
}

/** Classifies a payment status into its summary bucket. */
export function ClassifyPaymentBucket(status: PaymentSummaryStatus): PaymentSummaryBucketId {
    switch (status) {
        case 'Captured':
            return 'captured';
        case 'Pending':
            return 'pending';
        case 'Refunded':
            return 'refunded';
        case 'Disputed':
        case 'Failed':
            return 'attention';
    }
}

function statusToneFor(status: PaymentSummaryStatus): {
    statusTone: OrdersPrimitiveTone;
    rowTone: OrdersPrimitiveTone;
} {
    switch (status) {
        case 'Captured':
            return { statusTone: 'success', rowTone: 'neutral' };
        case 'Pending':
            return { statusTone: 'info', rowTone: 'neutral' };
        case 'Refunded':
            return { statusTone: 'warning', rowTone: 'neutral' };
        case 'Disputed':
        case 'Failed':
            return { statusTone: 'error', rowTone: 'error' };
    }
}

/** Pure domain rollup summarizing cash received, pending capture, fees, tender mix, and recent payments. */
export function BuildPaymentsSummary(options: {
    rows: readonly PaymentSummaryRow[];
    referenceDay?: string;
    maxItems?: number;
    activeBucket?: PaymentSummaryBucketId | null;
}): PaymentsSummaryResult {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS,
        1,
        MAX_PAYMENTS_SUMMARY_ITEMS_CAP,
    );
    const activeBucket = options.activeBucket ?? null;

    const bucketTotals: Record<PaymentSummaryBucketId, { count: number; total: number }> = {
        captured: { count: 0, total: 0 },
        pending: { count: 0, total: 0 },
        attention: { count: 0, total: 0 },
        refunded: { count: 0, total: 0 },
    };

    const tenderTotals = new Map<string, number>();
    let feeTotal = 0;

    const items: PaymentSummaryListItem[] = options.rows.map((row) => {
        const bucketId = ClassifyPaymentBucket(row.Status);
        const amount = FiniteOrderNumber(row.Amount);
        const fee = FiniteOrderNumber(row.ProcessingFeeAmount);
        const bucket = bucketTotals[bucketId];
        bucket.count += 1;
        bucket.total += amount;

        if (bucketId === 'captured') {
            feeTotal += fee;
            const method = row.PaymentType?.trim() || 'Other';
            tenderTotals.set(method, (tenderTotals.get(method) ?? 0) + amount);
        }

        const { statusTone, rowTone } = statusToneFor(row.Status);
        const dateLabel = FormatDate(row.PaymentDate);
        const methodLabel = row.PaymentType?.trim() || null;
        const companyLabel = row.ReceivingCompany?.trim() || null;
        const formattedAmount = FormatMoney(amount, { Round: true });
        const metaParts = [
            methodLabel,
            companyLabel,
            dateLabel !== '—' ? dateLabel : null,
        ].filter((part): part is string => part !== null);

        return {
            ID: row.ID,
            PaymentNumber: row.PaymentNumber || 'PMT',
            PayerName: FormatOrderCustomerName(row),
            BucketId: bucketId,
            StatusLabel: row.Status,
            StatusTone: statusTone,
            RowTone: rowTone,
            Amount: amount,
            FormattedAmount: formattedAmount,
            MetaLine: metaParts.join(' · ') || 'Payment record',
            CompactMetaLine:
                dateLabel !== '—' ? `${formattedAmount} · ${dateLabel}` : formattedAmount,
        };
    });

    const capturedTotal = bucketTotals.captured.total;
    const pendingTotal = bucketTotals.pending.total;
    const effectiveFeeRate =
        capturedTotal > 0 ? `${((feeTotal / capturedTotal) * 100).toFixed(2)}%` : '—';

    const tenderMix: PaymentTenderMixItem[] = [...tenderTotals.entries()]
        .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
        .map(([Method, TotalAmount]) => ({
            Method,
            TotalAmount,
            FormattedAmount: FormatMoney(TotalAmount, { Round: true }),
        }));

    const topTenderSummary =
        tenderMix.length > 0
            ? tenderMix
                  .slice(0, 3)
                  .map((t) => `${t.Method}: ${t.FormattedAmount}`)
                  .join(' · ')
            : `As of ${referenceDay}`;

    const buckets: PaymentSummaryBucketViewModel[] = [
        {
            Id: 'captured',
            Label: 'Captured',
            Count: bucketTotals.captured.count,
            TotalAmount: bucketTotals.captured.total,
            FormattedAmount: FormatMoney(bucketTotals.captured.total, { Round: true }),
            Tone: 'success',
            IconName: 'check',
            BadgeText: `${bucketTotals.captured.count} ${bucketTotals.captured.count === 1 ? 'payment' : 'payments'}`,
            Hint: 'Captured cash received and applied',
        },
        {
            Id: 'pending',
            Label: 'Pending',
            Count: bucketTotals.pending.count,
            TotalAmount: bucketTotals.pending.total,
            FormattedAmount: FormatMoney(bucketTotals.pending.total, { Round: true }),
            Tone: bucketTotals.pending.count > 0 ? 'info' : 'neutral',
            IconName: 'info',
            BadgeText:
                bucketTotals.pending.count > 0
                    ? `${bucketTotals.pending.count} awaiting`
                    : 'None waiting',
            Hint: 'Payments awaiting capture',
        },
        {
            Id: 'attention',
            Label: 'Failed / Disputed',
            Count: bucketTotals.attention.count,
            TotalAmount: bucketTotals.attention.total,
            FormattedAmount: FormatMoney(bucketTotals.attention.total, { Round: true }),
            Tone: bucketTotals.attention.count > 0 ? 'error' : 'neutral',
            IconName: 'alert-triangle',
            BadgeText:
                bucketTotals.attention.count > 0
                    ? `${bucketTotals.attention.count} flagged`
                    : 'All clear',
            Hint: 'Failed or disputed payments requiring follow-up',
        },
        {
            Id: 'refunded',
            Label: 'Refunded',
            Count: bucketTotals.refunded.count,
            TotalAmount: bucketTotals.refunded.total,
            FormattedAmount: FormatMoney(bucketTotals.refunded.total, { Round: true }),
            Tone: bucketTotals.refunded.count > 0 ? 'warning' : 'neutral',
            IconName: 'arrow-down',
            BadgeText: `${bucketTotals.refunded.count} ${bucketTotals.refunded.count === 1 ? 'refund' : 'refunds'}`,
            Hint: 'Refunded payment headers',
        },
    ];

    const filteredItems = activeBucket
        ? items.filter((item) => item.BucketId === activeBucket)
        : items;

    const overallTone: OrdersPrimitiveTone =
        bucketTotals.attention.count > 0
            ? 'error'
            : bucketTotals.pending.count > 0
              ? 'info'
              : items.length > 0
                ? 'success'
                : 'neutral';

    return {
        ReferenceDay: referenceDay,
        TotalPayments: items.length,
        CapturedTotal: capturedTotal,
        FormattedCapturedTotal: FormatMoney(capturedTotal, { Round: true }),
        PendingTotal: pendingTotal,
        FormattedPendingTotal: FormatMoney(pendingTotal, { Round: true }),
        FeeTotal: feeTotal,
        FormattedFeeTotal: FormatMoney(feeTotal),
        EffectiveFeeRate: effectiveFeeRate,
        TopTenderSummary: topTenderSummary,
        OverallTone: overallTone,
        Buckets: buckets,
        TenderMix: tenderMix,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget surfacing cash received, pending capture,
 * processing fees, and recent payments across `home`, `dashboard`, and `desktop-widget` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-payments-summary-widget',
    imports: [
        MJSurfaceComponent,
        MJSurfaceHeaderDirective,
        MJSurfaceBodyDirective,
        MJCardComponent,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJMetricComponent,
        MJBadgeComponent,
        MJRowComponent,
        MJRowLeadingDirective,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJIconComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-surface
            class="opsw-surface"
            [class.opsw-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="Payments Summary">
            <header mjSurfaceHeader class="opsw-header">
                <div class="opsw-title-group">
                    <span class="opsw-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-money-check-dollar"></i>
                    </span>
                    <div class="opsw-title-stack">
                        <h3 class="opsw-title">Payments Summary</h3>
                        @if (!IsCompactSurface) {
                            <span class="opsw-subtitle">{{ Summary.TopTenderSummary }}</span>
                        }
                    </div>
                </div>
                <div class="opsw-header-actions">
                    <mj-badge [Tone]="Summary.OverallTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalPayments }} {{ Summary.TotalPayments === 1 ? 'payment' : 'payments' }}
                    </mj-badge>
                    @if (ActiveBucketLabel) {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear payment status filter"
                            (Activated)="ClearBucketFilter()">
                            {{ ActiveBucketLabel }} ×
                        </mj-badge>
                    }
                    <mj-badge
                        Tone="neutral"
                        Variant="outline"
                        Size="xs"
                        [Pill]="true"
                        [Interactive]="true"
                        AriaLabel="Refresh Payments Summary"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="opsw-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="opsw-summary-card">
                    <div mjCardBody class="opsw-metrics-strip">
                        <mj-metric
                            Label="Cash Received"
                            [Value]="Summary.FormattedCapturedTotal"
                            Size="sm"
                            Density="sm"
                            Tone="success" />
                        <mj-metric
                            [Label]="Summary.EffectiveFeeRate === '—' ? 'Processing Fees' : 'Fees (' + Summary.EffectiveFeeRate + ')'"
                            [Value]="Summary.FormattedFeeTotal"
                            Size="sm"
                            Density="sm"
                            Tone="neutral" />
                    </div>
                </mj-card>

                <div class="opsw-bucket-grid" role="group" aria-label="Payment status buckets">
                    @for (bucket of Summary.Buckets; track bucket.Id) {
                        <mj-stat-tile
                            class="opsw-bucket-tile"
                            [Label]="bucket.Label"
                            [Value]="bucket.FormattedAmount"
                            [IconName]="bucket.IconName"
                            [IconTone]="bucket.Tone"
                            [Tone]="bucket.Tone"
                            [BadgeText]="IsCompactSurface ? null : bucket.BadgeText"
                            [BadgeTone]="bucket.Tone"
                            BadgeVariant="subtle"
                            [Interactive]="true"
                            [Selected]="ActiveBucket === bucket.Id"
                            [AriaLabel]="bucket.Hint + ': ' + bucket.FormattedAmount"
                            [Size]="IsCompactSurface ? 'xs' : 'sm'"
                            Level="elevated"
                            Elevation="sm"
                            (AfterActivate)="ToggleBucket(bucket.Id)" />
                    }
                </div>

                @if (IsLoading && Summary.TotalPayments === 0) {
                    <mj-surface class="opsw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="opsw-state-text">Loading payments summary…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="opsw-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="opsw-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading payments summary"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="opsw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="opsw-state-text">
                                    {{ ActiveBucket ? 'No payments in this status bucket.' : 'No payments recorded yet.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="opsw-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="opsw-row-list" role="listbox" aria-label="Recent payments">
                            @for (item of Summary.VisibleItems; track item.ID) {
                                <mj-row
                                    class="opsw-payment-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.RowTone"
                                    (AfterSelect)="OnOpenPayment(item.ID)">
                                    <span mjRowLeading class="opsw-payment-num">{{ item.PaymentNumber }}</span>
                                    <div mjRowContent class="opsw-payment-content">
                                        <span class="opsw-payment-payer">{{ item.PayerName }}</span>
                                        <span class="opsw-payment-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="opsw-payment-trailing">
                                        @if (!IsCompactSurface) {
                                            <span class="opsw-payment-amount">{{ item.FormattedAmount }}</span>
                                        }
                                        <mj-badge
                                            [Tone]="item.StatusTone"
                                            Variant="subtle"
                                            Size="xs"
                                            [Pill]="true">
                                            {{ item.StatusLabel }}
                                        </mj-badge>
                                    </div>
                                </mj-row>
                            }
                        </div>
                    </mj-surface>
                }
            </div>
        </mj-surface>
    `,
    styles: [
        `
            :host {
                display: block;
                min-width: 0;
            }

            .opsw-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                width: 100%;
                min-width: 0;
            }

            .opsw-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .opsw-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .opsw-header-icon {
                display: inline-flex;
                align-items: center;
                justify-content: center;
                width: var(--mj-space-7);
                height: var(--mj-space-7);
                border-radius: var(--mj-radius-md);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-brand-primary);
                font-size: var(--mj-text-sm);
                flex-shrink: 0;
            }

            .opsw-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .opsw-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .opsw-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .opsw-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .opsw-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                min-width: 0;
            }

            .opsw-summary-card {
                width: 100%;
                min-width: 0;
            }

            .opsw-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .opsw-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .opsw-bucket-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(8.5rem, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .opsw-compact .opsw-bucket-grid {
                grid-template-columns: repeat(2, minmax(0, 1fr));
            }

            .opsw-bucket-tile {
                min-width: 0;
            }

            .opsw-list-surface {
                width: 100%;
                min-width: 0;
            }

            .opsw-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .opsw-payment-row {
                min-width: 0;
            }

            .opsw-payment-num {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                white-space: nowrap;
            }

            .opsw-payment-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .opsw-payment-payer {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .opsw-payment-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .opsw-payment-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .opsw-payment-amount {
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
                white-space: nowrap;
            }

            .opsw-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .opsw-header {
                    align-items: flex-start;
                }

                .opsw-metrics-strip,
                .opsw-bucket-grid,
                .opsw-compact .opsw-bucket-grid {
                    grid-template-columns: 1fr;
                }

                .opsw-payment-trailing {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `,
    ],
})
export class OrdersPaymentsSummaryWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersPaymentsSummaryWidgetDiscoveryMetadata =
        ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedRows: PaymentSummaryRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'md';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = PAYMENTS_SUMMARY_SETTINGS_SCHEMA;

    @Input() public onOpenRecord: (request: OrdersWidgetOpenRecordRequest) => void | Promise<void> =
        () => undefined;
    @Input() public onInvokeAction: (
        request: OrdersWidgetInvokeActionRequest,
    ) => Promise<OrdersWidgetInvokeActionResult> = async () => ({
        success: false,
        message: 'No action host handler attached.',
    });
    @Input() public onNotify: (request: OrdersWidgetNotifyRequest) => void = () => undefined;
    @Input() public onSaveUserSettings: (
        settings: OrdersWidgetJsonObject,
    ) => Promise<void> | void = () => undefined;

    @Input() public MaxItems: number = DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> =
        new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveBucket: PaymentSummaryBucketId | null = null;
    public Summary: PaymentsSummaryResult = BuildPaymentsSummary({
        rows: [],
        maxItems: DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS,
        activeBucket: null,
    });

    /** Unified P13 host contract bound by `ComponentPartComponent`. */
    @Input()
    public set WidgetHostProps(value: OrdersWidgetHostProps | null) {
        this._widgetHostProps = value;
        if (value) {
            this.componentRole = value.componentRole;
            this.surface = value.surface;
            this.placementId = value.placementId;
            this.sizeClass = value.sizeClass;
            this.hostContext = value.hostContext;
            this.userSettings = value.userSettings;
            this.settingsSchema = value.settingsSchema ?? PAYMENTS_SUMMARY_SETTINGS_SCHEMA;
            this.onOpenRecord = value.onOpenRecord;
            this.onInvokeAction = value.onInvokeAction;
            this.onNotify = value.onNotify;
            this.onSaveUserSettings = value.onSaveUserSettings;
            if (this.hasInitialized && !this.isDestroyed) {
                void this.loadContent();
            }
        }
    }
    public get WidgetHostProps(): OrdersWidgetHostProps | null {
        return this._widgetHostProps;
    }

    constructor(@Inject(ChangeDetectorRef) cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /** True when mounted in a compact host container (`desktop-widget`, `tray`, `companion`, `sm`, or `hostContext.isCompact`). */
    public get IsCompactSurface(): boolean {
        return (
            this.surface === 'desktop-widget' ||
            this.surface === 'tray' ||
            this.surface === 'companion' ||
            this.sizeClass === 'sm' ||
            this.hostContext?.isCompact === true
        );
    }

    /** Effective item cap resolved from settings or `@Input() MaxItems`. */
    public get EffectiveMaxItems(): number {
        return ResolveNumericWidgetSetting({
            key: 'maxItems',
            hostUserSettings: this._widgetHostProps?.userSettings,
            localUserSettings: this.userSettings,
            panelConfig: this.Panel?.config,
            fallbackInput: this.MaxItems,
            defaultValue: DEFAULT_MAX_PAYMENTS_SUMMARY_ITEMS,
            min: 1,
            max: MAX_PAYMENTS_SUMMARY_ITEMS_CAP,
        });
    }

    /** Effective optional receiving Company UUID filter resolved from settings or `@Input() CompanyId`. */
    public get EffectiveCompanyId(): string | null {
        const candidate = ResolveStringWidgetSetting({
            key: 'companyId',
            hostUserSettings: this._widgetHostProps?.userSettings,
            localUserSettings: this.userSettings,
            panelConfig: this.Panel?.config,
            fallbackInput: this.CompanyId,
        });
        return candidate && IsValidUUID(candidate) ? candidate : null;
    }

    /** Human-readable label for the active status bucket filter badge, or `null` when unfiltered. */
    public get ActiveBucketLabel(): string | null {
        if (!this.ActiveBucket) {
            return null;
        }
        return this.Summary.Buckets.find((b) => b.Id === this.ActiveBucket)?.Label ?? null;
    }

    protected override initialize(): void {
        this.hasInitialized = true;
        queueMicrotask(() => {
            if (!this.isDestroyed) {
                void this.loadContent();
            }
        });
    }

    protected override cleanup(): void {
        this.isDestroyed = true;
        this.loadSequence += 1;
    }

    /** Toggles filtering the payment list to a single status bucket. */
    public ToggleBucket(bucketId: PaymentSummaryBucketId): void {
        this.ActiveBucket = this.ActiveBucket === bucketId ? null : bucketId;
        this.rebuildSummary();
    }

    /** Clears the active status bucket filter. */
    public ClearBucketFilter(): void {
        if (this.ActiveBucket !== null) {
            this.ActiveBucket = null;
            this.rebuildSummary();
        }
    }

    /** Loads payment header rows in a single batched `RunViews` request. */
    public override async loadContent(): Promise<void> {
        const seq = ++this.loadSequence;
        this.ErrorMessage = null;

        const provider: IMetadataProvider | null = this.ProviderToUse ?? null;
        if (!provider || !CanReadOrdersEntity(provider, MJO_ENTITIES.PaymentHeader)) {
            this.loadedRows = [];
            this.rebuildSummary();
            return;
        }

        this.IsLoading = true;
        this.cdr.markForCheck();

        try {
            const rv = RunView.FromMetadataProvider(provider);
            const queryParams: RunViewParams = {
                EntityName: MJO_ENTITIES.PaymentHeader,
                Fields: [...PAYMENTS_SUMMARY_FIELDS],
                ExtraFilter: BuildPaymentsSummaryFilter({
                    organizationId: this.hostContext?.organizationId ?? null,
                    companyId: this.EffectiveCompanyId,
                }),
                OrderBy: PAYMENTS_SUMMARY_ORDER,
                MaxRows: PAYMENTS_SUMMARY_QUERY_LIMIT,
                ResultType: 'simple',
            };

            const results = await rv.RunViews<PaymentSummaryRow>(
                [queryParams],
                provider.CurrentUser,
            );
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            const paymentResult = results?.[0];
            if (!paymentResult || !paymentResult.Success) {
                throw new Error(
                    paymentResult?.ErrorMessage || 'Unable to load payments summary.',
                );
            }

            this.loadedRows = paymentResult.Results ?? [];
            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load payments summary.';
            this.loadedRows = [];
            this.rebuildSummary();
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    /** Emits an upward open-record intent for the selected payment header row. */
    public OnOpenPayment(paymentId: string): void {
        if (!paymentId) {
            return;
        }
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenEntityRecord(MJO_ENTITIES.PaymentHeader, paymentId, 'view');
            return;
        }
        const request: OrdersWidgetOpenRecordRequest = {
            entityName: MJO_ENTITIES.PaymentHeader,
            primaryKey: [{ fieldName: 'ID', value: paymentId }],
            openMode: 'default',
        };
        if (this._widgetHostProps?.onOpenRecord) {
            void this._widgetHostProps.onOpenRecord(request);
            return;
        }
        if (this.navigationService && typeof this.navigationService.OpenEntityRecord === 'function') {
            this.navigationService.OpenEntityRecord(
                MJO_ENTITIES.PaymentHeader,
                CompositeKey.FromID(paymentId),
            );
            return;
        }
        void this.onOpenRecord(request);
    }

    private rebuildSummary(): void {
        this.Summary = BuildPaymentsSummary({
            rows: this.loadedRows,
            maxItems: this.EffectiveMaxItems,
            activeBucket: this.ActiveBucket,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersPaymentsSummaryWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersPaymentsSummaryWidget(): void {
    void OrdersPaymentsSummaryWidgetComponent;
}
