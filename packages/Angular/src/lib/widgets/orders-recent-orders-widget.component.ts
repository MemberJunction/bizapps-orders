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

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersRecentOrdersWidgetComponent}. */
export const ORDERS_RECENT_ORDERS_WIDGET_CLASS = 'OrdersRecentOrdersWidget';

/** Default maximum recent order rows displayed inside the widget list. */
export const DEFAULT_MAX_RECENT_ORDERS_ITEMS = 8;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_RECENT_ORDERS_ITEMS_CAP = 25;

/** Maximum rows fetched in the batched `RunViews` query (`ResultType: 'simple'`). */
export const RECENT_ORDERS_QUERY_LIMIT = 100;

/** Interactive filter bucket identifiers for recent orders. */
export type RecentOrdersFilterId = 'all' | 'confirmed' | 'draft-quoted' | 'open-balance';

/** Narrow projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export interface RecentOrderRow {
    ID: mjBizAppsOrdersOrderHeaderEntity['ID'];
    OrderNumber: mjBizAppsOrdersOrderHeaderEntity['OrderNumber'];
    OrderType: mjBizAppsOrdersOrderHeaderEntity['OrderType'];
    Status: mjBizAppsOrdersOrderHeaderEntity['Status'];
    FulfillmentStatus: mjBizAppsOrdersOrderHeaderEntity['FulfillmentStatus'];
    OrderDate: DateCell;
    DueDate: DateCell;
    NextDueDate?: DateCell;
    TotalGross: mjBizAppsOrdersOrderHeaderEntity['TotalGross'];
    AmountPaid: mjBizAppsOrdersOrderHeaderEntity['AmountPaid'];
    Balance: mjBizAppsOrdersOrderHeaderEntity['Balance'];
    BillToOrganizationID: mjBizAppsOrdersOrderHeaderEntity['BillToOrganizationID'];
    BillToOrganization: mjBizAppsOrdersOrderHeaderEntity['BillToOrganization'];
    BillToPersonID: mjBizAppsOrdersOrderHeaderEntity['BillToPersonID'];
    BillToPerson: mjBizAppsOrdersOrderHeaderEntity['BillToPerson'];
    CompanyID: mjBizAppsOrdersOrderHeaderEntity['CompanyID'];
    Company: mjBizAppsOrdersOrderHeaderEntity['Company'];
}

/** View model for one interactive recent orders filter tile. */
export interface RecentOrdersTileViewModel {
    Id: RecentOrdersFilterId;
    Label: string;
    Count: number;
    Tone: OrdersPrimitiveTone;
    IconName: OrdersPrimitiveIcon;
    BadgeText: string;
    Hint: string;
}

/** Single recent order item rendered in the widget list. */
export interface RecentOrderListItem {
    ID: string;
    OrderNumber: string;
    CustomerName: string;
    Status: mjBizAppsOrdersOrderHeaderEntity['Status'];
    StatusTone: OrdersPrimitiveTone;
    RowTone: OrdersPrimitiveTone;
    TotalGross: number;
    FormattedTotal: string;
    AmountPaid: number;
    Balance: number;
    FormattedBalance: string;
    HasOpenBalance: boolean;
    MetaLine: string;
    CompactMetaLine: string;
}

/** Computed rollup of recent orders volume, collections, filter tiles, and visible rows. */
export interface RecentOrdersSummary {
    ReferenceDay: string;
    TotalCount: number;
    ConfirmedCount: number;
    DraftQuotedCount: number;
    OpenBalanceCount: number;
    TotalVolume: number;
    FormattedTotalVolume: string;
    CollectedTotal: number;
    FormattedCollectedTotal: string;
    OverallTone: OrdersPrimitiveTone;
    Tiles: readonly RecentOrdersTileViewModel[];
    AllItems: readonly RecentOrderListItem[];
    VisibleItems: readonly RecentOrderListItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersRecentOrdersWidgetDiscoveryMetadata extends WidgetDiscoveryMetadata {
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-clock-rotate-left';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_RECENT_ORDERS_WIDGET_CLASS;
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

const RECENT_ORDERS_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Recent Orders Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum orders shown',
            description: 'Caps the number of recent orders rendered in the list.',
            minimum: 1,
            maximum: MAX_RECENT_ORDERS_ITEMS_CAP,
            default: DEFAULT_MAX_RECENT_ORDERS_ITEMS,
        },
        companyId: {
            type: 'string',
            title: 'Company Filter',
            description: 'Optional owning Company UUID filter for recent orders.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_RECENT_ORDERS_WIDGET_CLASS,
    {
        Name: 'OrdersRecentOrders',
        Title: 'Recent Orders',
        Description:
            'Latest commercial orders with customer, status, fulfillment state, total, and open balance.',
        Icon: 'fa-solid fa-clock-rotate-left',
        SupportedSurfaces: SUPPORTED_SURFACES,
        DefaultSizeClass: 'md',
        DefaultColSpan: 6,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_RECENT_ORDERS_ITEMS,
                description: 'Maximum number of recent orders displayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional Company UUID filter for recent orders.',
            },
        ],
        SettingsSchema: RECENT_ORDERS_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersRecentOrdersWidgetComponent}. */
export const ORDERS_RECENT_ORDERS_WIDGET_METADATA: OrdersRecentOrdersWidgetDiscoveryMetadata = {
    ...BASE_DISCOVERY_METADATA,
    id: ORDERS_RECENT_ORDERS_WIDGET_CLASS,
    title: 'Recent Orders',
    description:
        'Latest commercial orders with customer, status, fulfillment state, total, and open balance.',
    category: 'Orders',
    icon: 'fa-solid fa-clock-rotate-left',
    kind: 'compiled-angular',
    classRegistrationKey: ORDERS_RECENT_ORDERS_WIDGET_CLASS,
    supportedSurfaces: SUPPORTED_SURFACES,
    defaultSizeClass: 'md',
    defaultSpan: {
        colSpan: 6,
        rowSpan: 2,
    },
    sourceApp: ORDERS_WIDGET_SOURCE_APP,
};

/** Narrow field projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export const RECENT_ORDERS_FIELDS: ReadonlyArray<keyof RecentOrderRow> = [
    'ID',
    'OrderNumber',
    'OrderType',
    'Status',
    'FulfillmentStatus',
    'OrderDate',
    'DueDate',
    'NextDueDate',
    'TotalGross',
    'AmountPaid',
    'Balance',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
    'CompanyID',
    'Company',
];

/** Default sort: newest order date first, then order number descending. */
export const RECENT_ORDERS_ORDER = 'OrderDate DESC, OrderNumber DESC';

/** Builds the `ExtraFilter` for recent non-voided commercial orders. */
export function BuildRecentOrdersFilter(options?: {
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

function orderStatusTone(status: mjBizAppsOrdersOrderHeaderEntity['Status']): OrdersPrimitiveTone {
    switch (status) {
        case 'Confirmed':
            return 'success';
        case 'Quoted':
            return 'info';
        case 'Draft':
            return 'neutral';
        case 'Voided':
            return 'error';
    }
}

/** Pure domain rollup summarizing recent orders, collections, filter tiles, and visible rows. */
export function BuildRecentOrdersSummary(options: {
    rows: readonly RecentOrderRow[];
    referenceDay?: string;
    maxItems?: number;
    activeFilter?: RecentOrdersFilterId;
}): RecentOrdersSummary {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_RECENT_ORDERS_ITEMS,
        1,
        MAX_RECENT_ORDERS_ITEMS_CAP,
    );
    const activeFilter = options.activeFilter ?? 'all';

    let confirmedCount = 0;
    let draftQuotedCount = 0;
    let openBalanceCount = 0;
    let totalVolume = 0;
    let collectedTotal = 0;

    const liveRows = options.rows.filter((row) => row.Status !== 'Voided');
    const items: RecentOrderListItem[] = liveRows.map((row) => {
        const totalGross = FiniteOrderNumber(row.TotalGross);
        const amountPaid = FiniteOrderNumber(row.AmountPaid);
        const balance = FiniteOrderNumber(row.Balance);
        const hasOpenBalance = row.Status === 'Confirmed' && balance > 0;

        totalVolume += totalGross;
        collectedTotal += amountPaid;
        if (row.Status === 'Confirmed') {
            confirmedCount += 1;
        } else if (row.Status === 'Draft' || row.Status === 'Quoted') {
            draftQuotedCount += 1;
        }
        if (hasOpenBalance) {
            openBalanceCount += 1;
        }

        const dateLabel = FormatDate(row.OrderDate);
        const formattedTotal = FormatMoney(totalGross, { Round: true });
        const formattedBalance = FormatMoney(balance, { Round: true });
        const metaParts = [
            row.OrderType && row.OrderType !== 'Sale' ? row.OrderType : null,
            row.Company?.trim() || null,
            dateLabel !== '—' ? dateLabel : null,
            hasOpenBalance ? `${formattedBalance} open` : null,
        ].filter((part): part is string => part !== null);

        return {
            ID: row.ID,
            OrderNumber: row.OrderNumber || 'ORD',
            CustomerName: FormatOrderCustomerName(row),
            Status: row.Status,
            StatusTone: orderStatusTone(row.Status),
            RowTone: hasOpenBalance ? 'info' : 'neutral',
            TotalGross: totalGross,
            FormattedTotal: formattedTotal,
            AmountPaid: amountPaid,
            Balance: balance,
            FormattedBalance: formattedBalance,
            HasOpenBalance: hasOpenBalance,
            MetaLine: metaParts.join(' · ') || 'Commercial order',
            CompactMetaLine:
                dateLabel !== '—' ? `${formattedTotal} · ${dateLabel}` : formattedTotal,
        };
    });

    const filteredItems = items.filter((item) => {
        switch (activeFilter) {
            case 'confirmed':
                return item.Status === 'Confirmed';
            case 'draft-quoted':
                return item.Status === 'Draft' || item.Status === 'Quoted';
            case 'open-balance':
                return item.HasOpenBalance;
            default:
                return true;
        }
    });

    const tiles: RecentOrdersTileViewModel[] = [
        {
            Id: 'all',
            Label: 'All Recent',
            Count: items.length,
            Tone: 'neutral',
            IconName: 'activity',
            BadgeText: `${items.length} loaded`,
            Hint: 'Show all recent non-voided orders',
        },
        {
            Id: 'confirmed',
            Label: 'Confirmed',
            Count: confirmedCount,
            Tone: confirmedCount > 0 ? 'success' : 'neutral',
            IconName: 'check',
            BadgeText: `${confirmedCount} booked`,
            Hint: 'Filter confirmed orders',
        },
        {
            Id: 'draft-quoted',
            Label: 'Draft / Quoted',
            Count: draftQuotedCount,
            Tone: draftQuotedCount > 0 ? 'info' : 'neutral',
            IconName: 'info',
            BadgeText: `${draftQuotedCount} open`,
            Hint: 'Filter draft and quoted orders',
        },
        {
            Id: 'open-balance',
            Label: 'Open Balance',
            Count: openBalanceCount,
            Tone: openBalanceCount > 0 ? 'warning' : 'neutral',
            IconName: 'chart-line',
            BadgeText: `${openBalanceCount} unpaid`,
            Hint: 'Filter confirmed orders with unpaid balance',
        },
    ];

    const overallTone: OrdersPrimitiveTone =
        openBalanceCount > 0
            ? 'info'
            : confirmedCount > 0
              ? 'success'
              : 'neutral';

    return {
        ReferenceDay: referenceDay,
        TotalCount: items.length,
        ConfirmedCount: confirmedCount,
        DraftQuotedCount: draftQuotedCount,
        OpenBalanceCount: openBalanceCount,
        TotalVolume: totalVolume,
        FormattedTotalVolume: FormatMoney(totalVolume, { Round: true }),
        CollectedTotal: collectedTotal,
        FormattedCollectedTotal: FormatMoney(collectedTotal, { Round: true }),
        OverallTone: overallTone,
        Tiles: tiles,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget displaying the latest commercial orders
 * across `home`, `dashboard`, and `desktop-widget` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_RECENT_ORDERS_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-recent-orders-widget',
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
            class="orow-surface"
            [class.orow-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="Recent Orders">
            <header mjSurfaceHeader class="orow-header">
                <div class="orow-title-group">
                    <span class="orow-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-clock-rotate-left"></i>
                    </span>
                    <div class="orow-title-stack">
                        <h3 class="orow-title">Recent Orders</h3>
                        @if (!IsCompactSurface) {
                            <span class="orow-subtitle">Latest activity as of {{ Summary.ReferenceDay }}</span>
                        }
                    </div>
                </div>
                <div class="orow-header-actions">
                    <mj-badge [Tone]="Summary.OverallTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalCount }} {{ Summary.TotalCount === 1 ? 'order' : 'orders' }}
                    </mj-badge>
                    @if (ActiveFilter !== 'all') {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear recent orders filter"
                            (Activated)="SetFilter('all')">
                            {{ ActiveFilterLabel }} ×
                        </mj-badge>
                    }
                    <mj-badge
                        Tone="neutral"
                        Variant="outline"
                        Size="xs"
                        [Pill]="true"
                        [Interactive]="true"
                        AriaLabel="Refresh Recent Orders"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="orow-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="orow-summary-card">
                    <div mjCardBody class="orow-metrics-strip">
                        <mj-metric
                            Label="Recent Volume"
                            [Value]="Summary.FormattedTotalVolume"
                            Size="sm"
                            Density="sm"
                            Tone="info" />
                        <mj-metric
                            Label="Collected"
                            [Value]="Summary.FormattedCollectedTotal"
                            Size="sm"
                            Density="sm"
                            Tone="success" />
                    </div>
                </mj-card>

                <div class="orow-tile-grid" role="group" aria-label="Recent orders filters">
                    @for (tile of Summary.Tiles; track tile.Id) {
                        <mj-stat-tile
                            class="orow-tile"
                            [Label]="tile.Label"
                            [Value]="tile.Count"
                            [IconName]="tile.IconName"
                            [IconTone]="tile.Tone"
                            [Tone]="tile.Tone"
                            [BadgeText]="IsCompactSurface ? null : tile.BadgeText"
                            [BadgeTone]="tile.Tone"
                            BadgeVariant="subtle"
                            [Interactive]="true"
                            [Selected]="ActiveFilter === tile.Id"
                            [AriaLabel]="tile.Hint + ': ' + tile.Count"
                            [Size]="IsCompactSurface ? 'xs' : 'sm'"
                            Level="elevated"
                            Elevation="sm"
                            (AfterActivate)="SetFilter(tile.Id)" />
                    }
                </div>

                @if (IsLoading && Summary.TotalCount === 0) {
                    <mj-surface class="orow-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orow-state-text">Loading recent orders…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="orow-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="orow-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading recent orders"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="orow-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="orow-state-text">
                                    {{ ActiveFilter !== 'all' ? 'No orders match this filter.' : 'No recent orders found.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="orow-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="orow-row-list" role="listbox" aria-label="Recent orders list">
                            @for (item of Summary.VisibleItems; track item.ID) {
                                <mj-row
                                    class="orow-order-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.RowTone"
                                    (AfterSelect)="OnOpenOrder(item.ID)">
                                    <span mjRowLeading class="orow-order-num">{{ item.OrderNumber }}</span>
                                    <div mjRowContent class="orow-order-content">
                                        <span class="orow-order-customer">{{ item.CustomerName }}</span>
                                        <span class="orow-order-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="orow-order-trailing">
                                        @if (!IsCompactSurface) {
                                            <span class="orow-order-amount">{{ item.FormattedTotal }}</span>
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

            .orow-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                width: 100%;
                min-width: 0;
            }

            .orow-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .orow-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orow-header-icon {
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

            .orow-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .orow-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .orow-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orow-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .orow-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
                min-width: 0;
            }

            .orow-summary-card {
                width: 100%;
                min-width: 0;
            }

            .orow-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orow-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .orow-tile-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(8.5rem, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .orow-compact .orow-tile-grid {
                grid-template-columns: repeat(2, minmax(0, 1fr));
            }

            .orow-tile {
                min-width: 0;
            }

            .orow-list-surface {
                width: 100%;
                min-width: 0;
            }

            .orow-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .orow-order-row {
                min-width: 0;
            }

            .orow-order-num {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                white-space: nowrap;
            }

            .orow-order-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .orow-order-customer {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orow-order-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .orow-order-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .orow-order-amount {
                font-size: var(--mj-text-xs);
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
                white-space: nowrap;
            }

            .orow-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .orow-header {
                    align-items: flex-start;
                }

                .orow-metrics-strip,
                .orow-tile-grid,
                .orow-compact .orow-tile-grid {
                    grid-template-columns: 1fr;
                }

                .orow-order-trailing {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `,
    ],
})
export class OrdersRecentOrdersWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersRecentOrdersWidgetDiscoveryMetadata =
        ORDERS_RECENT_ORDERS_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedRows: RecentOrderRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'md';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = RECENT_ORDERS_SETTINGS_SCHEMA;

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

    @Input() public MaxItems: number = DEFAULT_MAX_RECENT_ORDERS_ITEMS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> =
        new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveFilter: RecentOrdersFilterId = 'all';
    public Summary: RecentOrdersSummary = BuildRecentOrdersSummary({
        rows: [],
        maxItems: DEFAULT_MAX_RECENT_ORDERS_ITEMS,
        activeFilter: 'all',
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
            this.settingsSchema = value.settingsSchema ?? RECENT_ORDERS_SETTINGS_SCHEMA;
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
            defaultValue: DEFAULT_MAX_RECENT_ORDERS_ITEMS,
            min: 1,
            max: MAX_RECENT_ORDERS_ITEMS_CAP,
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

    /** Human-readable label for the active filter tile. */
    public get ActiveFilterLabel(): string {
        return this.Summary.Tiles.find((t) => t.Id === this.ActiveFilter)?.Label ?? 'All Recent';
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

    /** Sets the active filter bucket for the recent orders list. */
    public SetFilter(filterId: RecentOrdersFilterId): void {
        this.ActiveFilter = filterId;
        this.rebuildSummary();
    }

    /** Loads recent non-voided order headers in one batched `RunViews` request. */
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
                Fields: [...RECENT_ORDERS_FIELDS],
                ExtraFilter: BuildRecentOrdersFilter({
                    organizationId: this.hostContext?.organizationId ?? null,
                    companyId: this.EffectiveCompanyId,
                }),
                OrderBy: RECENT_ORDERS_ORDER,
                MaxRows: RECENT_ORDERS_QUERY_LIMIT,
                ResultType: 'simple',
            };

            const results = await rv.RunViews<RecentOrderRow>(
                [queryParams],
                provider.CurrentUser,
            );
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            const orderResult = results?.[0];
            if (!orderResult || !orderResult.Success) {
                throw new Error(
                    orderResult?.ErrorMessage || 'Unable to load recent orders.',
                );
            }

            this.loadedRows = orderResult.Results ?? [];
            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load recent orders.';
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
        this.Summary = BuildRecentOrdersSummary({
            rows: this.loadedRows,
            maxItems: this.EffectiveMaxItems,
            activeFilter: this.ActiveFilter,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersRecentOrdersWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersRecentOrdersWidget(): void {
    void OrdersRecentOrdersWidgetComponent;
}
