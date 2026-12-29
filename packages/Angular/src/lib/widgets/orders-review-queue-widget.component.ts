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
    type mjBizAppsOrdersOrderHeaderEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import { FormatDate, FormatMoney } from '../panels/money-format';
import { MJOOrderReviewQueueComponent } from '../panels/order-review-queue.component';
import {
    CanReadOrdersEntity,
    ClampWidgetInteger,
    FiniteOrderNumber,
    FormatOrderCustomerName,
    ORDERS_WIDGET_SOURCE_APP,
    ResolveNumericWidgetSetting,
    ResolveStringWidgetSetting,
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

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersReviewQueueWidgetComponent}. */
export const ORDERS_REVIEW_QUEUE_WIDGET_CLASS = 'OrdersReviewQueueWidget';

/** Default maximum orders shown in the review queue fallback list. */
export const DEFAULT_MAX_REVIEW_QUEUE_ITEMS = 6;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_REVIEW_QUEUE_ITEMS_CAP = 20;

/** Maximum rows fetched in the batched `RunViews` query (`ResultType: 'simple'`). */
export const REVIEW_QUEUE_QUERY_LIMIT = 150;

/** Order status filter categories supported by {@link OrdersReviewQueueWidgetComponent}. */
export type ReviewQueueFilterStatus = 'Draft' | 'Quoted';

/** Narrow projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export interface ReviewQueueOrderRow {
    ID: mjBizAppsOrdersOrderHeaderEntity['ID'];
    OrderNumber: mjBizAppsOrdersOrderHeaderEntity['OrderNumber'];
    Status: mjBizAppsOrdersOrderHeaderEntity['Status'];
    OrderDate: DateCell;
    TotalGross: mjBizAppsOrdersOrderHeaderEntity['TotalGross'];
    ApprovalTaskID: mjBizAppsOrdersOrderHeaderEntity['ApprovalTaskID'];
    BillToOrganizationID: mjBizAppsOrdersOrderHeaderEntity['BillToOrganizationID'];
    BillToOrganization: mjBizAppsOrdersOrderHeaderEntity['BillToOrganization'];
    BillToPersonID: mjBizAppsOrdersOrderHeaderEntity['BillToPersonID'];
    BillToPerson: mjBizAppsOrdersOrderHeaderEntity['BillToPerson'];
    CompanyID: mjBizAppsOrdersOrderHeaderEntity['CompanyID'];
    Company: mjBizAppsOrdersOrderHeaderEntity['Company'];
}

/** Single order row awaiting review rendered in the widget list. */
export interface ReviewQueueOrderItem {
    ID: string;
    OrderNumber: string;
    CustomerName: string;
    Status: ReviewQueueFilterStatus;
    StatusTone: OrdersPrimitiveTone;
    TotalGross: number;
    FormattedTotal: string;
    MetaLine: string;
    CompactMetaLine: string;
}

/** Computed rollup of orders linked to active review tasks. */
export interface ReviewQueueSummary {
    ReferenceDay: string;
    TotalCount: number;
    DraftCount: number;
    QuotedCount: number;
    TotalValue: number;
    FormattedTotalValue: string;
    DraftValue: number;
    FormattedDraftValue: string;
    QuotedValue: number;
    FormattedQuotedValue: string;
    OverallTone: OrdersPrimitiveTone;
    AllItems: readonly ReviewQueueOrderItem[];
    VisibleItems: readonly ReviewQueueOrderItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersReviewQueueWidgetDiscoveryMetadata extends WidgetDiscoveryMetadata {
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-clipboard-check';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_REVIEW_QUEUE_WIDGET_CLASS;
    readonly supportedSurfaces: readonly OrdersWidgetSurface[];
    readonly defaultSizeClass: 'sm' | 'md' | 'lg' | 'wide' | 'tall';
    readonly defaultSpan: OrdersWidgetSpan;
    readonly sourceApp: typeof ORDERS_WIDGET_SOURCE_APP;
}

const SUPPORTED_SURFACES: readonly OrdersWidgetSurface[] = [
    'home',
    'dashboard',
    'tray',
];

const REVIEW_QUEUE_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Order Review Queue Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum orders shown',
            description: 'Caps the number of orders awaiting review displayed in the list.',
            minimum: 1,
            maximum: MAX_REVIEW_QUEUE_ITEMS_CAP,
            default: DEFAULT_MAX_REVIEW_QUEUE_ITEMS,
        },
        companyId: {
            type: 'string',
            title: 'Company Filter',
            description: 'Optional owning Company UUID filter for orders awaiting review.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_REVIEW_QUEUE_WIDGET_CLASS,
    {
        Name: 'OrdersReviewQueue',
        Title: 'Order Review Queue',
        Description:
            'Orders awaiting approval review assigned to you or your roles, with inline review tasks and pending order metrics.',
        Icon: 'fa-solid fa-clipboard-check',
        SupportedSurfaces: SUPPORTED_SURFACES,
        DefaultSizeClass: 'md',
        DefaultColSpan: 6,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_REVIEW_QUEUE_ITEMS,
                description: 'Maximum number of orders awaiting review displayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional Company UUID filter for orders awaiting review.',
            },
        ],
        SettingsSchema: REVIEW_QUEUE_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersReviewQueueWidgetComponent}. */
export const ORDERS_REVIEW_QUEUE_WIDGET_METADATA: OrdersReviewQueueWidgetDiscoveryMetadata = {
    ...BASE_DISCOVERY_METADATA,
    id: ORDERS_REVIEW_QUEUE_WIDGET_CLASS,
    title: 'Order Review Queue',
    description:
        'Orders awaiting approval review assigned to you or your roles, with inline review tasks and pending order metrics.',
    category: 'Orders',
    icon: 'fa-solid fa-clipboard-check',
    kind: 'compiled-angular',
    classRegistrationKey: ORDERS_REVIEW_QUEUE_WIDGET_CLASS,
    supportedSurfaces: SUPPORTED_SURFACES,
    defaultSizeClass: 'md',
    defaultSpan: {
        colSpan: 6,
        rowSpan: 2,
    },
    sourceApp: ORDERS_WIDGET_SOURCE_APP,
};

/** Narrow field projection requested with `ResultType: 'simple'`. */
export const REVIEW_QUEUE_FIELDS: ReadonlyArray<keyof ReviewQueueOrderRow> = [
    'ID',
    'OrderNumber',
    'Status',
    'OrderDate',
    'TotalGross',
    'ApprovalTaskID',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
    'CompanyID',
    'Company',
];

/** Default sort: oldest submitted review requests first so nothing stalls. */
export const REVIEW_QUEUE_ORDER = 'OrderDate ASC, OrderNumber ASC';

/** Builds the `ExtraFilter` selecting Draft or Quoted orders linked to an approval review task. */
export function BuildOrderReviewQueueFilter(options?: {
    organizationId?: string | null;
    companyId?: string | null;
}): string {
    const clauses: string[] = [
        `Status IN ('Draft', 'Quoted')`,
        `ApprovalTaskID IS NOT NULL`,
    ];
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

function isReviewQueueStatus(
    status: mjBizAppsOrdersOrderHeaderEntity['Status'],
): status is ReviewQueueFilterStatus {
    return status === 'Draft' || status === 'Quoted';
}

/** Pure domain rollup summarizing Draft and Quoted orders linked to review tasks. */
export function BuildOrderReviewQueueSummary(options: {
    rows: readonly ReviewQueueOrderRow[];
    referenceDay?: string;
    maxItems?: number;
    activeStatus?: ReviewQueueFilterStatus | null;
}): ReviewQueueSummary {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_REVIEW_QUEUE_ITEMS,
        1,
        MAX_REVIEW_QUEUE_ITEMS_CAP,
    );
    const activeStatus = options.activeStatus ?? null;

    let draftCount = 0;
    let quotedCount = 0;
    let draftValue = 0;
    let quotedValue = 0;

    const items: ReviewQueueOrderItem[] = [];
    for (const row of options.rows) {
        if (!row.ApprovalTaskID || !isReviewQueueStatus(row.Status)) {
            continue;
        }
        const totalGross = FiniteOrderNumber(row.TotalGross);
        const orderDateText = FormatDate(row.OrderDate);
        const statusTone: OrdersPrimitiveTone = row.Status === 'Quoted' ? 'info' : 'warning';
        if (row.Status === 'Draft') {
            draftCount += 1;
            draftValue += totalGross;
        } else {
            quotedCount += 1;
            quotedValue += totalGross;
        }
        const metaParts = [
            row.Company?.trim() || null,
            orderDateText !== '—' ? `Ordered ${orderDateText}` : null,
        ].filter((part): part is string => part !== null);

        const formattedTotal = FormatMoney(totalGross, { Round: true });
        items.push({
            ID: row.ID,
            OrderNumber: row.OrderNumber || 'ORD',
            CustomerName: FormatOrderCustomerName(row),
            Status: row.Status,
            StatusTone: statusTone,
            TotalGross: totalGross,
            FormattedTotal: formattedTotal,
            MetaLine: metaParts.join(' · ') || 'Awaiting approval review',
            CompactMetaLine:
                orderDateText !== '—' ? `${formattedTotal} · ${orderDateText}` : formattedTotal,
        });
    }

    const totalValue = draftValue + quotedValue;
    const filteredItems = activeStatus
        ? items.filter((item) => item.Status === activeStatus)
        : items;

    const overallTone: OrdersPrimitiveTone =
        items.length > 0 ? 'warning' : 'success';

    return {
        ReferenceDay: referenceDay,
        TotalCount: items.length,
        DraftCount: draftCount,
        QuotedCount: quotedCount,
        TotalValue: totalValue,
        FormattedTotalValue: FormatMoney(totalValue, { Round: true }),
        DraftValue: draftValue,
        FormattedDraftValue: FormatMoney(draftValue, { Round: true }),
        QuotedValue: quotedValue,
        FormattedQuotedValue: FormatMoney(quotedValue, { Round: true }),
        OverallTone: overallTone,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget surfacing the Order Review approval inbox
 * and pending review order metrics across `home`, `dashboard`, and `tray` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_REVIEW_QUEUE_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-review-queue-widget',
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
        MJOOrderReviewQueueComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-surface
            class="orqw-surface"
            [class.orqw-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="Order Review Queue">
            <header mjSurfaceHeader class="orqw-header">
                <div class="orqw-title-group">
                    <span class="orqw-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-clipboard-check"></i>
                    </span>
                    <div class="orqw-title-stack">
                        <h3 class="orqw-title">Order Review Queue</h3>
                        @if (!IsCompactSurface) {
                            <span class="orqw-subtitle">Approvals and pending reviews as of {{ Summary.ReferenceDay }}</span>
                        }
                    </div>
                </div>
                <div class="orqw-header-actions">
                    <mj-badge [Tone]="Summary.OverallTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalCount }} awaiting
                    </mj-badge>
                    @if (ActiveStatus) {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear review status filter"
                            (Activated)="ClearStatusFilter()">
                            {{ ActiveStatus }} ×
                        </mj-badge>
                    }
                    <mj-badge
                        Tone="neutral"
                        Variant="outline"
                        Size="xs"
                        [Pill]="true"
                        [Interactive]="true"
                        AriaLabel="Refresh Order Review Queue"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="orqw-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="orqw-summary-card">
                    <div mjCardBody class="orqw-metrics-strip">
                        <mj-metric
                            Label="Orders in Review"
                            [Value]="Summary.TotalCount"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.TotalCount > 0 ? 'warning' : 'success'" />
                        <mj-metric
                            Label="Value Awaiting Review"
                            [Value]="Summary.FormattedTotalValue"
                            Size="sm"
                            Density="sm"
                            Tone="info" />
                    </div>
                </mj-card>

                <div class="orqw-tile-grid" role="group" aria-label="Order review status filters">
                    <mj-stat-tile
                        class="orqw-tile"
                        Label="Draft Reviews"
                        [Value]="Summary.DraftCount"
                        IconName="activity"
                        [IconTone]="Summary.DraftCount > 0 ? 'warning' : 'neutral'"
                        [Tone]="Summary.DraftCount > 0 ? 'warning' : 'neutral'"
                        [BadgeText]="IsCompactSurface ? null : Summary.FormattedDraftValue"
                        BadgeTone="warning"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveStatus === 'Draft'"
                        [AriaLabel]="'Filter draft orders awaiting review: ' + Summary.DraftCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleStatus('Draft')" />

                    <mj-stat-tile
                        class="orqw-tile"
                        Label="Quoted Reviews"
                        [Value]="Summary.QuotedCount"
                        IconName="info"
                        [IconTone]="Summary.QuotedCount > 0 ? 'info' : 'neutral'"
                        [Tone]="Summary.QuotedCount > 0 ? 'info' : 'neutral'"
                        [BadgeText]="IsCompactSurface ? null : Summary.FormattedQuotedValue"
                        BadgeTone="info"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveStatus === 'Quoted'"
                        [AriaLabel]="'Filter quoted orders awaiting review: ' + Summary.QuotedCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleStatus('Quoted')" />
                </div>

                @if (!IsCompactSurface) {
                    <mjo-order-review-queue />
                }

                @if (IsLoading && Summary.TotalCount === 0) {
                    <mj-surface class="orqw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orqw-state-text">Loading order review queue…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="orqw-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="orqw-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading order review queue"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="orqw-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orqw-state-text">
                                    {{ ActiveStatus ? 'No ' + ActiveStatus.toLowerCase() + ' orders awaiting review.' : 'No orders currently awaiting review.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="orqw-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="orqw-row-list" role="listbox" aria-label="Orders awaiting review">
                            @for (item of Summary.VisibleItems; track item.ID) {
                                <mj-row
                                    class="orqw-order-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.StatusTone"
                                    (AfterSelect)="OnOpenOrder(item.ID)">
                                    <span mjRowLeading class="orqw-order-num">{{ item.OrderNumber }}</span>
                                    <div mjRowContent class="orqw-order-content">
                                        <span class="orqw-order-customer">{{ item.CustomerName }}</span>
                                        <span class="orqw-order-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="orqw-order-trailing">
                                        @if (!IsCompactSurface) {
                                            <span class="orqw-order-amount">{{ item.FormattedTotal }}</span>
                                        }
                                        <mj-badge
                                            [Tone]="item.StatusTone"
                                            Variant="subtle"
                                            Size="xs"
                                            [Pill]="true">
                                            {{ item.Status }}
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

            .orqw-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                width: 100%;
                min-width: 0;
            }

            .orqw-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .orqw-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orqw-header-icon {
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

            .orqw-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .orqw-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .orqw-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orqw-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .orqw-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                min-width: 0;
            }

            .orqw-summary-card {
                width: 100%;
                min-width: 0;
            }

            .orqw-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orqw-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .orqw-tile-grid {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orqw-tile {
                min-width: 0;
            }

            .orqw-list-surface {
                width: 100%;
                min-width: 0;
            }

            .orqw-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .orqw-order-row {
                min-width: 0;
            }

            .orqw-order-num {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                white-space: nowrap;
            }

            .orqw-order-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .orqw-order-customer {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orqw-order-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orqw-order-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .orqw-order-amount {
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
                white-space: nowrap;
            }

            .orqw-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .orqw-header {
                    align-items: flex-start;
                }

                .orqw-metrics-strip,
                .orqw-tile-grid {
                    grid-template-columns: 1fr;
                }

                .orqw-order-trailing {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `,
    ],
})
export class OrdersReviewQueueWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersReviewQueueWidgetDiscoveryMetadata =
        ORDERS_REVIEW_QUEUE_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedRows: ReviewQueueOrderRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'md';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = REVIEW_QUEUE_SETTINGS_SCHEMA;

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

    @Input() public MaxItems: number = DEFAULT_MAX_REVIEW_QUEUE_ITEMS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> =
        new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveStatus: ReviewQueueFilterStatus | null = null;
    public Summary: ReviewQueueSummary = BuildOrderReviewQueueSummary({
        rows: [],
        maxItems: DEFAULT_MAX_REVIEW_QUEUE_ITEMS,
        activeStatus: null,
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
            this.settingsSchema = value.settingsSchema ?? REVIEW_QUEUE_SETTINGS_SCHEMA;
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
            defaultValue: DEFAULT_MAX_REVIEW_QUEUE_ITEMS,
            min: 1,
            max: MAX_REVIEW_QUEUE_ITEMS_CAP,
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

    /** Toggles filtering the review order list to Draft or Quoted orders. */
    public ToggleStatus(status: ReviewQueueFilterStatus): void {
        this.ActiveStatus = this.ActiveStatus === status ? null : status;
        this.rebuildSummary();
    }

    /** Clears the active status filter so all orders awaiting review appear. */
    public ClearStatusFilter(): void {
        if (this.ActiveStatus !== null) {
            this.ActiveStatus = null;
            this.rebuildSummary();
        }
    }

    /** Loads Draft/Quoted orders linked to approval tasks in one batched `RunViews` request. */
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
                Fields: [...REVIEW_QUEUE_FIELDS],
                ExtraFilter: BuildOrderReviewQueueFilter({
                    organizationId: this.hostContext?.organizationId ?? null,
                    companyId: this.EffectiveCompanyId,
                }),
                OrderBy: REVIEW_QUEUE_ORDER,
                MaxRows: REVIEW_QUEUE_QUERY_LIMIT,
                ResultType: 'simple',
            };

            const results = await rv.RunViews<ReviewQueueOrderRow>(
                [queryParams],
                provider.CurrentUser,
            );
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            const orderResult = results?.[0];
            if (!orderResult || !orderResult.Success) {
                throw new Error(
                    orderResult?.ErrorMessage || 'Unable to load order review queue.',
                );
            }

            this.loadedRows = orderResult.Results ?? [];
            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load order review queue.';
            this.loadedRows = [];
            this.rebuildSummary();
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    /** Emits an upward open-record intent for the selected order awaiting review. */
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
        this.Summary = BuildOrderReviewQueueSummary({
            rows: this.loadedRows,
            maxItems: this.EffectiveMaxItems,
            activeStatus: this.ActiveStatus,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersReviewQueueWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersReviewQueueWidget(): void {
    void OrdersReviewQueueWidgetComponent;
}
