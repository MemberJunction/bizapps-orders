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
    type mjBizAppsOrdersExternalInvoiceEntity,
    type mjBizAppsOrdersExternalPaymentEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import { DispositionLabel } from '../panels/external-invoice-view';
import { FormatDate, FormatMoney } from '../panels/money-format';
import {
    CanReadOrdersEntity,
    ClampWidgetInteger,
    FiniteOrderNumber,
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

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersExternalInvoicingQueueWidgetComponent}. */
export const ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS = 'OrdersExternalInvoicingQueueWidget';

/** Default maximum queue items rendered inside the widget list. */
export const DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS = 6;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_EXTERNAL_QUEUE_ITEMS_CAP = 20;

/** Maximum rows fetched per entity in the single batched `RunViews` query. */
export const EXTERNAL_QUEUE_QUERY_LIMIT = 150;

/** Supported surface identifiers declared by {@link OrdersExternalInvoicingQueueWidgetComponent}. */
export type ExternalInvoicingQueueWidgetSurface = OrdersWidgetSurface | 'mobile';

/** External invoice status union derived from the generated entity class. */
export type ExternalInvoiceQueueStatus = mjBizAppsOrdersExternalInvoiceEntity['Status'];

/** External payment disposition union derived from the generated entity class. */
export type ExternalPaymentQueueDisposition = mjBizAppsOrdersExternalPaymentEntity['Disposition'];

/** Filter category identifiers displayed as interactive stat tiles. */
export type ExternalQueueCategory = 'failed-invoice' | 'sending-invoice' | 'payment-exception';

/** Narrow projection of `vwExternalInvoices` requested with `ResultType: 'simple'`. */
export interface ExternalInvoiceQueueRow {
    ID: mjBizAppsOrdersExternalInvoiceEntity['ID'];
    OrderHeaderID: mjBizAppsOrdersExternalInvoiceEntity['OrderHeaderID'];
    OrderHeader: mjBizAppsOrdersExternalInvoiceEntity['OrderHeader'];
    CompanyID: mjBizAppsOrdersExternalInvoiceEntity['CompanyID'];
    Company: mjBizAppsOrdersExternalInvoiceEntity['Company'];
    PaymentProvider: mjBizAppsOrdersExternalInvoiceEntity['PaymentProvider'];
    DocumentNumber: mjBizAppsOrdersExternalInvoiceEntity['DocumentNumber'];
    Amount: mjBizAppsOrdersExternalInvoiceEntity['Amount'];
    DueDate: DateCell;
    Status: ExternalInvoiceQueueStatus;
    LastError: mjBizAppsOrdersExternalInvoiceEntity['LastError'];
    LastSyncedAt: DateCell;
}

/** Narrow projection of `vwExternalPayments` requested with `ResultType: 'simple'`. */
export interface ExternalPaymentExceptionRow {
    ID: mjBizAppsOrdersExternalPaymentEntity['ID'];
    PaymentProvider: mjBizAppsOrdersExternalPaymentEntity['PaymentProvider'];
    ExternalPaymentRef: mjBizAppsOrdersExternalPaymentEntity['ExternalPaymentRef'];
    ExternalCustomerRef: mjBizAppsOrdersExternalPaymentEntity['ExternalCustomerRef'];
    Amount: mjBizAppsOrdersExternalPaymentEntity['Amount'];
    UnappliedAmount: mjBizAppsOrdersExternalPaymentEntity['UnappliedAmount'];
    PaymentDate: DateCell;
    Disposition: ExternalPaymentQueueDisposition;
    DispositionReason: mjBizAppsOrdersExternalPaymentEntity['DispositionReason'];
    PaymentHeaderID: mjBizAppsOrdersExternalPaymentEntity['PaymentHeaderID'];
    LastSeenAt: DateCell;
}

/** Unified queue item rendered inside the External Invoicing Queue widget list. */
export interface ExternalQueueListItem {
    Key: string;
    EntityName: string;
    RecordID: string;
    Category: ExternalQueueCategory;
    Reference: string;
    Title: string;
    BadgeLabel: string;
    StatusTone: OrdersPrimitiveTone;
    RowTone: OrdersPrimitiveTone;
    IconName: OrdersPrimitiveIcon;
    Amount: number;
    FormattedAmount: string;
    MetaLine: string;
    CompactMetaLine: string;
}

/** Computed aggregate summary across external invoice sends and external payment exceptions. */
export interface ExternalInvoicingQueueSummary {
    ReferenceDay: string;
    TotalItems: number;
    FailedInvoiceCount: number;
    SendingInvoiceCount: number;
    PaymentExceptionCount: number;
    InvoiceIssueTotal: number;
    FormattedInvoiceIssueTotal: string;
    PaymentExceptionTotal: number;
    FormattedPaymentExceptionTotal: string;
    OverallTone: OrdersPrimitiveTone;
    AllItems: readonly ExternalQueueListItem[];
    VisibleItems: readonly ExternalQueueListItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersExternalInvoicingQueueWidgetDiscoveryMetadata
    extends Omit<WidgetDiscoveryMetadata, 'SupportedSurfaces'> {
    readonly SupportedSurfaces: readonly ExternalInvoicingQueueWidgetSurface[];
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-paper-plane';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS;
    readonly supportedSurfaces: readonly ExternalInvoicingQueueWidgetSurface[];
    readonly defaultSizeClass: 'sm' | 'md' | 'lg' | 'wide' | 'tall';
    readonly defaultSpan: OrdersWidgetSpan;
    readonly sourceApp: typeof ORDERS_WIDGET_SOURCE_APP;
}

const BASE_WIDGET_SURFACES: readonly OrdersWidgetSurface[] = [
    'home',
    'dashboard',
    'tray',
];

const SUPPORTED_SURFACES: readonly ExternalInvoicingQueueWidgetSurface[] = [
    'home',
    'dashboard',
    'mobile',
    'tray',
];

type ExternalPaymentExceptionDisposition = Exclude<
    ExternalPaymentQueueDisposition,
    'Captured' | 'Ignored'
>;

const EXCEPTION_DISPOSITIONS: ReadonlyArray<ExternalPaymentExceptionDisposition> = [
    'Held',
    'Unmatched',
    'Refused',
    'Reapplied',
    'ReversalNeeded',
];

function isExceptionDisposition(
    disposition: ExternalPaymentQueueDisposition,
): disposition is ExternalPaymentExceptionDisposition {
    return (
        disposition === 'Held' ||
        disposition === 'Unmatched' ||
        disposition === 'Refused' ||
        disposition === 'Reapplied' ||
        disposition === 'ReversalNeeded'
    );
}

const EXTERNAL_QUEUE_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'External Invoicing Queue Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum queue items shown',
            description: 'Caps the number of external invoice and payment items rendered in the list.',
            minimum: 1,
            maximum: MAX_EXTERNAL_QUEUE_ITEMS_CAP,
            default: DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS,
        },
        companyId: {
            type: 'string',
            title: 'Company Filter',
            description: 'Optional owning Company UUID filter applied to external invoices.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS,
    {
        Name: 'OrdersExternalInvoicingQueue',
        Title: 'External Invoicing Queue',
        Description:
            'Failed or in-flight external invoices and payment exceptions awaiting review or reconciliation.',
        Icon: 'fa-solid fa-paper-plane',
        SupportedSurfaces: BASE_WIDGET_SURFACES,
        DefaultSizeClass: 'md',
        DefaultColSpan: 6,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS,
                description: 'Maximum number of external queue items displayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional Company UUID filter for external invoices.',
            },
        ],
        SettingsSchema: EXTERNAL_QUEUE_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersExternalInvoicingQueueWidgetComponent}. */
export const ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA: OrdersExternalInvoicingQueueWidgetDiscoveryMetadata =
    {
        ...BASE_DISCOVERY_METADATA,
        SupportedSurfaces: SUPPORTED_SURFACES,
        id: ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS,
        title: 'External Invoicing Queue',
        description:
            'Failed or in-flight external invoices and payment exceptions awaiting review or reconciliation.',
        category: 'Orders',
        icon: 'fa-solid fa-paper-plane',
        kind: 'compiled-angular',
        classRegistrationKey: ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS,
        supportedSurfaces: SUPPORTED_SURFACES,
        defaultSizeClass: 'md',
        defaultSpan: {
            colSpan: 6,
            rowSpan: 2,
        },
        sourceApp: ORDERS_WIDGET_SOURCE_APP,
    };

/** Narrow field projection of `vwExternalInvoices` requested with `ResultType: 'simple'`. */
export const EXTERNAL_INVOICE_QUEUE_FIELDS: ReadonlyArray<keyof ExternalInvoiceQueueRow> = [
    'ID',
    'OrderHeaderID',
    'OrderHeader',
    'CompanyID',
    'Company',
    'PaymentProvider',
    'DocumentNumber',
    'Amount',
    'DueDate',
    'Status',
    'LastError',
    'LastSyncedAt',
];

/** Narrow field projection of `vwExternalPayments` requested with `ResultType: 'simple'`. */
export const EXTERNAL_PAYMENT_EXCEPTION_FIELDS: ReadonlyArray<keyof ExternalPaymentExceptionRow> = [
    'ID',
    'PaymentProvider',
    'ExternalPaymentRef',
    'ExternalCustomerRef',
    'Amount',
    'UnappliedAmount',
    'PaymentDate',
    'Disposition',
    'DispositionReason',
    'PaymentHeaderID',
    'LastSeenAt',
];

/** Builds the `ExtraFilter` selecting failed or in-flight external invoices. */
export function BuildExternalInvoiceQueueFilter(options?: {
    companyId?: string | null;
}): string {
    const clauses: string[] = [`Status IN ('Failed', 'Sending')`];
    const companyId = options?.companyId?.trim() ?? '';
    if (companyId && IsValidUUID(companyId)) {
        clauses.push(`CompanyID = '${companyId}'`);
    }
    return clauses.join(' AND ');
}

/** Builds the `ExtraFilter` selecting external payments whose disposition awaits review. */
export function BuildExternalPaymentExceptionsFilter(): string {
    return `Disposition IN (${EXCEPTION_DISPOSITIONS.map((d) => `'${d}'`).join(', ')})`;
}

function categoryRank(category: ExternalQueueCategory): number {
    switch (category) {
        case 'failed-invoice':
            return 0;
        case 'payment-exception':
            return 1;
        case 'sending-invoice':
            return 2;
    }
}

/** Pure domain rollup summarizing failed/sending external invoices and external payment exceptions. */
export function BuildExternalInvoicingQueueSummary(options: {
    invoices: readonly ExternalInvoiceQueueRow[];
    payments?: readonly ExternalPaymentExceptionRow[];
    referenceDay?: string;
    maxItems?: number;
    activeCategory?: ExternalQueueCategory | null;
}): ExternalInvoicingQueueSummary {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS,
        1,
        MAX_EXTERNAL_QUEUE_ITEMS_CAP,
    );
    const activeCategory = options.activeCategory ?? null;

    let failedInvoiceCount = 0;
    let sendingInvoiceCount = 0;
    let paymentExceptionCount = 0;
    let invoiceIssueTotal = 0;
    let paymentExceptionTotal = 0;

    const items: ExternalQueueListItem[] = [];

    for (const inv of options.invoices) {
        if (inv.Status !== 'Failed' && inv.Status !== 'Sending') {
            continue;
        }
        const amount = FiniteOrderNumber(inv.Amount);
        const formattedAmount = FormatMoney(amount, { Round: true });
        invoiceIssueTotal += amount;
        const isFailed = inv.Status === 'Failed';
        if (isFailed) {
            failedInvoiceCount += 1;
        } else {
            sendingInvoiceCount += 1;
        }
        const dueLabel = FormatDate(inv.DueDate);
        const metaParts = [
            inv.PaymentProvider?.trim() || null,
            inv.LastError?.trim() || (isFailed ? 'Send failed' : 'In flight'),
            dueLabel !== '—' ? `Due ${dueLabel}` : null,
        ].filter((part): part is string => part !== null);

        items.push({
            Key: `inv-${inv.ID}`,
            EntityName: inv.OrderHeaderID ? MJO_ENTITIES.OrderHeader : MJO_ENTITIES.ExternalInvoice,
            RecordID: inv.OrderHeaderID || inv.ID,
            Category: isFailed ? 'failed-invoice' : 'sending-invoice',
            Reference: inv.DocumentNumber || 'INV',
            Title: inv.OrderHeader?.trim() || inv.Company?.trim() || inv.DocumentNumber || 'External Invoice',
            BadgeLabel: isFailed ? 'Failed' : 'Sending',
            StatusTone: isFailed ? 'error' : 'info',
            RowTone: isFailed ? 'error' : 'neutral',
            IconName: isFailed ? 'alert-triangle' : 'activity',
            Amount: amount,
            FormattedAmount: formattedAmount,
            MetaLine: metaParts.join(' · '),
            CompactMetaLine: `${formattedAmount} · ${isFailed ? 'Failed' : 'Sending'}`,
        });
    }

    for (const pmt of options.payments ?? []) {
        if (!isExceptionDisposition(pmt.Disposition)) {
            continue;
        }
        const amount = FiniteOrderNumber(pmt.UnappliedAmount || pmt.Amount);
        const formattedAmount = FormatMoney(amount, { Round: true });
        paymentExceptionCount += 1;
        paymentExceptionTotal += amount;
        const label = DispositionLabel(pmt.Disposition);
        const dateLabel = FormatDate(pmt.PaymentDate);
        const metaParts = [
            pmt.PaymentProvider?.trim() || null,
            pmt.DispositionReason?.trim() || label,
            dateLabel !== '—' ? dateLabel : null,
        ].filter((part): part is string => part !== null);

        const isError = pmt.Disposition === 'Refused' || pmt.Disposition === 'ReversalNeeded';
        items.push({
            Key: `pmt-${pmt.ID}`,
            EntityName: MJO_ENTITIES.ExternalPayment,
            RecordID: pmt.ID,
            Category: 'payment-exception',
            Reference: pmt.ExternalPaymentRef || 'EXT-PMT',
            Title: pmt.ExternalCustomerRef?.trim() || pmt.ExternalPaymentRef || 'External Payment',
            BadgeLabel: label,
            StatusTone: isError ? 'error' : 'warning',
            RowTone: isError ? 'error' : 'warning',
            IconName: isError ? 'alert-triangle' : 'info',
            Amount: amount,
            FormattedAmount: formattedAmount,
            MetaLine: metaParts.join(' · '),
            CompactMetaLine: `${formattedAmount} · ${label}`,
        });
    }

    items.sort(
        (a, b) =>
            categoryRank(a.Category) - categoryRank(b.Category) ||
            b.Amount - a.Amount ||
            a.Reference.localeCompare(b.Reference),
    );

    const filteredItems = activeCategory
        ? items.filter((item) => item.Category === activeCategory)
        : items;

    const overallTone: OrdersPrimitiveTone =
        failedInvoiceCount > 0
            ? 'error'
            : paymentExceptionCount > 0
              ? 'warning'
              : sendingInvoiceCount > 0
                ? 'info'
                : 'success';

    return {
        ReferenceDay: referenceDay,
        TotalItems: items.length,
        FailedInvoiceCount: failedInvoiceCount,
        SendingInvoiceCount: sendingInvoiceCount,
        PaymentExceptionCount: paymentExceptionCount,
        InvoiceIssueTotal: invoiceIssueTotal,
        FormattedInvoiceIssueTotal: FormatMoney(invoiceIssueTotal, { Round: true }),
        PaymentExceptionTotal: paymentExceptionTotal,
        FormattedPaymentExceptionTotal: FormatMoney(paymentExceptionTotal, { Round: true }),
        OverallTone: overallTone,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget surfacing failed/in-flight external invoices
 * and external payment exceptions across `home`, `dashboard`, `mobile`, and `tray` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-external-invoicing-queue-widget',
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
            class="oeiqw-surface"
            [class.oeiqw-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="External Invoicing Queue">
            <header mjSurfaceHeader class="oeiqw-header">
                <div class="oeiqw-title-group">
                    <span class="oeiqw-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-paper-plane"></i>
                    </span>
                    <div class="oeiqw-title-stack">
                        <h3 class="oeiqw-title">External Invoicing Queue</h3>
                        @if (!IsCompactSurface) {
                            <span class="oeiqw-subtitle">Invoices and payment exceptions as of {{ Summary.ReferenceDay }}</span>
                        }
                    </div>
                </div>
                <div class="oeiqw-header-actions">
                    <mj-badge [Tone]="Summary.OverallTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalItems }} open
                    </mj-badge>
                    @if (ActiveCategoryLabel) {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear external queue filter"
                            (Activated)="ClearCategoryFilter()">
                            {{ ActiveCategoryLabel }} ×
                        </mj-badge>
                    }
                    <mj-badge
                        Tone="neutral"
                        Variant="outline"
                        Size="xs"
                        [Pill]="true"
                        [Interactive]="true"
                        AriaLabel="Refresh External Invoicing Queue"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="oeiqw-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="oeiqw-summary-card">
                    <div mjCardBody class="oeiqw-metrics-strip">
                        <mj-metric
                            Label="Invoice Queue"
                            [Value]="Summary.FormattedInvoiceIssueTotal"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.FailedInvoiceCount > 0 ? 'error' : 'neutral'" />
                        <mj-metric
                            Label="Payment Exceptions"
                            [Value]="Summary.FormattedPaymentExceptionTotal"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.PaymentExceptionCount > 0 ? 'warning' : 'neutral'" />
                    </div>
                </mj-card>

                <div class="oeiqw-kpi-grid" role="group" aria-label="External invoicing queue filters">
                    <mj-stat-tile
                        class="oeiqw-kpi-tile"
                        Label="Failed Sends"
                        [Value]="Summary.FailedInvoiceCount"
                        IconName="alert-triangle"
                        [IconTone]="Summary.FailedInvoiceCount > 0 ? 'error' : 'neutral'"
                        [Tone]="Summary.FailedInvoiceCount > 0 ? 'error' : 'neutral'"
                        [BadgeText]="IsCompactSurface ? null : (Summary.FailedInvoiceCount > 0 ? 'Needs retry' : 'Clear')"
                        [BadgeTone]="Summary.FailedInvoiceCount > 0 ? 'error' : 'success'"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveCategory === 'failed-invoice'"
                        [AriaLabel]="'Filter failed external invoice sends: ' + Summary.FailedInvoiceCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleCategory('failed-invoice')" />

                    <mj-stat-tile
                        class="oeiqw-kpi-tile"
                        Label="Sending"
                        [Value]="Summary.SendingInvoiceCount"
                        IconName="activity"
                        [IconTone]="Summary.SendingInvoiceCount > 0 ? 'info' : 'neutral'"
                        [Tone]="Summary.SendingInvoiceCount > 0 ? 'info' : 'neutral'"
                        [BadgeText]="IsCompactSurface ? null : (Summary.SendingInvoiceCount > 0 ? 'In flight' : 'Idle')"
                        [BadgeTone]="Summary.SendingInvoiceCount > 0 ? 'info' : 'neutral'"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveCategory === 'sending-invoice'"
                        [AriaLabel]="'Filter in-flight external invoices: ' + Summary.SendingInvoiceCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleCategory('sending-invoice')" />

                    <mj-stat-tile
                        class="oeiqw-kpi-tile"
                        Label="Exceptions"
                        [Value]="Summary.PaymentExceptionCount"
                        IconName="info"
                        [IconTone]="Summary.PaymentExceptionCount > 0 ? 'warning' : 'success'"
                        [Tone]="Summary.PaymentExceptionCount > 0 ? 'warning' : 'success'"
                        [BadgeText]="IsCompactSurface ? null : (Summary.PaymentExceptionCount > 0 ? 'Reconcile' : 'Clean')"
                        [BadgeTone]="Summary.PaymentExceptionCount > 0 ? 'warning' : 'success'"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveCategory === 'payment-exception'"
                        [AriaLabel]="'Filter external payment exceptions: ' + Summary.PaymentExceptionCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleCategory('payment-exception')" />
                </div>

                @if (IsLoading && Summary.TotalItems === 0) {
                    <mj-surface class="oeiqw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="oeiqw-state-text">Loading external invoicing queue…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="oeiqw-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="oeiqw-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading external invoicing queue"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="oeiqw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="oeiqw-state-text">
                                    {{ ActiveCategory ? 'No items in this queue category.' : 'All external invoices and payments clear.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="oeiqw-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="oeiqw-row-list" role="listbox" aria-label="External invoicing queue items">
                            @for (item of Summary.VisibleItems; track item.Key) {
                                <mj-row
                                    class="oeiqw-queue-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.RowTone"
                                    (AfterSelect)="OnOpenItem(item)">
                                    <span mjRowLeading class="oeiqw-row-leading" aria-hidden="true">
                                        <mj-icon
                                            [Name]="item.IconName"
                                            Size="sm"
                                            [Tone]="item.StatusTone"
                                            [Decorative]="true" />
                                    </span>
                                    <div mjRowContent class="oeiqw-row-content">
                                        <div class="oeiqw-row-heading">
                                            <span class="oeiqw-row-title">{{ item.Title }}</span>
                                            @if (!IsCompactSurface) {
                                                <span class="oeiqw-row-ref">{{ item.Reference }}</span>
                                            }
                                        </div>
                                        <span class="oeiqw-row-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="oeiqw-row-trailing">
                                        @if (!IsCompactSurface) {
                                            <span class="oeiqw-row-amount">{{ item.FormattedAmount }}</span>
                                        }
                                        <mj-badge
                                            [Tone]="item.StatusTone"
                                            Variant="subtle"
                                            Size="xs"
                                            [Pill]="true">
                                            {{ item.BadgeLabel }}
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

            .oeiqw-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                width: 100%;
                min-width: 0;
            }

            .oeiqw-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .oeiqw-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .oeiqw-header-icon {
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

            .oeiqw-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .oeiqw-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .oeiqw-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .oeiqw-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .oeiqw-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                min-width: 0;
            }

            .oeiqw-summary-card {
                width: 100%;
                min-width: 0;
            }

            .oeiqw-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .oeiqw-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .oeiqw-kpi-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(8rem, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .oeiqw-kpi-tile {
                min-width: 0;
            }

            .oeiqw-list-surface {
                width: 100%;
                min-width: 0;
            }

            .oeiqw-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .oeiqw-queue-row {
                min-width: 0;
            }

            .oeiqw-row-leading {
                display: inline-flex;
                align-items: center;
                justify-content: center;
            }

            .oeiqw-row-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .oeiqw-row-heading {
                display: flex;
                align-items: baseline;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .oeiqw-row-title {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .oeiqw-row-ref {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                white-space: nowrap;
                flex-shrink: 0;
            }

            .oeiqw-row-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .oeiqw-row-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .oeiqw-row-amount {
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
                white-space: nowrap;
            }

            .oeiqw-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .oeiqw-header {
                    align-items: flex-start;
                }

                .oeiqw-metrics-strip,
                .oeiqw-kpi-grid {
                    grid-template-columns: 1fr;
                }

                .oeiqw-row-trailing {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `,
    ],
})
export class OrdersExternalInvoicingQueueWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersExternalInvoicingQueueWidgetDiscoveryMetadata =
        ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedInvoices: ExternalInvoiceQueueRow[] = [];
    private loadedPayments: ExternalPaymentExceptionRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'md';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = EXTERNAL_QUEUE_SETTINGS_SCHEMA;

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

    @Input() public MaxItems: number = DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> =
        new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveCategory: ExternalQueueCategory | null = null;
    public Summary: ExternalInvoicingQueueSummary = BuildExternalInvoicingQueueSummary({
        invoices: [],
        payments: [],
        maxItems: DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS,
        activeCategory: null,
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
            this.settingsSchema = value.settingsSchema ?? EXTERNAL_QUEUE_SETTINGS_SCHEMA;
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
            defaultValue: DEFAULT_MAX_EXTERNAL_QUEUE_ITEMS,
            min: 1,
            max: MAX_EXTERNAL_QUEUE_ITEMS_CAP,
        });
    }

    /** Effective optional Company UUID filter applied to external invoices. */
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

    /** Human-readable label for the active category filter badge, or `null` when unfiltered. */
    public get ActiveCategoryLabel(): string | null {
        switch (this.ActiveCategory) {
            case 'failed-invoice':
                return 'Failed Sends';
            case 'sending-invoice':
                return 'Sending';
            case 'payment-exception':
                return 'Exceptions';
            default:
                return null;
        }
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

    /** Toggles filtering the queue list to a single category. */
    public ToggleCategory(category: ExternalQueueCategory): void {
        this.ActiveCategory = this.ActiveCategory === category ? null : category;
        this.rebuildSummary();
    }

    /** Clears the active category filter. */
    public ClearCategoryFilter(): void {
        if (this.ActiveCategory !== null) {
            this.ActiveCategory = null;
            this.rebuildSummary();
        }
    }

    /** Loads external invoices and payment exceptions in one batched `RunViews` roundtrip. */
    public override async loadContent(): Promise<void> {
        const seq = ++this.loadSequence;
        this.ErrorMessage = null;

        const provider: IMetadataProvider | null = this.ProviderToUse ?? null;
        const canReadInvoices = Boolean(
            provider && CanReadOrdersEntity(provider, MJO_ENTITIES.ExternalInvoice),
        );
        const canReadPayments = Boolean(
            provider && CanReadOrdersEntity(provider, MJO_ENTITIES.ExternalPayment),
        );

        if (!provider || (!canReadInvoices && !canReadPayments)) {
            this.loadedInvoices = [];
            this.loadedPayments = [];
            this.rebuildSummary();
            return;
        }

        this.IsLoading = true;
        this.cdr.markForCheck();

        try {
            const rv = RunView.FromMetadataProvider(provider);
            const batch: RunViewParams[] = [];
            let invoiceIdx = -1;
            let paymentIdx = -1;

            if (canReadInvoices) {
                invoiceIdx = batch.length;
                batch.push({
                    EntityName: MJO_ENTITIES.ExternalInvoice,
                    Fields: [...EXTERNAL_INVOICE_QUEUE_FIELDS],
                    ExtraFilter: BuildExternalInvoiceQueueFilter({
                        companyId: this.EffectiveCompanyId,
                    }),
                    OrderBy: 'LastSyncedAt DESC, DocumentNumber ASC',
                    MaxRows: EXTERNAL_QUEUE_QUERY_LIMIT,
                    ResultType: 'simple',
                });
            }

            if (canReadPayments) {
                paymentIdx = batch.length;
                batch.push({
                    EntityName: MJO_ENTITIES.ExternalPayment,
                    Fields: [...EXTERNAL_PAYMENT_EXCEPTION_FIELDS],
                    ExtraFilter: BuildExternalPaymentExceptionsFilter(),
                    OrderBy: 'LastSeenAt DESC, ExternalPaymentRef ASC',
                    MaxRows: EXTERNAL_QUEUE_QUERY_LIMIT,
                    ResultType: 'simple',
                });
            }

            const results = await rv.RunViews<ExternalInvoiceQueueRow | ExternalPaymentExceptionRow>(
                batch,
                provider.CurrentUser,
            );
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            if (invoiceIdx >= 0) {
                const invRes = results?.[invoiceIdx];
                if (!invRes || !invRes.Success) {
                    throw new Error(
                        invRes?.ErrorMessage || 'Unable to load external invoice queue.',
                    );
                }
                this.loadedInvoices = (invRes.Results ?? []) as ExternalInvoiceQueueRow[];
            } else {
                this.loadedInvoices = [];
            }

            if (paymentIdx >= 0) {
                const pmtRes = results?.[paymentIdx];
                if (!pmtRes || !pmtRes.Success) {
                    throw new Error(
                        pmtRes?.ErrorMessage || 'Unable to load external payment exceptions.',
                    );
                }
                this.loadedPayments = (pmtRes.Results ?? []) as ExternalPaymentExceptionRow[];
            } else {
                this.loadedPayments = [];
            }

            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load external invoicing queue.';
            this.loadedInvoices = [];
            this.loadedPayments = [];
            this.rebuildSummary();
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    /** Emits an upward open-record intent for the selected queue item. */
    public OnOpenItem(item: Pick<ExternalQueueListItem, 'EntityName' | 'RecordID'>): void {
        if (!item.RecordID || !item.EntityName) {
            return;
        }
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenEntityRecord(item.EntityName, item.RecordID, 'view');
            return;
        }
        const request: OrdersWidgetOpenRecordRequest = {
            entityName: item.EntityName,
            primaryKey: [{ fieldName: 'ID', value: item.RecordID }],
            openMode: 'default',
        };
        if (this._widgetHostProps?.onOpenRecord) {
            void this._widgetHostProps.onOpenRecord(request);
            return;
        }
        if (this.navigationService && typeof this.navigationService.OpenEntityRecord === 'function') {
            this.navigationService.OpenEntityRecord(
                item.EntityName,
                CompositeKey.FromID(item.RecordID),
            );
            return;
        }
        void this.onOpenRecord(request);
    }

    private rebuildSummary(): void {
        this.Summary = BuildExternalInvoicingQueueSummary({
            invoices: this.loadedInvoices,
            payments: this.loadedPayments,
            maxItems: this.EffectiveMaxItems,
            activeCategory: this.ActiveCategory,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersExternalInvoicingQueueWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersExternalInvoicingQueueWidget(): void {
    void OrdersExternalInvoicingQueueWidgetComponent;
}
