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
    DaysOverdue,
    IsOverdue,
    Today,
    ToISODate,
    type DateCell,
    type mjBizAppsOrdersOrderHeaderEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import { NextDueDayOf } from '../panels/aging-bar.component';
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

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersRevenuePipelineWidgetComponent}. */
export const ORDERS_REVENUE_PIPELINE_WIDGET_CLASS = 'OrdersRevenuePipelineWidget';

/** Default maximum pipeline orders displayed inside the widget list. */
export const DEFAULT_MAX_REVENUE_PIPELINE_ITEMS = 6;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_REVENUE_PIPELINE_ITEMS_CAP = 20;

/** Maximum rows fetched in the batched `RunViews` query (`ResultType: 'simple'`). */
export const REVENUE_PIPELINE_QUERY_LIMIT = 200;

/** Canonical stage identifiers in the Orders Revenue Pipeline. */
export type RevenuePipelineStageId = 'draft' | 'quoted' | 'confirmed' | 'overdue';

/** Order header commercial status union derived from the generated entity class. */
export type PipelineOrderStatus = mjBizAppsOrdersOrderHeaderEntity['Status'];

/** Narrow projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export interface RevenuePipelineOrderRow {
    ID: mjBizAppsOrdersOrderHeaderEntity['ID'];
    OrderNumber: mjBizAppsOrdersOrderHeaderEntity['OrderNumber'];
    Status: PipelineOrderStatus;
    FulfillmentStatus: mjBizAppsOrdersOrderHeaderEntity['FulfillmentStatus'];
    OrderDate: DateCell;
    DueDate: DateCell;
    NextDueDate?: DateCell;
    TotalGross: mjBizAppsOrdersOrderHeaderEntity['TotalGross'];
    Balance: mjBizAppsOrdersOrderHeaderEntity['Balance'];
    BillToOrganizationID: mjBizAppsOrdersOrderHeaderEntity['BillToOrganizationID'];
    BillToOrganization: mjBizAppsOrdersOrderHeaderEntity['BillToOrganization'];
    BillToPersonID: mjBizAppsOrdersOrderHeaderEntity['BillToPersonID'];
    BillToPerson: mjBizAppsOrdersOrderHeaderEntity['BillToPerson'];
    CompanyID: mjBizAppsOrdersOrderHeaderEntity['CompanyID'];
    Company: mjBizAppsOrdersOrderHeaderEntity['Company'];
}

/** View model for one commercial stage `<mj-stat-tile>` in the revenue pipeline. */
export interface RevenuePipelineStageViewModel {
    Id: RevenuePipelineStageId;
    Label: string;
    Count: number;
    TotalAmount: number;
    FormattedAmount: string;
    Tone: OrdersPrimitiveTone;
    IconName: OrdersPrimitiveIcon;
    BadgeText: string;
    Hint: string;
}

/** Single classified order item rendered in the revenue pipeline list. */
export interface RevenuePipelineOrderItem {
    ID: string;
    OrderNumber: string;
    CustomerName: string;
    StageId: RevenuePipelineStageId;
    StageLabel: string;
    StageTone: OrdersPrimitiveTone;
    RowTone: OrdersPrimitiveTone;
    TotalGross: number;
    FormattedTotal: string;
    Balance: number;
    FormattedBalance: string;
    MetaLine: string;
    CompactMetaLine: string;
    DaysPastDue: number;
}

/** Computed commercial revenue pipeline summary across all four stages and visible rows. */
export interface RevenuePipelineSummary {
    ReferenceDay: string;
    TotalOrders: number;
    PipelineTotal: number;
    FormattedPipelineTotal: string;
    OpenBalanceTotal: number;
    FormattedOpenBalance: string;
    OverdueTotal: number;
    OverdueCount: number;
    HealthTone: OrdersPrimitiveTone;
    Stages: readonly RevenuePipelineStageViewModel[];
    AllItems: readonly RevenuePipelineOrderItem[];
    VisibleItems: readonly RevenuePipelineOrderItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersRevenuePipelineWidgetDiscoveryMetadata extends WidgetDiscoveryMetadata {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-cart-shopping';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_REVENUE_PIPELINE_WIDGET_CLASS;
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

const REVENUE_PIPELINE_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Orders Revenue Pipeline Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum orders shown',
            description: 'Caps the number of revenue pipeline orders rendered in the list.',
            minimum: 1,
            maximum: MAX_REVENUE_PIPELINE_ITEMS_CAP,
            default: DEFAULT_MAX_REVENUE_PIPELINE_ITEMS,
        },
        companyId: {
            type: 'string',
            title: 'Company Filter',
            description: 'Optional owning Company UUID filter for pipeline orders.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_REVENUE_PIPELINE_WIDGET_CLASS,
    {
        Name: 'OrdersRevenuePipeline',
        Title: 'Orders Revenue Pipeline',
        Description:
            'Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.',
        Icon: 'fa-solid fa-cart-shopping',
        SupportedSurfaces: SUPPORTED_SURFACES,
        DefaultSizeClass: 'md',
        DefaultColSpan: 6,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_REVENUE_PIPELINE_ITEMS,
                description: 'Maximum number of pipeline orders displayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional Company UUID filter for pipeline orders.',
            },
        ],
        SettingsSchema: REVENUE_PIPELINE_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersRevenuePipelineWidgetComponent}. */
export const ORDERS_REVENUE_PIPELINE_WIDGET_METADATA: OrdersRevenuePipelineWidgetDiscoveryMetadata = {
    ...BASE_DISCOVERY_METADATA,
    id: ORDERS_REVENUE_PIPELINE_WIDGET_CLASS,
    title: 'Orders Revenue Pipeline',
    description:
        'Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.',
    category: 'Orders',
    icon: 'fa-solid fa-cart-shopping',
    kind: 'compiled-angular',
    classRegistrationKey: ORDERS_REVENUE_PIPELINE_WIDGET_CLASS,
    supportedSurfaces: SUPPORTED_SURFACES,
    defaultSizeClass: 'md',
    defaultSpan: {
        colSpan: 6,
        rowSpan: 2,
    },
    sourceApp: ORDERS_WIDGET_SOURCE_APP,
};

/** Narrow field projection requested with `ResultType: 'simple'`. */
export const REVENUE_PIPELINE_FIELDS: ReadonlyArray<keyof RevenuePipelineOrderRow> = [
    'ID',
    'OrderNumber',
    'Status',
    'FulfillmentStatus',
    'OrderDate',
    'DueDate',
    'NextDueDate',
    'TotalGross',
    'Balance',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
    'CompanyID',
    'Company',
];

/** Default sort: newest order date first, then order number descending. */
export const REVENUE_PIPELINE_ORDER = 'OrderDate DESC, OrderNumber DESC';

/**
 * Builds the single batched `ExtraFilter` covering all active pipeline stages in one `RunViews`
 * query rather than issuing per-stage queries.
 */
export function BuildRevenuePipelineFilter(options?: {
    organizationId?: string | null;
    companyId?: string | null;
}): string {
    const clauses: string[] = [`Status <> 'Voided'`];
    const orgId = options?.organizationId?.trim() ?? '';
    if (orgId && IsValidUUID(orgId)) {
        clauses.push(`BillToOrganizationID = '${orgId}'`);
    }
    const companyId = options?.companyId?.trim() ?? '';
    if (companyId && IsValidUUID(companyId)) {
        clauses.push(`CompanyID = '${companyId}'`);
    }
    return clauses.join(' AND ');
}

/** Classifies a single non-voided order row into its revenue pipeline stage. */
export function ClassifyRevenuePipelineStage(
    row: Pick<RevenuePipelineOrderRow, 'Status' | 'Balance' | 'DueDate' | 'NextDueDate'>,
    referenceDay: string,
): RevenuePipelineStageId {
    if (row.Status === 'Draft') return 'draft';
    if (row.Status === 'Quoted') return 'quoted';
    const dueIso = ToISODate(NextDueDayOf(row));
    if (IsOverdue({ Status: row.Status, Balance: row.Balance, DueDateISO: dueIso }, referenceDay)) {
        return 'overdue';
    }
    return 'confirmed';
}

function stageSortRank(stage: RevenuePipelineStageId): number {
    switch (stage) {
        case 'overdue':
            return 0;
        case 'quoted':
            return 1;
        case 'draft':
            return 2;
        case 'confirmed':
            return 3;
    }
}

function toOrderItem(
    row: RevenuePipelineOrderRow,
    referenceDay: string,
): RevenuePipelineOrderItem {
    const stageId = ClassifyRevenuePipelineStage(row, referenceDay);
    const totalGross = FiniteOrderNumber(row.TotalGross);
    const balance = FiniteOrderNumber(row.Balance);
    const customerName = FormatOrderCustomerName(row);
    const dueCell = NextDueDayOf(row);
    const dueIso = ToISODate(dueCell);
    const daysPastDue =
        stageId === 'overdue'
            ? DaysOverdue({ Status: row.Status, Balance: balance, DueDateISO: dueIso }, referenceDay)
            : 0;
    const formattedTotal = FormatMoney(totalGross, { Round: true });
    const formattedBalance = FormatMoney(balance, { Round: true });

    let stageLabel = 'Confirmed';
    let stageTone: OrdersPrimitiveTone = 'success';
    let rowTone: OrdersPrimitiveTone = 'neutral';
    if (stageId === 'overdue') {
        stageLabel = daysPastDue > 0 ? `${daysPastDue}d overdue` : 'Overdue';
        stageTone = 'error';
        rowTone = 'error';
    } else if (stageId === 'quoted') {
        stageLabel = 'Quoted';
        stageTone = 'info';
    } else if (stageId === 'draft') {
        stageLabel = 'Draft';
        stageTone = 'neutral';
    } else if (balance > 0) {
        stageLabel = 'Open Balance';
        stageTone = 'info';
    }

    const orderDateLabel = FormatDate(row.OrderDate);
    const dueDateLabel = FormatDate(dueCell);
    const metaParts = [
        row.Company?.trim() || null,
        orderDateLabel !== '—' ? `Ordered ${orderDateLabel}` : null,
        dueDateLabel !== '—' && balance > 0 ? `Due ${dueDateLabel}` : null,
    ].filter((part): part is string => part !== null);

    const compactMetaLine =
        stageId === 'overdue' && balance > 0
            ? `${formattedBalance} due`
            : `${formattedTotal} · ${orderDateLabel !== '—' ? orderDateLabel : stageLabel}`;

    return {
        ID: row.ID,
        OrderNumber: row.OrderNumber || 'ORD',
        CustomerName: customerName,
        StageId: stageId,
        StageLabel: stageLabel,
        StageTone: stageTone,
        RowTone: rowTone,
        TotalGross: totalGross,
        FormattedTotal: formattedTotal,
        Balance: balance,
        FormattedBalance: formattedBalance,
        MetaLine: metaParts.join(' · ') || 'Commercial order',
        CompactMetaLine: compactMetaLine,
        DaysPastDue: daysPastDue,
    };
}

/**
 * Pure domain rollup computing stage totals, pipeline value, open receivables, and ranked order rows.
 */
export function BuildRevenuePipelineSummary(options: {
    rows: readonly RevenuePipelineOrderRow[];
    referenceDay?: string;
    maxItems?: number;
    activeStage?: RevenuePipelineStageId | null;
}): RevenuePipelineSummary {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_REVENUE_PIPELINE_ITEMS,
        1,
        MAX_REVENUE_PIPELINE_ITEMS_CAP,
    );
    const activeStage = options.activeStage ?? null;

    const liveRows = options.rows.filter((row) => row.Status !== 'Voided');
    const items = liveRows.map((row) => toOrderItem(row, referenceDay));

    const stageStats: Record<RevenuePipelineStageId, { count: number; total: number }> = {
        draft: { count: 0, total: 0 },
        quoted: { count: 0, total: 0 },
        confirmed: { count: 0, total: 0 },
        overdue: { count: 0, total: 0 },
    };

    let pipelineTotal = 0;
    let openBalanceTotal = 0;
    let overdueTotal = 0;

    for (const item of items) {
        pipelineTotal += item.TotalGross;
        if (item.StageId !== 'draft' && item.StageId !== 'quoted' && item.Balance > 0) {
            openBalanceTotal += item.Balance;
        }
        if (item.StageId === 'overdue') {
            overdueTotal += Math.max(0, item.Balance);
        }
        const bucket = stageStats[item.StageId];
        bucket.count += 1;
        bucket.total += item.StageId === 'overdue' ? Math.max(0, item.Balance) : item.TotalGross;
    }

    items.sort(
        (a, b) =>
            stageSortRank(a.StageId) - stageSortRank(b.StageId) ||
            b.DaysPastDue - a.DaysPastDue ||
            b.TotalGross - a.TotalGross ||
            a.OrderNumber.localeCompare(b.OrderNumber),
    );

    const stages: RevenuePipelineStageViewModel[] = [
        {
            Id: 'draft',
            Label: 'Draft',
            Count: stageStats.draft.count,
            TotalAmount: stageStats.draft.total,
            FormattedAmount: FormatMoney(stageStats.draft.total, { Round: true }),
            Tone: 'neutral',
            IconName: 'activity',
            BadgeText: `${stageStats.draft.count} ${stageStats.draft.count === 1 ? 'order' : 'orders'}`,
            Hint: 'Draft orders awaiting quote or confirmation',
        },
        {
            Id: 'quoted',
            Label: 'Quoted',
            Count: stageStats.quoted.count,
            TotalAmount: stageStats.quoted.total,
            FormattedAmount: FormatMoney(stageStats.quoted.total, { Round: true }),
            Tone: 'info',
            IconName: 'chart-line',
            BadgeText: `${stageStats.quoted.count} ${stageStats.quoted.count === 1 ? 'quote' : 'quotes'}`,
            Hint: 'Open commercial quotes pending confirmation',
        },
        {
            Id: 'confirmed',
            Label: 'Confirmed',
            Count: stageStats.confirmed.count,
            TotalAmount: stageStats.confirmed.total,
            FormattedAmount: FormatMoney(stageStats.confirmed.total, { Round: true }),
            Tone: 'success',
            IconName: 'check',
            BadgeText: `${stageStats.confirmed.count} active`,
            Hint: 'Confirmed orders current or settled',
        },
        {
            Id: 'overdue',
            Label: 'Overdue',
            Count: stageStats.overdue.count,
            TotalAmount: stageStats.overdue.total,
            FormattedAmount: FormatMoney(stageStats.overdue.total, { Round: true }),
            Tone: stageStats.overdue.count > 0 ? 'error' : 'neutral',
            IconName: 'alert-triangle',
            BadgeText:
                stageStats.overdue.count > 0
                    ? `${stageStats.overdue.count} past due`
                    : 'None late',
            Hint: 'Confirmed orders with past-due unpaid installments or balances',
        },
    ];

    const filteredItems = activeStage
        ? items.filter((item) => item.StageId === activeStage)
        : items;

    const healthTone: OrdersPrimitiveTone =
        stageStats.overdue.count > 0
            ? 'error'
            : stageStats.quoted.count > 0
              ? 'info'
              : items.length > 0
                ? 'success'
                : 'neutral';

    return {
        ReferenceDay: referenceDay,
        TotalOrders: items.length,
        PipelineTotal: pipelineTotal,
        FormattedPipelineTotal: FormatMoney(pipelineTotal, { Round: true }),
        OpenBalanceTotal: openBalanceTotal,
        FormattedOpenBalance: FormatMoney(openBalanceTotal, { Round: true }),
        OverdueTotal: overdueTotal,
        OverdueCount: stageStats.overdue.count,
        HealthTone: healthTone,
        Stages: stages,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget displaying commercial order revenue stages
 * (Draft, Quoted, Confirmed, Overdue) across `home`, `dashboard`, and `desktop-widget` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_REVENUE_PIPELINE_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-revenue-pipeline-widget',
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
            class="orpw-surface"
            [class.orpw-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="Orders Revenue Pipeline">
            <header mjSurfaceHeader class="orpw-header">
                <div class="orpw-title-group">
                    <span class="orpw-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-cart-shopping"></i>
                    </span>
                    <div class="orpw-title-stack">
                        <h3 class="orpw-title">Orders Revenue Pipeline</h3>
                        @if (!IsCompactSurface) {
                            <span class="orpw-subtitle">Commercial stages as of {{ Summary.ReferenceDay }}</span>
                        }
                    </div>
                </div>
                <div class="orpw-header-actions">
                    <mj-badge [Tone]="Summary.HealthTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalOrders }} {{ Summary.TotalOrders === 1 ? 'order' : 'orders' }}
                    </mj-badge>
                    @if (ActiveStageLabel) {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear pipeline stage filter"
                            (Activated)="ClearStageFilter()">
                            {{ ActiveStageLabel }} ×
                        </mj-badge>
                    }
                    <mj-badge
                        Tone="neutral"
                        Variant="outline"
                        Size="xs"
                        [Pill]="true"
                        [Interactive]="true"
                        AriaLabel="Refresh Orders Revenue Pipeline"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="orpw-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="orpw-summary-card">
                    <div mjCardBody class="orpw-metrics-strip">
                        <mj-metric
                            Label="Pipeline Volume"
                            [Value]="Summary.FormattedPipelineTotal"
                            Size="sm"
                            Density="sm"
                            Tone="info" />
                        <mj-metric
                            Label="Open Receivable"
                            [Value]="Summary.FormattedOpenBalance"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.OverdueCount > 0 ? 'warning' : 'neutral'" />
                    </div>
                </mj-card>

                <div class="orpw-stage-grid" role="group" aria-label="Revenue pipeline stages">
                    @for (stage of Summary.Stages; track stage.Id) {
                        <mj-stat-tile
                            class="orpw-stage-tile"
                            [Label]="stage.Label"
                            [Value]="stage.FormattedAmount"
                            [IconName]="stage.IconName"
                            [IconTone]="stage.Tone"
                            [Tone]="stage.Tone"
                            [BadgeText]="IsCompactSurface ? null : stage.BadgeText"
                            [BadgeTone]="stage.Tone"
                            BadgeVariant="subtle"
                            [Interactive]="true"
                            [Selected]="ActiveStage === stage.Id"
                            [AriaLabel]="stage.Hint + ': ' + stage.FormattedAmount"
                            [Size]="IsCompactSurface ? 'xs' : 'sm'"
                            Level="elevated"
                            Elevation="sm"
                            (AfterActivate)="ToggleStage(stage.Id)" />
                    }
                </div>

                @if (IsLoading && Summary.TotalOrders === 0) {
                    <mj-surface class="orpw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orpw-state-text">Loading orders revenue pipeline…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="orpw-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="orpw-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading orders revenue pipeline"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="orpw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orpw-state-text">
                                    {{ ActiveStage ? 'No orders in this pipeline stage.' : 'No active orders in pipeline.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="orpw-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="orpw-row-list" role="listbox" aria-label="Pipeline orders">
                            @for (item of Summary.VisibleItems; track item.ID) {
                                <mj-row
                                    class="orpw-order-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.RowTone"
                                    (AfterSelect)="OnOpenOrder(item.ID)">
                                    <span mjRowLeading class="orpw-order-num">{{ item.OrderNumber }}</span>
                                    <div mjRowContent class="orpw-order-content">
                                        <span class="orpw-order-customer">{{ item.CustomerName }}</span>
                                        <span class="orpw-order-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="orpw-order-trailing">
                                        @if (!IsCompactSurface) {
                                            <span class="orpw-order-amount">{{ item.FormattedTotal }}</span>
                                        }
                                        <mj-badge
                                            [Tone]="item.StageTone"
                                            Variant="subtle"
                                            Size="xs"
                                            [Pill]="true">
                                            {{ item.StageLabel }}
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

            .orpw-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                width: 100%;
                min-width: 0;
            }

            .orpw-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .orpw-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orpw-header-icon {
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

            .orpw-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .orpw-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .orpw-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orpw-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .orpw-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                min-width: 0;
            }

            .orpw-summary-card {
                width: 100%;
                min-width: 0;
            }

            .orpw-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orpw-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .orpw-stage-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(8.5rem, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orpw-compact .orpw-stage-grid {
                grid-template-columns: repeat(2, minmax(0, 1fr));
            }

            .orpw-stage-tile {
                min-width: 0;
            }

            .orpw-list-surface {
                width: 100%;
                min-width: 0;
            }

            .orpw-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .orpw-order-row {
                min-width: 0;
            }

            .orpw-order-num {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                white-space: nowrap;
            }

            .orpw-order-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .orpw-order-customer {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orpw-order-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orpw-order-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .orpw-order-amount {
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
                white-space: nowrap;
            }

            .orpw-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .orpw-header {
                    align-items: flex-start;
                }

                .orpw-metrics-strip,
                .orpw-stage-grid,
                .orpw-compact .orpw-stage-grid {
                    grid-template-columns: 1fr;
                }

                .orpw-order-trailing {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `
    ],
})
export class OrdersRevenuePipelineWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersRevenuePipelineWidgetDiscoveryMetadata =
        ORDERS_REVENUE_PIPELINE_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedRows: RevenuePipelineOrderRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public surface: OrdersWidgetSurface = 'dashboard';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public placementId = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public sizeClass: OrdersWidgetSizeClass = 'md';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public hostContext: OrdersWidgetHostContext = {};  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = REVENUE_PIPELINE_SETTINGS_SCHEMA;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    @Input() public onOpenRecord: (request: OrdersWidgetOpenRecordRequest) => void | Promise<void> =  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        () => undefined;
    @Input() public onInvokeAction: (  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        request: OrdersWidgetInvokeActionRequest,
    ) => Promise<OrdersWidgetInvokeActionResult> = async () => ({
        success: false,
        message: 'No action host handler attached.',
    });
    @Input() public onNotify: (request: OrdersWidgetNotifyRequest) => void = () => undefined;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public onSaveUserSettings: (  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        settings: OrdersWidgetJsonObject,
    ) => Promise<void> | void = () => undefined;

    @Input() public MaxItems: number = DEFAULT_MAX_REVENUE_PIPELINE_ITEMS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> = new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveStage: RevenuePipelineStageId | null = null;
    public Summary: RevenuePipelineSummary = BuildRevenuePipelineSummary({
        rows: [],
        maxItems: DEFAULT_MAX_REVENUE_PIPELINE_ITEMS,
        activeStage: null,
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
            this.settingsSchema = value.settingsSchema ?? REVENUE_PIPELINE_SETTINGS_SCHEMA;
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

    /** Effective item cap resolved from `WidgetHostProps.userSettings`, `userSettings`, `Panel.config.props`, or `@Input() MaxItems`. */
    public get EffectiveMaxItems(): number {
        return ResolveNumericWidgetSetting({
            key: 'maxItems',
            hostUserSettings: this._widgetHostProps?.userSettings,
            localUserSettings: this.userSettings,
            panelConfig: this.Panel?.config,
            fallbackInput: this.MaxItems,
            defaultValue: DEFAULT_MAX_REVENUE_PIPELINE_ITEMS,
            min: 1,
            max: MAX_REVENUE_PIPELINE_ITEMS_CAP,
        });
    }

    /** Effective optional Company UUID filter resolved from settings or `@Input() CompanyId`. */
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

    /** Human-readable label for the active stage filter badge, or `null` when unfiltered. */
    public get ActiveStageLabel(): string | null {
        if (!this.ActiveStage) {
            return null;
        }
        return this.Summary.Stages.find((s) => s.Id === this.ActiveStage)?.Label ?? null;
    }

    protected override initialize(): void {
        this.hasInitialized = true;
        // Defer async RunViews load out of synchronous ngOnInit to avoid NG0100.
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

    /** Toggles filtering the visible order list to a single revenue pipeline stage. */
    public ToggleStage(stageId: RevenuePipelineStageId): void {
        this.ActiveStage = this.ActiveStage === stageId ? null : stageId;
        this.rebuildSummary();
    }

    /** Clears the active stage filter so all pipeline stages appear. */
    public ClearStageFilter(): void {
        if (this.ActiveStage !== null) {
            this.ActiveStage = null;
            this.rebuildSummary();
        }
    }

    /** Loads all non-voided pipeline order rows in a single batched `RunViews` request. */
    public override async loadContent(): Promise<void> {
        const seq = ++this.loadSequence;
        this.ErrorMessage = null;

        const provider: IMetadataProvider | null = this.ProviderToUse ?? null;
        if (!provider || !CanReadOrdersEntity(provider, MJO_ENTITIES.OrderHeader)) {
            this.loadedRows = [];
            this.rebuildSummary();
            return;
        }

        this.IsLoading = true;
        this.cdr.markForCheck();

        try {
            const rv = RunView.FromMetadataProvider(provider);
            const queryParams: RunViewParams = {
                EntityName: MJO_ENTITIES.OrderHeader,
                Fields: [...REVENUE_PIPELINE_FIELDS],
                ExtraFilter: BuildRevenuePipelineFilter({
                    organizationId: this.hostContext?.organizationId ?? null,
                    companyId: this.EffectiveCompanyId,
                }),
                OrderBy: REVENUE_PIPELINE_ORDER,
                MaxRows: REVENUE_PIPELINE_QUERY_LIMIT,
                ResultType: 'simple',
            };

            const results = await rv.RunViews<RevenuePipelineOrderRow>(
                [queryParams],
                provider.CurrentUser,
            );
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            const orderResult = results?.[0];
            if (!orderResult || !orderResult.Success) {
                throw new Error(
                    orderResult?.ErrorMessage || 'Unable to load orders revenue pipeline.',
                );
            }

            this.loadedRows = orderResult.Results ?? [];
            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load orders revenue pipeline.';
            this.loadedRows = [];
            this.rebuildSummary();
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    /** Emits an upward open-record intent for the selected order row. */
    public OnOpenOrder(orderId: string): void {
        if (!orderId) {
            return;
        }
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenEntityRecord(MJO_ENTITIES.OrderHeader, orderId, 'view');
            return;
        }
        const request: OrdersWidgetOpenRecordRequest = {
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: orderId }],
            openMode: 'default',
        };
        if (this._widgetHostProps?.onOpenRecord) {
            void this._widgetHostProps.onOpenRecord(request);
            return;
        }
        if (this.navigationService && typeof this.navigationService.OpenEntityRecord === 'function') {
            this.navigationService.OpenEntityRecord(
                MJO_ENTITIES.OrderHeader,
                CompositeKey.FromID(orderId),
            );
            return;
        }
        void this.onOpenRecord(request);
    }

    private rebuildSummary(): void {
        this.Summary = BuildRevenuePipelineSummary({
            rows: this.loadedRows,
            maxItems: this.EffectiveMaxItems,
            activeStage: this.ActiveStage,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersRevenuePipelineWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersRevenuePipelineWidget(): void {
    void OrdersRevenuePipelineWidgetComponent;
}
