/**
 * Orders domain detail plugin for `TaskApprovalNotificationCard` (Wave 4 Unified Inbox).
 *
 * Registers with `MJGlobal.Instance.ClassFactory` against a `StampClassName` anchor matching
 * `@mj-biz-apps/tasks-core`'s `BaseTaskApprovalDetailPlugin` so Unified Inbox approval cards
 * for Order Concessions, Refund Requests, and Entitlement Access Overrides render domain-native
 * labels, metrics, metadata rows, and deep-link navigation without taking a direct runtime
 * dependency on `@mj-biz-apps/tasks-core`.
 *
 * @module @mj-biz-apps/orders-ng
 */
import { RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass, StampClassName } from '@memberjunction/global';

/** Canonical unminified base class name queried by `TaskApprovalDetailPluginRegistry`. */
export const TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS = 'BaseTaskApprovalDetailPlugin';

/** Orders approval entity names registered in `MJGlobal.Instance.ClassFactory`. */
export const ORDERS_CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';
export const ORDERS_REFUND_REQUEST_ENTITY = 'MJ_BizApps_Orders: Refund Requests';
export const ORDERS_ACCESS_OVERRIDE_ENTITY = 'MJ_BizApps_Orders: Entitlement Access Overrides';
const ORDERS_ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const ORDERS_PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';
const TASKS_ENTITY = 'MJ_BizApps_Tasks: Tasks';

/** Orders approval task type codes handled by `OrdersApprovalDetailPlugin`. */
export const ORDERS_CONCESSION_TASK_TYPE_CODE = 'ORDERS_CONCESSION_APPROVAL';
export const ORDERS_REFUND_TASK_TYPE_CODE = 'ORDERS_REFUND_APPROVAL';
export const ORDERS_ACCESS_OVERRIDE_TASK_TYPE_CODE = 'ORDERS_ACCESS_OVERRIDE';

/** Tone values aligned with `@mj-biz-apps/tasks-core` `TaskApprovalBadgeTone`. */
export type OrdersTaskApprovalBadgeTone = 'neutral' | 'info' | 'warning' | 'danger' | 'success';

/** Navigation intent aligned with `@mj-biz-apps/tasks-core` `TaskApprovalNavigationIntent`. */
export interface OrdersTaskApprovalNavigationIntent {
    Kind: 'record' | 'conversation' | 'dashboard' | 'view' | 'query' | 'app' | 'tour' | 'external' | 'inbox';
    EntityName?: string;
    RecordID?: string;
    AppName?: string;
    NavItemName?: string;
    Url?: string;
    QueryParams?: Record<string, string>;
}

/** Linked record reference aligned with `@mj-biz-apps/tasks-core` `TaskApprovalLinkRef`. */
export interface OrdersTaskApprovalLinkRef {
    EntityID?: string | null;
    EntityName: string;
    RecordID: string;
    Label?: string | null;
}

/** Context passed to `BuildSummary` / `LoadEnrichedSummary` by `TaskApprovalNotificationCard`. */
export interface OrdersTaskApprovalDetailContext {
    NotificationID: string;
    TaskID: string | null;
    TaskName: string | null;
    TaskTypeID: string | null;
    TaskTypeCode: string | null;
    TaskTypeName: string | null;
    LinkedEntityID: string | null;
    LinkedEntityName: string | null;
    LinkedRecordID: string | null;
    LinkedRecordLabel: string | null;
    Links: readonly OrdersTaskApprovalLinkRef[];
    Priority: string | null;
    DueAt: string | null;
    RequestedByName: string | null;
    ViaRoleName: string | null;
    SourceAppName: string | null;
    NotificationTitle: string | null;
    NotificationMessage: string | null;
    DomainPayload: Readonly<Record<string, unknown>>;
}

/** Compact KPI metric pill displayed on the approval card. */
export interface OrdersTaskApprovalSummaryMetric {
    Label: string;
    Value: string;
    Tone?: OrdersTaskApprovalBadgeTone;
    IconClass?: string;
}

/** Badge rendered alongside status & priority pills in the approval card. */
export interface OrdersTaskApprovalSummaryBadge {
    Label: string;
    Tone: OrdersTaskApprovalBadgeTone;
    IconClass?: string;
}

/** Key/value detail row rendered inside the approval card body. */
export interface OrdersTaskApprovalMetadataRow {
    Label: string;
    Value: string;
}

/** Structured summary returned to `TaskApprovalNotificationCard`. */
export interface OrdersTaskApprovalDetailSummary {
    CategoryLabel?: string | null;
    Subtitle?: string | null;
    Description?: string | null;
    IconClass?: string | null;
    Badges?: OrdersTaskApprovalSummaryBadge[];
    Metrics?: OrdersTaskApprovalSummaryMetric[];
    MetadataRows?: OrdersTaskApprovalMetadataRow[];
    PrimaryActionLabel?: string | null;
    PrimaryNavigateIntent?: OrdersTaskApprovalNavigationIntent | null;
    ApproveActionLabel?: string | null;
    RejectActionLabel?: string | null;
}

/**
 * Local anchor base class stamped with `'BaseTaskApprovalDetailPlugin'` so `MJGlobal.Instance.ClassFactory`
 * discovers `OrdersApprovalDetailPlugin` when `TaskApprovalDetailPluginRegistry` queries for
 * `BaseTaskApprovalDetailPlugin` registrations.
 */
export abstract class BaseTaskApprovalDetailPluginAnchor {
    public abstract readonly PluginKey: string;
    public readonly AlternateKeys?: readonly string[];
    public abstract CanHandle(context: OrdersTaskApprovalDetailContext): boolean;
    public abstract BuildSummary(context: OrdersTaskApprovalDetailContext): OrdersTaskApprovalDetailSummary;
    public LoadEnrichedSummary?(
        context: OrdersTaskApprovalDetailContext,
        provider?: IMetadataProvider,
        contextUser?: UserInfo,
    ): Promise<OrdersTaskApprovalDetailSummary | null>;
}
StampClassName(BaseTaskApprovalDetailPluginAnchor, TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS);

type OrdersApprovalKind = 'concession' | 'refund' | 'accessOverride';

const UUID_SHAPE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const ENTITY_BY_KIND: Record<OrdersApprovalKind, string> = {
    concession: ORDERS_CONCESSION_ENTITY,
    refund: ORDERS_REFUND_REQUEST_ENTITY,
    accessOverride: ORDERS_ACCESS_OVERRIDE_ENTITY,
};

const OVERRIDE_TYPE_LABELS: Record<string, string> = {
    WaivePaymentHold: 'Waive Payment Hold',
    DeferCutoff: 'Defer Renewal Cutoff',
};

interface EnrichedConcessionRow {
    ID: string;
    OrderHeaderID?: string | null;
    OrderHeader?: string | null;
    DeliveryForm?: string | null;
    ReasonCategory?: string | null;
    Reason?: string | null;
    ComputedValue?: number | null;
    CumulativeShare?: number | null;
    AddedDays?: number | null;
    AddedQuantity?: number | null;
    Status?: string | null;
    RequestedByUser?: string | null;
}

interface EnrichedRefundRow {
    ID: string;
    PaymentHeaderID?: string | null;
    PaymentHeader?: string | null;
    Amount?: number | null;
    Reason?: string | null;
    Status?: string | null;
    RequestedByUser?: string | null;
}

interface EnrichedOverrideRow {
    ID: string;
    OrderHeaderID?: string | null;
    OrderHeader?: string | null;
    OverrideType?: string | null;
    Reason?: string | null;
    EffectiveThrough?: string | Date | null;
    Status?: string | null;
    RequestedByUser?: string | null;
}

/**
 * Unified Inbox approval detail plugin for BizApps Orders.
 * Handles Order Concessions, Refund Requests, and Entitlement Access Overrides.
 */
@RegisterClass(BaseTaskApprovalDetailPluginAnchor, ORDERS_CONCESSION_ENTITY)
@RegisterClass(BaseTaskApprovalDetailPluginAnchor, ORDERS_REFUND_REQUEST_ENTITY)
@RegisterClass(BaseTaskApprovalDetailPluginAnchor, ORDERS_ACCESS_OVERRIDE_ENTITY)
export class OrdersApprovalDetailPlugin extends BaseTaskApprovalDetailPluginAnchor {
    public readonly PluginKey = ORDERS_CONCESSION_ENTITY;

    public override readonly AlternateKeys: readonly string[] = [
        ORDERS_REFUND_REQUEST_ENTITY,
        ORDERS_ACCESS_OVERRIDE_ENTITY,
        ORDERS_CONCESSION_TASK_TYPE_CODE,
        ORDERS_REFUND_TASK_TYPE_CODE,
        ORDERS_ACCESS_OVERRIDE_TASK_TYPE_CODE,
    ];

    public CanHandle(context: OrdersTaskApprovalDetailContext): boolean {
        return resolveOrdersApprovalKind(context) !== null;
    }

    public BuildSummary(context: OrdersTaskApprovalDetailContext): OrdersTaskApprovalDetailSummary {
        const kind = resolveOrdersApprovalKind(context) ?? 'concession';
        const linked = resolveLinkedRecord(context, kind);
        const payload = context.DomainPayload ?? {};

        switch (kind) {
            case 'concession':
                return this.buildConcessionSummary(context, payload, linked);
            case 'refund':
                return this.buildRefundSummary(context, payload, linked);
            case 'accessOverride':
                return this.buildAccessOverrideSummary(context, payload, linked);
        }
    }

    /**
     * Reads the linked Order Concession, Refund Request, or Entitlement Access Override record
     * safely via `RunView` to enrich the card summary. Returns `null` gracefully if the record
     * cannot be read (e.g. RLS denial, missing record, or non-UUID identifier).
     */
    public override async LoadEnrichedSummary(
        context: OrdersTaskApprovalDetailContext,
        provider?: IMetadataProvider,
        contextUser?: UserInfo,
    ): Promise<OrdersTaskApprovalDetailSummary | null> {
        const kind = resolveOrdersApprovalKind(context);
        if (!kind) return null;

        const linked = resolveLinkedRecord(context, kind);
        if (!linked?.RecordID || !UUID_SHAPE.test(linked.RecordID)) {
            return null;
        }

        try {
            const rv = provider ? RunView.FromMetadataProvider(provider) : new RunView();
            const filter = `ID = '${linked.RecordID}'`;

            if (kind === 'concession') {
                const res = await rv.RunView<EnrichedConcessionRow>(
                    {
                        EntityName: ORDERS_CONCESSION_ENTITY,
                        ExtraFilter: filter,
                        Fields: [
                            'ID',
                            'OrderHeaderID',
                            'OrderHeader',
                            'DeliveryForm',
                            'ReasonCategory',
                            'Reason',
                            'ComputedValue',
                            'CumulativeShare',
                            'AddedDays',
                            'AddedQuantity',
                            'Status',
                            'RequestedByUser',
                        ],
                        MaxRows: 1,
                        ResultType: 'simple',
                    },
                    contextUser,
                );
                const row = res?.Success ? res.Results?.[0] : undefined;
                if (!row) return null;
                return this.BuildSummary({
                    ...context,
                    RequestedByName: context.RequestedByName || row.RequestedByUser || null,
                    DomainPayload: {
                        ...context.DomainPayload,
                        orderNumber: row.OrderHeader ?? readString(context.DomainPayload, 'orderNumber', 'OrderNumber'),
                        deliveryForm: row.DeliveryForm ?? readString(context.DomainPayload, 'deliveryForm', 'DeliveryForm'),
                        reasonCategory: row.ReasonCategory ?? readString(context.DomainPayload, 'reasonCategory', 'ReasonCategory'),
                        reason: row.Reason ?? readString(context.DomainPayload, 'reason', 'Reason'),
                        computedValue: row.ComputedValue ?? readNumber(context.DomainPayload, 'computedValue', 'ComputedValue', 'amount', 'Amount'),
                        cumulativeShare: row.CumulativeShare ?? readNumber(context.DomainPayload, 'cumulativeShare', 'CumulativeShare'),
                        addedDays: row.AddedDays ?? readNumber(context.DomainPayload, 'addedDays', 'AddedDays'),
                        addedQuantity: row.AddedQuantity ?? readNumber(context.DomainPayload, 'addedQuantity', 'AddedQuantity'),
                        status: row.Status ?? readString(context.DomainPayload, 'status', 'Status'),
                    },
                });
            }

            if (kind === 'refund') {
                const res = await rv.RunView<EnrichedRefundRow>(
                    {
                        EntityName: ORDERS_REFUND_REQUEST_ENTITY,
                        ExtraFilter: filter,
                        Fields: ['ID', 'PaymentHeaderID', 'PaymentHeader', 'Amount', 'Reason', 'Status', 'RequestedByUser'],
                        MaxRows: 1,
                        ResultType: 'simple',
                    },
                    contextUser,
                );
                const row = res?.Success ? res.Results?.[0] : undefined;
                if (!row) return null;
                return this.BuildSummary({
                    ...context,
                    RequestedByName: context.RequestedByName || row.RequestedByUser || null,
                    DomainPayload: {
                        ...context.DomainPayload,
                        paymentNumber: row.PaymentHeader ?? readString(context.DomainPayload, 'paymentNumber', 'PaymentNumber'),
                        amount: row.Amount ?? readNumber(context.DomainPayload, 'amount', 'Amount'),
                        reason: row.Reason ?? readString(context.DomainPayload, 'reason', 'Reason'),
                        status: row.Status ?? readString(context.DomainPayload, 'status', 'Status'),
                    },
                });
            }

            const res = await rv.RunView<EnrichedOverrideRow>(
                {
                    EntityName: ORDERS_ACCESS_OVERRIDE_ENTITY,
                    ExtraFilter: filter,
                    Fields: ['ID', 'OrderHeaderID', 'OrderHeader', 'OverrideType', 'Reason', 'EffectiveThrough', 'Status', 'RequestedByUser'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                contextUser,
            );
            const row = res?.Success ? res.Results?.[0] : undefined;
            if (!row) return null;
            return this.BuildSummary({
                ...context,
                RequestedByName: context.RequestedByName || row.RequestedByUser || null,
                DomainPayload: {
                    ...context.DomainPayload,
                    orderNumber: row.OrderHeader ?? readString(context.DomainPayload, 'orderNumber', 'OrderNumber'),
                    overrideType: row.OverrideType ?? readString(context.DomainPayload, 'overrideType', 'OverrideType'),
                    effectiveThrough: formatDateValue(row.EffectiveThrough) ?? readString(context.DomainPayload, 'effectiveThrough', 'EffectiveThrough'),
                    reason: row.Reason ?? readString(context.DomainPayload, 'reason', 'Reason'),
                    status: row.Status ?? readString(context.DomainPayload, 'status', 'Status'),
                },
            });
        } catch {
            return null;
        }
    }

    private buildConcessionSummary(
        context: OrdersTaskApprovalDetailContext,
        payload: Readonly<Record<string, unknown>>,
        linked: { EntityName: string; RecordID: string } | null,
    ): OrdersTaskApprovalDetailSummary {
        const deliveryForm = readString(payload, 'deliveryForm', 'DeliveryForm', 'concessionType', 'ConcessionType');
        const orderNumber = readString(payload, 'orderNumber', 'OrderNumber', 'orderHeader', 'OrderHeader') ?? findLinkLabel(context, ORDERS_ORDER_HEADER_ENTITY);
        const amount = readNumber(payload, 'computedValue', 'ComputedValue', 'amount', 'Amount');
        const cumulativeShare = readNumber(payload, 'cumulativeShare', 'CumulativeShare');
        const addedDays = readNumber(payload, 'addedDays', 'AddedDays');
        const addedQuantity = readNumber(payload, 'addedQuantity', 'AddedQuantity');
        const reasonCategory = readString(payload, 'reasonCategory', 'ReasonCategory');
        const reason = readString(payload, 'reason', 'Reason');

        const metrics: OrdersTaskApprovalSummaryMetric[] = [];
        if (amount != null) {
            metrics.push({ Label: 'Concession Value', Value: formatCurrency(amount), Tone: 'warning', IconClass: 'fa-solid fa-tag' });
        }
        if (cumulativeShare != null) {
            metrics.push({ Label: 'Order Share', Value: formatPercent(cumulativeShare), Tone: 'info' });
        }
        if (addedDays != null && addedDays !== 0) {
            metrics.push({ Label: 'Added Days', Value: `${addedDays}d`, Tone: 'info' });
        }
        if (addedQuantity != null && addedQuantity > 0) {
            metrics.push({ Label: 'Added Seats', Value: String(addedQuantity), Tone: 'info' });
        }

        const metadataRows: OrdersTaskApprovalMetadataRow[] = [];
        if (orderNumber) metadataRows.push({ Label: 'Order', Value: orderNumber });
        if (deliveryForm) metadataRows.push({ Label: 'Concession Type', Value: deliveryForm });
        if (reasonCategory) metadataRows.push({ Label: 'Reason Category', Value: reasonCategory });
        appendCommonMetadataRows(metadataRows, context);

        const badges: OrdersTaskApprovalSummaryBadge[] = [];
        if (deliveryForm) badges.push({ Label: deliveryForm, Tone: 'info', IconClass: 'fa-solid fa-receipt' });

        return {
            CategoryLabel: 'Order Concession',
            Subtitle: context.SourceAppName || 'Orders',
            Description: reason || context.NotificationMessage || null,
            IconClass: 'fa-solid fa-receipt',
            Badges: badges,
            Metrics: metrics,
            MetadataRows: metadataRows,
            PrimaryActionLabel: linked ? 'Open Order Concession' : context.TaskID ? 'Open Approval Task' : null,
            PrimaryNavigateIntent: buildNavigateIntent(linked, context.TaskID),
            ApproveActionLabel: 'Approve Concession',
            RejectActionLabel: 'Reject Concession',
        };
    }

    private buildRefundSummary(
        context: OrdersTaskApprovalDetailContext,
        payload: Readonly<Record<string, unknown>>,
        linked: { EntityName: string; RecordID: string } | null,
    ): OrdersTaskApprovalDetailSummary {
        const amount = readNumber(payload, 'amount', 'Amount', 'refundAmount', 'RefundAmount');
        const paymentNumber =
            readString(payload, 'paymentNumber', 'PaymentNumber', 'paymentHeader', 'PaymentHeader') ?? findLinkLabel(context, ORDERS_PAYMENT_HEADER_ENTITY);
        const orderNumber = readString(payload, 'orderNumber', 'OrderNumber', 'orderHeader', 'OrderHeader') ?? findLinkLabel(context, ORDERS_ORDER_HEADER_ENTITY);
        const reason = readString(payload, 'reason', 'Reason');

        const metrics: OrdersTaskApprovalSummaryMetric[] = [];
        if (amount != null) {
            metrics.push({ Label: 'Refund Amount', Value: formatCurrency(amount), Tone: 'warning', IconClass: 'fa-solid fa-rotate-left' });
        }

        const metadataRows: OrdersTaskApprovalMetadataRow[] = [];
        if (paymentNumber) metadataRows.push({ Label: 'Payment', Value: paymentNumber });
        if (orderNumber) metadataRows.push({ Label: 'Order', Value: orderNumber });
        if (amount != null) metadataRows.push({ Label: 'Refund Amount', Value: formatCurrency(amount) });
        appendCommonMetadataRows(metadataRows, context);

        return {
            CategoryLabel: 'Refund Request',
            Subtitle: context.SourceAppName || 'Orders',
            Description: reason || context.NotificationMessage || null,
            IconClass: 'fa-solid fa-receipt',
            Badges: [{ Label: 'Refund', Tone: 'warning', IconClass: 'fa-solid fa-rotate-left' }],
            Metrics: metrics,
            MetadataRows: metadataRows,
            PrimaryActionLabel: linked ? 'Open Refund Request' : context.TaskID ? 'Open Approval Task' : null,
            PrimaryNavigateIntent: buildNavigateIntent(linked, context.TaskID),
            ApproveActionLabel: 'Approve Refund',
            RejectActionLabel: 'Reject Refund',
        };
    }

    private buildAccessOverrideSummary(
        context: OrdersTaskApprovalDetailContext,
        payload: Readonly<Record<string, unknown>>,
        linked: { EntityName: string; RecordID: string } | null,
    ): OrdersTaskApprovalDetailSummary {
        const rawOverrideType = readString(payload, 'overrideType', 'OverrideType');
        const overrideTypeLabel = rawOverrideType ? (OVERRIDE_TYPE_LABELS[rawOverrideType] ?? rawOverrideType) : null;
        const orderNumber = readString(payload, 'orderNumber', 'OrderNumber', 'orderHeader', 'OrderHeader') ?? findLinkLabel(context, ORDERS_ORDER_HEADER_ENTITY);
        const effectiveThrough = formatDateValue(payload['effectiveThrough'] ?? payload['EffectiveThrough']);
        const reason = readString(payload, 'reason', 'Reason');

        const metrics: OrdersTaskApprovalSummaryMetric[] = [];
        if (overrideTypeLabel) {
            metrics.push({ Label: 'Override Type', Value: overrideTypeLabel, Tone: 'info', IconClass: 'fa-solid fa-key' });
        }
        if (effectiveThrough) {
            metrics.push({ Label: 'Effective Through', Value: effectiveThrough, Tone: 'neutral', IconClass: 'fa-solid fa-calendar' });
        }

        const metadataRows: OrdersTaskApprovalMetadataRow[] = [];
        if (orderNumber) metadataRows.push({ Label: 'Order', Value: orderNumber });
        if (overrideTypeLabel) metadataRows.push({ Label: 'Override Type', Value: overrideTypeLabel });
        if (effectiveThrough) metadataRows.push({ Label: 'Effective Through', Value: effectiveThrough });
        appendCommonMetadataRows(metadataRows, context);

        return {
            CategoryLabel: 'Access Override',
            Subtitle: context.SourceAppName || 'Orders',
            Description: reason || context.NotificationMessage || null,
            IconClass: 'fa-solid fa-receipt',
            Badges: overrideTypeLabel ? [{ Label: overrideTypeLabel, Tone: 'info', IconClass: 'fa-solid fa-key' }] : [],
            Metrics: metrics,
            MetadataRows: metadataRows,
            PrimaryActionLabel: linked ? 'Open Access Override' : context.TaskID ? 'Open Approval Task' : null,
            PrimaryNavigateIntent: buildNavigateIntent(linked, context.TaskID),
            ApproveActionLabel: 'Approve Override',
            RejectActionLabel: 'Reject Override',
        };
    }
}
StampClassName(OrdersApprovalDetailPlugin, 'OrdersApprovalDetailPlugin');

/** Tree-shaking anchor — call from `LoadBizAppsOrdersClient` so `@RegisterClass` is retained. */
export function LoadOrdersApprovalDetailPlugin(): void {
    void OrdersApprovalDetailPlugin;
}

// ─── pure helpers ──────────────────────────────────────────────────────────────

function matchEntityToKind(entityName: string | null | undefined): OrdersApprovalKind | null {
    const normalized = entityName?.trim().toLowerCase();
    if (!normalized) return null;
    if (normalized === ORDERS_CONCESSION_ENTITY.toLowerCase()) return 'concession';
    if (normalized === ORDERS_REFUND_REQUEST_ENTITY.toLowerCase()) return 'refund';
    if (normalized === ORDERS_ACCESS_OVERRIDE_ENTITY.toLowerCase()) return 'accessOverride';
    return null;
}

function matchTaskTypeToKind(taskTypeCode: string | null | undefined): OrdersApprovalKind | null {
    const normalized = taskTypeCode?.trim().toUpperCase();
    if (!normalized) return null;
    if (normalized === ORDERS_CONCESSION_TASK_TYPE_CODE) return 'concession';
    if (normalized === ORDERS_REFUND_TASK_TYPE_CODE) return 'refund';
    if (normalized === ORDERS_ACCESS_OVERRIDE_TASK_TYPE_CODE) return 'accessOverride';
    return null;
}

function resolveOrdersApprovalKind(context: OrdersTaskApprovalDetailContext): OrdersApprovalKind | null {
    const primary = matchEntityToKind(context.LinkedEntityName);
    if (primary) return primary;

    for (const link of context.Links ?? []) {
        const fromLink = matchEntityToKind(link.EntityName);
        if (fromLink) return fromLink;
    }

    return matchTaskTypeToKind(context.TaskTypeCode);
}

function resolveLinkedRecord(
    context: OrdersTaskApprovalDetailContext,
    kind: OrdersApprovalKind,
): { EntityName: string; RecordID: string } | null {
    const expectedEntity = ENTITY_BY_KIND[kind];
    if (
        context.LinkedEntityName &&
        context.LinkedRecordID &&
        context.LinkedEntityName.trim().toLowerCase() === expectedEntity.toLowerCase()
    ) {
        return { EntityName: expectedEntity, RecordID: context.LinkedRecordID };
    }
    for (const link of context.Links ?? []) {
        if (link.EntityName && link.RecordID && link.EntityName.trim().toLowerCase() === expectedEntity.toLowerCase()) {
            return { EntityName: expectedEntity, RecordID: link.RecordID };
        }
    }
    if (context.LinkedEntityName && context.LinkedRecordID) {
        return { EntityName: context.LinkedEntityName, RecordID: context.LinkedRecordID };
    }
    return null;
}

function buildNavigateIntent(
    linked: { EntityName: string; RecordID: string } | null,
    taskId: string | null,
): OrdersTaskApprovalNavigationIntent | null {
    if (linked) {
        return { Kind: 'record', EntityName: linked.EntityName, RecordID: linked.RecordID };
    }
    if (taskId) {
        return { Kind: 'record', EntityName: TASKS_ENTITY, RecordID: taskId };
    }
    return null;
}

function findLinkLabel(context: OrdersTaskApprovalDetailContext, entityName: string): string | null {
    const target = entityName.toLowerCase();
    for (const link of context.Links ?? []) {
        if (link.EntityName?.trim().toLowerCase() === target && link.Label?.trim()) {
            return link.Label.trim();
        }
    }
    return null;
}

function appendCommonMetadataRows(rows: OrdersTaskApprovalMetadataRow[], context: OrdersTaskApprovalDetailContext): void {
    if (context.RequestedByName) {
        rows.push({ Label: 'Requested By', Value: context.RequestedByName });
    }
    if (context.ViaRoleName) {
        rows.push({ Label: 'Assigned Role', Value: context.ViaRoleName });
    }
    if (context.Priority) {
        rows.push({ Label: 'Priority', Value: context.Priority });
    }
    if (context.DueAt) {
        rows.push({ Label: 'Due', Value: formatDateValue(context.DueAt) ?? context.DueAt });
    }
}

function readString(payload: Readonly<Record<string, unknown>>, ...keys: string[]): string | null {
    for (const key of keys) {
        const val = payload[key];
        if (typeof val === 'string' && val.trim().length > 0) {
            return val.trim();
        }
    }
    return null;
}

function readNumber(payload: Readonly<Record<string, unknown>>, ...keys: string[]): number | null {
    for (const key of keys) {
        const val = payload[key];
        if (typeof val === 'number' && Number.isFinite(val)) {
            return val;
        }
        if (typeof val === 'string' && val.trim().length > 0) {
            const parsed = Number(val);
            if (Number.isFinite(parsed)) {
                return parsed;
            }
        }
    }
    return null;
}

function formatCurrency(value: number): string {
    return `$${Number(value).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
}

function formatPercent(fraction: number): string {
    const pct = fraction <= 1 && fraction >= 0 ? fraction * 100 : fraction;
    return `${Number(pct.toFixed(2))}%`;
}

function formatDateValue(raw: unknown): string | null {
    if (raw == null) return null;
    if (raw instanceof Date) {
        if (Number.isNaN(raw.getTime())) return null;
        return raw.toISOString().slice(0, 10);
    }
    if (typeof raw === 'string' && raw.trim().length > 0) {
        const trimmed = raw.trim();
        if (/^\d{4}-\d{2}-\d{2}$/.test(trimmed)) return trimmed;
        const parsed = new Date(trimmed);
        if (!Number.isNaN(parsed.getTime())) {
            return parsed.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' });
        }
        return trimmed;
    }
    return null;
}
