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
    ToISODate,
    type DateCell,
    type mjBizAppsOrdersOrderHeaderEntity,
    type mjBizAppsOrdersOrderLineEntity,
    type mjBizAppsOrdersOrderShipmentEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import { DaysSince, FormatDate } from '../panels/money-format';
import {
    CanReadOrdersEntity,
    ClampWidgetInteger,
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

/** Registered `BaseDashboardPart` ClassFactory key for {@link OrdersFulfillmentExceptionsWidgetComponent}. */
export const ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS = 'OrdersFulfillmentExceptionsWidget';

/** Default maximum fulfillment exception items rendered inside the widget list. */
export const DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS = 6;

/** Upper bound on configurable `maxItems` per-placement setting. */
export const MAX_FULFILLMENT_EXCEPTION_ITEMS_CAP = 20;

/** Default age in days after which a pending physical order becomes a delayed fulfillment exception. */
export const DEFAULT_FULFILLMENT_SLA_DAYS = 5;

/** Minimum configurable fulfillment SLA threshold in days. */
export const MIN_FULFILLMENT_SLA_DAYS = 1;

/** Maximum configurable fulfillment SLA threshold in days. */
export const MAX_FULFILLMENT_SLA_DAYS = 60;

/** Maximum rows fetched per entity in the single batched `RunViews` query. */
export const FULFILLMENT_EXCEPTIONS_QUERY_LIMIT = 150;

/** Supported surface identifiers declared by {@link OrdersFulfillmentExceptionsWidgetComponent}. */
export type FulfillmentExceptionsWidgetSurface = OrdersWidgetSurface | 'mobile';

/** Order header fulfillment status union derived from the generated entity class. */
export type OrderHeaderFulfillmentStatus = mjBizAppsOrdersOrderHeaderEntity['FulfillmentStatus'];

/** Order line fulfillment status union derived from the generated entity class. */
export type OrderLineFulfillmentStatus = mjBizAppsOrdersOrderLineEntity['FulfillmentStatus'];

/** Classified exception severity category. */
export type FulfillmentExceptionCategory = 'delayed' | 'pending' | 'returned';

/** Narrow projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export interface FulfillmentExceptionOrderRow {
    ID: mjBizAppsOrdersOrderHeaderEntity['ID'];
    OrderNumber: mjBizAppsOrdersOrderHeaderEntity['OrderNumber'];
    Status: mjBizAppsOrdersOrderHeaderEntity['Status'];
    FulfillmentStatus: OrderHeaderFulfillmentStatus;
    OrderDate: DateCell;
    RequestedDeliveryDate: DateCell;
    BillToOrganizationID: mjBizAppsOrdersOrderHeaderEntity['BillToOrganizationID'];
    BillToOrganization: mjBizAppsOrdersOrderHeaderEntity['BillToOrganization'];
    BillToPersonID: mjBizAppsOrdersOrderHeaderEntity['BillToPersonID'];
    BillToPerson: mjBizAppsOrdersOrderHeaderEntity['BillToPerson'];
    CompanyID: mjBizAppsOrdersOrderHeaderEntity['CompanyID'];
    Company: mjBizAppsOrdersOrderHeaderEntity['Company'];
}

/** Narrow projection of `vwOrderLines` requested with `ResultType: 'simple'`. */
export interface FulfillmentExceptionLineRow {
    ID: mjBizAppsOrdersOrderLineEntity['ID'];
    OrderHeaderID: mjBizAppsOrdersOrderLineEntity['OrderHeaderID'];
    LineNumber: mjBizAppsOrdersOrderLineEntity['LineNumber'];
    Product: mjBizAppsOrdersOrderLineEntity['Product'];
    Quantity: mjBizAppsOrdersOrderLineEntity['Quantity'];
    FulfillmentStatus: OrderLineFulfillmentStatus;
}

/** Narrow projection of `vwOrderShipments` for carrier exceptions and label creation failures. */
export interface FulfillmentExceptionShipmentRow {
    ID: mjBizAppsOrdersOrderShipmentEntity['ID'];
    OrderHeaderID: mjBizAppsOrdersOrderShipmentEntity['OrderHeaderID'];
    Status: mjBizAppsOrdersOrderShipmentEntity['Status'];
    CarrierCode: mjBizAppsOrdersOrderShipmentEntity['CarrierCode'];
    TrackingNumber: mjBizAppsOrdersOrderShipmentEntity['TrackingNumber'];
    LastErrorCode: mjBizAppsOrdersOrderShipmentEntity['LastErrorCode'];
}

/** View model for one exception item rendered in the widget list. */
export interface FulfillmentExceptionItem {
    ID: string;
    OrderNumber: string;
    CustomerName: string;
    Category: FulfillmentExceptionCategory;
    CategoryLabel: string;
    StatusTone: OrdersPrimitiveTone;
    RowTone: OrdersPrimitiveTone;
    IconName: OrdersPrimitiveIcon;
    PendingLineCount: number;
    ReturnedLineCount: number;
    PrimaryProduct: string | null;
    DaysOpen: number;
    MetaLine: string;
    CompactMetaLine: string;
    SecondaryBadgeLabel: string | null;
}

/** Aggregate fulfillment exceptions summary computed by {@link BuildFulfillmentExceptionsSummary}. */
export interface FulfillmentExceptionsSummary {
    ReferenceDay: string;
    SlaDays: number;
    TotalExceptions: number;
    DelayedCount: number;
    PendingCount: number;
    ReturnedCount: number;
    OpenLineCount: number;
    CarrierExceptionCount: number;
    LabelFailedCount: number;
    OverallTone: OrdersPrimitiveTone;
    AllItems: readonly FulfillmentExceptionItem[];
    VisibleItems: readonly FulfillmentExceptionItem[];
}

/** Extended discovery metadata exposing both MJ P13 and catalog fields. */
export interface OrdersFulfillmentExceptionsWidgetDiscoveryMetadata
    extends Omit<WidgetDiscoveryMetadata, 'SupportedSurfaces'> {
    readonly SupportedSurfaces: readonly FulfillmentExceptionsWidgetSurface[];
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-triangle-exclamation';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS;
    readonly supportedSurfaces: readonly FulfillmentExceptionsWidgetSurface[];
    readonly defaultSizeClass: 'sm' | 'md' | 'lg' | 'wide' | 'tall';
    readonly defaultSpan: OrdersWidgetSpan;
    readonly sourceApp: typeof ORDERS_WIDGET_SOURCE_APP;
}

const BASE_WIDGET_SURFACES: readonly OrdersWidgetSurface[] = [
    'home',
    'dashboard',
    'tray',
];

const SUPPORTED_SURFACES: readonly FulfillmentExceptionsWidgetSurface[] = [
    'home',
    'dashboard',
    'mobile',
    'tray',
];

const FULFILLMENT_EXCEPTIONS_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Fulfillment Exceptions Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum exceptions shown',
            description: 'Caps the number of fulfillment exception orders rendered in the list.',
            minimum: 1,
            maximum: MAX_FULFILLMENT_EXCEPTION_ITEMS_CAP,
            default: DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS,
        },
        slaDays: {
            type: 'integer',
            title: 'Fulfillment SLA threshold (days)',
            description:
                'Days after order date before a pending physical shipment is flagged delayed.',
            minimum: MIN_FULFILLMENT_SLA_DAYS,
            maximum: MAX_FULFILLMENT_SLA_DAYS,
            default: DEFAULT_FULFILLMENT_SLA_DAYS,
        },
        companyId: {
            type: 'string',
            title: 'Company Filter',
            description: 'Optional owning Company UUID filter for fulfillment exceptions.',
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS,
    {
        Name: 'OrdersFulfillmentExceptions',
        Title: 'Fulfillment Exceptions',
        Description:
            'Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.',
        Icon: 'fa-solid fa-triangle-exclamation',
        SupportedSurfaces: BASE_WIDGET_SURFACES,
        DefaultSizeClass: 'sm',
        DefaultColSpan: 4,
        DefaultRowSpan: 2,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS,
                description: 'Maximum number of fulfillment exception orders displayed.',
            },
            {
                name: 'slaDays',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_FULFILLMENT_SLA_DAYS,
                description: 'Age in days before a pending shipment is marked delayed.',
            },
            {
                name: 'companyId',
                type: 'string',
                required: false,
                description: 'Optional Company UUID filter for fulfillment exceptions.',
            },
        ],
        SettingsSchema: FULFILLMENT_EXCEPTIONS_SETTINGS_SCHEMA,
    },
);

/** Canonical discovery metadata for {@link OrdersFulfillmentExceptionsWidgetComponent}. */
export const ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA: OrdersFulfillmentExceptionsWidgetDiscoveryMetadata =
    {
        ...BASE_DISCOVERY_METADATA,
        SupportedSurfaces: SUPPORTED_SURFACES,
        id: ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS,
        title: 'Fulfillment Exceptions',
        description:
            'Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.',
        category: 'Orders',
        icon: 'fa-solid fa-triangle-exclamation',
        kind: 'compiled-angular',
        classRegistrationKey: ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS,
        supportedSurfaces: SUPPORTED_SURFACES,
        defaultSizeClass: 'sm',
        defaultSpan: {
            colSpan: 4,
            rowSpan: 2,
        },
        sourceApp: ORDERS_WIDGET_SOURCE_APP,
    };

/** Narrow field projection of `vwOrderHeaders` requested with `ResultType: 'simple'`. */
export const FULFILLMENT_EXCEPTION_ORDER_FIELDS: ReadonlyArray<keyof FulfillmentExceptionOrderRow> = [
    'ID',
    'OrderNumber',
    'Status',
    'FulfillmentStatus',
    'OrderDate',
    'RequestedDeliveryDate',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
    'CompanyID',
    'Company',
];

/** Narrow field projection of `vwOrderLines` requested with `ResultType: 'simple'`. */
export const FULFILLMENT_EXCEPTION_LINE_FIELDS: ReadonlyArray<keyof FulfillmentExceptionLineRow> = [
    'ID',
    'OrderHeaderID',
    'LineNumber',
    'Product',
    'Quantity',
    'FulfillmentStatus',
];

/** Narrow field projection of `vwOrderShipments` requested with `ResultType: 'simple'`. */
export const FULFILLMENT_EXCEPTION_SHIPMENT_FIELDS: ReadonlyArray<keyof FulfillmentExceptionShipmentRow> = [
    'ID',
    'OrderHeaderID',
    'Status',
    'CarrierCode',
    'TrackingNumber',
    'LastErrorCode',
];

/** Builds the companion `ExtraFilter` selecting shipments in carrier `Exception` or `LabelFailed` state. */
export function BuildFulfillmentExceptionsShipmentFilter(orderHeaderIds?: readonly string[]): string {
    const clauses = [`Status IN ('Exception', 'LabelFailed')`];
    if (orderHeaderIds && orderHeaderIds.length > 0) {
        const valid = orderHeaderIds.filter((id) => IsValidUUID(id));
        if (valid.length > 0) {
            clauses.push(`OrderHeaderID IN (${valid.map((id) => `'${id}'`).join(',')})`);
        }
    }
    return clauses.join(' AND ');
}

/** Default sort: oldest unfulfilled orders first. */
export const FULFILLMENT_EXCEPTION_ORDERS_ORDER = 'OrderDate ASC, OrderNumber ASC';

/**
 * Builds the `ExtraFilter` selecting confirmed orders with pending, partial, or returned fulfillment.
 */
export function BuildFulfillmentExceptionsOrderFilter(options?: {
    organizationId?: string | null;
    companyId?: string | null;
}): string {
    const clauses: string[] = [
        `Status = 'Confirmed'`,
        `FulfillmentStatus IN ('Pending', 'PartiallyFulfilled', 'Returned')`,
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

/**
 * Builds the companion `ExtraFilter` selecting physical order lines awaiting shipment or returned
 * in the same batched `RunViews` roundtrip.
 */
export function BuildFulfillmentExceptionsLineFilter(options?: {
    companyId?: string | null;
}): string {
    const clauses: string[] = [`FulfillmentStatus IN ('Pending', 'Returned')`];
    const companyId = options?.companyId?.trim() ?? '';
    if (companyId && IsValidUUID(companyId)) {
        clauses.push(`CompanyID = '${companyId}'`);
    }
    return clauses.join(' AND ');
}

function categorySortRank(category: FulfillmentExceptionCategory): number {
    switch (category) {
        case 'delayed':
            return 0;
        case 'pending':
            return 1;
        case 'returned':
            return 2;
    }
}

/** Classifies a confirmed unfulfilled/returned order into its exception category. */
export function ClassifyFulfillmentException(
    row: Pick<FulfillmentExceptionOrderRow, 'FulfillmentStatus' | 'OrderDate' | 'RequestedDeliveryDate'>,
    referenceDay: string,
    slaDays: number,
): { category: FulfillmentExceptionCategory; daysOpen: number; pastRequestedDelivery: boolean } {
    const daysOpen = row.OrderDate ? Math.max(0, DaysSince(row.OrderDate, referenceDay)) : 0;
    const reqIso = ToISODate(row.RequestedDeliveryDate);
    const pastRequestedDelivery = Boolean(reqIso && reqIso < referenceDay);

    if (row.FulfillmentStatus === 'Returned') {
        return { category: 'returned', daysOpen, pastRequestedDelivery };
    }
    if (pastRequestedDelivery || daysOpen >= slaDays) {
        return { category: 'delayed', daysOpen, pastRequestedDelivery };
    }
    return { category: 'pending', daysOpen, pastRequestedDelivery };
}

/**
 * Pure domain rollup computing fulfillment exception counts, pending line totals, and priority rows.
 */
export function BuildFulfillmentExceptionsSummary(options: {
    orders: readonly FulfillmentExceptionOrderRow[];
    lines?: readonly FulfillmentExceptionLineRow[];
    shipments?: readonly FulfillmentExceptionShipmentRow[];
    referenceDay?: string;
    maxItems?: number;
    slaDays?: number;
    activeCategory?: FulfillmentExceptionCategory | null;
}): FulfillmentExceptionsSummary {
    const referenceDay = options.referenceDay ?? Today();
    const maxItems = ClampWidgetInteger(
        options.maxItems,
        DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS,
        1,
        MAX_FULFILLMENT_EXCEPTION_ITEMS_CAP,
    );
    const slaDays = ClampWidgetInteger(
        options.slaDays,
        DEFAULT_FULFILLMENT_SLA_DAYS,
        MIN_FULFILLMENT_SLA_DAYS,
        MAX_FULFILLMENT_SLA_DAYS,
    );
    const activeCategory = options.activeCategory ?? null;

    const linesByOrder = new Map<
        string,
        { pending: number; returned: number; firstProduct: string | null }
    >();
    for (const line of options.lines ?? []) {
        const orderKey = String(line.OrderHeaderID ?? '').trim().toLowerCase();
        if (!orderKey) continue;
        const entry = linesByOrder.get(orderKey) ?? {
            pending: 0,
            returned: 0,
            firstProduct: null,
        };
        if (line.FulfillmentStatus === 'Pending') {
            entry.pending += 1;
        } else if (line.FulfillmentStatus === 'Returned') {
            entry.returned += 1;
        }
        if (!entry.firstProduct && line.Product?.trim()) {
            entry.firstProduct = line.Product.trim();
        }
        linesByOrder.set(orderKey, entry);
    }

    const exceptionOrders = options.orders.filter(
        (order) =>
            order.Status === 'Confirmed' &&
            (order.FulfillmentStatus === 'Pending' ||
                order.FulfillmentStatus === 'PartiallyFulfilled' ||
                order.FulfillmentStatus === 'Returned'),
    );

    let delayedCount = 0;
    let pendingCount = 0;
    let returnedCount = 0;
    let openLineCount = 0;

    const items: FulfillmentExceptionItem[] = exceptionOrders.map((order) => {
        const lineStats = linesByOrder.get(String(order.ID ?? '').trim().toLowerCase());
        const pendingLineCount = lineStats?.pending ?? 0;
        const returnedLineCount = lineStats?.returned ?? 0;
        const primaryProduct = lineStats?.firstProduct ?? null;
        openLineCount += pendingLineCount;

        const { category, daysOpen, pastRequestedDelivery } = ClassifyFulfillmentException(
            order,
            referenceDay,
            slaDays,
        );

        let categoryLabel = 'Pending Ship';
        let statusTone: OrdersPrimitiveTone = 'warning';
        let rowTone: OrdersPrimitiveTone = 'warning';
        let iconName: OrdersPrimitiveIcon = 'activity';

        if (category === 'delayed') {
            delayedCount += 1;
            categoryLabel = pastRequestedDelivery
                ? 'Past Requested Date'
                : `Delayed ${daysOpen}d`;
            statusTone = 'error';
            rowTone = 'error';
            iconName = 'alert-triangle';
        } else if (category === 'returned') {
            returnedCount += 1;
            categoryLabel = 'Returned';
            statusTone = 'info';
            rowTone = 'neutral';
            iconName = 'info';
        } else {
            pendingCount += 1;
            categoryLabel =
                order.FulfillmentStatus === 'PartiallyFulfilled' ? 'Partial Ship' : 'Pending Ship';
            statusTone = 'warning';
            rowTone = 'warning';
            iconName = 'activity';
        }

        const lineText =
            pendingLineCount > 0
                ? `${pendingLineCount} ${pendingLineCount === 1 ? 'line' : 'lines'} pending`
                : returnedLineCount > 0
                  ? `${returnedLineCount} returned`
                  : order.FulfillmentStatus === 'PartiallyFulfilled'
                    ? 'Partially fulfilled'
                    : 'Awaiting shipment';

        const reqDateText = FormatDate(order.RequestedDeliveryDate);
        const metaParts = [
            lineText,
            primaryProduct,
            reqDateText !== '—' ? `Req ${reqDateText}` : null,
        ].filter((part): part is string => Boolean(part));

        const secondaryBadgeLabel =
            order.FulfillmentStatus === 'PartiallyFulfilled' && category === 'delayed'
                ? 'Partial'
                : pendingLineCount > 0
                  ? `${pendingLineCount} ${pendingLineCount === 1 ? 'line' : 'lines'}`
                  : null;

        const orderNum = order.OrderNumber || 'ORD';
        const compactMetaLine = primaryProduct
            ? `${orderNum} · ${lineText} · ${primaryProduct}`
            : `${orderNum} · ${lineText}`;

        return {
            ID: order.ID,
            OrderNumber: order.OrderNumber || 'ORD',
            CustomerName: FormatOrderCustomerName(order),
            Category: category,
            CategoryLabel: categoryLabel,
            StatusTone: statusTone,
            RowTone: rowTone,
            IconName: iconName,
            PendingLineCount: pendingLineCount,
            ReturnedLineCount: returnedLineCount,
            PrimaryProduct: primaryProduct,
            DaysOpen: daysOpen,
            MetaLine: metaParts.join(' · '),
            CompactMetaLine: compactMetaLine,
            SecondaryBadgeLabel: secondaryBadgeLabel,
        };
    });

    items.sort(
        (a, b) =>
            categorySortRank(a.Category) - categorySortRank(b.Category) ||
            b.DaysOpen - a.DaysOpen ||
            b.PendingLineCount - a.PendingLineCount ||
            a.OrderNumber.localeCompare(b.OrderNumber),
    );

    const filteredItems = activeCategory
        ? items.filter((item) => item.Category === activeCategory)
        : items;

    let carrierExceptionCount = 0;
    let labelFailedCount = 0;
    for (const shipment of options.shipments ?? []) {
        if (shipment.Status === 'Exception') carrierExceptionCount += 1;
        else if (shipment.Status === 'LabelFailed') labelFailedCount += 1;
    }

    const overallTone: OrdersPrimitiveTone =
        delayedCount > 0 || carrierExceptionCount > 0 || labelFailedCount > 0
            ? 'error'
            : pendingCount > 0
              ? 'warning'
              : returnedCount > 0
                ? 'info'
                : 'success';

    return {
        ReferenceDay: referenceDay,
        SlaDays: slaDays,
        TotalExceptions: items.length,
        DelayedCount: delayedCount,
        PendingCount: pendingCount,
        ReturnedCount: returnedCount,
        OpenLineCount: openLineCount,
        CarrierExceptionCount: carrierExceptionCount,
        LabelFailedCount: labelFailedCount,
        OverallTone: overallTone,
        AllItems: items,
        VisibleItems: filteredItems.slice(0, maxItems),
    };
}

/**
 * Standalone compiled Angular dashboard widget surfacing physical order fulfillment exceptions,
 * delayed shipments, and returned lines across `home`, `dashboard`, `mobile`, and `tray` surfaces.
 */
@RegisterClass(BaseDashboardPart, ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS)
@Component({
    standalone: true,
    selector: 'mjo-orders-fulfillment-exceptions-widget',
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
            class="ofew-surface"
            [class.ofew-compact]="IsCompactSurface"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            aria-label="Fulfillment Exceptions">
            <header mjSurfaceHeader class="ofew-header">
                <div class="ofew-title-group">
                    <span class="ofew-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-triangle-exclamation"></i>
                    </span>
                    <div class="ofew-title-stack">
                        <h3 class="ofew-title">Fulfillment Exceptions</h3>
                        @if (!IsCompactSurface) {
                            <span class="ofew-subtitle">SLA {{ Summary.SlaDays }}d · as of {{ Summary.ReferenceDay }}</span>
                        }
                    </div>
                </div>
                <div class="ofew-header-actions">
                    <mj-badge [Tone]="Summary.OverallTone" Variant="subtle" Size="xs" [Pill]="true">
                        {{ Summary.TotalExceptions }} open
                    </mj-badge>
                    @if (ActiveCategoryLabel) {
                        <mj-badge
                            Tone="info"
                            Variant="outline"
                            Size="xs"
                            [Pill]="true"
                            [Interactive]="true"
                            AriaLabel="Clear exception category filter"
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
                        AriaLabel="Refresh Fulfillment Exceptions"
                        (Activated)="loadContent()">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </mj-badge>
                </div>
            </header>

            <div mjSurfaceBody class="ofew-body">
                <mj-card Level="sunken" Padding="sm" Gap="none" class="ofew-summary-card">
                    <div mjCardBody class="ofew-metrics-strip">
                        <mj-metric
                            Label="Pending Lines"
                            [Value]="Summary.OpenLineCount"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.OpenLineCount > 0 ? 'warning' : 'neutral'" />
                        <mj-metric
                            Label="Returned Orders"
                            [Value]="Summary.ReturnedCount"
                            Size="sm"
                            Density="sm"
                            [Tone]="Summary.ReturnedCount > 0 ? 'info' : 'neutral'" />
                        @if (Summary.CarrierExceptionCount > 0 || Summary.LabelFailedCount > 0) {
                            <mj-metric
                                Label="Carrier Exceptions"
                                [Value]="Summary.CarrierExceptionCount"
                                Size="sm"
                                Density="sm"
                                [Tone]="Summary.CarrierExceptionCount > 0 ? 'error' : 'neutral'" />
                            <mj-metric
                                Label="Label Failed"
                                [Value]="Summary.LabelFailedCount"
                                Size="sm"
                                Density="sm"
                                [Tone]="Summary.LabelFailedCount > 0 ? 'error' : 'neutral'" />
                        }
                    </div>
                </mj-card>

                <div class="ofew-kpi-grid" role="group" aria-label="Fulfillment exception filters">
                    <mj-stat-tile
                        class="ofew-kpi-tile"
                        Label="Delayed"
                        [Value]="Summary.DelayedCount"
                        IconName="alert-triangle"
                        [IconTone]="Summary.DelayedCount > 0 ? 'error' : 'neutral'"
                        [Tone]="Summary.DelayedCount > 0 ? 'error' : 'neutral'"
                        [BadgeText]="IsCompactSurface ? null : (Summary.DelayedCount > 0 ? 'Past SLA' : 'Clear')"
                        [BadgeTone]="Summary.DelayedCount > 0 ? 'error' : 'success'"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveCategory === 'delayed'"
                        [AriaLabel]="'Filter delayed shipments: ' + Summary.DelayedCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleCategory('delayed')" />

                    <mj-stat-tile
                        class="ofew-kpi-tile"
                        Label="Awaiting Ship"
                        [Value]="Summary.PendingCount"
                        IconName="activity"
                        [IconTone]="Summary.PendingCount > 0 ? 'warning' : 'success'"
                        [Tone]="Summary.PendingCount > 0 ? 'warning' : 'success'"
                        [BadgeText]="IsCompactSurface ? null : (Summary.PendingCount > 0 ? 'In queue' : 'On track')"
                        [BadgeTone]="Summary.PendingCount > 0 ? 'warning' : 'success'"
                        BadgeVariant="subtle"
                        [Interactive]="true"
                        [Selected]="ActiveCategory === 'pending'"
                        [AriaLabel]="'Filter pending shipments: ' + Summary.PendingCount"
                        [Size]="IsCompactSurface ? 'xs' : 'sm'"
                        Level="elevated"
                        Elevation="sm"
                        (AfterActivate)="ToggleCategory('pending')" />
                </div>

                @if (IsLoading && Summary.TotalExceptions === 0) {
                    <mj-surface class="ofew-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="activity" Size="sm" Tone="info" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="ofew-state-text">Loading fulfillment exceptions…</span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (ErrorMessage) {
                    <mj-surface class="ofew-list-surface" Level="sunken" Padding="sm" Radius="surface" Tone="error">
                        <div mjSurfaceBody>
                            <mj-row Density="sm" Tone="error">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                </span>
                                <span mjRowContent role="alert" class="ofew-state-text">{{ ErrorMessage }}</span>
                                <span mjRowTrailing>
                                    <mj-badge
                                        Tone="error"
                                        Variant="subtle"
                                        Size="xs"
                                        [Pill]="true"
                                        [Interactive]="true"
                                        AriaLabel="Retry loading fulfillment exceptions"
                                        (Activated)="loadContent()">
                                        Retry
                                    </mj-badge>
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else if (Summary.VisibleItems.length === 0) {
                    <mj-surface class="ofew-list-surface" Level="sunken" Padding="sm" Radius="surface">
                        <div mjSurfaceBody>
                            <mj-row Density="sm">
                                <span mjRowLeading aria-hidden="true">
                                    <mj-icon Name="check" Size="sm" Tone="success" [Decorative]="true" />
                                </span>
                                <span mjRowContent class="ofew-state-text">
                                    {{ ActiveCategory ? 'No orders in this exception category.' : 'All physical orders fulfilled.' }}
                                </span>
                            </mj-row>
                        </div>
                    </mj-surface>
                } @else {
                    <mj-surface class="ofew-list-surface" Level="sunken" Padding="xs" Radius="surface">
                        <div mjSurfaceBody class="ofew-row-list" role="listbox" aria-label="Fulfillment exception orders">
                            @for (item of Summary.VisibleItems; track item.ID) {
                                <mj-row
                                    class="ofew-exception-row"
                                    [Density]="IsCompactSurface ? 'xs' : 'sm'"
                                    [Interactive]="true"
                                    ItemRole="option"
                                    [Tone]="item.RowTone"
                                    (AfterSelect)="OnOpenOrder(item.ID)">
                                    <span mjRowLeading class="ofew-row-leading" aria-hidden="true">
                                        <mj-icon
                                            [Name]="item.IconName"
                                            Size="sm"
                                            [Tone]="item.StatusTone"
                                            [Decorative]="true" />
                                    </span>
                                    <div mjRowContent class="ofew-row-content">
                                        <div class="ofew-row-heading">
                                            <span class="ofew-row-customer">{{ item.CustomerName }}</span>
                                            @if (!IsCompactSurface) {
                                                <span class="ofew-order-num">{{ item.OrderNumber }}</span>
                                            }
                                        </div>
                                        <span class="ofew-row-meta">
                                            {{ IsCompactSurface ? item.CompactMetaLine : item.MetaLine }}
                                        </span>
                                    </div>
                                    <div mjRowTrailing class="ofew-row-badges">
                                        <mj-badge
                                            [Tone]="item.StatusTone"
                                            Variant="subtle"
                                            Size="xs"
                                            [Pill]="true">
                                            {{ item.CategoryLabel }}
                                        </mj-badge>
                                        @if (!IsCompactSurface && item.SecondaryBadgeLabel) {
                                            <mj-badge
                                                Tone="neutral"
                                                Variant="outline"
                                                Size="xs"
                                                [Pill]="true">
                                                {{ item.SecondaryBadgeLabel }}
                                            </mj-badge>
                                        }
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

            .ofew-surface {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
                width: 100%;
                min-width: 0;
            }

            .ofew-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2);
                flex-wrap: wrap;
            }

            .ofew-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .ofew-header-icon {
                display: inline-flex;
                align-items: center;
                justify-content: center;
                width: var(--mj-space-7);
                height: var(--mj-space-7);
                border-radius: var(--mj-radius-md);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-status-warning-text, var(--mj-brand-primary));
                font-size: var(--mj-text-sm);
                flex-shrink: 0;
            }

            .ofew-title-stack {
                display: flex;
                flex-direction: column;
                min-width: 0;
            }

            .ofew-title {
                margin: 0;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                line-height: 1.3;
            }

            .ofew-subtitle {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .ofew-header-actions {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
            }

            .ofew-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .ofew-summary-card {
                width: 100%;
                min-width: 0;
            }

            .ofew-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .ofew-metrics-strip mj-metric {
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
            }

            .ofew-kpi-grid {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .ofew-compact .ofew-kpi-grid {
                gap: var(--mj-space-1);
            }

            .ofew-kpi-tile {
                min-width: 0;
            }

            .ofew-list-surface {
                width: 100%;
                min-width: 0;
            }

            .ofew-row-list {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
                min-width: 0;
            }

            .ofew-exception-row {
                min-width: 0;
            }

            .ofew-row-leading {
                display: inline-flex;
                align-items: center;
                justify-content: center;
                flex-shrink: 0;
            }

            .ofew-row-content {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-0-5);
                min-width: 0;
            }

            .ofew-row-heading {
                display: flex;
                align-items: baseline;
                gap: var(--mj-space-2);
                min-width: 0;
            }

            .ofew-row-customer {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .ofew-order-num {
                font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                white-space: nowrap;
                flex-shrink: 0;
            }

            .ofew-row-meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
                overflow: hidden;
                text-overflow: ellipsis;
                white-space: nowrap;
            }

            .ofew-row-badges {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-1);
                flex-wrap: wrap;
                justify-content: flex-end;
                flex-shrink: 0;
            }

            .ofew-state-text {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-secondary);
            }

            @media (max-width: 640px) {
                .ofew-header {
                    align-items: flex-start;
                }

                .ofew-metrics-strip,
                .ofew-kpi-grid {
                    grid-template-columns: 1fr;
                }

                .ofew-row-heading {
                    flex-wrap: wrap;
                    gap: var(--mj-space-1);
                }

                .ofew-row-badges {
                    justify-content: flex-start;
                    max-width: 100%;
                }
            }
        `
    ],
})
export class OrdersFulfillmentExceptionsWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    /** Canonical MJ P13 {@link WidgetDiscoveryMetadata} + catalog descriptor. */
    public static readonly WidgetDiscoveryMetadata: OrdersFulfillmentExceptionsWidgetDiscoveryMetadata =
        ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA;

    private readonly navigationService = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedOrders: FulfillmentExceptionOrderRow[] = [];
    private loadedLines: FulfillmentExceptionLineRow[] = [];
    private loadedShipments: FulfillmentExceptionShipmentRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'sm';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema =
        FULFILLMENT_EXCEPTIONS_SETTINGS_SCHEMA;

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

    @Input() public MaxItems: number = DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS;
    @Input() public SlaDays: number = DEFAULT_FULFILLMENT_SLA_DAYS;
    @Input() public CompanyId: string | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> = new EventEmitter<OrdersWidgetJsonObject>();

    public ActiveCategory: FulfillmentExceptionCategory | null = null;
    public Summary: FulfillmentExceptionsSummary = BuildFulfillmentExceptionsSummary({
        orders: [],
        lines: [],
        maxItems: DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS,
        slaDays: DEFAULT_FULFILLMENT_SLA_DAYS,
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
            this.settingsSchema = value.settingsSchema ?? FULFILLMENT_EXCEPTIONS_SETTINGS_SCHEMA;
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

    /** True when mounted in a compact surface (`mobile`, `tray`, `desktop-widget`, `companion`, `sm`, or `hostContext.isCompact`). */
    public get IsCompactSurface(): boolean {
        const activeSurface: string = this.surface;
        return (
            activeSurface === 'mobile' ||
            activeSurface === 'tray' ||
            activeSurface === 'desktop-widget' ||
            activeSurface === 'companion' ||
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
            defaultValue: DEFAULT_MAX_FULFILLMENT_EXCEPTION_ITEMS,
            min: 1,
            max: MAX_FULFILLMENT_EXCEPTION_ITEMS_CAP,
        });
    }

    /** Effective fulfillment SLA threshold in days resolved from settings or `@Input() SlaDays`. */
    public get EffectiveSlaDays(): number {
        return ResolveNumericWidgetSetting({
            key: 'slaDays',
            hostUserSettings: this._widgetHostProps?.userSettings,
            localUserSettings: this.userSettings,
            panelConfig: this.Panel?.config,
            fallbackInput: this.SlaDays,
            defaultValue: DEFAULT_FULFILLMENT_SLA_DAYS,
            min: MIN_FULFILLMENT_SLA_DAYS,
            max: MAX_FULFILLMENT_SLA_DAYS,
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

    /** Human-readable label for the active exception category filter badge, or `null` when unfiltered. */
    public get ActiveCategoryLabel(): string | null {
        switch (this.ActiveCategory) {
            case 'delayed':
                return 'Delayed';
            case 'pending':
                return 'Awaiting Ship';
            case 'returned':
                return 'Returned';
            default:
                return null;
        }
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

    /** Toggles filtering the visible exception list to a single category. */
    public ToggleCategory(category: FulfillmentExceptionCategory): void {
        this.ActiveCategory = this.ActiveCategory === category ? null : category;
        this.rebuildSummary();
    }

    /** Clears the active exception category filter. */
    public ClearCategoryFilter(): void {
        if (this.ActiveCategory !== null) {
            this.ActiveCategory = null;
            this.rebuildSummary();
        }
    }

    /** Loads unfulfilled orders and physical lines in a single batched `RunViews` request. */
    public override async loadContent(): Promise<void> {
        const seq = ++this.loadSequence;
        this.ErrorMessage = null;

        const provider: IMetadataProvider | null = this.ProviderToUse ?? null;
        if (!provider || !CanReadOrdersEntity(provider, MJO_ENTITIES.OrderHeader)) {
            this.loadedOrders = [];
            this.loadedLines = [];
            this.loadedShipments = [];
            this.rebuildSummary();
            return;
        }

        this.IsLoading = true;
        this.cdr.markForCheck();

        try {
            const rv = RunView.FromMetadataProvider(provider);
            const companyId = this.EffectiveCompanyId;
            const canReadLines = CanReadOrdersEntity(provider, MJO_ENTITIES.OrderLine);
            const canReadShipments = CanReadOrdersEntity(provider, MJO_ENTITIES.OrderShipment);

            const queries: RunViewParams[] = [
                {
                    EntityName: MJO_ENTITIES.OrderHeader,
                    Fields: [...FULFILLMENT_EXCEPTION_ORDER_FIELDS],
                    ExtraFilter: BuildFulfillmentExceptionsOrderFilter({
                        organizationId: this.hostContext?.organizationId ?? null,
                        companyId,
                    }),
                    OrderBy: FULFILLMENT_EXCEPTION_ORDERS_ORDER,
                    MaxRows: FULFILLMENT_EXCEPTIONS_QUERY_LIMIT,
                    ResultType: 'simple',
                },
                ...(canReadLines
                    ? [
                          {
                              EntityName: MJO_ENTITIES.OrderLine,
                              Fields: [...FULFILLMENT_EXCEPTION_LINE_FIELDS],
                              ExtraFilter: BuildFulfillmentExceptionsLineFilter({ companyId }),
                              OrderBy: 'LineNumber ASC',
                              MaxRows: FULFILLMENT_EXCEPTIONS_QUERY_LIMIT,
                              ResultType: 'simple' as const,
                          },
                      ]
                    : []),
                ...(canReadShipments
                    ? [
                          {
                              EntityName: MJO_ENTITIES.OrderShipment,
                              Fields: [...FULFILLMENT_EXCEPTION_SHIPMENT_FIELDS],
                              ExtraFilter: BuildFulfillmentExceptionsShipmentFilter(),
                              MaxRows: FULFILLMENT_EXCEPTIONS_QUERY_LIMIT,
                              ResultType: 'simple' as const,
                          },
                      ]
                    : []),
            ];

            const results = await rv.RunViews(queries, provider.CurrentUser);
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }

            const orderResult = results?.[0];
            if (!orderResult || !orderResult.Success) {
                throw new Error(
                    orderResult?.ErrorMessage || 'Unable to load fulfillment exceptions.',
                );
            }

            const lineIdx = canReadLines ? 1 : -1;
            const shipmentIdx = canReadShipments ? (canReadLines ? 2 : 1) : -1;
            const lineResult = lineIdx >= 0 ? results?.[lineIdx] : undefined;
            const shipmentResult = shipmentIdx >= 0 ? results?.[shipmentIdx] : undefined;
            this.loadedOrders =
                (orderResult.Results as FulfillmentExceptionOrderRow[] | undefined) ?? [];
            this.loadedLines =
                lineResult?.Success
                    ? ((lineResult.Results as FulfillmentExceptionLineRow[] | undefined) ?? [])
                    : [];

            const rawShipments = shipmentResult?.Success
                ? ((shipmentResult.Results as FulfillmentExceptionShipmentRow[] | undefined) ?? [])
                : [];

            // F-12: When company-scoped, filter exception shipments by querying their parent OrderHeaders
            // for CompanyID (NOT only unfulfilled loadedOrders!) so post-pickup carrier exceptions on
            // already-Fulfilled orders are ALWAYS counted! Chunk IDs in batches of 100.
            if (canReadShipments && companyId && rawShipments.length > 0) {
                const uniqueOrderIds = [...new Set(rawShipments.map((s) => s.OrderHeaderID).filter((id) => IsValidUUID(id)))];
                const matchingOrderIds = new Set<string>();
                const chunkSize = 100;
                const chunkQueries: RunViewParams[] = [];
                for (let i = 0; i < uniqueOrderIds.length; i += chunkSize) {
                    const chunk = uniqueOrderIds.slice(i, i + chunkSize);
                    chunkQueries.push({
                        EntityName: MJO_ENTITIES.OrderHeader,
                        Fields: ['ID'],
                        ExtraFilter: `CompanyID = '${companyId}' AND ID IN (${chunk.map((id) => `'${id}'`).join(',')})`,
                        MaxRows: chunkSize,
                        ResultType: 'simple',
                    });
                }
                if (chunkQueries.length > 0) {
                    const matchResults = await rv.RunViews(chunkQueries, provider.CurrentUser);
                    if (this.isDestroyed || seq !== this.loadSequence) return;
                    for (const res of matchResults ?? []) {
                        if (res?.Success) {
                            for (const row of (res.Results ?? []) as Array<{ ID: string }>) {
                                matchingOrderIds.add(row.ID.toLowerCase());
                            }
                        }
                    }
                }
                this.loadedShipments = rawShipments.filter((s) => matchingOrderIds.has(s.OrderHeaderID.toLowerCase()));
            } else {
                this.loadedShipments = rawShipments;
            }
            this.rebuildSummary();
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) {
                return;
            }
            this.ErrorMessage =
                err instanceof Error ? err.message : 'Unable to load fulfillment exceptions.';
            this.loadedOrders = [];
            this.loadedLines = [];
            this.loadedShipments = [];
            this.rebuildSummary();
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    /** Emits an upward open-record intent for the selected exception order row. */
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
        this.Summary = BuildFulfillmentExceptionsSummary({
            orders: this.loadedOrders,
            lines: this.loadedLines,
            shipments: this.loadedShipments,
            maxItems: this.EffectiveMaxItems,
            slaDays: this.EffectiveSlaDays,
            activeCategory: this.ActiveCategory,
        });
        this.cdr.markForCheck();
    }
}

/**
 * Tree-shaking retention helper so `@RegisterClass(BaseDashboardPart, 'OrdersFulfillmentExceptionsWidget')`
 * stays intact in production ESBuild bundles.
 */
export function LoadOrdersFulfillmentExceptionsWidget(): void {
    void OrdersFulfillmentExceptionsWidgetComponent;
}
