/**
 * @fileoverview `orders-shipping-queue-widget` — L2 pluggable compiled Angular widget for
 * batch shipping labels, packing slips, weekly quota throttle visibility, box-splitting, and
 * red `LabelFailed` exception handling (v1 A-3.6 & v2 §8).
 *
 * Follows `docs/ui-architecture.md`: ZERO data-access service layer — reads `OrderShipment` via
 * batched `RunView` and invokes `OrdersCreateShipmentLabelsOperation`,
 * `OrdersGetShipmentDocumentsOperation`, `OrdersPlanShipmentsOperation`, and
 * `OrdersRetryShipmentLabelsOperation` directly. Uses `--mj-*` design tokens exclusively.
 */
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
import { FormsModule } from '@angular/forms';
import {
    CompositeKey,
    RunView,
    type IMetadataProvider,
    type RunViewParams,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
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
    LoadOrdersEngine,
    OrdersCancelShipmentOperation,
    OrdersCreateShipmentLabelsOperation,
    OrdersEngine,
    OrdersGetShipmentDocumentsOperation,
    OrdersPlanShipmentsOperation,
    OrdersRetryShipmentLabelsOperation,
    RequireUUID,
    type OrdersGetShipmentDocumentsOutput,
    type mjBizAppsOrdersOrderShipmentEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';
import {
    CanReadOrdersEntity,
    ClampWidgetInteger,
    ORDERS_WIDGET_SOURCE_APP,
    ResolveNumericWidgetSetting,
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

export const ORDERS_SHIPPING_QUEUE_WIDGET_CLASS = 'OrdersShippingQueueWidget';
export const DEFAULT_MAX_SHIPPING_QUEUE_ITEMS = 25;
export const MAX_SHIPPING_QUEUE_ITEMS_CAP = 100;
export const SHIPPING_QUEUE_QUERY_LIMIT = 200;

export type ShippingQueueShipmentStatus = mjBizAppsOrdersOrderShipmentEntity['Status'];

export interface ShippingQueueShipmentRow {
    ID: mjBizAppsOrdersOrderShipmentEntity['ID'];
    OrderHeaderID: mjBizAppsOrdersOrderShipmentEntity['OrderHeaderID'];
    OrderHeader: mjBizAppsOrdersOrderShipmentEntity['OrderHeader'];
    ShippingProviderAccountID: mjBizAppsOrdersOrderShipmentEntity['ShippingProviderAccountID'];
    CarrierCode: mjBizAppsOrdersOrderShipmentEntity['CarrierCode'];
    PackageSequence: mjBizAppsOrdersOrderShipmentEntity['PackageSequence'];
    Status: ShippingQueueShipmentStatus;
    TrackingNumber: mjBizAppsOrdersOrderShipmentEntity['TrackingNumber'];
    ServiceLevel: mjBizAppsOrdersOrderShipmentEntity['ServiceLevel'];
    LabelFormat: mjBizAppsOrdersOrderShipmentEntity['LabelFormat'];
    LastErrorCode: mjBizAppsOrdersOrderShipmentEntity['LastErrorCode'];
    LastError: mjBizAppsOrdersOrderShipmentEntity['LastError'];
    LeaseUntil?: mjBizAppsOrdersOrderShipmentEntity['LeaseUntil'];
    /** Optional linked `ORDERS_SHIPMENT_EXCEPTION` Task summary surfaced in the exception lane. */
    ExceptionTaskID?: string | null;
    ExceptionTaskName?: string | null;
    ExceptionTaskStatus?: string | null;
}

export interface ShippingQueueSummary {
    PendingCount: number;
    LabelFailedCount: number;
    LabelCreatedCount: number;
    InTransitCount: number;
    ExceptionCount: number;
    FailedRows: readonly ShippingQueueShipmentRow[];
    ReadyRows: readonly ShippingQueueShipmentRow[];
    ActiveRows: readonly ShippingQueueShipmentRow[];
}

export interface OrdersShippingQueueWidgetDiscoveryMetadata
    extends Omit<WidgetDiscoveryMetadata, 'SupportedSurfaces'> {
    readonly SupportedSurfaces: readonly OrdersWidgetSurface[];
    readonly id: string;
    readonly title: string;
    readonly description: string;
    readonly category: 'Orders';
    readonly icon: 'fa-solid fa-truck-fast';
    readonly kind: 'compiled-angular';
    readonly classRegistrationKey: typeof ORDERS_SHIPPING_QUEUE_WIDGET_CLASS;
    readonly supportedSurfaces: readonly OrdersWidgetSurface[];
    readonly defaultSizeClass: 'sm' | 'md' | 'lg' | 'wide' | 'tall';
    readonly defaultSpan: OrdersWidgetSpan;
    readonly sourceApp: typeof ORDERS_WIDGET_SOURCE_APP;
}

const SUPPORTED_SURFACES: readonly OrdersWidgetSurface[] = ['home', 'dashboard', 'tray'];

const SHIPPING_QUEUE_SETTINGS_SCHEMA: OrdersWidgetSettingsSchema = {
    type: 'object',
    title: 'Shipping Queue Settings',
    properties: {
        maxItems: {
            type: 'integer',
            title: 'Maximum shipments shown',
            description: 'Caps rows displayed in the shipping queue list.',
            minimum: 1,
            maximum: MAX_SHIPPING_QUEUE_ITEMS_CAP,
            default: DEFAULT_MAX_SHIPPING_QUEUE_ITEMS,
        },
        weeklyLimitDisplay: {
            type: 'integer',
            title: 'Weekly quota target',
            description: 'Optional weekly label budget shown in the batch print button.',
            minimum: 0,
        },
    },
    additionalProperties: false,
};

const BASE_DISCOVERY_METADATA = BuildWidgetDiscoveryFromCompiledClass(
    ORDERS_SHIPPING_QUEUE_WIDGET_CLASS,
    {
        Name: 'OrdersShippingQueue',
        Title: 'Shipping Queue',
        Description:
            'Batch label printing with weekly throttle quota, box-splitting drawer, and carrier LabelFailed exception lane.',
        Icon: 'fa-solid fa-truck-fast',
        SupportedSurfaces: SUPPORTED_SURFACES,
        DefaultSizeClass: 'lg',
        DefaultColSpan: 6,
        DefaultRowSpan: 4,
        Properties: [
            {
                name: 'maxItems',
                type: 'number',
                required: false,
                defaultValue: DEFAULT_MAX_SHIPPING_QUEUE_ITEMS,
                description: 'Maximum number of shipments displayed.',
            },
            {
                name: 'weeklyLimitDisplay',
                type: 'number',
                required: false,
                description: 'Optional weekly label quota shown in batch print CTA.',
            },
        ],
        SettingsSchema: SHIPPING_QUEUE_SETTINGS_SCHEMA,
    },
);

export const ORDERS_SHIPPING_QUEUE_WIDGET_METADATA: OrdersShippingQueueWidgetDiscoveryMetadata =
    Object.freeze({
        ...BASE_DISCOVERY_METADATA,
        SupportedSurfaces: SUPPORTED_SURFACES,
        id: ORDERS_SHIPPING_QUEUE_WIDGET_CLASS,
        title: 'Shipping Queue',
        description:
            'Batch label printing with weekly throttle quota, box-splitting drawer, and carrier LabelFailed exception lane.',
        category: 'Orders',
        icon: 'fa-solid fa-truck-fast',
        kind: 'compiled-angular',
        classRegistrationKey: ORDERS_SHIPPING_QUEUE_WIDGET_CLASS,
        supportedSurfaces: SUPPORTED_SURFACES,
        defaultSizeClass: 'lg',
        defaultSpan: { colSpan: 6, rowSpan: 4 },
        sourceApp: ORDERS_WIDGET_SOURCE_APP,
    });

export const SHIPPING_QUEUE_FIELDS: readonly (keyof ShippingQueueShipmentRow)[] = [
    'ID',
    'OrderHeaderID',
    'OrderHeader',
    'ShippingProviderAccountID',
    'CarrierCode',
    'PackageSequence',
    'Status',
    'TrackingNumber',
    'ServiceLevel',
    'LabelFormat',
    'LastErrorCode',
    'LastError',
    'LeaseUntil',
];

export interface SplitBoxLineDraft {
    OrderLineID: string;
    LineNumber?: number | null;
    ProductName?: string | null;
    TotalQuantity: number;
    Box1Quantity: number;
    Box2Quantity: number;
}

export interface PrintableShipmentDocument {
    OrderShipmentID: string;
    Format: 'PDF' | 'PNG' | 'ZPL';
    LabelURL: string | null;
    LabelFileID: string | null;
    LabelContentBase64: string | null;
    LabelContentType: string | null;
    PackingSlipFileID: string | null;
    PackingSlipHTML: string | null;
    RawZPL: string | null;
}

/** Validate that every split-box line allocates its exact total quantity across Box 1 and Box 2 (F-15). */
export function FindSplitBoxQuantityMismatch(lines: readonly SplitBoxLineDraft[]): SplitBoxLineDraft | null {
    for (const line of lines) {
        const b1 = Number(line.Box1Quantity ?? 0);
        const b2 = Number(line.Box2Quantity ?? 0);
        const total = Number(line.TotalQuantity ?? 0);
        if (b1 < 0 || b2 < 0 || Math.abs(b1 + b2 - total) > 0.0001) {
            return line;
        }
    }
    return null;
}

/** Validate an external carrier URL to https:/http: only (Electron-safe L4 rule). */
export function IsSafeExternalShippingUrl(url: string | null | undefined): boolean {
    if (!url) return false;
    try {
        const parsed = new URL(url);
        return parsed.protocol === 'https:' || parsed.protocol === 'http:';
    } catch {
        return false;
    }
}

/** Build the validated two-box payload for `Orders.PlanShipments` (F-14). */
export function BuildSplitBoxPayload(
    orderHeaderID: string,
    existingShipmentID: string,
    serviceLevel: string | null,
    weightValue: number,
    lines: readonly SplitBoxLineDraft[],
): {
    OrderHeaderID: string;
    Boxes: Array<{
        OrderShipmentID?: string | null;
        ServiceLevel?: string | null;
        WeightValue?: number | null;
        WeightUnit?: 'LB' | 'KG' | null;
        Lines: Array<{ OrderLineID: string; Quantity: number }>;
    }>;
} {
    const box1Lines = lines
        .filter((l) => l.Box1Quantity > 0)
        .map((l) => ({ OrderLineID: l.OrderLineID, Quantity: l.Box1Quantity }));
    const box2Lines = lines
        .filter((l) => l.Box2Quantity > 0)
        .map((l) => ({ OrderLineID: l.OrderLineID, Quantity: l.Box2Quantity }));

    const boxes: Array<{
        OrderShipmentID?: string | null;
        ServiceLevel?: string | null;
        WeightValue?: number | null;
        WeightUnit?: 'LB' | 'KG' | null;
        Lines: Array<{ OrderLineID: string; Quantity: number }>;
    }> = [];
    if (box1Lines.length > 0) {
        boxes.push({
            OrderShipmentID: existingShipmentID,
            ServiceLevel: serviceLevel || null,
            WeightValue: weightValue,
            WeightUnit: 'LB',
            Lines: box1Lines,
        });
    }
    if (box2Lines.length > 0) {
        boxes.push({
            OrderShipmentID: null,
            ServiceLevel: serviceLevel || null,
            WeightValue: weightValue,
            WeightUnit: 'LB',
            Lines: box2Lines,
        });
    }
    return { OrderHeaderID: orderHeaderID, Boxes: boxes };
}

/**
 * F-4 (Cycle 4): Determine whether a shipment row uses the Manual shipping provider,
 * checking both `row.CarrierCode` and the underlying `ShippingProviderAccount` -> `ShippingProvider.Code`
 * in `OrdersEngine` (covers planned shipments whose `CarrierCode` is still null).
 */
export function IsManualShipmentRow(
    row: Pick<ShippingQueueShipmentRow, 'CarrierCode' | 'ShippingProviderAccountID'>,
): boolean {
    if ((row.CarrierCode ?? '').trim().toLowerCase() === 'manual') return true;
    if (!row.ShippingProviderAccountID) return false;
    const acct = OrdersEngine.Instance.ShippingProviderAccountByID(row.ShippingProviderAccountID);
    if (!acct?.ShippingProviderID) return false;
    const prov = OrdersEngine.Instance.ShippingProviderByID(acct.ShippingProviderID);
    return (prov?.Code ?? '').trim().toLowerCase() === 'manual';
}

/** Pure summary builder for shipping queue counts and lanes. */
export function BuildShippingQueueSummary(
    rows: readonly ShippingQueueShipmentRow[],
    maxItems = DEFAULT_MAX_SHIPPING_QUEUE_ITEMS,
): ShippingQueueSummary {
    const cap = ClampWidgetInteger(maxItems, DEFAULT_MAX_SHIPPING_QUEUE_ITEMS, 1, MAX_SHIPPING_QUEUE_ITEMS_CAP);
    // F-5 (Cycle 4): Include CancelRequested rows in the Action Required lane so pending manual-review
    // cancellations remain visible until an operator verifies the carrier portal and closes them.
    const failedRows = rows.filter((r) => r.Status === 'LabelFailed' || r.Status === 'CancelRequested');
    const readyRows = rows.filter((r) => r.Status === 'Pending').slice(0, cap);
    const activeRows = rows
        .filter((r) =>
            r.Status === 'LabelCreated' ||
            r.Status === 'InTransit' ||
            r.Status === 'OutForDelivery' ||
            r.Status === 'Exception',
        )
        .slice(0, cap);

    return {
        PendingCount: rows.filter((r) => r.Status === 'Pending').length,
        LabelFailedCount: failedRows.length,
        LabelCreatedCount: rows.filter((r) => r.Status === 'LabelCreated').length,
        InTransitCount: rows.filter((r) => r.Status === 'InTransit' || r.Status === 'OutForDelivery').length,
        ExceptionCount: rows.filter((r) => r.Status === 'Exception').length,
        FailedRows: failedRows.slice(0, cap),
        ReadyRows: readyRows,
        ActiveRows: activeRows,
    };
}

/** Pure label for the weekly-throttled batch print button (v1 A-3.6). */
export function FormatBatchPrintLabel(
    selectedCount: number,
    remainingWeekly: number | null,
    weeklyLimit: number | null,
): string {
    if (remainingWeekly != null && weeklyLimit != null) {
        return `Print labels + slips (${selectedCount} selected · ${remainingWeekly} of ${weeklyLimit} remaining this week)`;
    }
    return `Print labels + slips (${selectedCount} selected)`;
}

@RegisterClass(BaseDashboardPart, ORDERS_SHIPPING_QUEUE_WIDGET_CLASS)
@Component({
    selector: 'orders-shipping-queue-widget',
    standalone: true,
    imports: [
        FormsModule,
        MJSurfaceComponent,
        MJSurfaceHeaderDirective,
        MJSurfaceBodyDirective,
        MJCardComponent,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJMetricComponent,
        MJBadgeComponent,
        MJIconComponent,
        MJRowComponent,
        MJRowLeadingDirective,
        MJRowContentDirective,
        MJRowTrailingDirective,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-surface
            class="osq-root"
            Level="bare"
            [Frameless]="true"
            Padding="none"
            [attr.data-surface]="surface"
            aria-label="Shipping Queue">
            <header mjSurfaceHeader class="osq-header">
                <div class="osq-title-group">
                    <span class="osq-header-icon" aria-hidden="true">
                        <i class="fa-solid fa-truck-fast"></i>
                    </span>
                    <span class="osq-title">Shipping Queue</span>
                    @if (Summary.LabelFailedCount > 0) {
                        <mj-badge Tone="error" Variant="subtle" Size="xs" [Pill]="true">
                            {{ Summary.LabelFailedCount }} label failed
                        </mj-badge>
                    }
                </div>
                <div class="osq-actions">
                    <button
                        type="button"
                        class="osq-btn osq-btn--primary"
                        [disabled]="SelectedIDs.size === 0 || Working"
                        (click)="PrintSelectedLabels()"
                        data-testid="shipping-print-batch-btn">
                        {{ BatchPrintLabel }}
                    </button>
                    <button
                        type="button"
                        class="osq-btn"
                        [disabled]="Working"
                        (click)="loadContent()"
                        data-testid="shipping-refresh-btn">
                        {{ IsLoading ? 'Refreshing…' : 'Refresh' }}
                    </button>
                </div>
            </header>

            <div mjSurfaceBody class="osq-body">
                @if (StatusBanner) {
                    <div class="osq-banner" data-testid="shipping-status-banner">{{ StatusBanner }}</div>
                }
                @if (LastDocuments.length > 0) {
                    <mj-card Level="sunken" Padding="sm" class="osq-docs-card" data-testid="shipping-documents-ready">
                        <div mjCardBody>
                            <div class="osq-lane-header">
                                <span class="osq-lane-title">Ready to Print ({{ LastDocuments.length }} document(s))</span>
                                <button type="button" class="osq-btn osq-btn--sm" (click)="ClearDocuments()">Dismiss</button>
                            </div>
                            @for (doc of LastDocuments; track doc.OrderShipmentID) {
                                <div class="osq-doc-row">
                                    <span class="osq-row-sub">Shipment {{ doc.OrderShipmentID }} ({{ doc.Format }})</span>
                                    <div class="osq-row-trailing">
                                        @if (doc.LabelContentBase64) {
                                            <button
                                                type="button"
                                                class="osq-btn osq-btn--sm osq-btn--primary"
                                                (click)="DownloadBase64Document(doc.LabelContentBase64, 'label-' + doc.OrderShipmentID + '.' + doc.Format.toLowerCase(), doc.LabelContentType || 'application/pdf')"
                                                data-testid="shipping-download-label-btn">
                                                Download Label ({{ doc.Format }})
                                            </button>
                                        }
                                        @if (doc.LabelURL) {
                                            <button type="button" class="osq-btn osq-btn--sm osq-btn--primary" (click)="OpenLabelUrl(doc.LabelURL)">Open Label</button>
                                        }
                                        @if (doc.PackingSlipHTML) {
                                            <button type="button" class="osq-btn osq-btn--sm" (click)="DownloadDocument(doc.PackingSlipHTML, 'packing-slip-' + doc.OrderShipmentID + '.html', 'text/html')">Download Slip</button>
                                        }
                                        @if (doc.RawZPL) {
                                            <button type="button" class="osq-btn osq-btn--sm" (click)="DownloadDocument(doc.RawZPL, 'label-' + doc.OrderShipmentID + '.zpl', 'text/plain')">Download ZPL</button>
                                        }
                                    </div>
                                </div>
                            }
                        </div>
                    </mj-card>
                }
                @if (ErrorMessage) {
                    <div class="osq-error" data-testid="shipping-error-banner">{{ ErrorMessage }}</div>
                }

                <mj-card Level="sunken" Padding="sm" Gap="none" class="osq-metrics-card">
                    <div mjCardBody class="osq-metrics-strip">
                        <mj-metric
                            Label="In Transit"
                            [Value]="Summary.InTransitCount"
                            Size="sm"
                            Density="sm"
                            Tone="info" />
                        <mj-metric
                            Label="Label Ready"
                            [Value]="Summary.LabelCreatedCount"
                            Size="sm"
                            Density="sm"
                            Tone="neutral" />
                    </div>
                </mj-card>

                <div class="osq-stats">
                    <mj-stat-tile
                        Label="Pending"
                        [Value]="Summary.PendingCount"
                        IconName="activity"
                        [IconTone]="Summary.PendingCount > 0 ? 'warning' : 'neutral'"
                        [Tone]="Summary.PendingCount > 0 ? 'warning' : 'neutral'"
                        Size="sm"
                        Level="elevated"
                        Elevation="sm" />
                    <mj-stat-tile
                        Label="Label Failed"
                        [Value]="Summary.LabelFailedCount"
                        IconName="alert-triangle"
                        [IconTone]="Summary.LabelFailedCount > 0 ? 'error' : 'neutral'"
                        [Tone]="Summary.LabelFailedCount > 0 ? 'error' : 'neutral'"
                        Size="sm"
                        Level="elevated"
                        Elevation="sm" />
                    <mj-stat-tile
                        Label="Exceptions"
                        [Value]="Summary.ExceptionCount"
                        IconName="alert-triangle"
                        [IconTone]="Summary.ExceptionCount > 0 ? 'error' : 'neutral'"
                        [Tone]="Summary.ExceptionCount > 0 ? 'error' : 'neutral'"
                        Size="sm"
                        Level="elevated"
                        Elevation="sm" />
                </div>

                @if (Summary.FailedRows.length > 0) {
                    <mj-card Level="sunken" Padding="sm" class="osq-failed-lane" data-testid="shipping-label-failed-lane">
                        <div mjCardBody>
                            <div class="osq-lane-header">
                                <span class="osq-lane-title osq-lane-title--error">Label Failed — Action Required</span>
                                <button
                                    type="button"
                                    class="osq-btn osq-btn--danger"
                                    [disabled]="Working || RetryableFailedRows.length === 0"
                                    (click)="RetryFailedLabels()"
                                    data-testid="shipping-retry-failed-btn">
                                    Retry failed ({{ RetryableFailedRows.length }})
                                </button>
                            </div>
                            @for (row of Summary.FailedRows; track row.ID) {
                                <mj-row Density="sm" Tone="error" [Interactive]="false">
                                    <span mjRowLeading class="osq-row-leading">
                                        <input
                                            type="checkbox"
                                            [checked]="SelectedIDs.has(row.ID)"
                                            (change)="ToggleSelect(row.ID)" />
                                        <mj-icon Name="alert-triangle" Size="sm" Tone="error" [Decorative]="true" />
                                    </span>
                                    <div mjRowContent>
                                        <div class="osq-row-main">
                                            <button type="button" class="osq-row-link" (click)="OpenShipment(row.ID)">
                                                {{ row.OrderHeader || row.OrderHeaderID }} · Box #{{ row.PackageSequence }}
                                            </button>
                                        </div>
                                        <div class="osq-row-sub osq-row-sub--error">
                                            {{ row.LastErrorCode || row.Status }}: {{ row.LastError || 'Label creation or cancellation requires action' }}
                                        </div>
                                        @if (row.ExceptionTaskName || row.ExceptionTaskID) {
                                            <div class="osq-row-sub" data-testid="shipping-exception-task-link">
                                                Linked Task (<code>ORDERS_SHIPMENT_EXCEPTION</code>):
                                                <strong>{{ row.ExceptionTaskName || row.ExceptionTaskID }}</strong>
                                                @if (row.ExceptionTaskStatus) { · {{ row.ExceptionTaskStatus }} }
                                            </div>
                                        }
                                    </div>
                                    <div mjRowTrailing class="osq-row-trailing">
                                        @if (IsManualRow(row)) {
                                            <input
                                                type="text"
                                                class="osq-field"
                                                placeholder="Manual tracking #"
                                                [(ngModel)]="ManualTrackingInputs[row.ID]"
                                                (click)="$event.stopPropagation()"
                                                data-testid="shipping-failed-manual-tracking-input" />
                                            <button
                                                type="button"
                                                class="osq-btn osq-btn--sm osq-btn--primary"
                                                [disabled]="Working || !(ManualTrackingInputs[row.ID] || '').trim()"
                                                (click)="$event.stopPropagation(); SubmitManualTracking(row.ID)"
                                                data-testid="shipping-failed-manual-submit-btn">
                                                Apply tracking
                                            </button>
                                        }
                                        @if (IsManualReviewRow(row)) {
                                            <button
                                                type="button"
                                                class="osq-btn osq-btn--sm osq-btn--danger"
                                                [disabled]="Working"
                                                (click)="$event.stopPropagation(); OpenManualReviewConfirm(row.ID)"
                                                data-testid="shipping-manual-review-open-btn">
                                                Verify &amp; resolve
                                            </button>
                                        }
                                        <mj-badge Tone="error" Variant="subtle" Size="xs" [Pill]="true">
                                            {{ row.Status }}
                                        </mj-badge>
                                    </div>
                                </mj-row>
                                @if (ManualReviewTargetID === row.ID) {
                                    <div class="osq-manual-review-panel" data-testid="shipping-manual-review-panel" (click)="$event.stopPropagation()">
                                        <label class="osq-manual-review-check">
                                            <input type="checkbox" [(ngModel)]="ManualReviewConfirmed" data-testid="shipping-manual-review-checkbox" />
                                            <span>I verified the carrier portal and confirmed no active label exists for Box #{{ row.PackageSequence }}.</span>
                                        </label>
                                        <input
                                            type="text"
                                            class="osq-field"
                                            placeholder="Operator verification note (e.g., Checked UPS portal at 14:30, no label)"
                                            [(ngModel)]="ManualReviewNote"
                                            data-testid="shipping-manual-review-note" />
                                        <div class="osq-row-trailing">
                                            @if (row.Status === 'LabelFailed') {
                                                <button
                                                    type="button"
                                                    class="osq-btn osq-btn--sm osq-btn--primary"
                                                    [disabled]="Working || !ManualReviewConfirmed"
                                                    (click)="ConfirmAndRetryManualReview(row.ID)"
                                                    data-testid="shipping-manual-review-retry-btn">
                                                    Confirm &amp; Retry Label
                                                </button>
                                            }
                                            <button
                                                type="button"
                                                class="osq-btn osq-btn--sm osq-btn--danger"
                                                [disabled]="Working || !ManualReviewConfirmed"
                                                (click)="ConfirmAndCloseManualReview(row.ID)"
                                                data-testid="shipping-manual-review-close-btn">
                                                Confirm &amp; Close Cancel
                                            </button>
                                            <button
                                                type="button"
                                                class="osq-btn osq-btn--sm"
                                                [disabled]="Working"
                                                (click)="CancelManualReviewConfirm()">
                                                Dismiss
                                            </button>
                                        </div>
                                    </div>
                                }
                            }
                        </div>
                    </mj-card>
                }

                <div class="osq-section">
                    <div class="osq-lane-header">
                        <span class="osq-lane-title">Ready to Label ({{ Summary.ReadyRows.length }})</span>
                    </div>
                    @if (Summary.ReadyRows.length === 0 && !IsLoading) {
                        <div class="osq-empty">No pending boxes waiting for labels.</div>
                    }
                    @for (row of Summary.ReadyRows; track row.ID) {
                        <mj-row Density="sm" Tone="neutral" [Interactive]="false">
                            <span mjRowLeading class="osq-row-leading">
                                <input
                                    type="checkbox"
                                    [checked]="SelectedIDs.has(row.ID)"
                                    (change)="ToggleSelect(row.ID)" />
                                <mj-icon Name="activity" Size="sm" Tone="warning" [Decorative]="true" />
                            </span>
                            <div mjRowContent>
                                <div class="osq-row-main">
                                    <button type="button" class="osq-row-link" (click)="OpenShipment(row.ID)">
                                        {{ row.OrderHeader || row.OrderHeaderID }} · Box #{{ row.PackageSequence }}
                                    </button>
                                </div>
                                <div class="osq-row-sub">
                                    {{ row.CarrierCode || 'Default carrier' }} · {{ row.ServiceLevel || 'Default service' }} · {{ row.LabelFormat || 'PDF' }}
                                </div>
                            </div>
                            <div mjRowTrailing class="osq-row-trailing">
                                @if (IsManualRow(row)) {
                                    <input
                                        type="text"
                                        class="osq-field"
                                        placeholder="Manual tracking #"
                                        [(ngModel)]="ManualTrackingInputs[row.ID]"
                                        (click)="$event.stopPropagation()"
                                        data-testid="shipping-manual-tracking-input" />
                                }
                                <button
                                    type="button"
                                    class="osq-btn osq-btn--sm"
                                    (click)="$event.stopPropagation(); OpenSplitDrawer(row)"
                                    data-testid="shipping-split-box-btn">
                                    Split box
                                </button>
                                <mj-badge [Tone]="StatusTone(row.Status)" Variant="subtle" Size="xs" [Pill]="true">
                                    {{ row.Status }}
                                </mj-badge>
                            </div>
                        </mj-row>
                    }
                </div>

                @if (Summary.ActiveRows.length > 0) {
                    <div class="osq-section" data-testid="shipping-active-lane">
                        <div class="osq-lane-header">
                            <span class="osq-lane-title">Labelled &amp; In Transit ({{ Summary.ActiveRows.length }})</span>
                        </div>
                        @for (row of Summary.ActiveRows; track row.ID) {
                            <mj-row Density="sm" [Tone]="StatusTone(row.Status)" [Interactive]="false">
                                <span mjRowLeading class="osq-row-leading">
                                    <mj-icon Name="truck" Size="sm" [Tone]="StatusTone(row.Status)" [Decorative]="true" />
                                </span>
                                <div mjRowContent>
                                    <div class="osq-row-main">
                                        <button type="button" class="osq-row-link" (click)="OpenShipment(row.ID)">
                                            {{ row.OrderHeader || row.OrderHeaderID }} · Box #{{ row.PackageSequence }}
                                        </button>
                                    </div>
                                    <div class="osq-row-sub">
                                        {{ row.CarrierCode || 'Carrier' }} · {{ row.TrackingNumber || 'Pending tracking' }}
                                    </div>
                                </div>
                                <div mjRowTrailing class="osq-row-trailing">
                                    @if (row.Status === 'LabelCreated') {
                                        <button
                                            type="button"
                                            class="osq-btn osq-btn--sm"
                                            [disabled]="Working"
                                            (click)="$event.stopPropagation(); ReprintShipment(row.ID)"
                                            data-testid="shipping-reprint-btn">
                                            Reprint
                                        </button>
                                    }
                                    <mj-badge [Tone]="StatusTone(row.Status)" Variant="subtle" Size="xs" [Pill]="true">
                                        {{ row.Status }}
                                    </mj-badge>
                                </div>
                            </mj-row>
                        }
                    </div>
                }

                @if (SplitDrawerOrderID) {
                    <mj-card Level="elevated" Padding="sm" class="osq-drawer" data-testid="shipping-box-split-drawer">
                        <div mjCardBody>
                            <div class="osq-lane-header">
                                <span class="osq-lane-title">Split Box — Order {{ SplitDrawerOrderLabel }}</span>
                                <button type="button" class="osq-btn osq-btn--sm" (click)="CloseSplitDrawer()">Close</button>
                            </div>
                            <div class="osq-drawer-fields">
                                <label class="osq-field">
                                    <span>Weight (LB)</span>
                                    <input type="number" min="0.1" step="0.1" [(ngModel)]="SplitWeightValue" />
                                </label>
                                <label class="osq-field">
                                    <span>Service Level</span>
                                    <input type="text" [(ngModel)]="SplitServiceLevel" placeholder="e.g. FEDEX_GROUND" />
                                </label>
                            </div>
                            @for (line of SplitLines; track line.OrderLineID) {
                                <div class="osq-doc-row">
                                    <span class="osq-row-sub">
                                        {{ line.LineNumber != null ? '#' + line.LineNumber + ' · ' : '' }}{{ line.ProductName || line.OrderLineID }} (Total {{ line.TotalQuantity }})
                                    </span>
                                    <div class="osq-row-trailing">
                                        <label class="osq-field">
                                            <span>Box 1 Qty</span>
                                            <input type="number" min="0" [max]="line.TotalQuantity" [(ngModel)]="line.Box1Quantity" />
                                        </label>
                                        <label class="osq-field">
                                            <span>Box 2 Qty</span>
                                            <input type="number" min="0" [max]="line.TotalQuantity" [(ngModel)]="line.Box2Quantity" />
                                        </label>
                                    </div>
                                </div>
                            }
                            @if (HasSplitQuantityMismatch) {
                                <div class="osq-error" data-testid="shipping-split-mismatch-error">
                                    Box 1 + Box 2 must equal each line's total quantity before saving.
                                </div>
                            }
                            <button
                                type="button"
                                class="osq-btn osq-btn--primary"
                                [disabled]="Working || SplitLines.length === 0 || HasSplitQuantityMismatch"
                                (click)="SaveBoxSplit()"
                                data-testid="shipping-save-split-btn">
                                Save box plan
                            </button>
                        </div>
                    </mj-card>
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
            .osq-root {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3, 12px);
                color: var(--mj-text-primary);
                width: 100%;
                min-width: 0;
            }
            .osq-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2, 8px);
                flex-wrap: wrap;
            }
            .osq-title-group {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2, 8px);
            }
            .osq-header-icon {
                display: inline-flex;
                align-items: center;
                justify-content: center;
                width: var(--mj-space-7, 28px);
                height: var(--mj-space-7, 28px);
                border-radius: var(--mj-radius-md, 8px);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-brand-primary);
                font-size: var(--mj-text-sm, 13px);
            }
            .osq-title {
                font-weight: var(--mj-font-semibold, 600);
                font-size: var(--mj-text-sm, 13px);
                color: var(--mj-text-primary);
            }
            .osq-actions {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2, 8px);
                flex-wrap: wrap;
            }
            .osq-body {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
            }
            .osq-metrics-card {
                width: 100%;
            }
            .osq-metrics-strip {
                display: grid;
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: var(--mj-space-2, 8px);
            }
            .osq-stats {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(110px, 1fr));
                gap: var(--mj-space-2, 8px);
            }
            .osq-failed-lane {
                border: 1px solid var(--mj-status-error);
            }
            .osq-section {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
            }
            .osq-lane-header {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2, 8px);
                margin-bottom: var(--mj-space-2, 8px);
            }
            .osq-lane-title {
                font-weight: var(--mj-font-semibold, 600);
                font-size: var(--mj-text-sm, 13px);
                color: var(--mj-text-secondary);
            }
            .osq-lane-title--error {
                color: var(--mj-status-error);
            }
            .osq-row-leading {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2, 8px);
            }
            .osq-row-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2, 8px);
            }
            .osq-manual-review-panel {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
                padding: var(--mj-space-2, 8px) var(--mj-space-3, 12px);
                margin: var(--mj-space-1, 4px) 0 var(--mj-space-2, 8px);
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-status-error-border, var(--mj-border-default));
            }
            .osq-manual-review-check {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2, 8px);
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-primary);
            }
            .osq-row-main {
                font-weight: 500;
                color: var(--mj-text-primary);
            }
            .osq-row-link {
                appearance: none;
                border: 0;
                padding: 0;
                background: transparent;
                font: inherit;
                font-weight: 500;
                color: var(--mj-text-primary);
                text-align: left;
                cursor: pointer;
            }
            .osq-row-link:hover {
                color: var(--mj-brand-primary);
                text-decoration: underline;
            }
            .osq-row-sub {
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
            }
            .osq-row-sub--error {
                color: var(--mj-status-error);
            }
            .osq-btn {
                padding: 6px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                border: 1px solid var(--mj-border-default);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
                font-size: var(--mj-text-xs, 12px);
                cursor: pointer;
            }
            .osq-btn--primary {
                background: var(--mj-brand-primary);
                color: var(--mj-text-inverse);
                border-color: var(--mj-brand-primary);
            }
            .osq-btn--danger {
                background: var(--mj-status-error);
                color: var(--mj-text-inverse);
                border-color: var(--mj-status-error);
            }
            .osq-btn--sm {
                padding: 4px 8px;
            }
            .osq-btn:disabled {
                opacity: 0.5;
                cursor: not-allowed;
            }
            .osq-banner {
                padding: 8px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-primary);
                font-size: var(--mj-text-xs, 12px);
            }
            .osq-error {
                padding: 8px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                border: 1px solid var(--mj-status-error);
                color: var(--mj-status-error);
                font-size: var(--mj-text-xs, 12px);
            }
            .osq-empty {
                padding: 12px;
                text-align: center;
                color: var(--mj-text-muted);
                font-size: var(--mj-text-xs, 12px);
            }
            .osq-drawer {
                border: 1px solid var(--mj-border-strong);
            }
            .osq-docs-card {
                border: 1px solid var(--mj-brand-primary);
            }
            .osq-doc-row {
                display: flex;
                align-items: center;
                justify-content: space-between;
                gap: var(--mj-space-2, 8px);
                padding: var(--mj-space-1, 4px) 0;
            }
            .osq-drawer-fields {
                display: flex;
                flex-wrap: wrap;
                gap: var(--mj-space-2, 8px);
                align-items: flex-end;
            }
            .osq-field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
            }
            .osq-field input {
                padding: 5px 8px;
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
        `,
    ],
})
export class OrdersShippingQueueWidgetComponent
    extends BaseDashboardPart
    implements OrdersWidgetHostProps, CompiledWidgetComponentInstance
{
    public static readonly WidgetDiscoveryMetadata: OrdersShippingQueueWidgetDiscoveryMetadata =
        ORDERS_SHIPPING_QUEUE_WIDGET_METADATA;

    private readonly nav = inject(NavigationService, { optional: true });
    private _widgetHostProps: OrdersWidgetHostProps | null = null;
    private hasInitialized = false;
    private isDestroyed = false;
    private loadSequence = 0;
    private loadedRows: ShippingQueueShipmentRow[] = [];

    @Input() public componentRole: 'widget' = 'widget';
    @Input() public surface: OrdersWidgetSurface = 'dashboard';
    @Input() public placementId = '';
    @Input() public sizeClass: OrdersWidgetSizeClass = 'lg';
    @Input() public hostContext: OrdersWidgetHostContext = {};
    @Input() public userSettings: Readonly<OrdersWidgetJsonObject> = {};
    @Input() public settingsSchema?: OrdersWidgetSettingsSchema = SHIPPING_QUEUE_SETTINGS_SCHEMA;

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

    @Input() public MaxItems: number = DEFAULT_MAX_SHIPPING_QUEUE_ITEMS;
    @Input() public WeeklyLimitDisplay: number | null = null;
    @Input() public UserStateScope: string | null = null;
    @Output() public UserSettingsChanged: EventEmitter<OrdersWidgetJsonObject> = new EventEmitter<OrdersWidgetJsonObject>();

    public Working = false;
    public StatusBanner: string | null = null;
    public RemainingWeeklyQuota: number | null = null;
    public SelectedIDs = new Set<string>();
    public Summary: ShippingQueueSummary = BuildShippingQueueSummary([]);

    public SplitDrawerOrderID: string | null = null;
    public SplitDrawerOrderLabel = '';
    public SplitDrawerShipmentID: string | null = null;
    public SplitWeightValue = 1;
    public SplitServiceLevel = '';
    public SplitLines: SplitBoxLineDraft[] = [];
    public LastDocuments: PrintableShipmentDocument[] = [];
    public LastMergedFileID: string | null = null;
    /** F-3 & F-4: Manual tracking numbers keyed by OrderShipmentID for Manual provider rows. */
    public ManualTrackingInputs: Record<string, string> = {};
    /** F-5 (Cycle 4): Inline carrier-portal verification panel state for ManualReviewRequired / CancelRequested rows. */
    public ManualReviewTargetID: string | null = null;
    public ManualReviewConfirmed = false;
    public ManualReviewNote = '';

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
            this.settingsSchema = value.settingsSchema ?? SHIPPING_QUEUE_SETTINGS_SCHEMA;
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

    public get EffectiveMaxItems(): number {
        return ResolveNumericWidgetSetting({
            key: 'maxItems',
            hostUserSettings: this._widgetHostProps?.userSettings,
            localUserSettings: this.userSettings,
            panelConfig: this.Panel?.config,
            fallbackInput: this.MaxItems,
            defaultValue: DEFAULT_MAX_SHIPPING_QUEUE_ITEMS,
            min: 1,
            max: MAX_SHIPPING_QUEUE_ITEMS_CAP,
        });
    }

    public get BatchPrintLabel(): string {
        return FormatBatchPrintLabel(this.SelectedIDs.size, this.RemainingWeeklyQuota, this.WeeklyLimitDisplay);
    }

    public StatusTone(status: ShippingQueueShipmentStatus): OrdersPrimitiveTone {
        if (status === 'LabelFailed' || status === 'Exception') return 'error';
        if (status === 'Delivered') return 'success';
        if (status === 'Pending') return 'warning';
        return 'info';
    }

    public ToggleSelect(id: string): void {
        if (this.SelectedIDs.has(id)) this.SelectedIDs.delete(id);
        else this.SelectedIDs.add(id);
        this.cdr.markForCheck();
    }

    public get HasSplitQuantityMismatch(): boolean {
        return FindSplitBoxQuantityMismatch(this.SplitLines) !== null;
    }

    public OpenSplitDrawer(row: ShippingQueueShipmentRow): void {
        this.SplitDrawerOrderID = row.OrderHeaderID;
        this.SplitDrawerOrderLabel = row.OrderHeader ?? row.OrderHeaderID;
        this.SplitDrawerShipmentID = row.ID;
        this.SplitServiceLevel = row.ServiceLevel ?? '';
        this.SplitLines = [];
        this.cdr.markForCheck();
        void this.loadSplitLines(row.ID, row.OrderHeaderID);
    }

    private async loadSplitLines(shipmentID: string, orderHeaderID: string): Promise<void> {
        const provider = this.ProviderToUse;
        if (!provider || !CanReadOrdersEntity(provider, MJO_ENTITIES.OrderShipmentLine)) return;
        const rv = RunView.FromMetadataProvider(provider);
        const canReadOrderLines = CanReadOrdersEntity(provider, MJO_ENTITIES.OrderLine);
        const queries: RunViewParams[] = [
            {
                EntityName: MJO_ENTITIES.OrderShipmentLine,
                ExtraFilter: `OrderShipmentID = '${RequireUUID(shipmentID, 'OrderShipmentID')}'`,
                Fields: ['OrderLineID', 'Quantity'],
                ResultType: 'simple',
            },
            ...(canReadOrderLines
                ? [
                      {
                          EntityName: MJO_ENTITIES.OrderLine,
                          ExtraFilter: `OrderHeaderID = '${RequireUUID(orderHeaderID, 'OrderHeaderID')}'`,
                          Fields: ['ID', 'LineNumber', 'Product', 'Description'],
                          ResultType: 'simple' as const,
                      },
                  ]
                : []),
        ];
        const results = await rv.RunViews(queries, provider.CurrentUser);
        const res = results?.[0];
        const olRes = canReadOrderLines ? results?.[1] : undefined;
        const orderLinesByID = new Map<string, { LineNumber: number | null; Label: string | null }>();
        if (olRes?.Success) {
            for (const ol of (olRes.Results ?? []) as Array<{ ID: string; LineNumber?: number | null; Product?: string | null; Description?: string | null }>) {
                orderLinesByID.set(ol.ID.toLowerCase(), {
                    LineNumber: ol.LineNumber ?? null,
                    Label: ol.Product || ol.Description || null,
                });
            }
        }
        if (res?.Success) {
            this.SplitLines = ((res.Results ?? []) as Array<{ OrderLineID: string; Quantity: number }>).map((r) => {
                const total = Number(r.Quantity ?? 0);
                const box1 = total > 1 ? Math.ceil(total / 2) : total;
                const meta = orderLinesByID.get(r.OrderLineID.toLowerCase());
                return {
                    OrderLineID: r.OrderLineID,
                    LineNumber: meta?.LineNumber ?? null,
                    ProductName: meta?.Label ?? null,
                    TotalQuantity: total,
                    Box1Quantity: box1,
                    Box2Quantity: Math.max(0, total - box1),
                };
            });
            this.cdr.markForCheck();
        }
    }

    public CloseSplitDrawer(): void {
        this.SplitDrawerOrderID = null;
        this.SplitDrawerShipmentID = null;
        this.SplitLines = [];
        this.cdr.markForCheck();
    }

    public ClearDocuments(): void {
        this.LastDocuments = [];
        this.LastMergedFileID = null;
        this.cdr.markForCheck();
    }

    public OpenLabelUrl(url: string | null): void {
        if (IsSafeExternalShippingUrl(url)) {
            window.open(url!, '_blank', 'noopener,noreferrer');
        }
    }

    public DownloadDocument(content: string, filename: string, mimeType: string): void {
        if (typeof document === 'undefined' || typeof URL === 'undefined' || typeof Blob === 'undefined') return;
        const blob = new Blob([content], { type: mimeType });
        const objectUrl = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = objectUrl;
        a.download = filename;
        a.rel = 'noopener noreferrer';
        a.click();
        URL.revokeObjectURL(objectUrl);
    }

    /** Decode Base64 PDF/PNG label bytes and trigger a safe browser/Electron file download (F-2). */
    public DownloadBase64Document(base64: string, filename: string, mimeType: string): void {
        if (typeof document === 'undefined' || typeof URL === 'undefined' || typeof Blob === 'undefined') return;
        const binary = atob(base64);
        const bytes = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
        const blob = new Blob([bytes], { type: mimeType });
        const objectUrl = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = objectUrl;
        a.download = filename;
        a.rel = 'noopener noreferrer';
        a.click();
        URL.revokeObjectURL(objectUrl);
    }

    /** Fetch & display printable documents for an already-labelled (`LabelCreated`) shipment (F-2). */
    public async ReprintShipment(shipmentID: string): Promise<void> {
        if (!shipmentID) return;
        this.Working = true;
        this.ErrorMessage = null;
        this.StatusBanner = null;
        this.cdr.markForCheck();
        try {
            const docOp = new OrdersGetShipmentDocumentsOperation();
            const docRes = await docOp.Execute({ OrderShipmentIDs: [shipmentID], IncludePackingSlips: true });
            if (!docRes.Success || !docRes.Output) {
                throw new Error(docRes.ErrorMessage || 'Could not retrieve printable documents for reprint.');
            }
            const docOut: OrdersGetShipmentDocumentsOutput = docRes.Output;
            this.LastMergedFileID = docOut.MergedFileID ?? null;
            this.LastDocuments = (docOut.Documents ?? []).map((d) => ({
                OrderShipmentID: d.OrderShipmentID,
                Format: d.Format,
                LabelURL: d.LabelURL ?? null,
                LabelFileID: d.LabelFileID ?? null,
                LabelContentBase64: d.LabelContentBase64 ?? null,
                LabelContentType: d.LabelContentType ?? null,
                PackingSlipFileID: d.PackingSlipFileID ?? null,
                PackingSlipHTML: d.PackingSlipHTML ?? null,
                RawZPL: d.RawZPL ?? null,
            }));
            if (!docOut.Success) {
                this.ErrorMessage =
                    docOut.Failures?.map((f) => f.Error).join('; ') ||
                    docOut.Message ||
                    'Some documents had warnings or missing label files.';
            }
            this.StatusBanner = `Reprint ready for shipment ${shipmentID}.`;
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not retrieve shipment documents.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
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

    public IsManualRow(row: ShippingQueueShipmentRow): boolean {
        return IsManualShipmentRow(row);
    }

    /** F-6 (Cycle 5): Rows eligible for automatic bulk retry (excludes ManualReviewRequired, CancelRequested, and Manual rows). */
    public get RetryableFailedRows(): readonly ShippingQueueShipmentRow[] {
        return this.Summary.FailedRows.filter(
            (r) => r.Status === 'LabelFailed' && r.LastErrorCode !== 'ManualReviewRequired' && !this.IsManualRow(r),
        );
    }

    /**
     * F-4 (Cycle 5): Offer Verify & resolve ONLY for `ManualReviewRequired` rows or `CancelRequested` rows
     * whose in-flight purchase lease (`LeaseUntil`) has already expired (never while a carrier label purchase is active!).
     */
    public IsManualReviewRow(row: ShippingQueueShipmentRow): boolean {
        const leaseActive = row.LeaseUntil != null && new Date(row.LeaseUntil).getTime() > Date.now();
        if (leaseActive) return false;
        return row.Status === 'CancelRequested' || row.LastErrorCode === 'ManualReviewRequired';
    }

    /** F-6 (Cycle 5): Submit a typed Manual tracking number directly from the Label Failed lane. */
    public async SubmitManualTracking(shipmentID: string): Promise<void> {
        const tracking = (this.ManualTrackingInputs[shipmentID] ?? '').trim();
        if (!tracking) {
            this.ErrorMessage = 'Enter a manual tracking number before applying.';
            this.cdr.markForCheck();
            return;
        }
        this.Working = true;
        this.ErrorMessage = null;
        this.StatusBanner = null;
        this.cdr.markForCheck();
        try {
            const createOp = new OrdersCreateShipmentLabelsOperation();
            const res = await createOp.Execute({
                OrderShipmentIDs: [shipmentID],
                Preview: false,
                ManualTrackingNumbers: { [shipmentID]: tracking },
            });
            if (!res.Success || !res.Output) {
                throw new Error(res.ErrorMessage || 'Could not apply manual tracking number.');
            }
            if (res.Output.Failed.length > 0) {
                this.ErrorMessage = res.Output.Failed.map((f) => f.Error || f.ErrorCode).join('; ');
            } else {
                this.StatusBanner = `Recorded manual tracking ${tracking} on shipment ${shipmentID}.`;
                delete this.ManualTrackingInputs[shipmentID];
            }
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not apply manual tracking number.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    public OpenManualReviewConfirm(shipmentID: string): void {
        this.ManualReviewTargetID = shipmentID;
        this.ManualReviewConfirmed = false;
        this.ManualReviewNote = '';
        this.ErrorMessage = null;
        this.cdr.markForCheck();
    }

    public CancelManualReviewConfirm(): void {
        this.ManualReviewTargetID = null;
        this.ManualReviewConfirmed = false;
        this.ManualReviewNote = '';
        this.cdr.markForCheck();
    }

    /** F-5 (Cycle 4): Operator-confirmed retry of a ManualReviewRequired shipment via Orders.RetryShipmentLabels. */
    public async ConfirmAndRetryManualReview(shipmentID: string): Promise<void> {
        if (!this.ManualReviewConfirmed) {
            this.ErrorMessage = 'Confirm that the carrier portal was checked and no active label exists before retrying.';
            this.cdr.markForCheck();
            return;
        }
        this.Working = true;
        this.ErrorMessage = null;
        this.StatusBanner = null;
        this.cdr.markForCheck();
        try {
            const retryOp = new OrdersRetryShipmentLabelsOperation();
            const res = await retryOp.Execute({
                OrderShipmentIDs: [shipmentID],
                Preview: false,
                ConfirmNoExistingLabel: true,
                OperatorConfirmationNote: this.ManualReviewNote.trim() || undefined,
            });
            if (!res.Success || !res.Output) {
                throw new Error(res.ErrorMessage || 'Manual-review label retry failed.');
            }
            this.StatusBanner = `Manual-review retry completed: ${res.Output.Succeeded} succeeded, ${res.Output.Adopted} adopted, ${res.Output.Failed} failed.`;
            this.CancelManualReviewConfirm();
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not retry manual-review shipment.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    /** F-5 (Cycle 4): Operator-confirmed closure of a ManualReviewRequired or CancelRequested shipment via Orders.CancelShipment. */
    public async ConfirmAndCloseManualReview(shipmentID: string): Promise<void> {
        if (!this.ManualReviewConfirmed) {
            this.ErrorMessage = 'Confirm that the carrier portal was checked and no active label exists before closing.';
            this.cdr.markForCheck();
            return;
        }
        this.Working = true;
        this.ErrorMessage = null;
        this.StatusBanner = null;
        this.cdr.markForCheck();
        try {
            const cancelOp = new OrdersCancelShipmentOperation();
            const res = await cancelOp.Execute({
                OrderShipmentID: shipmentID,
                Reason: this.ManualReviewNote.trim() || 'Closed after operator confirmed no active carrier label',
                ConfirmNoExistingLabel: true,
                OperatorConfirmationNote: this.ManualReviewNote.trim() || undefined,
            });
            if (!res.Success || !res.Output?.Success) {
                throw new Error(res.ErrorMessage || res.Output?.Message || 'Could not close shipment cancellation.');
            }
            this.StatusBanner = `Shipment ${shipmentID} closed as Cancelled.`;
            this.CancelManualReviewConfirm();
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not close manual-review shipment.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    public override async loadContent(): Promise<void> {
        const seq = ++this.loadSequence;
        this.ErrorMessage = null;

        const provider: IMetadataProvider | null = this.ProviderToUse ?? null;
        if (!provider || !CanReadOrdersEntity(provider, MJO_ENTITIES.OrderShipment)) {
            this.loadedRows = [];
            this.Summary = BuildShippingQueueSummary([], this.EffectiveMaxItems);
            this.cdr.markForCheck();
            return;
        }
        this.IsLoading = true;
        this.cdr.markForCheck();

        try {
            try {
                await LoadOrdersEngine(provider, provider.CurrentUser);
            } catch {
                // Non-fatal in minimal test environments where OrdersEngine metadata is mocked directly.
            }
            const rv = RunView.FromMetadataProvider(provider);
            const params: RunViewParams = {
                EntityName: MJO_ENTITIES.OrderShipment,
                ExtraFilter: `Status IN ('Pending', 'LabelFailed', 'CancelRequested', 'LabelCreated', 'InTransit', 'OutForDelivery', 'Exception')`,
                Fields: [...SHIPPING_QUEUE_FIELDS],
                OrderBy: 'Status ASC, PackageSequence ASC',
                MaxRows: SHIPPING_QUEUE_QUERY_LIMIT,
                ResultType: 'simple',
            };
            const results = await rv.RunViews([params], provider.CurrentUser);
            if (this.isDestroyed || seq !== this.loadSequence) return;
            const res = results?.[0];
            if (!res || !res.Success) {
                throw new Error(res?.ErrorMessage || 'Could not load shipping queue.');
            }
            this.loadedRows = (res.Results as ShippingQueueShipmentRow[] | undefined) ?? [];
            this.Summary = BuildShippingQueueSummary(this.loadedRows, this.EffectiveMaxItems);
        } catch (err) {
            if (this.isDestroyed || seq !== this.loadSequence) return;
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not load shipping queue.';
        } finally {
            if (!this.isDestroyed && seq === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    public async PrintSelectedLabels(): Promise<void> {
        const ids = [...this.SelectedIDs];
        if (ids.length === 0) return;
        this.Working = true;
        this.ErrorMessage = null;
        this.StatusBanner = null;
        this.cdr.markForCheck();
        try {
            const manualMap: Record<string, string> = {};
            for (const id of ids) {
                const v = (this.ManualTrackingInputs[id] ?? '').trim();
                if (v) manualMap[id] = v;
            }
            const createOp = new OrdersCreateShipmentLabelsOperation();
            const res = await createOp.Execute({
                OrderShipmentIDs: ids,
                Preview: false,
                ...(Object.keys(manualMap).length > 0 ? { ManualTrackingNumbers: manualMap } : {}),
            });
            if (!res.Success || !res.Output) {
                throw new Error(res.ErrorMessage || 'Label creation failed.');
            }
            const out = res.Output;
            this.RemainingWeeklyQuota = out.RemainingWeeklyQuota ?? this.RemainingWeeklyQuota;
            const createdIDs = out.Created.map((c) => c.OrderShipmentID);
            const urlByShipment = new Map(out.Created.map((c) => [c.OrderShipmentID, c.LabelURL ?? null]));
            if (createdIDs.length > 0) {
                const docOp = new OrdersGetShipmentDocumentsOperation();
                const docRes = await docOp.Execute({ OrderShipmentIDs: createdIDs, IncludePackingSlips: true });
                if (!docRes.Success || !docRes.Output) {
                    this.ErrorMessage =
                        docRes.ErrorMessage ||
                        'Labels were purchased, but retrieving printable documents failed.';
                } else {
                    // F-3: Always show ALL returned documents even on partial batch failure, and list Failures beside them!
                    const docOut: OrdersGetShipmentDocumentsOutput = docRes.Output;
                    this.LastMergedFileID = docOut.MergedFileID ?? null;
                    this.LastDocuments = (docOut.Documents ?? []).map((d) => ({
                        OrderShipmentID: d.OrderShipmentID,
                        Format: d.Format,
                        LabelURL: d.LabelURL ?? urlByShipment.get(d.OrderShipmentID) ?? null,
                        LabelFileID: d.LabelFileID ?? null,
                        LabelContentBase64: d.LabelContentBase64 ?? null,
                        LabelContentType: d.LabelContentType ?? null,
                        PackingSlipFileID: d.PackingSlipFileID ?? null,
                        PackingSlipHTML: d.PackingSlipHTML ?? null,
                        RawZPL: d.RawZPL ?? null,
                    }));
                    if (!docOut.Success) {
                        this.ErrorMessage =
                            docOut.Failures?.map((f) => `${f.OrderShipmentID ?? 'Batch'}: ${f.Error}`).join('; ') ||
                            docOut.Message ||
                            'Some shipments are missing printable label files.';
                    }
                }
            }
            this.StatusBanner = `Created ${out.Created.length} label(s), ${out.Failed.length} failed, ${out.Throttled.length} throttled.`;
            this.SelectedIDs.clear();
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not create labels.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    public async RetryFailedLabels(): Promise<void> {
        // F-1, F-5 & F-6: Retry ONLY automatic-retryable carrier failures (exclude ManualReviewRequired,
        // CancelRequested, and Manual rows — Manual rows use Apply tracking / Print labels with tracking input).
        const failedIDs = this.RetryableFailedRows.map((r) => r.ID);
        if (failedIDs.length === 0) {
            this.ErrorMessage =
                'No automatic-retryable failed shipments (use Verify & resolve for manual-review rows or Apply tracking / Print labels for Manual rows).';
            this.cdr.markForCheck();
            return;
        }
        this.Working = true;
        this.ErrorMessage = null;
        this.cdr.markForCheck();
        try {
            const retryOp = new OrdersRetryShipmentLabelsOperation();
            const res = await retryOp.Execute({ OrderShipmentIDs: failedIDs, Preview: false });
            if (!res.Success || !res.Output) throw new Error(res.ErrorMessage || 'Retry failed.');
            this.StatusBanner = `Retried ${res.Output.Attempted}: ${res.Output.Succeeded} succeeded, ${res.Output.Adopted} adopted, ${res.Output.Failed} failed.`;
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not retry failed labels.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    public async SaveBoxSplit(): Promise<void> {
        if (!this.SplitDrawerOrderID || !this.SplitDrawerShipmentID) return;
        const mismatch = FindSplitBoxQuantityMismatch(this.SplitLines);
        if (mismatch) {
            this.ErrorMessage = `Box 1 + Box 2 must equal total quantity (${mismatch.TotalQuantity}) for ${mismatch.ProductName || mismatch.OrderLineID}.`;
            this.cdr.markForCheck();
            return;
        }
        const payload = BuildSplitBoxPayload(
            this.SplitDrawerOrderID,
            this.SplitDrawerShipmentID,
            this.SplitServiceLevel || null,
            this.SplitWeightValue,
            this.SplitLines,
        );
        if (payload.Boxes.length === 0) {
            this.ErrorMessage = 'Assign at least one line quantity to a box before saving.';
            this.cdr.markForCheck();
            return;
        }
        this.Working = true;
        this.ErrorMessage = null;
        this.cdr.markForCheck();
        try {
            const planOp = new OrdersPlanShipmentsOperation();
            const res = await planOp.Execute(payload);
            if (!res.Success || !res.Output?.Success) {
                throw new Error(res.ErrorMessage || res.Output?.Message || 'Could not update box plan.');
            }
            this.StatusBanner = `Box plan saved (${payload.Boxes.length} box(es)).`;
            this.CloseSplitDrawer();
            await this.loadContent();
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Could not save box split.';
        } finally {
            this.Working = false;
            this.cdr.markForCheck();
        }
    }

    public OpenShipment(id: string): void {
        if (!id) return;
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenEntityRecord(MJO_ENTITIES.OrderShipment, id, 'view');
            return;
        }
        const request: OrdersWidgetOpenRecordRequest = {
            entityName: MJO_ENTITIES.OrderShipment,
            primaryKey: [{ fieldName: 'ID', value: id }],
            openMode: 'default',
        };
        if (this._widgetHostProps?.onOpenRecord) {
            void this._widgetHostProps.onOpenRecord(request);
            return;
        }
        if (this.nav && typeof this.nav.OpenEntityRecord === 'function') {
            this.nav.OpenEntityRecord(MJO_ENTITIES.OrderShipment, CompositeKey.FromID(id));
            return;
        }
        void this.onOpenRecord(request);
    }
}

export function LoadOrdersShippingQueueWidget(): void {
    void OrdersShippingQueueWidgetComponent;
}
