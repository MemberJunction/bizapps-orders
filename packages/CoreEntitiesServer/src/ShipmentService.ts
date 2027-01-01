/**
 * @fileoverview ShipmentService — owns all shipping state transitions, label creation with
 * weekly batch throttle, MJ File persistence for carrier labels & packing slips, deduplicated
 * transactional tracking event ingestion, carrier-pickup -> FulfillOrderLines bridge (ZERO
 * accounting journal entries per D15), pre-ship cancel/void, and linked
 * `ORDERS_SHIPMENT_EXCEPTION` Task creation via `Task Links`.
 *
 * CRITICAL ACCOUNTING INVARIANT (D15):
 *   This module NEVER imports or calls `AccountingBridge`, `OrderJournalEntryFactory`, or
 *   `PaymentJournalEntryFactory`. `OrderShipment.CarrierChargeAmount` is purely informational.
 *   `Orders.FulfillOrderLines` creates zero journal entries.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import {
    LogError,
    RunView,
    type DatabaseProviderBase,
    type EntitySaveOptions,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { EscapeSQLString } from '@memberjunction/global';
import { FileStorageEngine } from '@memberjunction/storage';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    BuildAddressSnapshot,
    LoadOrdersEngine,
    NormalizeGiftText,
    OrdersEngine,
    ParseAddressSnapshot,
    ResolveEffectiveGiftNote,
    type OrderAddressSnapshot,
    type OrdersCancelShipmentOutput,
    type OrdersCreateShipmentLabelsInput,
    type OrdersCreateShipmentLabelsOutput,
    type OrdersGetShipmentDocumentsInput,
    type OrdersGetShipmentDocumentsOutput,
    type OrdersPlanShipmentsInput,
    type OrdersPlanShipmentsOutput,
    type OrdersPollShipmentTrackingInput,
    type OrdersPollShipmentTrackingOutput,
    type OrdersRecordShipmentEventInput,
    type OrdersRecordShipmentEventOutput,
    type OrdersRetryShipmentLabelsInput,
    type OrdersRetryShipmentLabelsOutput,
    type mjBizAppsOrdersOrderHeaderEntity,
    type mjBizAppsOrdersOrderLineEntity,
    type mjBizAppsOrdersOrderShipmentEntity,
    type mjBizAppsOrdersOrderShipmentEventEntity,
    type mjBizAppsOrdersOrderShipmentLineEntity,
} from '@mj-biz-apps/orders-entities';
import {
    type BaseShippingProvider,
    type CanonicalShipmentEventCode,
    type CarrierTrackingEvent,
    type ShippingLabelFormat,
} from './BaseShippingProvider.js';
import { CreateTaskLink, EnsureTaskLink, type ApprovalTaskContext } from './ConcessionApprovalTask.js';
import { FulfillOrderLinesOperation } from './FulfillOrderLinesOperation.js';
import { OUTBOUND_RETRY_MINUTES, RecordOutboundEvent } from './OutboundEvents.js';
import { OrdersSettings } from './OrdersSettings.js';
import { RunViewsBatch } from './run-views-batch.js';
import {
    BuildClaimLabelLeaseSQL,
    BuildTrackingUrl,
    ComputeWeeklyRemaining,
    DefaultLabelFormatForCarrier,
    DeterministicEventKey,
    LinesNowFulfilled,
    NextShipmentStatus,
    ParseCarrierEventTimestamp,
    SanitizeShippingError,
    ShippingAccountSelector,
    StartOfISOWeekUTC,
    SupportedLabelFormatsForCarrier,
    TERMINAL_SHIPMENT_STATUSES,
    type OrderShipmentStatus,
} from './ShippingBehavior.js';
import { ORDER_SHIPMENT_ENTITY, ORDER_SHIPMENT_LINE_ENTITY } from './ShippingEntityServers.js';
import { ResolveShippingDriver, ShippingProviderNotConfiguredError } from './ShippingProviderResolver.js';
import { RequireUUID } from './sql-guards.js';

const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const ORDER_SHIPMENT_EVENT_ENTITY = 'MJ_BizApps_Orders: Order Shipment Events';
const ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';
const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';
const FILE_ENTITY = 'MJ: Files';
const TEMPLATE_ENTITY = 'MJ: Templates';
const TEMPLATE_CONTENT_ENTITY = 'MJ: Template Contents';

export const SHIPMENT_EXCEPTION_TASK_TYPE_CODE = 'ORDERS_SHIPMENT_EXCEPTION';
export const PACKING_SLIP_TEMPLATE_NAME = 'Orders: Standard Packing Slip';
const LABEL_LEASE_MS = 5 * 60 * 1000;
const REPEATED_FAILURE_TASK_THRESHOLD = 3;

// ─── Pluggable MJ File Storage Seam (F-1 & F-2) ─────────────────────────────────────────────────

export interface StoredShippingFile {
    FileID: string;
    ContentType: string;
    ProviderKey: string;
}

export interface ShippingFileStorageAdapter {
    storeBase64(params: {
        FileName: string;
        ContentType: string;
        Base64Content: string;
        Description: string;
        Provider: IMetadataProvider;
        User: UserInfo;
    }): Promise<StoredShippingFile>;
    readBase64(fileID: string, provider: IMetadataProvider, user: UserInfo): Promise<string | null>;
}

const MIME_BY_FORMAT: Readonly<Record<ShippingLabelFormat, { mime: string; ext: string }>> = {
    PDF: { mime: 'application/pdf', ext: 'pdf' },
    PNG: { mime: 'image/png', ext: 'png' },
    ZPL: { mime: 'application/zpl', ext: 'zpl' },
};

function decodeBase64Utf8(b64: string): string {
    const binary = atob(b64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return new TextDecoder().decode(bytes);
}

function encodeUtf8Base64(text: string): string {
    const bytes = new TextEncoder().encode(text);
    let binary = '';
    for (const b of bytes) binary += String.fromCharCode(b);
    return btoa(binary);
}

function decodeBase64ToBytes(b64: string): Uint8Array {
    const binary = atob(b64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return bytes;
}

function encodeBytesToBase64(bytes: Uint8Array): string {
    let binary = '';
    for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
    return btoa(binary);
}

/**
 * Default storage adapter persisting shipping labels and packing slips through MemberJunction's
 * `FileStorageEngine` (F-2): uploads real binary bytes through the configured storage provider
 * driver (`PutObject`) and marks the `MJ: Files` record `Uploaded` ONLY after upload succeeds.
 * Reads real binary bytes back through `ResolveFileObject` + `Driver.GetObject`.
 */
const defaultShippingFileStorage: ShippingFileStorageAdapter = {
    async storeBase64(params): Promise<StoredShippingFile> {
        await FileStorageEngine.Instance.Config(false, params.User, params.Provider);
        const bufCtor = (globalThis as { Buffer?: { from(data: string, enc: 'base64'): Uint8Array } }).Buffer;
        const content = bufCtor ? bufCtor.from(params.Base64Content, 'base64') : decodeBase64ToBytes(params.Base64Content);
        const uploaded = await FileStorageEngine.Instance.UploadFile({
            content: content as Parameters<typeof FileStorageEngine.Instance.UploadFile>[0]['content'],
            fileName: params.FileName,
            mimeType: params.ContentType,
            contextUser: params.User,
            provider: params.Provider,
            description: params.Description,
            pathPrefix: 'orders/shipping',
        });
        return {
            FileID: uploaded.FileID,
            ContentType: params.ContentType,
            ProviderKey: uploaded.StoragePath,
        };
    },

    async readBase64(fileID: string, provider: IMetadataProvider, user: UserInfo): Promise<string | null> {
        const id = RequireUUID(fileID, 'FileID');
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ProviderID: string; ProviderKey: string | null; Name: string; Status: string }>(
            {
                EntityName: FILE_ENTITY,
                ExtraFilter: `ID = '${id}'`,
                Fields: ['ProviderID', 'ProviderKey', 'Name', 'Status'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        if (!res.Success) {
            throw new Error(`Could not load MJ: Files row '${id}': ${res.ErrorMessage ?? 'query failed'}`);
        }
        const row = res.Results?.[0];
        if (!row || row.Status !== 'Uploaded') return null;

        await FileStorageEngine.Instance.Config(false, user, provider);
        const resolved = await FileStorageEngine.Instance.ResolveFileObject(
            { ProviderID: row.ProviderID, ProviderKey: row.ProviderKey, Name: row.Name },
            user,
            'Read',
            provider,
        );
        if (!resolved) return null;
        const buf = await resolved.Driver.GetObject({ fullPath: resolved.ObjectKey });
        return typeof (buf as { toString?: (enc?: string) => string }).toString === 'function' &&
            'byteLength' in buf
            ? encodeBytesToBase64(buf)
            : encodeBytesToBase64(new Uint8Array(buf));
    },
};

let activeFileStorage: ShippingFileStorageAdapter = defaultShippingFileStorage;

/** Swap the MJ File storage adapter in unit/integration tests; pass `null` to restore default. */
export function UseShippingFileStorage(adapter: ShippingFileStorageAdapter | null): void {
    activeFileStorage = adapter ?? defaultShippingFileStorage;
}

function escapeHtml(value: string | number | null | undefined): string {
    return String(value ?? '')
        .replace(/\0/g, '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
}

const DEFAULT_PACKING_SLIP_TEMPLATE = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8" /><title>Packing Slip — {{ OrderNumber }} (Box {{ PackageSequence }})</title></head>
<body>
  <h1>Packing Slip</h1>
  <div>Order {{ OrderNumber }} · Package {{ PackageSequence }} of {{ PackageCount }}</div>
  <div><strong>{{ CarrierName }}</strong> · Tracking: {{ TrackingNumber }}</div>
  <div><strong>Ship To:</strong><br/>{{ ShipToName }}<br/>{{ ShipToAddressText }}</div>
  {% if HasGiftNote %}
  <div class="gift-card">
    <div class="gift-card__label">Gift Note</div>
    {% if GiftMessage %}<p class="gift-card__message">{{ GiftMessage }}</p>{% endif %}
    {% if GiftCardSignature %}<div class="gift-card__signature">{{ GiftCardSignature }}</div>{% endif %}
  </div>
  {% endif %}
  <table>
    <thead><tr><th>Line</th><th>SKU</th><th>Product</th><th>Qty in Box</th></tr></thead>
    <tbody>
      {% for line in Lines %}
      <tr>
        <td>{{ line.LineNumber }}</td>
        <td>{{ line.SKU }}</td>
        <td>{{ line.ProductName }}{% if line.HasLineGiftOverride %}<div class="line-gift">{% if line.GiftMessage %}<div>{{ line.GiftMessage }}</div>{% endif %}{% if line.GiftCardSignature %}<div class="line-gift__sig">{{ line.GiftCardSignature }}</div>{% endif %}</div>{% endif %}</td>
        <td>{{ line.Quantity }}</td>
      </tr>
      {% endfor %}
    </tbody>
  </table>
</body>
</html>`;

export interface PackingSlipLineView {
    LineNumber: number;
    SKU: string;
    ProductName: string;
    Quantity: number;
    GiftMessage?: string | null;
    GiftCardSignature?: string | null;
    HasGiftNote?: boolean;
    HasLineGiftOverride?: boolean;
}

/**
 * Resolve innermost-first `{% if key %}...{% endif %}` blocks against a fixed boolean flag map.
 * Evaluated strictly BEFORE substituting user strings so user data can never inject template syntax.
 */
function renderTemplateConditionals(template: string, flags: Readonly<Record<string, boolean>>): string {
    const pattern = /\{%\s*if\s+([\w.]+)\s*%\}((?:(?!\{%\s*if\b)[\s\S])*?)\{%\s*endif\s*%\}/g;
    let current = template;
    let prev: string;
    do {
        prev = current;
        current = current.replace(pattern, (_m, key: string, body: string) => (flags[key] ? body : ''));
    } while (current !== prev);
    return current;
}

/**
 * Render the shipped `'Orders: Standard Packing Slip'` Nunjucks-style template with strict HTML escaping
 * on every interpolated value (including order-level and per-line `GiftMessage` / `GiftCardSignature`)
 * and single-pass substitution so user data can never be re-evaluated as template directives (F-2).
 */
export function RenderPackingSlipTemplate(
    templateText: string,
    vars: {
        OrderNumber: string;
        PackageSequence: number;
        PackageCount: number;
        CarrierName: string;
        TrackingNumber: string;
        ShipToName: string;
        ShipToAddressText: string;
        GiftMessage?: string | null;
        GiftCardSignature?: string | null;
        HasGiftNote?: boolean;
        Lines: readonly PackingSlipLineView[];
    },
): string {
    const headerGiftMessage = NormalizeGiftText(vars.GiftMessage);
    const headerGiftSignature = NormalizeGiftText(vars.GiftCardSignature);
    const headerHasGiftNote = vars.HasGiftNote ?? Boolean(headerGiftMessage || headerGiftSignature);

    const headerFlags: Record<string, boolean> = {
        HasGiftNote: headerHasGiftNote,
        GiftMessage: Boolean(headerGiftMessage),
        GiftCardSignature: Boolean(headerGiftSignature),
    };

    const scalarMap: Record<string, string> = {
        OrderNumber: escapeHtml(vars.OrderNumber),
        PackageSequence: escapeHtml(vars.PackageSequence),
        PackageCount: escapeHtml(vars.PackageCount),
        CarrierName: escapeHtml(vars.CarrierName),
        TrackingNumber: escapeHtml(vars.TrackingNumber),
        ShipToName: escapeHtml(vars.ShipToName),
        ShipToAddressText: escapeHtml(vars.ShipToAddressText),
        GiftMessage: escapeHtml(headerGiftMessage ?? ''),
        GiftCardSignature: escapeHtml(headerGiftSignature ?? ''),
    };

    // 1. Render each `{% for line in Lines %}` block independently and replace with opaque tokens
    //    so user-supplied strings inside line rows are never re-processed by outer scalar passes.
    const renderedLoops: string[] = [];
    const withoutLoops = templateText.replace(
        /\{%\s*for\s+line\s+in\s+Lines\s*%\}([\s\S]*?)\{%\s*endfor\s*%\}/g,
        (_m, rowTpl: string) => {
            const rendered = vars.Lines.map((line) => {
                const lineGiftMessage = NormalizeGiftText(line.GiftMessage);
                const lineGiftSignature = NormalizeGiftText(line.GiftCardSignature);
                const lineHasGiftNote = line.HasGiftNote ?? Boolean(lineGiftMessage || lineGiftSignature);
                const lineHasOverride =
                    line.HasLineGiftOverride ??
                    (lineHasGiftNote &&
                        (lineGiftMessage !== headerGiftMessage || lineGiftSignature !== headerGiftSignature));

                const lineFlags: Record<string, boolean> = {
                    ...headerFlags,
                    'line.GiftMessage': Boolean(lineGiftMessage),
                    'line.GiftCardSignature': Boolean(lineGiftSignature),
                    'line.HasGiftNote': lineHasGiftNote,
                    'line.HasLineGiftOverride': lineHasOverride,
                };
                const lineValues: Record<string, string> = {
                    LineNumber: escapeHtml(line.LineNumber),
                    SKU: escapeHtml(line.SKU),
                    ProductName: escapeHtml(line.ProductName),
                    Quantity: escapeHtml(line.Quantity),
                    GiftMessage: escapeHtml(lineGiftMessage ?? ''),
                    GiftCardSignature: escapeHtml(lineGiftSignature ?? ''),
                };

                const condResolved = renderTemplateConditionals(rowTpl, lineFlags);
                return condResolved.replace(/\{\{\s*line\.(\w+)\s*\}\}/g, (_lm, field: string) => lineValues[field] ?? '');
            }).join('');

            const tokenIndex = renderedLoops.push(rendered) - 1;
            return `\u0000PACKING_SLIP_LOOP_${tokenIndex}\u0000`;
        },
    );

    // 2. Evaluate outer conditionals, then substitute outer scalars in a single pass.
    const outerCond = renderTemplateConditionals(withoutLoops, headerFlags);
    const outerRendered = outerCond.replace(/\{\{\s*(\w+)\s*\}\}/g, (_m, key: string) => scalarMap[key] ?? '');

    // 3. Splice rendered loop HTML back without interpreting replacement `$` patterns.
    return outerRendered.replace(/\u0000PACKING_SLIP_LOOP_(\d+)\u0000/g, (_m, idx: string) => renderedLoops[Number(idx)] ?? '');
}

async function loadPackingSlipTemplateText(provider: IMetadataProvider, user: UserInfo): Promise<string> {
    if (!provider.EntityByName(TEMPLATE_ENTITY) || !provider.EntityByName(TEMPLATE_CONTENT_ENTITY)) {
        return DEFAULT_PACKING_SLIP_TEMPLATE;
    }
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const tRes = await rv.RunView<{ ID: string }>(
        {
            EntityName: TEMPLATE_ENTITY,
            ExtraFilter: `Name = '${EscapeSQLString(PACKING_SLIP_TEMPLATE_NAME)}'`,
            Fields: ['ID'],
            MaxRows: 1,
            ResultType: 'simple',
        },
        user,
    );
    const templateID = tRes.Success ? tRes.Results?.[0]?.ID : undefined;
    if (!templateID) return DEFAULT_PACKING_SLIP_TEMPLATE;

    const cRes = await rv.RunView<{ TemplateText: string | null }>(
        {
            EntityName: TEMPLATE_CONTENT_ENTITY,
            ExtraFilter: `TemplateID = '${RequireUUID(templateID, 'TemplateID')}' AND IsActive = 1`,
            OrderBy: 'Priority ASC',
            Fields: ['TemplateText'],
            MaxRows: 1,
            ResultType: 'simple',
        },
        user,
    );
    const text = cRes.Success ? cRes.Results?.[0]?.TemplateText : null;
    return text && text.trim() ? text : DEFAULT_PACKING_SLIP_TEMPLATE;
}

interface ShipmentRowLite {
    ID: string;
    OrderHeaderID: string;
    ShippingProviderAccountID: string;
    Status: string;
    CarrierAcceptedAt: Date | string | null;
    TrackingNumber: string | null;
    PackageSequence: number;
}

/**
 * Inside the Order confirm transaction: if `ShippingAutoPlanOnConfirm` is on, the order has
 * fulfillable physical lines, and the company has an eligible active shipping account, create
 * one `Pending` `OrderShipment` per distinct ship-to address covering all fulfillable lines.
 *
 * Makes ZERO carrier API calls — confirming an order never waits on a carrier.
 */
export async function PlanShipmentsOnConfirm(
    order: mjBizAppsOrdersOrderHeaderEntity,
    lines: readonly mjBizAppsOrdersOrderLineEntity[],
    provider: IMetadataProvider,
    user: UserInfo,
    options?: EntitySaveOptions,
): Promise<mjBizAppsOrdersOrderShipmentEntity[]> {
    if (!OrdersSettings.ShippingAutoPlanOnConfirm) return [];

    await LoadOrdersEngine(provider, user);
    const fulfillable = lines.filter(
        (l) =>
            !l.IsRollupParent &&
            !l.ReversesOrderLineID &&
            Number(l.Quantity ?? 0) > 0 &&
            OrdersEngine.Instance.ProductRequiresFulfillment(l.ProductID),
    );
    if (fulfillable.length === 0) return [];

    const providersByID = new Map(
        OrdersEngine.Instance.ShippingProviders.map((p) => [p.ID.toLowerCase(), { ID: p.ID, Code: p.Code, IsActive: Boolean(p.IsActive) }]),
    );
    const account = ShippingAccountSelector.Select(
        OrdersEngine.Instance.ShippingProviderAccounts,
        order.CompanyID,
        new Date(),
        null,
        providersByID,
    );
    if (!account) return [];

    const groups = new Map<string, mjBizAppsOrdersOrderLineEntity[]>();
    for (const line of fulfillable) {
        const addrKey = (line.ShipToAddressID ?? order.ShipToAddressID ?? '__header__').toLowerCase();
        const bucket = groups.get(addrKey) ?? [];
        bucket.push(line);
        groups.set(addrKey, bucket);
    }

    const headerSnapshot: OrderAddressSnapshot =
        ParseAddressSnapshot(order.ShipToAddressSnapshot) ?? {
            AddressID: order.ShipToAddressID ?? '',
            Line1: null,
            Line2: null,
            Line3: null,
            City: null,
            StateProvince: null,
            PostalCode: null,
            Country: null,
        };

    const overrideAddrIDs = [...new Set(fulfillable.map((l) => l.ShipToAddressID).filter((id): id is string => Boolean(id) && id !== order.ShipToAddressID))];
    const addrSnapshotsByID = new Map<string, OrderAddressSnapshot>();
    if (overrideAddrIDs.length > 0) {
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const quoted = overrideAddrIDs.map((id) => `'${RequireUUID(id, 'ShipToAddressID')}'`).join(',');
        const res = await rv.RunView<Record<string, unknown>>(
            {
                EntityName: ADDRESS_ENTITY,
                ExtraFilter: `ID IN (${quoted})`,
                ResultType: 'simple',
            },
            user,
        );
        for (const row of res.Results ?? []) {
            const id = String(row.ID ?? '').toLowerCase();
            if (id) {
                const parsed = ParseAddressSnapshot(BuildAddressSnapshot(row as unknown as Parameters<typeof BuildAddressSnapshot>[0]));
                if (parsed) addrSnapshotsByID.set(id, parsed);
            }
        }
    }

    const created: mjBizAppsOrdersOrderShipmentEntity[] = [];
    let seq = 1;
    for (const [, groupLines] of groups) {
        const first = groupLines[0];
        const resolvedAddrID = first.ShipToAddressID ?? order.ShipToAddressID ?? null;
        const baseSnap =
            (first.ShipToAddressID && addrSnapshotsByID.get(first.ShipToAddressID.toLowerCase())) || headerSnapshot;
        const recipientFields = order as unknown as {
            ShipToPerson?: string | null;
            ShipToOrganization?: string | null;
            BillToPerson?: string | null;
            BillToOrganization?: string | null;
        };
        const snapshotJson = JSON.stringify({
            ...baseSnap,
            RecipientName:
                recipientFields.ShipToPerson ??
                recipientFields.ShipToOrganization ??
                recipientFields.BillToPerson ??
                recipientFields.BillToOrganization ??
                'Recipient',
        });

        const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
        shipment.NewRecord();
        shipment.OrderHeaderID = order.ID;
        shipment.ShippingProviderAccountID = account.ID;
        const providerRec = OrdersEngine.Instance.ShippingProviderByID(account.ShippingProviderID);
        if (providerRec?.Code === 'Manual') {
            shipment.CarrierCode = 'Manual';
        }
        shipment.PackageSequence = seq++;
        shipment.ServiceLevel = account.DefaultServiceLevel ?? null;
        shipment.Status = 'Pending';
        shipment.LabelAttempt = 0;
        shipment.Attempts = 0;
        shipment.IdempotencyKey = `shp:${shipment.ID}:0`;
        shipment.LabelFormat = account.LabelFormat;
        shipment.ShipToAddressID = resolvedAddrID;
        shipment.ShipToAddressSnapshot = snapshotJson;
        shipment.ShipToPersonID = first.ShipToPersonID ?? order.ShipToPersonID ?? null;
        shipment.ShipToOrganizationID = first.ShipToOrganizationID ?? order.ShipToOrganizationID ?? null;
        if (!(await shipment.Save(options))) {
            throw new Error(`Could not auto-plan OrderShipment for order ${order.OrderNumber}: ${shipment.LatestResult?.CompleteMessage}`);
        }

        for (const line of groupLines) {
            const sl = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentLineEntity>(ORDER_SHIPMENT_LINE_ENTITY, user);
            sl.NewRecord();
            sl.OrderShipmentID = shipment.ID;
            sl.OrderLineID = line.ID;
            sl.Quantity = Number(line.Quantity ?? 0);
            if (!(await sl.Save(options))) {
                throw new Error(`Could not save OrderShipmentLine for order ${order.OrderNumber}: ${sl.LatestResult?.CompleteMessage}`);
            }
        }
        created.push(shipment);
    }
    return created;
}

/**
 * `Orders.PlanShipments` (F-24): validates ALL company/order/line ownership & quantities up front,
 * then executes every delete and save inside ONE transaction with checked results.
 */
export async function PlanShipments(
    input: OrdersPlanShipmentsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersPlanShipmentsOutput> {
    const orderID = RequireUUID(input.OrderHeaderID, 'OrderHeaderID');
    if (!input.Boxes?.length) {
        return { Success: false, Message: 'At least one box is required to plan shipments.', Shipments: [] };
    }

    await LoadOrdersEngine(provider, user);
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const [orderRes, orderLinesRes, existingShipsRes] = await RunViewsBatch(
        provider as unknown as IRunViewProvider,
        [
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID = '${orderID}'`,
                Fields: ['ID', 'OrderNumber', 'CompanyID', 'Status', 'ShipToAddressID', 'ShipToAddressSnapshot', 'ShipToPersonID', 'ShipToOrganizationID'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'Quantity', 'IsRollupParent', 'ReversesOrderLineID'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_SHIPMENT_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'OrderHeaderID', 'PackageSequence', 'Status', 'TrackingNumber', 'LastErrorCode'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
        ],
        user,
    );

    const order = orderRes?.Success
        ? (orderRes.Results?.[0] as
              | {
                    ID: string;
                    OrderNumber: string;
                    CompanyID: string;
                    Status: string;
                    ShipToAddressID: string | null;
                    ShipToAddressSnapshot: string | null;
                    ShipToPersonID: string | null;
                    ShipToOrganizationID: string | null;
                }
              | undefined)
        : undefined;
    if (!order) return { Success: false, Message: `Order ${orderID} was not found.`, Shipments: [] };
    if (order.Status !== 'Confirmed') {
        return { Success: false, Message: `Only Confirmed orders can have shipments planned (status is '${order.Status}').`, Shipments: [] };
    }

    const orderLinesByID = new Map(
        ((orderLinesRes?.Success ? orderLinesRes.Results ?? [] : []) as Array<{
            ID: string;
            Quantity: number;
            IsRollupParent: boolean;
            ReversesOrderLineID: string | null;
        }>).map((l) => [l.ID.toLowerCase(), l]),
    );
    const existingShips = (existingShipsRes?.Success ? existingShipsRes.Results ?? [] : []) as Array<{
        ID: string;
        OrderHeaderID: string;
        PackageSequence: number;
        Status: string;
        TrackingNumber: string | null;
        LastErrorCode: string | null;
    }>;
    const existingShipByID = new Map(existingShips.map((s) => [s.ID.toLowerCase(), s]));
    const providersByID = new Map(
        OrdersEngine.Instance.ShippingProviders.map((p) => [p.ID.toLowerCase(), { ID: p.ID, Code: p.Code, IsActive: Boolean(p.IsActive) }]),
    );

    // Pre-validate every box, account ownership, shipment ownership, and line ownership/quantity BEFORE writing!
    const validatedBoxes: Array<{
        Box: OrdersPlanShipmentsInput['Boxes'][number];
        AccountID: string;
        AccountDefaultService: string | null;
        AccountLabelFormat: ShippingLabelFormat;
        ExistingShipmentID: string | null;
    }> = [];

    for (const box of input.Boxes) {
        if (!box.Lines?.length) {
            return { Success: false, Message: 'Each planned box must contain at least one OrderLine.', Shipments: [] };
        }
        for (const lineInput of box.Lines) {
            const lineID = RequireUUID(lineInput.OrderLineID, 'OrderLineID');
            const ol = orderLinesByID.get(lineID.toLowerCase());
            if (!ol) {
                return {
                    Success: false,
                    Message: `OrderLine '${lineID}' does not belong to order '${orderID}'.`,
                    Shipments: [],
                };
            }
            const qty = Number(lineInput.Quantity ?? 0);
            if (!Number.isFinite(qty) || qty <= 0) {
                return { Success: false, Message: `Box line quantity must be greater than zero (line '${lineID}').`, Shipments: [] };
            }
        }

        let accountID: string;
        if (box.ShippingProviderAccountID) {
            accountID = RequireUUID(box.ShippingProviderAccountID, 'ShippingProviderAccountID');
            const acct = OrdersEngine.Instance.ShippingProviderAccountByID(accountID);
            if (!acct) {
                return { Success: false, Message: `ShippingProviderAccount '${accountID}' was not found.`, Shipments: [] };
            }
            if (acct.CompanyID.toLowerCase() !== order.CompanyID.toLowerCase()) {
                return {
                    Success: false,
                    Message: `ShippingProviderAccount '${accountID}' belongs to a different company than order '${orderID}'.`,
                    Shipments: [],
                };
            }
            if (acct.Status !== 'Active') {
                return {
                    Success: false,
                    Message: `ShippingProviderAccount '${acct.Name}' is not Active (status is '${acct.Status}').`,
                    Shipments: [],
                };
            }
        } else {
            const selected = ShippingAccountSelector.Select(
                OrdersEngine.Instance.ShippingProviderAccounts,
                order.CompanyID,
                new Date(),
                box.CarrierCode ?? null,
                providersByID,
            );
            if (!selected) {
                return {
                    Success: false,
                    Message: `No active ShippingProviderAccount is configured for company ${order.CompanyID}.`,
                    Shipments: [],
                };
            }
            accountID = selected.ID;
        }
        const acct = OrdersEngine.Instance.ShippingProviderAccountByID(accountID)!;

        let existingShipmentID: string | null = null;
        if (box.OrderShipmentID) {
            existingShipmentID = RequireUUID(box.OrderShipmentID, 'OrderShipmentID');
            const existing = existingShipByID.get(existingShipmentID.toLowerCase());
            if (!existing) {
                return {
                    Success: false,
                    Message: `OrderShipment '${existingShipmentID}' does not belong to order '${orderID}'.`,
                    Shipments: [],
                };
            }
            // F-1: Never allow re-planning a LabelFailed row whose carrier outcome is unknown or held for manual review!
            const hasUnknownOutcome =
                existing.LastErrorCode === 'CarrierOutcomeUnknown' ||
                existing.LastErrorCode === 'ManualReviewRequired';
            const canReplan =
                existing.Status === 'Pending' ||
                (existing.Status === 'LabelFailed' && !existing.TrackingNumber && !hasUnknownOutcome);
            if (!canReplan) {
                return {
                    Success: false,
                    Message: hasUnknownOutcome
                        ? `OrderShipment '${existingShipmentID}' is held with '${existing.LastErrorCode}' and cannot be re-planned until carrier outcome is reconciled.`
                        : `OrderShipment '${existingShipmentID}' has status '${existing.Status}' and cannot be re-planned.`,
                    Shipments: [],
                };
            }
        }

        validatedBoxes.push({
            Box: box,
            AccountID: accountID,
            AccountDefaultService: acct.DefaultServiceLevel ?? null,
            AccountLabelFormat: (acct.LabelFormat as ShippingLabelFormat | undefined) ?? 'PDF',
            ExistingShipmentID: existingShipmentID,
        });
    }

    let nextSeq = existingShips.reduce((max, s) => Math.max(max, Number(s.PackageSequence ?? 0)), 0) + 1;
    const dbProvider = provider as unknown as DatabaseProviderBase;
    const hasTx = typeof dbProvider.BeginTransaction === 'function';
    const planned: OrdersPlanShipmentsOutput['Shipments'] = [];

    if (hasTx) await dbProvider.BeginTransaction();
    try {
        for (const vb of validatedBoxes) {
            const { Box: box, AccountID, AccountDefaultService, AccountLabelFormat, ExistingShipmentID } = vb;
            const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
            if (ExistingShipmentID) {
                if (!(await shipment.Load(ExistingShipmentID))) {
                    throw new Error(`OrderShipment '${ExistingShipmentID}' could not be loaded.`);
                }
                const oldLines = await rv.RunView<mjBizAppsOrdersOrderShipmentLineEntity>(
                    {
                        EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                        ExtraFilter: `OrderShipmentID = '${ExistingShipmentID}'`,
                        ResultType: 'entity_object',
                    },
                    user,
                );
                if (!oldLines.Success) {
                    throw new Error(`Could not load existing box lines for '${ExistingShipmentID}': ${oldLines.ErrorMessage}`);
                }
                for (const ol of oldLines.Results ?? []) {
                    if (!(await ol.Delete())) {
                        throw new Error(`Could not remove existing OrderShipmentLine '${ol.ID}': ${ol.LatestResult?.CompleteMessage ?? 'delete failed'}`);
                    }
                }
                if (shipment.Status === 'LabelFailed' && !shipment.TrackingNumber) {
                    shipment.Status = 'Pending';
                    shipment.LastError = null;
                    shipment.LastErrorCode = null;
                    shipment.NextAttemptAt = null;
                    shipment.LeaseUntil = null;
                }
            } else {
                shipment.NewRecord();
                shipment.OrderHeaderID = order.ID;
                shipment.PackageSequence = nextSeq++;
                shipment.Status = 'Pending';
                shipment.LabelAttempt = 0;
                shipment.Attempts = 0;
                shipment.IdempotencyKey = `shp:${shipment.ID}:0`;
                shipment.ShipToAddressID = order.ShipToAddressID ?? null;
                shipment.ShipToAddressSnapshot = order.ShipToAddressSnapshot || JSON.stringify({ RecipientName: 'Recipient' });
                shipment.ShipToPersonID = order.ShipToPersonID ?? null;
                shipment.ShipToOrganizationID = order.ShipToOrganizationID ?? null;
            }

            shipment.ShippingProviderAccountID = AccountID;
            const acctRec = OrdersEngine.Instance.ShippingProviderAccountByID(AccountID);
            const provRec = acctRec ? OrdersEngine.Instance.ShippingProviderByID(acctRec.ShippingProviderID) : undefined;
            shipment.CarrierCode = box.CarrierCode ?? (provRec?.Code === 'Manual' ? 'Manual' : null);
            shipment.ServiceLevel = box.ServiceLevel ?? AccountDefaultService ?? null;
            shipment.LabelFormat = AccountLabelFormat;
            shipment.WeightValue = box.WeightValue ?? null;
            shipment.WeightUnit = box.WeightUnit ?? null;
            shipment.DimensionsJSON = box.DimensionsJSON ?? null;
            shipment.Notes = box.Notes ?? null;

            if (!(await shipment.Save())) {
                throw new Error(`Could not save OrderShipment: ${shipment.LatestResult?.CompleteMessage ?? 'unknown error'}`);
            }

            for (const lineInput of box.Lines) {
                const sl = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentLineEntity>(ORDER_SHIPMENT_LINE_ENTITY, user);
                sl.NewRecord();
                sl.OrderShipmentID = shipment.ID;
                sl.OrderLineID = RequireUUID(lineInput.OrderLineID, 'OrderLineID');
                sl.Quantity = Number(lineInput.Quantity);
                if (!(await sl.Save())) {
                    throw new Error(
                        `Could not save OrderShipmentLine for line ${lineInput.OrderLineID}: ${sl.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                    );
                }
            }

            planned.push({
                OrderShipmentID: shipment.ID,
                PackageSequence: shipment.PackageSequence,
                Status: shipment.Status,
                ShippingProviderAccountID: shipment.ShippingProviderAccountID,
                LineCount: box.Lines.length,
            });
        }

        if (hasTx) await dbProvider.CommitTransaction();
        return { Success: true, Shipments: planned };
    } catch (err) {
        if (hasTx) {
            try {
                await dbProvider.RollbackTransaction();
            } catch {
                // ignore rollback failure
            }
        }
        return {
            Success: false,
            Message: err instanceof Error ? err.message : String(err),
            Shipments: [],
        };
    }
}

/**
 * Count how many labels an account has created in the current ISO week (UTC Monday 00:00).
 * F-21: Fails CLOSED (throws) if the count query fails so the weekly limit is never bypassed.
 */
async function countWeeklyLabelsUsed(
    accountID: string,
    provider: IMetadataProvider,
    user: UserInfo,
    now: Date = new Date(),
): Promise<number> {
    const weekStart = StartOfISOWeekUTC(now).toISOString();
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const res = await rv.RunView<{ ID: string }>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `ShippingProviderAccountID = '${RequireUUID(accountID, 'ShippingProviderAccountID')}' AND LabelCreatedAt >= '${EscapeSQLString(weekStart)}'`,
            ResultType: 'count_only',
        },
        user,
    );
    if (!res.Success) {
        throw new Error(`Unable to determine weekly label count for account '${accountID}': ${res.ErrorMessage ?? 'query failed'}`);
    }
    return Number(res.TotalRowCount ?? 0);
}

/**
 * Atomic conditional lease claim (F-1): ensures two concurrent workers cannot both buy a label
 * for the same `OrderShipment`. Uses dialect-safe SQL (`OUTPUT ... INTO @claimed` for SQL Server
 * because `OrderShipment` has an enabled `AFTER UPDATE` trigger; `COALESCE` + `RETURNING "ID"`
 * for PostgreSQL), passes `{ isMutation: true }` and `user`, and runs inside per-shipment error handling.
 */
async function claimLabelLease(
    shipment: mjBizAppsOrdersOrderShipmentEntity,
    now: Date,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<boolean> {
    const leaseUntil = new Date(now.getTime() + LABEL_LEASE_MS);
    const sqlProvider = provider as unknown as {
        PlatformKey?: string;
        ExecuteSQL?: <T>(sql: string, params?: unknown[], options?: { isMutation?: boolean }, user?: UserInfo) => Promise<T[]>;
    };

    if (typeof sqlProvider.ExecuteSQL === 'function') {
        const id = RequireUUID(shipment.ID, 'OrderShipmentID');
        const entityInfo = provider.EntityByName?.(ORDER_SHIPMENT_ENTITY);
        const schemaName = entityInfo?.SchemaName ?? '__mj_BizAppsOrders';
        const tableName = entityInfo?.BaseTable ?? 'OrderShipment';
        const platformKey = sqlProvider.PlatformKey === 'postgresql' ? 'postgresql' : 'sqlserver';
        const { Sql } = BuildClaimLabelLeaseSQL({
            PlatformKey: platformKey,
            SchemaName: schemaName,
            TableName: tableName,
        });
        const rows = await sqlProvider.ExecuteSQL<{ ID: string }>(
            Sql,
            [leaseUntil.toISOString(), now.toISOString(), id],
            { isMutation: true },
            user,
        );
        const claimed = Array.isArray(rows) && rows.length > 0;
        if (!claimed) return false;
        // Refresh local entity state after atomic SQL claim
        await shipment.Load(id);
        return true;
    }

    // Fallback when ExecuteSQL is absent (e.g., pure in-memory entity mocks in unit tests)
    if (shipment.LeaseUntil && new Date(shipment.LeaseUntil).getTime() >= now.getTime()) {
        return false;
    }
    if (!['Pending', 'LabelFailed'].includes(shipment.Status)) {
        return false;
    }
    shipment.Status = 'LabelRequested';
    shipment.LeaseUntil = leaseUntil;
    shipment.LastAttemptAt = now;
    shipment.Attempts = (shipment.Attempts ?? 0) + 1;
    return await shipment.Save();
}

/**
 * Per-shipment cancellation classification (F-4 & F-9):
 * - `'FullyCancelled'`: parent order is no longer `Confirmed`, OR every packed unit across every
 *   line in THIS box has been completely reversed (`remainingActive === 0` for all lines in the box).
 * - `'PartiallyReversed'`: some units on a line in THIS box were reversed so the box's packed
 *   quantities no longer match remaining active units, but at least one unit still needs to ship
 *   (box must be re-planned rather than silently cancelled or shipped with cancelled units).
 * - `'Active'`: box is unaffected and safe to label.
 */
async function classifyShipmentCancellation(
    shipmentID: string,
    orderHeaderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<'Active' | 'PartiallyReversed' | 'FullyCancelled'> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const shipID = RequireUUID(shipmentID, 'OrderShipmentID');
    const [hdrRes, shipLinesRes, cancelOrdersRes] = await RunViewsBatch(
        provider as unknown as IRunViewProvider,
        [
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID = '${orderID}'`,
                Fields: ['ID', 'Status'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                ExtraFilter: `OrderShipmentID = '${shipID}'`,
                Fields: ['OrderLineID', 'Quantity'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ReversesOrderHeaderID = '${orderID}' AND OrderType = 'Cancellation' AND Status = 'Confirmed'`,
                Fields: ['ID'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
        ],
        user,
    );

    if (!hdrRes?.Success) {
        throw new Error(`Could not verify parent order status for shipment '${shipID}': ${hdrRes?.ErrorMessage ?? 'query failed'}`);
    }
    const hdr = hdrRes.Results?.[0] as { Status: string } | undefined;
    if (!hdr) {
        throw new Error(`Parent OrderHeader '${orderID}' for shipment '${shipID}' was not found.`);
    }
    if (hdr.Status !== 'Confirmed') return 'FullyCancelled';

    if (!cancelOrdersRes?.Success) {
        throw new Error(`Could not verify cancellation orders for '${orderID}': ${cancelOrdersRes?.ErrorMessage ?? 'query failed'}`);
    }
    const cancelOrders = (cancelOrdersRes.Results ?? []) as Array<{ ID: string }>;
    if (cancelOrders.length === 0) return 'Active';

    if (!shipLinesRes?.Success) {
        throw new Error(`Could not load shipment lines for '${shipID}': ${shipLinesRes?.ErrorMessage ?? 'query failed'}`);
    }
    const shipLines = (shipLinesRes.Results ?? []) as Array<{ OrderLineID: string; Quantity: number }>;
    if (shipLines.length === 0) return 'Active';

    const lineIDs = [...new Set(shipLines.map((l) => RequireUUID(l.OrderLineID, 'OrderLineID')))];
    const cancelOrderIDs = cancelOrders.map((c) => `'${RequireUUID(c.ID, 'OrderHeaderID')}'`).join(',');
    const quotedLines = lineIDs.map((id) => `'${id}'`).join(',');

    const [origLinesRes, revLinesRes] = await RunViewsBatch(
        provider as unknown as IRunViewProvider,
        [
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `ID IN (${quotedLines})`,
                Fields: ['ID', 'Quantity'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID IN (${cancelOrderIDs}) AND ReversesOrderLineID IN (${quotedLines})`,
                Fields: ['ReversesOrderLineID', 'Quantity'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
        ],
        user,
    );
    if (!origLinesRes?.Success || !revLinesRes?.Success) {
        throw new Error(
            `Could not verify reversal quantities for shipment '${shipID}': ${origLinesRes?.ErrorMessage ?? revLinesRes?.ErrorMessage ?? 'query failed'}`,
        );
    }

    const origQtyByLine = new Map<string, number>();
    for (const l of (origLinesRes.Results ?? []) as Array<{ ID: string; Quantity: number }>) {
        origQtyByLine.set(l.ID.toLowerCase(), Math.abs(Number(l.Quantity ?? 0)));
    }
    const reversedQtyByLine = new Map<string, number>();
    for (const r of (revLinesRes.Results ?? []) as Array<{ ReversesOrderLineID: string | null; Quantity: number }>) {
        if (!r.ReversesOrderLineID) continue;
        const k = r.ReversesOrderLineID.toLowerCase();
        reversedQtyByLine.set(k, (reversedQtyByLine.get(k) ?? 0) + Math.abs(Number(r.Quantity ?? 0)));
    }

    let allFullyReversed = true;
    let anyShortfall = false;
    for (const sl of shipLines) {
        const k = sl.OrderLineID.toLowerCase();
        const orig = origQtyByLine.get(k) ?? Number(sl.Quantity ?? 0);
        const rev = reversedQtyByLine.get(k) ?? 0;
        const remainingActive = Math.max(0, orig - rev);
        if (remainingActive > 0) allFullyReversed = false;
        if (remainingActive < Number(sl.Quantity ?? 0)) anyShortfall = true;
    }

    if (allFullyReversed) return 'FullyCancelled';
    if (anyShortfall) return 'PartiallyReversed';
    return 'Active';
}

/**
 * Reconciles an unknown carrier label outcome (`CarrierOutcomeUnknown` or expired `LabelRequested`)
 * before any repurchase is ever allowed (F-3 & F-10).
 * Returns:
 * - `'Adopted'` if carrier lookup found an existing label and adopted it (with reprint Task if no label file).
 * - `'SafeToPurchase'` if carrier lookup succeeded and confirmed no label exists.
 * - `'Blocked'` if carrier lacks lookup or lookup failed (shipment held as `ManualReviewRequired` + Task).
 */
async function reconcileUnknownLabelOutcome(
    shipment: mjBizAppsOrdersOrderShipmentEntity,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<{ Outcome: 'Adopted' | 'SafeToPurchase' | 'Blocked'; Reason?: string }> {
    try {
        const { Driver, Account } = await ResolveShippingDriver(shipment.ShippingProviderAccountID, provider, user);
        if (!Driver.Capabilities.SupportsReferenceLookup) {
            shipment.Status = 'LabelFailed';
            shipment.LeaseUntil = null;
            shipment.NextAttemptAt = null;
            shipment.LastErrorCode = 'ManualReviewRequired';
            shipment.LastError = `Previous ${Account.ProviderCode} label purchase outcome was unknown and ${Account.ProviderCode} does not support reference lookup. Verify in carrier portal before retrying.`;
            await shipment.Save();
            await RaiseShipmentExceptionTask(shipment, shipment.LastError, provider, user);
            return { Outcome: 'Blocked', Reason: shipment.LastError };
        }

        const found = await Driver.LookupByReference(shipment.IdempotencyKey);
        if (found.Found && found.TrackingNumber) {
            shipment.Status = 'LabelCreated';
            shipment.TrackingNumber = found.TrackingNumber;
            shipment.MasterTrackingNumber = found.MasterTrackingNumber ?? found.TrackingNumber;
            shipment.CarrierShipmentRef = found.CarrierShipmentRef ?? found.TrackingNumber;
            shipment.CarrierCode = found.CarrierCode ?? Account.ProviderCode;
            shipment.LabelCreatedAt = new Date();
            shipment.LeaseUntil = null;
            shipment.NextAttemptAt = null;
            shipment.LastErrorCode = null;
            shipment.LastError = null;
            if (!(await shipment.Save())) {
                throw new Error(`Adopted tracking ${found.TrackingNumber} could not be saved.`);
            }
            await recordSystemShipmentEvent(shipment, 'LabelCreated', 'System', 'Adopted carrier label via reference lookup', provider, user);
            // F-10: Adopted labels typically have no stored label file; raise a Task so ops knows to reprint in carrier portal
            if (!shipment.LabelFileID && !shipment.LabelURL) {
                await RaiseShipmentExceptionTask(
                    shipment,
                    `Carrier label ${found.TrackingNumber} was adopted via reference lookup without stored label bytes. Reprint the label directly from the ${Account.ProviderCode} portal.`,
                    provider,
                    user,
                );
            }
            return { Outcome: 'Adopted' };
        }

        // Confirmed not created at carrier -> clear CarrierOutcomeUnknown so CreateShipmentLabels can proceed
        if (shipment.Status === 'LabelRequested') {
            shipment.Status = 'LabelFailed';
            shipment.LeaseUntil = null;
        }
        shipment.LastErrorCode = null;
        shipment.LastError = null;
        await shipment.Save();
        return { Outcome: 'SafeToPurchase' };
    } catch (err) {
        const msg = SanitizeShippingError(err);
        LogError(`[Shipping] Reference lookup failed for shipment ${shipment.ID}: ${msg}`);
        return { Outcome: 'Blocked', Reason: `Carrier reference lookup failed; refusing to repurchase: ${msg}` };
    }
}

/**
 * `Orders.CreateShipmentLabels`: purchases labels for a batch of shipments with weekly throttle,
 * atomic lease claim, MJ File persistence for Base64 labels, and cancel-race protection.
 */
export async function CreateShipmentLabels(
    input: OrdersCreateShipmentLabelsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersCreateShipmentLabelsOutput> {
    const ids = [...new Set((input.OrderShipmentIDs ?? []).map((id) => RequireUUID(id, 'OrderShipmentID')))];
    const preview = Boolean(input.Preview);
    const out: OrdersCreateShipmentLabelsOutput = {
        Success: true,
        Preview: preview,
        Created: [],
        Failed: [],
        Throttled: [],
        RemainingWeeklyQuota: null,
    };
    if (ids.length === 0) return out;

    await LoadOrdersEngine(provider, user);
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const quoted = ids.map((id) => `'${id}'`).join(',');
    const shipsRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `ID IN (${quoted})`,
            ResultType: 'entity_object',
        },
        user,
    );
    if (!shipsRes.Success) {
        return { ...out, Success: false, Message: `Could not load shipments: ${shipsRes.ErrorMessage}` };
    }
    const shipments = shipsRes.Results ?? [];

    const orderIDs = [...new Set(shipments.map((s) => s.OrderHeaderID))];
    const orderNumberByID = new Map<string, string>();
    if (orderIDs.length > 0) {
        const orderRes = await rv.RunView<{ ID: string; OrderNumber: string }>(
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID IN (${orderIDs.map((id) => `'${RequireUUID(id, 'OrderHeaderID')}'`).join(',')})`,
                Fields: ['ID', 'OrderNumber'],
                ResultType: 'simple',
            },
            user,
        );
        for (const o of orderRes.Results ?? []) {
            orderNumberByID.set(o.ID.toLowerCase(), o.OrderNumber);
        }
    }

    const usedByAccount = new Map<string, number>();
    const defaultWeeklyLimit = OrdersSettings.ShippingWeeklyLabelLimit;

    for (const shipment of shipments) {
        if (!['Pending', 'LabelFailed'].includes(shipment.Status)) {
            out.Failed.push({
                OrderShipmentID: shipment.ID,
                Status: shipment.Status,
                ErrorCode: 'CarrierRefused',
                Error: `Shipment is in status '${shipment.Status}' and cannot create a label.`,
            });
            continue;
        }

        // F-4 & F-9: Check per-shipment cancellation (throws on read error; NEVER mutates in Preview mode)
        let cancelState: 'Active' | 'PartiallyReversed' | 'FullyCancelled' = 'Active';
        try {
            cancelState = await classifyShipmentCancellation(shipment.ID, shipment.OrderHeaderID, provider, user);
        } catch (err) {
            out.Failed.push({
                OrderShipmentID: shipment.ID,
                Status: shipment.Status,
                ErrorCode: 'CancellationCheckFailed',
                Error: SanitizeShippingError(err),
            });
            continue;
        }
        if (cancelState === 'FullyCancelled') {
            if (!preview) {
                shipment.Status = 'Cancelled';
                shipment.CancelledAt = new Date();
                shipment.CancelReason = 'Shipment lines were cancelled prior to label purchase';
                await shipment.Save();
            }
            out.Failed.push({
                OrderShipmentID: shipment.ID,
                Status: preview ? shipment.Status : 'Cancelled',
                ErrorCode: 'OrderCancelled',
                Error: 'Shipment lines were cancelled prior to label creation.',
            });
            continue;
        }
        if (cancelState === 'PartiallyReversed') {
            out.Failed.push({
                OrderShipmentID: shipment.ID,
                Status: shipment.Status,
                ErrorCode: 'BoxNeedsReplan',
                Error: 'Box contains partially reversed order lines; re-plan box quantities before creating a label.',
            });
            continue;
        }

        // F-1: ManualReviewRequired blocks repurchase until an operator explicitly passes ConfirmNoExistingLabel=true!
        if (!preview && shipment.LastErrorCode === 'ManualReviewRequired') {
            if (!input.ConfirmNoExistingLabel) {
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'ManualReviewRequired',
                    Error:
                        shipment.LastError ??
                        'Shipment is held for manual carrier verification. Confirm in carrier portal and retry with ConfirmNoExistingLabel=true.',
                });
                continue;
            }
            const note = `[OperatorConfirmedNoLabel user=${user.ID} at=${new Date().toISOString()}${input.OperatorConfirmationNote ? ` note=${input.OperatorConfirmationNote}` : ''}]`;
            shipment.Notes = shipment.Notes ? `${shipment.Notes}\n${note}` : note;
            shipment.LastErrorCode = null;
            shipment.LastError = null;
            shipment.LabelAttempt = (shipment.LabelAttempt ?? 0) + 1;
            shipment.IdempotencyKey = `shp:${shipment.ID}:${shipment.LabelAttempt}`;
            if (!(await shipment.Save())) {
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'ManualReviewRequired',
                    Error: `Could not persist operator confirmation note: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
                });
                continue;
            }
        }

        // F-3: Enforce reconcile-first inside CreateShipmentLabels for unknown outcomes so EVERY caller
        // (including Shipping Queue widget 'Print labels') cannot blindly repurchase a duplicate label!
        if (!preview && shipment.LastErrorCode === 'CarrierOutcomeUnknown') {
            const rec = await reconcileUnknownLabelOutcome(shipment, provider, user);
            if (rec.Outcome === 'Adopted') {
                out.Created.push({
                    OrderShipmentID: shipment.ID,
                    Status: 'LabelCreated',
                    TrackingNumber: shipment.TrackingNumber,
                    CarrierCode: shipment.CarrierCode,
                    LabelFileID: shipment.LabelFileID,
                    LabelURL: shipment.LabelURL,
                });
                continue;
            }
            if (rec.Outcome === 'Blocked') {
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: shipment.LastErrorCode ?? 'ManualReviewRequired',
                    Error: rec.Reason ?? 'Carrier outcome unknown; manual verification required before retrying.',
                });
                continue;
            }
        }

        const acctID = shipment.ShippingProviderAccountID;
        const acct = OrdersEngine.Instance.ShippingProviderAccountByID(acctID);
        const weeklyLimit = acct?.WeeklyLabelLimit ?? defaultWeeklyLimit;
        if (!usedByAccount.has(acctID.toLowerCase())) {
            try {
                usedByAccount.set(acctID.toLowerCase(), await countWeeklyLabelsUsed(acctID, provider, user));
            } catch (err) {
                // F-21: Fail closed when weekly usage cannot be verified
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'QuotaCheckFailed',
                    Error: SanitizeShippingError(err),
                });
                continue;
            }
        }
        const used = usedByAccount.get(acctID.toLowerCase()) ?? 0;
        const remaining = ComputeWeeklyRemaining(weeklyLimit, used);
        if (remaining !== null) {
            out.RemainingWeeklyQuota = remaining;
            if (remaining <= 0) {
                out.Throttled.push({
                    OrderShipmentID: shipment.ID,
                    ShippingProviderAccountID: acctID,
                    WeeklyLimit: weeklyLimit!,
                    UsedThisWeek: used,
                });
                continue;
            }
        }

        if (preview) {
            out.Created.push({
                OrderShipmentID: shipment.ID,
                Status: 'Pending',
                CarrierCode: shipment.CarrierCode ?? null,
            });
            usedByAccount.set(acctID.toLowerCase(), used + 1);
            if (remaining !== null) out.RemainingWeeklyQuota = Math.max(0, remaining - 1);
            continue;
        }

        // F-1: Atomic lease claim moved INSIDE per-shipment try/catch so a lease error never aborts the whole batch!
        let calledCarrier = false;
        let leaseClaimed = false;
        try {
            const now = new Date();
            leaseClaimed = await claimLabelLease(shipment, now, provider, user);
            if (!leaseClaimed) {
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'LeaseNotAcquired',
                    Error: 'Shipment is already claimed by another label-creation pass.',
                });
                continue;
            }

            const { Driver, Account } = await ResolveShippingDriver(acctID, provider, user);

            // F-3: Refuse cleanly when ShipFrom address is missing — never invent a hardcoded warehouse address!
            if (!Account.ShipFrom || !Account.ShipFrom.Line1) {
                shipment.Status = 'LabelFailed';
                shipment.LeaseUntil = null;
                shipment.NextAttemptAt = null;
                shipment.LastErrorCode = 'ShipFromMissing';
                shipment.LastError = `ShippingProviderAccount '${Account.Name}' has no ShipFromAddressID or ConfigJSON.shipFrom address configured.`;
                await shipment.Save();
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: 'LabelFailed',
                    ErrorCode: 'ShipFromMissing',
                    Error: shipment.LastError,
                });
                continue;
            }

            // F-11: If the shipment has no label yet and its stored LabelFormat is unsupported by the carrier
            // (e.g., UPS account repaired from PDF -> PNG), adopt the account's current LabelFormat!
            const supportedFormats = SupportedLabelFormatsForCarrier(Account.ProviderCode);
            let effectiveFormat = (shipment.LabelFormat as ShippingLabelFormat | null) ?? Account.LabelFormat;
            if (!shipment.TrackingNumber && !supportedFormats.includes(effectiveFormat)) {
                if (supportedFormats.includes(Account.LabelFormat)) {
                    effectiveFormat = Account.LabelFormat;
                }
            }

            const shipToRaw = JSON.parse(shipment.ShipToAddressSnapshot) as OrderAddressSnapshot & {
                RecipientName?: string;
                Phone?: string | null;
            };

            let Dimensions: { L: number; W: number; H: number; Unit: 'IN' | 'CM' } | undefined;
            if (shipment.DimensionsJSON) {
                try {
                    Dimensions = JSON.parse(shipment.DimensionsJSON) as { L: number; W: number; H: number; Unit: 'IN' | 'CM' };
                } catch {
                    Dimensions = undefined;
                }
            }

            calledCarrier = true;
            const res = await Driver.CreateLabel({
                IdempotencyKey: shipment.IdempotencyKey,
                ServiceLevel: shipment.ServiceLevel ?? Account.DefaultServiceLevel ?? '',
                LabelFormat: effectiveFormat,
                CarrierCode: shipment.CarrierCode ?? null,
                ShipTo: {
                    ...shipToRaw,
                    RecipientName: shipToRaw.RecipientName ?? 'Recipient',
                    Phone: shipToRaw.Phone ?? null,
                },
                ShipFrom: Account.ShipFrom,
                Package: {
                    WeightValue: Number(shipment.WeightValue ?? 1),
                    WeightUnit: (shipment.WeightUnit as 'LB' | 'KG' | null) ?? 'LB',
                    Dimensions,
                },
                Reference: {
                    OrderNumber: orderNumberByID.get(shipment.OrderHeaderID.toLowerCase()) ?? shipment.OrderHeaderID,
                    PackageSequence: shipment.PackageSequence,
                },
                ManualTrackingNumber: input.ManualTrackingNumbers?.[shipment.ID] ?? null,
            });

            // Helper to detect concurrent cancellation (`CancelRequested` OR `Cancelled`) written while carrier call was in flight (F-9, F-4 Cycle 5)
            const checkCancelRequested = async (): Promise<boolean> => {
                const check = await rv.RunView<{ Status: string }>(
                    {
                        EntityName: ORDER_SHIPMENT_ENTITY,
                        ExtraFilter: `ID = '${RequireUUID(shipment.ID, 'OrderShipmentID')}'`,
                        Fields: ['Status'],
                        MaxRows: 1,
                        ResultType: 'simple',
                    },
                    user,
                );
                const status = check.Success ? check.Results?.[0]?.Status : null;
                return status === 'CancelRequested' || status === 'Cancelled';
            };

            if (!res.Success) {
                // F-9: If CancelRequested arrived while carrier was refusing, finalize as Cancelled instead of LabelFailed!
                if (await checkCancelRequested()) {
                    shipment.Status = 'Cancelled';
                    shipment.CancelledAt = new Date();
                    shipment.LeaseUntil = null;
                    shipment.NextAttemptAt = null;
                    shipment.LastErrorCode = null;
                    shipment.LastError = null;
                    await shipment.Save();
                    await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', 'Cancelled after in-flight label refusal', provider, user);
                    out.Failed.push({
                        OrderShipmentID: shipment.ID,
                        Status: 'Cancelled',
                        ErrorCode: 'OrderCancelled',
                        Error: 'Shipment was cancelled while label request was refused by carrier.',
                    });
                    continue;
                }

                // Definite carrier refusal: increment LabelAttempt so the next fixed attempt gets a new IdempotencyKey; do NOT auto-retry.
                shipment.Status = 'LabelFailed';
                shipment.LeaseUntil = null;
                shipment.NextAttemptAt = null;
                shipment.LabelAttempt = (shipment.LabelAttempt ?? 0) + 1;
                shipment.IdempotencyKey = `shp:${shipment.ID}:${shipment.LabelAttempt}`;
                shipment.LastErrorCode = res.ErrorCode ?? 'CarrierRefused';
                shipment.LastError = SanitizeShippingError(res.Reason ?? 'Carrier refused label creation.');
                if (!(await shipment.Save())) {
                    LogError(`[Shipping] Failed to persist LabelFailed state for shipment ${shipment.ID}: ${shipment.LatestResult?.CompleteMessage}`);
                }

                if ((shipment.Attempts ?? 0) >= REPEATED_FAILURE_TASK_THRESHOLD) {
                    await RaiseShipmentExceptionTask(
                        shipment,
                        `Repeated label creation failures (${shipment.Attempts} attempts): ${shipment.LastError}`,
                        provider,
                        user,
                    );
                }

                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: 'LabelFailed',
                    ErrorCode: shipment.LastErrorCode,
                    Error: shipment.LastError,
                });
                continue;
            }

            // F-25: Re-check if cancellation was requested concurrently while carrier call was in flight
            const concurrentCancel = await checkCancelRequested();
            if (concurrentCancel) {
                const voidRes = await Driver.CancelLabel({
                    TrackingNumber: res.TrackingNumber ?? '',
                    CarrierShipmentRef: res.CarrierShipmentRef,
                    IdempotencyKey: `void-race:${shipment.ID}:${Date.now()}`,
                });
                shipment.TrackingNumber = res.TrackingNumber ?? null;
                shipment.CarrierShipmentRef = res.CarrierShipmentRef ?? null;
                shipment.Status = voidRes.Success ? 'Cancelled' : 'LabelCreated';
                shipment.CancelledAt = voidRes.Success ? new Date() : null;
                shipment.LeaseUntil = null;
                await shipment.Save();
                if (!voidRes.Success) {
                    await RaiseShipmentExceptionTask(
                        shipment,
                        `Cancel requested while label ${res.TrackingNumber} was in flight, and automatic void failed: ${voidRes.Reason ?? 'unknown'}`,
                        provider,
                        user,
                    );
                }
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'OrderCancelled',
                    Error: voidRes.Success
                        ? 'Shipment cancelled while label was in flight; carrier label voided.'
                        : 'Shipment cancelled while label was in flight; manual carrier void required.',
                });
                continue;
            }

            // F-1 (CRITICAL): Persist Base64 label bytes into MJ: Files BEFORE saving OrderShipment!
            const finalFormat: ShippingLabelFormat = res.Label?.Format ?? effectiveFormat ?? DefaultLabelFormatForCarrier(Account.ProviderCode);
            let storedFileID: string | null = null;
            let storageError: string | null = null;
            if (res.Label?.Base64) {
                const mimeInfo = MIME_BY_FORMAT[finalFormat] ?? MIME_BY_FORMAT.PDF;
                try {
                    const stored = await activeFileStorage.storeBase64({
                        FileName: `label-${orderNumberByID.get(shipment.OrderHeaderID.toLowerCase()) ?? shipment.OrderHeaderID}-box${shipment.PackageSequence}.${mimeInfo.ext}`,
                        ContentType: mimeInfo.mime,
                        Base64Content: res.Label.Base64,
                        Description: `Carrier shipping label (${res.CarrierCode ?? Account.ProviderCode}) for tracking ${res.TrackingNumber ?? shipment.ID}`,
                        Provider: provider,
                        User: user,
                    });
                    storedFileID = stored.FileID;
                } catch (err) {
                    storageError = SanitizeShippingError(err);
                    LogError(`[Shipping] Label purchased (${res.TrackingNumber}) but MJ File storage failed: ${storageError}`);
                }
            }

            // F-2 (Cycle 6): Re-check for concurrent cancellation (`CancelRequested` or `Cancelled`) AFTER file upload
            // and immediately BEFORE saving `LabelCreated` so a cancel issued during storage upload voids the label!
            if (await checkCancelRequested()) {
                const voidRes = await Driver.CancelLabel({
                    TrackingNumber: res.TrackingNumber ?? '',
                    CarrierShipmentRef: res.CarrierShipmentRef,
                    IdempotencyKey: `void-upload-race:${shipment.ID}:${Date.now()}`,
                });
                shipment.TrackingNumber = res.TrackingNumber ?? null;
                shipment.CarrierShipmentRef = res.CarrierShipmentRef ?? null;
                shipment.Status = voidRes.Success ? 'Cancelled' : 'LabelCreated';
                shipment.CancelledAt = voidRes.Success ? new Date() : null;
                shipment.LeaseUntil = null;
                await shipment.Save();
                if (!voidRes.Success) {
                    await RaiseShipmentExceptionTask(
                        shipment,
                        `Cancel arrived while uploading label ${res.TrackingNumber}, and automatic void failed: ${voidRes.Reason ?? 'unknown'}`,
                        provider,
                        user,
                    );
                }
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'OrderCancelled',
                    Error: voidRes.Success
                        ? 'Shipment cancelled while storing label; carrier label voided.'
                        : 'Shipment cancelled while storing label; manual carrier void required.',
                });
                continue;
            }

            shipment.Status = 'LabelCreated';
            shipment.LeaseUntil = null;
            shipment.NextAttemptAt = null;
            shipment.LastErrorCode = storageError ? 'LabelStorageFailed' : null;
            shipment.LastError = storageError ? `Label purchased (${res.TrackingNumber}), but file storage failed: ${storageError}` : null;
            shipment.TrackingNumber = res.TrackingNumber ?? null;
            shipment.MasterTrackingNumber = res.MasterTrackingNumber ?? null;
            shipment.CarrierShipmentRef = res.CarrierShipmentRef ?? null;
            shipment.CarrierCode = res.CarrierCode ?? Account.ProviderCode;
            shipment.LabelFormat = finalFormat;
            shipment.LabelFileID = storedFileID;
            shipment.LabelURL = res.Label?.Url ?? null;
            shipment.CarrierChargeAmount = res.CarrierChargeAmount ?? null;
            shipment.EstimatedDeliveryAt = res.EstimatedDeliveryAt ?? null;
            shipment.LabelCreatedAt = new Date();

            // F-5: Check post-purchase Save() result; retry once, and raise an exception Task if still failing!
            let saved = await shipment.Save();
            if (!saved) {
                saved = await shipment.Save();
            }
            if (!saved) {
                const saveErr = shipment.LatestResult?.CompleteMessage ?? 'Database save failed after carrier purchase';
                await RaiseShipmentExceptionTask(
                    shipment,
                    `CRITICAL: Carrier label WAS purchased (tracking ${res.TrackingNumber}, ref ${res.CarrierShipmentRef ?? 'n/a'}), but saving OrderShipment failed: ${saveErr}. Manual reconciliation required.`,
                    provider,
                    user,
                );
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: 'LabelRequested',
                    ErrorCode: 'PostPurchaseSaveFailed',
                    Error: `Carrier purchased tracking ${res.TrackingNumber}, but saving OrderShipment failed: ${saveErr}`,
                });
                continue;
            }

            if (storageError) {
                await RaiseShipmentExceptionTask(
                    shipment,
                    `Carrier label ${res.TrackingNumber} was purchased and saved, but persisting the label file to MJ: Files failed: ${storageError}.`,
                    provider,
                    user,
                );
            }

            usedByAccount.set(acctID.toLowerCase(), used + 1);
            if (remaining !== null) out.RemainingWeeklyQuota = Math.max(0, remaining - 1);

            await recordSystemShipmentEvent(shipment, 'LabelCreated', 'System', 'Shipping label created', provider, user);

            out.Created.push({
                OrderShipmentID: shipment.ID,
                Status: 'LabelCreated',
                TrackingNumber: shipment.TrackingNumber,
                CarrierCode: shipment.CarrierCode,
                LabelFileID: shipment.LabelFileID,
                LabelURL: shipment.LabelURL,
            });
        } catch (err) {
            const sanitized = SanitizeShippingError(err);
            // If lease claim itself threw (before we ever acquired the lease), record failure without corrupting status
            if (!leaseClaimed) {
                out.Failed.push({
                    OrderShipmentID: shipment.ID,
                    Status: shipment.Status,
                    ErrorCode: 'LeaseClaimFailed',
                    Error: sanitized,
                });
                continue;
            }

            // F-9 & F-2 (Cycle 6): Check whether CancelRequested or Cancelled arrived during the failed/timed-out carrier call
            const cancelCheck = await rv.RunView<{ Status: string }>(
                {
                    EntityName: ORDER_SHIPMENT_ENTITY,
                    ExtraFilter: `ID = '${RequireUUID(shipment.ID, 'OrderShipmentID')}'`,
                    Fields: ['Status'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                user,
            );
            const currentCancelStatus = cancelCheck.Success ? cancelCheck.Results?.[0]?.Status : null;
            const wasCancelRequested = currentCancelStatus === 'CancelRequested' || currentCancelStatus === 'Cancelled';

            // F-4: Mark unknown carrier outcomes distinctly (`CarrierOutcomeUnknown`)
            const errorCode =
                err instanceof ShippingProviderNotConfiguredError
                    ? err.ErrorCode
                    : calledCarrier
                    ? 'CarrierOutcomeUnknown'
                    : 'CarrierUnavailable';
            const retryMins =
                OUTBOUND_RETRY_MINUTES[Math.min(Math.max(shipment.Attempts ?? 1, 1), OUTBOUND_RETRY_MINUTES.length) - 1];

            if (wasCancelRequested) {
                // Keep CancelRequested so the retry sweep looks up any purchased label, voids it, and finishes cancel!
                shipment.Status = 'CancelRequested';
                shipment.LeaseUntil = null;
                shipment.LastErrorCode = errorCode;
                shipment.LastError = sanitized;
                shipment.NextAttemptAt = new Date(Date.now() + retryMins * 60 * 1000);
            } else {
                shipment.Status = 'LabelFailed';
                shipment.LeaseUntil = null;
                shipment.LastErrorCode = errorCode;
                shipment.LastError = sanitized;
                shipment.NextAttemptAt =
                    errorCode === 'CredentialExpired' || errorCode === 'EnvironmentMismatch'
                        ? null
                        : new Date(Date.now() + retryMins * 60 * 1000);
            }
            if (!(await shipment.Save())) {
                LogError(`[Shipping] Failed to persist catch state for ${shipment.ID}: ${shipment.LatestResult?.CompleteMessage}`);
            }

            if ((shipment.Attempts ?? 0) >= REPEATED_FAILURE_TASK_THRESHOLD) {
                await RaiseShipmentExceptionTask(
                    shipment,
                    `Label generation failed ${shipment.Attempts} times (${errorCode}): ${sanitized}`,
                    provider,
                    user,
                );
            }

            out.Failed.push({
                OrderShipmentID: shipment.ID,
                Status: shipment.Status,
                ErrorCode: errorCode,
                Error: sanitized,
            });
        }
    }

    return out;
}

/**
 * Ingest deduplicated carrier tracking events for one shipment (used by webhook, poll, and manual entry).
 *
 * - F-21: When `RequiresPollConfirmation` is true (UPS Track Alert) and a terminal event arrives,
 *   requires `GetTracking` to confirm the terminal status; otherwise leaves it unapplied.
 * - F-22: Writes `OrderShipmentEvent`, `OrderShipment`, and `OutboundEvent` inside ONE DB transaction.
 * - F-34: Computes `eventChangedStatus` per event before emitting `ShipmentStatusChanged`.
 * - F-22: Attempts `fulfillCompletedLinesForShipment` whenever `CarrierAcceptedAt != null` so
 *   a transient `FulfillOrderLines` refusal is automatically retried on the next scan/poll!
 */
export async function IngestCarrierEvents(
    shipment: mjBizAppsOrdersOrderShipmentEntity,
    events: readonly CarrierTrackingEvent[],
    source: 'Webhook' | 'Poll' | 'Manual' | 'System',
    driver: BaseShippingProvider,
    provider: IMetadataProvider,
    user: UserInfo,
    options?: { RequiresPollConfirmation?: boolean },
): Promise<{ EventsRecorded: number; StatusChanged: boolean; FulfilledOrderLineIDs: string[] }> {
    await LoadOrdersEngine(provider, user);
    const rv = new RunView(provider as unknown as IRunViewProvider);

    let effectiveEvents = [...events];
    // F-21: Fail CLOSED on unconfirmed terminal events from shared-secret webhooks (UPS Track Alert)
    if (options?.RequiresPollConfirmation) {
        const hasTerminal = effectiveEvents.some((ev) => {
            const code = driver.MapCarrierEventToStandardType(ev);
            const et = code ? OrdersEngine.Instance.ShipmentEventTypeByCode(code) : undefined;
            return Boolean(et?.IsTerminal);
        });
        if (hasTerminal) {
            let confirmedByPoll = false;
            if (shipment.TrackingNumber) {
                try {
                    const polled = await driver.GetTracking(shipment.TrackingNumber);
                    if (polled.Success && polled.Events.length > 0) {
                        effectiveEvents = polled.Events;
                        confirmedByPoll = true;
                    }
                } catch (err) {
                    LogError(`[Shipping] Poll confirmation failed for ${shipment.TrackingNumber}: ${SanitizeShippingError(err)}`);
                }
            }
            if (!confirmedByPoll) {
                // Drop unconfirmed terminal events; keep only non-terminal progress events and leave LastTrackedAt stale so poll retries!
                effectiveEvents = effectiveEvents.filter((ev) => {
                    const code = driver.MapCarrierEventToStandardType(ev);
                    const et = code ? OrdersEngine.Instance.ShipmentEventTypeByCode(code) : undefined;
                    return !et?.IsTerminal;
                });
                shipment.LastTrackedAt = null;
                await shipment.Save();
            }
        }
    }

    const existingRes = await rv.RunView<{ CarrierEventKey: string }>(
        {
            EntityName: ORDER_SHIPMENT_EVENT_ENTITY,
            ExtraFilter: `OrderShipmentID = '${RequireUUID(shipment.ID, 'OrderShipmentID')}'`,
            Fields: ['CarrierEventKey'],
            IgnoreMaxRows: true,
            ResultType: 'simple',
        },
        user,
    );
    const seenKeys = new Set((existingRes.Results ?? []).map((r) => r.CarrierEventKey));

    effectiveEvents.sort((a, b) => a.EventAt.getTime() - b.EventAt.getTime());

    let eventsRecorded = 0;
    let statusChanged = false;
    const fulfilledLineIDs: string[] = [];
    const dbProvider = provider as unknown as DatabaseProviderBase;
    const hasTx = typeof dbProvider.BeginTransaction === 'function';

    for (const ev of effectiveEvents) {
        if (seenKeys.has(ev.CarrierEventKey)) continue;

        const canonicalCode = driver.MapCarrierEventToStandardType(ev);
        if (!canonicalCode) continue;

        const eventType = OrdersEngine.Instance.ShipmentEventTypeByCode(canonicalCode);
        if (!eventType) continue;

        // F-22: Atomic transaction across event row + shipment status update + outbound outbox event
        if (hasTx) await dbProvider.BeginTransaction();
        try {
            const row = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEventEntity>(ORDER_SHIPMENT_EVENT_ENTITY, user);
            row.NewRecord();
            row.OrderShipmentID = shipment.ID;
            row.ShipmentEventTypeID = eventType.ID;
            row.EventAt = ev.EventAt;
            row.ReceivedAt = new Date();
            row.Source = source;
            row.CarrierEventKey = ev.CarrierEventKey;
            row.CarrierEventCode = ev.CarrierEventCode;
            row.CarrierDescription = ev.Description ?? null;
            row.LocationCity = ev.City ?? null;
            row.LocationStateProvince = ev.StateProvince ?? null;
            row.LocationPostalCode = ev.PostalCode ?? null;
            row.LocationCountry = ev.Country ? ev.Country.slice(0, 2) : null;
            row.SignedBy = ev.SignedBy ?? null;
            row.RawPayloadJSON = ev.Raw !== undefined ? JSON.stringify(ev.Raw) : null;
            row.RecordedByUserID = source === 'Manual' ? user.ID : null;

            if (!(await row.Save())) {
                const msg = row.LatestResult?.CompleteMessage ?? '';
                if (/UQ_OrderShipmentEvent_Dedup|unique|duplicate/i.test(msg)) {
                    if (hasTx) await dbProvider.RollbackTransaction();
                    seenKeys.add(ev.CarrierEventKey);
                    continue;
                }
                throw new Error(`Could not save OrderShipmentEvent: ${msg}`);
            }

            const prevStatus = shipment.Status as OrderShipmentStatus;
            const nextStatus = NextShipmentStatus(prevStatus, {
                Code: eventType.Code,
                Sequence: eventType.Sequence,
                ResultingStatus: eventType.ResultingStatus as OrderShipmentStatus,
                IsTerminal: Boolean(eventType.IsTerminal),
                IsException: Boolean(eventType.IsException),
            });

            if (eventType.IsCarrierPossession && !shipment.CarrierAcceptedAt) {
                shipment.CarrierAcceptedAt = ev.EventAt;
                if (!shipment.ShippedAt) shipment.ShippedAt = ev.EventAt;
            }
            if (nextStatus === 'Delivered') {
                if (!shipment.DeliveredAt) shipment.DeliveredAt = ev.EventAt;
                if (ev.SignedBy) shipment.SignedBy = ev.SignedBy;
            }

            // F-34: Per-event status change check (not cumulative across batch)
            const eventChangedStatus = nextStatus !== prevStatus;
            if (eventChangedStatus) {
                shipment.Status = nextStatus;
                statusChanged = true;
            }

            if (!(await shipment.Save())) {
                throw new Error(`Could not save OrderShipment update: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`);
            }

            if (eventType.RaisesOutboundEvent && (eventChangedStatus || canonicalCode === 'Exception')) {
                const acct = OrdersEngine.Instance.ShippingProviderAccountByID(shipment.ShippingProviderAccountID);
                const carrier = acct ? OrdersEngine.Instance.ShippingProviderByID(acct.ShippingProviderID) : undefined;
                await RecordOutboundEvent(
                    {
                        EventType: 'ShipmentStatusChanged',
                        OrderHeaderID: shipment.OrderHeaderID,
                        OrderShipmentID: shipment.ID,
                        Payload: {
                            OrderShipmentID: shipment.ID,
                            OrderID: shipment.OrderHeaderID,
                            PackageSequence: shipment.PackageSequence,
                            TrackingNumber: shipment.TrackingNumber,
                            CarrierCode: shipment.CarrierCode ?? carrier?.Code ?? null,
                            TrackingUrl: BuildTrackingUrl(carrier?.TrackingUrlTemplate, shipment.TrackingNumber),
                            FromStatus: prevStatus,
                            ToStatus: shipment.Status,
                            EventCode: eventType.Code,
                            EventAt: ev.EventAt.toISOString(),
                            SignedBy: shipment.SignedBy ?? null,
                            ShipToPersonID: shipment.ShipToPersonID ?? null,
                            ShipToOrganizationID: shipment.ShipToOrganizationID ?? null,
                        },
                    },
                    provider,
                    user,
                );
            }

            if (hasTx) await dbProvider.CommitTransaction();
            seenKeys.add(ev.CarrierEventKey);
            eventsRecorded++;
        } catch (err) {
            if (hasTx) {
                try {
                    await dbProvider.RollbackTransaction();
                } catch {
                    // ignore rollback error
                }
            }
            throw err;
        }
    }

    // F-22: Carrier pickup -> Orders.FulfillOrderLines (retryable whenever CarrierAcceptedAt is set, ZERO JEs per D15)
    if (shipment.CarrierAcceptedAt != null) {
        const flipped = await fulfillCompletedLinesForShipment(shipment, provider, user);
        fulfilledLineIDs.push(...flipped);
    }

    return { EventsRecorded: eventsRecorded, StatusChanged: statusChanged, FulfilledOrderLineIDs: fulfilledLineIDs };
}

async function fulfillCompletedLinesForShipment(
    shipment: mjBizAppsOrdersOrderShipmentEntity,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string[]> {
    const orderID = RequireUUID(shipment.OrderHeaderID, 'OrderHeaderID');
    const [orderLinesRes, allShipsRes] = await RunViewsBatch(
        provider as unknown as IRunViewProvider,
        [
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'Quantity', 'FulfillmentStatus'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_SHIPMENT_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'Status', 'CarrierAcceptedAt'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
        ],
        user,
    );

    const orderLines = (orderLinesRes?.Results ?? []) as Array<{ ID: string; Quantity: number; FulfillmentStatus: string | null }>;
    const allShips = (allShipsRes?.Results ?? []) as ShipmentRowLite[];
    if (allShips.length === 0) return [];

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const shipIds = allShips.map((s) => `'${RequireUUID(s.ID, 'OrderShipmentID')}'`).join(',');
    const slRes = await rv.RunView<{ OrderShipmentID: string; OrderLineID: string; Quantity: number }>(
        {
            EntityName: ORDER_SHIPMENT_LINE_ENTITY,
            ExtraFilter: `OrderShipmentID IN (${shipIds})`,
            Fields: ['OrderShipmentID', 'OrderLineID', 'Quantity'],
            IgnoreMaxRows: true,
            ResultType: 'simple',
        },
        user,
    );

    const doneLineIDs = LinesNowFulfilled(orderLines, slRes.Results ?? [], allShips);
    if (doneLineIDs.length === 0) return [];

    const fulfillOp = new FulfillOrderLinesOperation();
    const res = await fulfillOp.ExecuteServer(
        {
            OrderLineIDs: doneLineIDs,
            AllOrNothing: false,
            Notes: `Shipment ${shipment.TrackingNumber ?? shipment.ID}`,
        },
        { provider, user, emitProgress: () => undefined },
    );
    if (!res.Success || !res.Output?.Success) {
        shipment.LastErrorCode = 'FulfillRefused';
        shipment.LastError = SanitizeShippingError(res.ErrorMessage ?? res.Output?.Message ?? 'FulfillOrderLines refused.');
        await shipment.Save();
        return [];
    }
    if (shipment.LastErrorCode === 'FulfillRefused') {
        shipment.LastErrorCode = null;
        shipment.LastError = null;
        await shipment.Save();
    }
    return doneLineIDs;
}

async function recordSystemShipmentEvent(
    shipment: mjBizAppsOrdersOrderShipmentEntity,
    code: CanonicalShipmentEventCode,
    source: 'System' | 'Manual',
    description: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    await LoadOrdersEngine(provider, user);
    const et = OrdersEngine.Instance.ShipmentEventTypeByCode(code);
    if (!et) return null;

    const now = new Date();
    const event = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEventEntity>(ORDER_SHIPMENT_EVENT_ENTITY, user);
    event.NewRecord();
    event.OrderShipmentID = shipment.ID;
    event.ShipmentEventTypeID = et.ID;
    event.EventAt = now;
    event.ReceivedAt = now;
    event.Source = source;
    event.CarrierEventKey = DeterministicEventKey([shipment.ID, code, now.toISOString(), String(shipment.LabelAttempt ?? 0)]);
    event.CarrierEventCode = code;
    event.CarrierDescription = description;
    event.RecordedByUserID = source === 'Manual' ? user.ID : null;
    if (await event.Save()) return event.ID;
    return null;
}

/**
 * `Orders.CancelShipment`: cancels Pending/LabelFailed locally, flags in-flight LabelRequested
 * as CancelRequested (F-25), or voids a LabelCreated label at the carrier. If the carrier reports
 * `AlreadyTendered`, raises a linked `ORDERS_SHIPMENT_EXCEPTION` Task via `Task Links`.
 */
export async function CancelShipment(
    orderShipmentID: string,
    reason: string | null | undefined,
    provider: IMetadataProvider,
    user: UserInfo,
    options?: {
        ConfirmNoExistingLabel?: boolean;
        OperatorConfirmationNote?: string | null;
    },
): Promise<OrdersCancelShipmentOutput> {
    const id = RequireUUID(orderShipmentID, 'OrderShipmentID');
    const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
    if (!(await shipment.Load(id))) {
        return {
            Success: false,
            Message: `OrderShipment ${id} was not found.`,
            OrderShipmentID: id,
            Status: 'Pending',
            Outcome: 'Refused',
        };
    }

    if (shipment.CarrierAcceptedAt != null || TERMINAL_SHIPMENT_STATUSES.has(shipment.Status as OrderShipmentStatus)) {
        return {
            Success: false,
            Message: `Shipment ${id} cannot be cancelled in status '${shipment.Status}' (already tendered or terminal).`,
            OrderShipmentID: id,
            Status: shipment.Status,
            Outcome: 'Refused',
        };
    }

    // F-5 (Cycle 4) & F-4 (Cycle 5): Allow operator-confirmed closure of a CancelRequested or ManualReviewRequired
    // shipment with no TrackingNumber once the carrier portal has been verified — NEVER while an active purchase
    // lease (`LeaseUntil > now`) is still in flight!
    if (
        !shipment.TrackingNumber &&
        (shipment.Status === 'CancelRequested' ||
            (shipment.Status === 'LabelFailed' && shipment.LastErrorCode === 'ManualReviewRequired'))
    ) {
        if (options?.ConfirmNoExistingLabel) {
            if (shipment.LeaseUntil && new Date(shipment.LeaseUntil).getTime() > Date.now()) {
                return {
                    Success: false,
                    Message:
                        'Shipment has an active in-flight label purchase lease (LeaseUntil is still in the future); wait until the lease expires before confirming cancellation.',
                    OrderShipmentID: id,
                    Status: shipment.Status,
                    Outcome: 'Refused',
                };
            }
            const noteSuffix = options.OperatorConfirmationNote?.trim()
                ? `: ${options.OperatorConfirmationNote.trim()}`
                : '';
            const auditLine = `[Operator confirmed no active carrier label exists${noteSuffix}]`;
            shipment.Notes = shipment.Notes?.trim() ? `${shipment.Notes.trim()}\n${auditLine}` : auditLine;
            shipment.Status = 'Cancelled';
            shipment.CancelledAt = new Date();
            shipment.CancelReason = reason ?? shipment.CancelReason ?? 'Cancelled after operator verified no active carrier label';
            shipment.LeaseUntil = null;
            shipment.NextAttemptAt = null;
            shipment.LastErrorCode = null;
            shipment.LastError = null;
            if (!(await shipment.Save())) {
                return {
                    Success: false,
                    Message: `Could not persist Cancelled status: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
                    OrderShipmentID: id,
                    Status: shipment.Status,
                    Outcome: 'Refused',
                };
            }
            await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', shipment.CancelReason, provider, user);
            return { Success: true, OrderShipmentID: id, Status: 'Cancelled', Outcome: 'Cancelled' };
        }
        if (shipment.Status === 'CancelRequested') {
            return {
                Success: false,
                Message:
                    'Shipment is CancelRequested without a carrier tracking number. Verify the carrier portal has no active label and re-submit with ConfirmNoExistingLabel: true to close.',
                OrderShipmentID: id,
                Status: shipment.Status,
                Outcome: 'Refused',
            };
        }
    }

    if (shipment.Status === 'Pending' || shipment.Status === 'LabelFailed') {
        // F-4: Never silently cancel a LabelFailed row whose carrier outcome is unknown or under manual review!
        const hasUnknownOutcome =
            shipment.Status === 'LabelFailed' &&
            (shipment.LastErrorCode === 'CarrierOutcomeUnknown' || shipment.LastErrorCode === 'ManualReviewRequired');
        if (hasUnknownOutcome) {
            const rec = await reconcileUnknownLabelOutcome(shipment, provider, user);
            if (rec.Outcome === 'Adopted' && shipment.TrackingNumber) {
                // Label WAS created at the carrier -> fall through to void it via Driver.CancelLabel below!
            } else if (rec.Outcome === 'Blocked') {
                shipment.Status = 'CancelRequested';
                shipment.CancelReason = reason ?? 'Cancel requested with unknown carrier outcome';
                shipment.LastErrorCode = 'ManualReviewRequired';
                shipment.LastError = rec.Reason ?? 'Carrier outcome unknown; verify and void in carrier portal before closing cancel.';
                shipment.LeaseUntil = null;
                shipment.NextAttemptAt = null;
                await shipment.Save();
                const taskID = await RaiseShipmentExceptionTask(shipment, shipment.LastError, provider, user);
                return {
                    Success: false,
                    Message: shipment.LastError,
                    OrderShipmentID: id,
                    Status: shipment.Status,
                    Outcome: 'Refused',
                    ExceptionTaskID: taskID,
                };
            } else {
                // Confirmed not created at carrier -> safe to mark Cancelled
                shipment.Status = 'Cancelled';
                shipment.CancelledAt = new Date();
                shipment.CancelReason = reason ?? 'Cancelled prior to label creation';
                shipment.NextAttemptAt = null;
                shipment.LeaseUntil = null;
                if (!(await shipment.Save())) {
                    return {
                        Success: false,
                        Message: `Could not persist Cancelled status: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
                        OrderShipmentID: id,
                        Status: shipment.Status,
                        Outcome: 'Refused',
                    };
                }
                await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', shipment.CancelReason, provider, user);
                return { Success: true, OrderShipmentID: id, Status: 'Cancelled', Outcome: 'Cancelled' };
            }
        } else {
            shipment.Status = 'Cancelled';
            shipment.CancelledAt = new Date();
            shipment.CancelReason = reason ?? 'Cancelled prior to label creation';
            shipment.NextAttemptAt = null;
            shipment.LeaseUntil = null;
            if (!(await shipment.Save())) {
                return {
                    Success: false,
                    Message: `Could not persist Cancelled status: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
                    OrderShipmentID: id,
                    Status: shipment.Status,
                    Outcome: 'Refused',
                };
            }
            await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', shipment.CancelReason, provider, user);
            return { Success: true, OrderShipmentID: id, Status: 'Cancelled', Outcome: 'Cancelled' };
        }
    }

    // F-25: Label purchase is currently in flight -> mark CancelRequested so CreateShipmentLabels voids immediately on return
    if (shipment.Status === 'LabelRequested') {
        shipment.Status = 'CancelRequested';
        shipment.CancelReason = reason ?? 'Cancelled while label request was in flight';
        if (!(await shipment.Save())) {
            return {
                Success: false,
                Message: `Could not flag in-flight shipment for cancellation: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
                OrderShipmentID: id,
                Status: shipment.Status,
                Outcome: 'Refused',
            };
        }
        return {
            Success: true,
            Message: 'Shipment flagged CancelRequested; carrier label will be voided automatically when the in-flight request completes.',
            OrderShipmentID: id,
            Status: 'CancelRequested',
            Outcome: 'Cancelled',
        };
    }

    // F-4: Set a LeaseUntil while CancelShipment executes its carrier void call so background sweeps cannot race!
    const priorStatus = shipment.Status;
    shipment.Status = 'CancelRequested';
    shipment.CancelReason = reason ?? 'Pre-ship cancellation';
    shipment.LeaseUntil = new Date(Date.now() + LABEL_LEASE_MS);
    if (!(await shipment.Save())) {
        return {
            Success: false,
            Message: `Could not save CancelRequested status: ${shipment.LatestResult?.CompleteMessage ?? 'save failed'}`,
            OrderShipmentID: id,
            Status: priorStatus,
            Outcome: 'Refused',
        };
    }

    try {
        const { Driver } = await ResolveShippingDriver(shipment.ShippingProviderAccountID, provider, user);
        const res = await Driver.CancelLabel({
            TrackingNumber: shipment.TrackingNumber ?? '',
            CarrierShipmentRef: shipment.CarrierShipmentRef,
            IdempotencyKey: `void:${shipment.ID}:${Date.now()}`,
        });

        if (res.Success && (res.Outcome === 'Voided' || res.Outcome === 'AlreadyVoided')) {
            shipment.Status = 'Cancelled';
            shipment.CancelledAt = new Date();
            shipment.LeaseUntil = null;
            if (!(await shipment.Save())) {
                throw new Error(`Carrier voided label, but saving Cancelled status failed: ${shipment.LatestResult?.CompleteMessage}`);
            }
            await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', res.Reason ?? 'Carrier label voided', provider, user);
            return {
                Success: true,
                OrderShipmentID: id,
                Status: 'Cancelled',
                Outcome: res.Outcome,
            };
        }

        if (res.Outcome === 'AlreadyTendered') {
            shipment.Status = priorStatus;
            shipment.LeaseUntil = null;
            shipment.LastErrorCode = 'AlreadyTendered';
            shipment.LastError = SanitizeShippingError(res.Reason ?? 'Package already tendered to carrier; recall or RTS required.');
            await shipment.Save();

            const taskID = await RaiseShipmentExceptionTask(
                shipment,
                `Cancel requested for tracking ${shipment.TrackingNumber ?? shipment.ID}, but carrier reported AlreadyTendered. Intercept / return-to-sender required.`,
                provider,
                user,
            );
            return {
                Success: false,
                Message: shipment.LastError ?? 'Package already tendered to carrier.',
                OrderShipmentID: id,
                Status: shipment.Status,
                Outcome: 'AlreadyTendered',
                ExceptionTaskID: taskID,
            };
        }

        shipment.Status = priorStatus;
        shipment.LeaseUntil = null;
        shipment.LastError = SanitizeShippingError(res.Reason ?? 'Carrier refused void.');
        await shipment.Save();
        return {
            Success: false,
            Message: shipment.LastError ?? 'Carrier refused void.',
            OrderShipmentID: id,
            Status: shipment.Status,
            Outcome: 'Refused',
        };
    } catch (err) {
        shipment.Status = priorStatus;
        shipment.LeaseUntil = null;
        shipment.LastError = SanitizeShippingError(err);
        await shipment.Save();
        return {
            Success: false,
            Message: shipment.LastError,
            OrderShipmentID: id,
            Status: shipment.Status,
            Outcome: 'Refused',
        };
    }
}

/**
 * Called when a confirmed Cancellation order reverses lines on an origin order (v1 A-3.3).
 * F-25 & F-9: Includes `LabelRequested` rows so in-flight label requests are marked `CancelRequested`,
 * and checks `RunView.Success` on every read.
 */
export async function CancelOrderShipments(
    orderHeaderID: string,
    cancelledLineIDs: readonly string[] | null,
    reason: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersCancelShipmentOutput[]> {
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const shipsRes = await rv.RunView<ShipmentRowLite>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `OrderHeaderID = '${orderID}' AND CarrierAcceptedAt IS NULL AND Status IN ('Pending', 'LabelRequested', 'LabelFailed', 'LabelCreated')`,
            Fields: ['ID', 'OrderHeaderID', 'ShippingProviderAccountID', 'Status', 'CarrierAcceptedAt', 'TrackingNumber', 'PackageSequence'],
            ResultType: 'simple',
        },
        user,
    );
    if (!shipsRes.Success) {
        throw new Error(`CancelOrderShipments failed to load shipments for order '${orderID}': ${shipsRes.ErrorMessage ?? 'query failed'}`);
    }
    let targets = shipsRes.Results ?? [];
    if (targets.length === 0) return [];

    if (cancelledLineIDs && cancelledLineIDs.length > 0) {
        const lineSet = new Set(cancelledLineIDs.map((id) => id.toLowerCase()));
        const shipIDs = targets.map((s) => `'${RequireUUID(s.ID, 'OrderShipmentID')}'`).join(',');
        const slRes = await rv.RunView<{ OrderShipmentID: string; OrderLineID: string }>(
            {
                EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                ExtraFilter: `OrderShipmentID IN (${shipIDs})`,
                Fields: ['OrderShipmentID', 'OrderLineID'],
                ResultType: 'simple',
            },
            user,
        );
        if (!slRes.Success) {
            throw new Error(`CancelOrderShipments failed to load shipment lines for order '${orderID}': ${slRes.ErrorMessage ?? 'query failed'}`);
        }
        const affectedShips = new Set(
            (slRes.Results ?? [])
                .filter((sl) => lineSet.has(sl.OrderLineID.toLowerCase()))
                .map((sl) => sl.OrderShipmentID.toLowerCase()),
        );
        targets = targets.filter((t) => affectedShips.has(t.ID.toLowerCase()));
    }

    const results: OrdersCancelShipmentOutput[] = [];
    for (const s of targets) {
        results.push(await CancelShipment(s.ID, reason, provider, user));
    }
    return results;
}

/**
 * `Orders.RetryShipmentLabels` (F-1, F-4 & F-20):
 * - Automatic sweeps exclude `LastErrorCode = 'ManualReviewRequired'` so rows awaiting human
 *   carrier-portal verification NEVER starve the sweep or get repeatedly retried.
 * - Explicit operator retries ALSO refuse `ManualReviewRequired` rows unless `ConfirmNoExistingLabel`
 *   is explicitly true (and record the operator attestation before retrying or closing a cancel).
 * - For `CancelRequested` rows with a known `TrackingNumber`, voids directly via `Driver.CancelLabel`
 *   instead of running `LookupByReference`.
 */
export async function RetryShipmentLabels(
    input: OrdersRetryShipmentLabelsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersRetryShipmentLabelsOutput> {
    const preview = Boolean(input.Preview);
    const maxCount = input.MaxCount != null ? Math.max(1, Number(input.MaxCount)) : 50;
    const nowDate = new Date();
    const nowIso = nowDate.toISOString();
    const explicitIDs = Boolean(input.OrderShipmentIDs?.length);

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const filter = explicitIDs
        ? `ID IN (${input.OrderShipmentIDs!.map((id) => `'${RequireUUID(id, 'OrderShipmentID')}'`).join(',')}) AND Status IN ('LabelFailed', 'LabelRequested', 'CancelRequested')`
        : `(Status = 'LabelFailed' AND NextAttemptAt IS NOT NULL AND NextAttemptAt <= '${EscapeSQLString(nowIso)}' AND (LastErrorCode IS NULL OR LastErrorCode <> 'ManualReviewRequired')) OR (Status IN ('LabelRequested', 'CancelRequested') AND (LeaseUntil IS NULL OR LeaseUntil < '${EscapeSQLString(nowIso)}') AND (LastErrorCode IS NULL OR LastErrorCode <> 'ManualReviewRequired'))`;

    const dueRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: filter,
            MaxRows: maxCount,
            ResultType: 'entity_object',
        },
        user,
    );
    const rawDue = dueRes.Results ?? [];
    // F-3 & F-4: Strictly skip rows with an unexpired lease, and skip ManualReviewRequired in sweeps!
    const due = rawDue.filter((s) => {
        if (!explicitIDs && s.LastErrorCode === 'ManualReviewRequired') {
            return false;
        }
        if (s.Status === 'LabelRequested' || s.Status === 'CancelRequested') {
            if (s.LeaseUntil && new Date(s.LeaseUntil).getTime() > nowDate.getTime()) {
                return false;
            }
        }
        return true;
    });
    if (preview) {
        return {
            Success: true,
            Preview: true,
            Attempted: due.length,
            Succeeded: 0,
            Adopted: 0,
            Failed: 0,
            Throttled: 0,
        };
    }

    let adopted = 0;
    let heldForManualReview = 0;
    let cancelledFromSweep = 0;
    const toRetryIDs: string[] = [];

    for (const s of due) {
        // F-1 & F-4: Block ManualReviewRequired unless operator explicitly confirms ConfirmNoExistingLabel=true!
        if (s.LastErrorCode === 'ManualReviewRequired') {
            if (!input.ConfirmNoExistingLabel) {
                heldForManualReview++;
                continue;
            }
            if (s.Status === 'CancelRequested') {
                const note = `[OperatorConfirmedCancelNoLabel user=${user.ID} at=${new Date().toISOString()}${input.OperatorConfirmationNote ? ` note=${input.OperatorConfirmationNote}` : ''}]`;
                s.Notes = s.Notes ? `${s.Notes}\n${note}` : note;
                s.Status = 'Cancelled';
                s.CancelledAt = new Date();
                s.LeaseUntil = null;
                s.NextAttemptAt = null;
                s.LastErrorCode = null;
                s.LastError = null;
                await s.Save();
                await recordSystemShipmentEvent(s, 'Cancelled', 'System', 'Operator confirmed no label exists; cancel finalized', provider, user);
                cancelledFromSweep++;
                continue;
            }
            // For LabelFailed + ConfirmNoExistingLabel=true, pass straight to CreateShipmentLabels which records attestation & buys
            toRetryIDs.push(s.ID);
            continue;
        }

        // F-4 & F-9: Reconcile expired CancelRequested rows
        if (s.Status === 'CancelRequested') {
            try {
                const { Driver, Account } = await ResolveShippingDriver(s.ShippingProviderAccountID, provider, user);
                // F-4: If TrackingNumber is ALREADY populated on the row, void it DIRECTLY (never skip via LookupByReference)!
                let trackingToVoid = s.TrackingNumber ?? null;
                let refToVoid = s.CarrierShipmentRef ?? null;

                if (!trackingToVoid) {
                    if (!Driver.Capabilities.SupportsReferenceLookup) {
                        const reason = `Shipment was CancelRequested while a ${Account.ProviderCode} label call was in flight and ${Account.ProviderCode} lacks reference lookup. Verify and void manually in carrier portal.`;
                        s.LastErrorCode = 'ManualReviewRequired';
                        s.LastError = reason;
                        s.NextAttemptAt = null;
                        await s.Save();
                        await RaiseShipmentExceptionTask(s, reason, provider, user);
                        heldForManualReview++;
                        continue;
                    }
                    const found = await Driver.LookupByReference(s.IdempotencyKey);
                    if (found.Found && found.TrackingNumber) {
                        trackingToVoid = found.TrackingNumber;
                        refToVoid = found.CarrierShipmentRef ?? found.TrackingNumber;
                    }
                }

                if (trackingToVoid) {
                    const voidRes = await Driver.CancelLabel({
                        TrackingNumber: trackingToVoid,
                        CarrierShipmentRef: refToVoid,
                        IdempotencyKey: `void-sweep:${s.ID}:${Date.now()}`,
                    });
                    s.TrackingNumber = trackingToVoid;
                    s.CarrierShipmentRef = refToVoid ?? trackingToVoid;
                    if (voidRes.Success && (voidRes.Outcome === 'Voided' || voidRes.Outcome === 'AlreadyVoided')) {
                        s.Status = 'Cancelled';
                        s.CancelledAt = new Date();
                        s.LeaseUntil = null;
                        s.NextAttemptAt = null;
                        s.LastErrorCode = null;
                        s.LastError = null;
                        await s.Save();
                        await recordSystemShipmentEvent(s, 'Cancelled', 'System', 'Voided carrier label during cancel sweep', provider, user);
                        cancelledFromSweep++;
                    } else {
                        s.Status = 'LabelCreated';
                        s.LeaseUntil = null;
                        s.LastErrorCode = voidRes.Outcome === 'AlreadyTendered' ? 'AlreadyTendered' : 'CarrierRefused';
                        s.LastError = SanitizeShippingError(voidRes.Reason ?? 'Could not void label during cancel sweep');
                        await s.Save();
                        await RaiseShipmentExceptionTask(
                            s,
                            `CancelRequested sweep found label ${trackingToVoid} at ${Account.ProviderCode}, but void failed: ${s.LastError}`,
                            provider,
                            user,
                        );
                        heldForManualReview++;
                    }
                    continue;
                }

                // Confirmed no label was purchased -> finalize Cancelled cleanly!
                s.Status = 'Cancelled';
                s.CancelledAt = new Date();
                s.LeaseUntil = null;
                s.NextAttemptAt = null;
                s.LastErrorCode = null;
                s.LastError = null;
                await s.Save();
                await recordSystemShipmentEvent(s, 'Cancelled', 'System', 'Confirmed no carrier label created during cancel sweep', provider, user);
                cancelledFromSweep++;
            } catch (err) {
                LogError(`[Shipping] CancelRequested sweep reconciliation failed for ${s.ID}: ${SanitizeShippingError(err)}`);
                heldForManualReview++;
            }
            continue;
        }

        const needsOrphanCheck =
            s.Status === 'LabelRequested' || s.LastErrorCode === 'CarrierOutcomeUnknown';

        if (needsOrphanCheck) {
            const rec = await reconcileUnknownLabelOutcome(s, provider, user);
            if (rec.Outcome === 'Adopted') {
                adopted++;
                continue;
            }
            if (rec.Outcome === 'Blocked') {
                heldForManualReview++;
                continue;
            }
        }
        toRetryIDs.push(s.ID);
    }

    const batch = toRetryIDs.length
        ? await CreateShipmentLabels(
              {
                  OrderShipmentIDs: toRetryIDs,
                  Preview: false,
                  ConfirmNoExistingLabel: input.ConfirmNoExistingLabel,
                  OperatorConfirmationNote: input.OperatorConfirmationNote,
              },
              provider,
              user,
          )
        : { Created: [], Failed: [], Throttled: [] };

    return {
        Success: batch.Failed.length === 0 && heldForManualReview === 0,
        Preview: false,
        Attempted: due.length,
        Succeeded: batch.Created.length + cancelledFromSweep,
        Adopted: adopted,
        Failed: batch.Failed.length + heldForManualReview,
        Throttled: batch.Throttled.length,
    };
}

/**
 * `Orders.RecordShipmentEvent`: records a manual milestone on a Manual shipment.
 * F-23: Refuses unparseable `EventAt` timestamps instead of silently substituting now.
 */
export async function RecordManualShipmentEvent(
    input: OrdersRecordShipmentEventInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersRecordShipmentEventOutput> {
    const id = RequireUUID(input.OrderShipmentID, 'OrderShipmentID');
    const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
    if (!(await shipment.Load(id))) {
        return { Success: false, Message: `OrderShipment ${id} was not found.`, FulfilledOrderLineIDs: [] };
    }

    const { Driver, Account } = await ResolveShippingDriver(shipment.ShippingProviderAccountID, provider, user);
    if (Account.ProviderCode !== 'Manual') {
        return {
            Success: false,
            Message: `Orders.RecordShipmentEvent is only allowed on Manual shipments (account carrier is '${Account.ProviderCode}').`,
            FulfilledOrderLineIDs: [],
        };
    }

    let eventAt: Date;
    if (input.EventAt != null && String(input.EventAt).trim() !== '') {
        const parsed = ParseCarrierEventTimestamp(input.EventAt);
        if (!parsed) {
            return { Success: false, Message: `Invalid EventAt timestamp '${input.EventAt}'.`, FulfilledOrderLineIDs: [] };
        }
        eventAt = parsed;
    } else {
        eventAt = new Date(Date.now());
    }

    const ev: CarrierTrackingEvent = {
        CarrierEventKey: DeterministicEventKey([shipment.ID, input.EventCode, eventAt.toISOString(), input.Description ?? '']),
        CarrierEventCode: input.EventCode,
        Description: input.Description ?? undefined,
        EventAt: eventAt,
        City: input.LocationCity ?? undefined,
        StateProvince: input.LocationStateProvince ?? undefined,
        PostalCode: input.LocationPostalCode ?? undefined,
        Country: input.LocationCountry ?? undefined,
        SignedBy: input.SignedBy ?? undefined,
        Raw: { Manual: true, ...input },
    };

    const res = await IngestCarrierEvents(shipment, [ev], 'Manual', Driver, provider, user);
    return {
        Success: true,
        NewStatus: shipment.Status,
        FulfilledOrderLineIDs: res.FulfilledOrderLineIDs,
    };
}

/**
 * `Orders.PollShipmentTracking`: polls open shipments ordered by oldest `LastTrackedAt`.
 */
export async function PollShipmentTracking(
    input: OrdersPollShipmentTrackingInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersPollShipmentTrackingOutput> {
    const preview = Boolean(input.Preview);
    const maxCount = input.MaxCount != null ? Math.max(1, Number(input.MaxCount)) : 100;
    const filters = [`Status IN ('LabelCreated', 'InTransit', 'OutForDelivery', 'Exception') AND TrackingNumber IS NOT NULL`];
    if (input.ShippingProviderAccountID) {
        filters.push(`ShippingProviderAccountID = '${RequireUUID(input.ShippingProviderAccountID, 'ShippingProviderAccountID')}'`);
    }
    if (input.OrderShipmentIDs?.length) {
        filters.push(`ID IN (${input.OrderShipmentIDs.map((id) => `'${RequireUUID(id, 'OrderShipmentID')}'`).join(',')})`);
    }

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const openRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: filters.join(' AND '),
            OrderBy: 'LastTrackedAt ASC',
            MaxRows: maxCount,
            ResultType: 'entity_object',
        },
        user,
    );
    const openShipments = openRes.Results ?? [];
    if (preview) {
        return {
            Success: true,
            Preview: true,
            Polled: openShipments.length,
            EventsRecorded: 0,
            StatusChanges: 0,
            Errors: [],
        };
    }

    let polled = 0;
    let eventsRecorded = 0;
    let statusChanges = 0;
    const errors: Array<{ OrderShipmentID: string; Error: string }> = [];

    for (const shipment of openShipments) {
        try {
            const { Driver } = await ResolveShippingDriver(shipment.ShippingProviderAccountID, provider, user);
            if (!Driver.Capabilities.Tracks || !shipment.TrackingNumber) continue;

            const trackRes = await Driver.GetTracking(shipment.TrackingNumber);
            shipment.LastTrackedAt = new Date();
            if (trackRes.EstimatedDeliveryAt) shipment.EstimatedDeliveryAt = trackRes.EstimatedDeliveryAt;
            await shipment.Save();
            polled++;

            if (trackRes.Success && trackRes.Events.length > 0) {
                const ing = await IngestCarrierEvents(shipment, trackRes.Events, 'Poll', Driver, provider, user);
                eventsRecorded += ing.EventsRecorded;
                if (ing.StatusChanged) statusChanges++;
            }
        } catch (err) {
            errors.push({ OrderShipmentID: shipment.ID, Error: SanitizeShippingError(err) });
        }
    }

    return {
        Success: errors.length === 0,
        Preview: false,
        Polled: polled,
        EventsRecorded: eventsRecorded,
        StatusChanges: statusChanges,
        Errors: errors,
    };
}

/**
 * `Orders.GetShipmentDocuments` (F-2):
 * - Returns REAL stored carrier ZPL (decoded from `LabelFileID`) rather than a fabricated stub.
 * - Renders packing slips through the shipped `'Orders: Standard Packing Slip'` template with
 *   HTML-escaped address fields and actual `OrderShipmentLine` + `OrderLine` + `Product` rows.
 * - Persists packing slip HTML into `MJ: Files` (`PackingSlipFileID`) and persists a real combined
 *   merged HTML packet (`MergedFileID`) when packing slips are included; never aliases `MergedFileID`
 *   to the first shipment's `LabelFileID`.
 */
export async function GetShipmentDocuments(
    input: OrdersGetShipmentDocumentsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersGetShipmentDocumentsOutput> {
    const ids = [...new Set((input.OrderShipmentIDs ?? []).map((id) => RequireUUID(id, 'OrderShipmentID')))];
    if (ids.length === 0) return { Success: true, Documents: [] };

    await LoadOrdersEngine(provider, user);
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const shipsRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `ID IN (${ids.map((id) => `'${id}'`).join(',')})`,
            ResultType: 'entity_object',
        },
        user,
    );
    if (!shipsRes.Success) {
        return { Success: false, Message: `Could not load shipments: ${shipsRes.ErrorMessage}`, Documents: [] };
    }
    const shipments = shipsRes.Results ?? [];
    if (shipments.length === 0) return { Success: true, Documents: [] };

    const includeSlips = input.IncludePackingSlips !== false;
    const shipIDsQuoted = shipments.map((s) => `'${RequireUUID(s.ID, 'OrderShipmentID')}'`).join(',');
    const orderIDs = [...new Set(shipments.map((s) => s.OrderHeaderID))];
    const orderIDsQuoted = orderIDs.map((id) => `'${RequireUUID(id, 'OrderHeaderID')}'`).join(',');

    // Batch-load OrderHeaders, OrderShipmentLines, and OrderLines (Rule 3)
    const [ordersRes, shipLinesRes, orderLinesRes, allOrderShipsRes] = await RunViewsBatch(
        provider as unknown as IRunViewProvider,
        [
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID IN (${orderIDsQuoted})`,
                Fields: ['ID', 'OrderNumber', 'GiftMessage', 'GiftCardSignature'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                ExtraFilter: `OrderShipmentID IN (${shipIDsQuoted})`,
                Fields: ['OrderShipmentID', 'OrderLineID', 'Quantity'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID IN (${orderIDsQuoted})`,
                Fields: ['ID', 'OrderHeaderID', 'LineNumber', 'ProductID', 'GiftMessage', 'GiftCardSignature'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
            {
                EntityName: ORDER_SHIPMENT_ENTITY,
                ExtraFilter: `OrderHeaderID IN (${orderIDsQuoted}) AND Status <> 'Cancelled'`,
                Fields: ['ID', 'OrderHeaderID', 'PackageSequence'],
                IgnoreMaxRows: true,
                ResultType: 'simple',
            },
        ],
        user,
    );

    const orderByID = new Map(
        (
            (ordersRes?.Results ?? []) as Array<{
                ID: string;
                OrderNumber: string;
                GiftMessage?: string | null;
                GiftCardSignature?: string | null;
            }>
        ).map((o) => [o.ID.toLowerCase(), o]),
    );
    const orderNumByID = new Map(
        Array.from(orderByID.entries()).map(([k, o]) => [k, o.OrderNumber]),
    );
    const orderLineByID = new Map(
        (
            (orderLinesRes?.Results ?? []) as Array<{
                ID: string;
                LineNumber: number;
                ProductID: string;
                GiftMessage?: string | null;
                GiftCardSignature?: string | null;
            }>
        ).map((l) => [l.ID.toLowerCase(), l]),
    );
    const shipLinesByShipID = new Map<string, Array<{ OrderLineID: string; Quantity: number }>>();
    for (const sl of (shipLinesRes?.Results ?? []) as Array<{ OrderShipmentID: string; OrderLineID: string; Quantity: number }>) {
        const k = sl.OrderShipmentID.toLowerCase();
        const arr = shipLinesByShipID.get(k) ?? [];
        arr.push(sl);
        shipLinesByShipID.set(k, arr);
    }

    // F-10: Count ALL non-cancelled shipments on each order for accurate "Package X of Y"
    const packageCountByOrder = new Map<string, number>();
    const allNonCancelled = (allOrderShipsRes?.Success ? allOrderShipsRes.Results ?? [] : []) as Array<{
        ID: string;
        OrderHeaderID: string;
        PackageSequence: number;
    }>;
    for (const s of allNonCancelled.length > 0 ? allNonCancelled : shipments) {
        const k = s.OrderHeaderID.toLowerCase();
        packageCountByOrder.set(k, (packageCountByOrder.get(k) ?? 0) + 1);
    }

    const templateText = includeSlips ? await loadPackingSlipTemplateText(provider, user) : '';
    const docs: OrdersGetShipmentDocumentsOutput['Documents'] = [];
    const failures: Array<{ OrderShipmentID?: string | null; Error: string }> = [];
    const mergedHtmlParts: string[] = [];

    for (const s of shipments) {
        const format = (s.LabelFormat as ShippingLabelFormat | null) ?? 'PDF';
        const mimeInfo = MIME_BY_FORMAT[format] ?? MIME_BY_FORMAT.PDF;
        const snap = ParseAddressSnapshot(s.ShipToAddressSnapshot);
        const rawSnapObj = (() => {
            try {
                return JSON.parse(s.ShipToAddressSnapshot) as { RecipientName?: string | null };
            } catch {
                return {};
            }
        })();

        // F-2 & F-10: Read REAL stored label bytes for PDF, PNG, and ZPL; report missing/unreadable labels explicitly!
        let rawZpl: string | null = null;
        let labelContentBase64: string | null = null;
        let labelContentType: string | null = null;
        if (s.LabelFileID) {
            try {
                const b64 = await activeFileStorage.readBase64(s.LabelFileID, provider, user);
                if (!b64) {
                    failures.push({
                        OrderShipmentID: s.ID,
                        Error: `Stored label file '${s.LabelFileID}' could not be read from MJ File Storage.`,
                    });
                } else {
                    labelContentBase64 = b64;
                    labelContentType = mimeInfo.mime;
                    if (format === 'ZPL') rawZpl = decodeBase64Utf8(b64);
                }
            } catch (err) {
                failures.push({
                    OrderShipmentID: s.ID,
                    Error: `Error reading label file '${s.LabelFileID}': ${SanitizeShippingError(err)}`,
                });
            }
        } else if (!s.LabelURL) {
            // F-3: Manual shipments never have carrier-generated label files by design; only report missing
            // label as a failure for non-Manual carrier shipments!
            const acct = OrdersEngine.Instance.ShippingProviderAccountByID(s.ShippingProviderAccountID);
            const prov = acct ? OrdersEngine.Instance.ShippingProviderByID(acct.ShippingProviderID) : undefined;
            const isManualShipment =
                (s.CarrierCode ?? '').toLowerCase() === 'manual' ||
                (prov?.Code ?? '').toLowerCase() === 'manual';
            if (!isManualShipment) {
                failures.push({
                    OrderShipmentID: s.ID,
                    Error: `Shipment '${s.ID}' (tracking ${s.TrackingNumber ?? 'none'}) has no stored label file or label URL. Reprint from the carrier portal if adopted by reference.`,
                });
            }
        }

        // Embed label representation in the merged packet alongside the packing slip (F-10)
        if (labelContentBase64 && format === 'PNG') {
            mergedHtmlParts.push(
                `<section class="shipping-label-page" style="page-break-after:always;"><img alt="Shipping Label" src="data:image/png;base64,${labelContentBase64}" style="max-width:100%;" /></section>`,
            );
        } else if (labelContentBase64 && format === 'PDF') {
            mergedHtmlParts.push(
                `<section class="shipping-label-page" style="page-break-after:always;"><embed type="application/pdf" src="data:application/pdf;base64,${labelContentBase64}" style="width:100%;height:11in;" /></section>`,
            );
        } else if (rawZpl) {
            mergedHtmlParts.push(
                `<section class="shipping-label-page" style="page-break-after:always;"><pre>${escapeHtml(rawZpl)}</pre></section>`,
            );
        }

        let slipHtml: string | null = null;
        if (includeSlips) {
            const orderHeader = orderByID.get(s.OrderHeaderID.toLowerCase());
            const boxLines = (shipLinesByShipID.get(s.ID.toLowerCase()) ?? [])
                .map((sl): PackingSlipLineView => {
                    const ol = orderLineByID.get(sl.OrderLineID.toLowerCase());
                    const prod = ol?.ProductID ? OrdersEngine.Instance.ProductByID(ol.ProductID) : undefined;
                    const effectiveGift = ResolveEffectiveGiftNote(ol, orderHeader);
                    return {
                        LineNumber: ol?.LineNumber ?? 0,
                        SKU: prod?.SKU ?? '',
                        ProductName: prod?.Name ?? ol?.ProductID ?? sl.OrderLineID,
                        Quantity: Number(sl.Quantity ?? 0),
                        GiftMessage: effectiveGift.GiftMessage,
                        GiftCardSignature: effectiveGift.GiftCardSignature,
                        HasGiftNote: effectiveGift.HasGiftNote,
                        HasLineGiftOverride: effectiveGift.IsMessageFromLine || effectiveGift.IsSignatureFromLine,
                    };
                })
                .sort((a, b) => a.LineNumber - b.LineNumber);

            const addrText = [
                snap?.Line1,
                snap?.Line2,
                [snap?.City, snap?.StateProvince, snap?.PostalCode].filter(Boolean).join(', '),
                snap?.Country,
            ]
                .filter((part): part is string => Boolean(part && part.trim()))
                .join(', ');

            const totalPkgs = Math.max(packageCountByOrder.get(s.OrderHeaderID.toLowerCase()) ?? 1, Number(s.PackageSequence ?? 1));
            slipHtml = RenderPackingSlipTemplate(templateText, {
                OrderNumber: orderHeader?.OrderNumber ?? s.OrderHeaderID,
                PackageSequence: Number(s.PackageSequence ?? 1),
                PackageCount: totalPkgs,
                CarrierName: s.CarrierCode ?? 'Carrier',
                TrackingNumber: s.TrackingNumber ?? 'Pending',
                ShipToName: rawSnapObj.RecipientName ?? 'Recipient',
                ShipToAddressText: addrText,
                GiftMessage: NormalizeGiftText(orderHeader?.GiftMessage),
                GiftCardSignature: NormalizeGiftText(orderHeader?.GiftCardSignature),
                Lines: boxLines,
            });
            mergedHtmlParts.push(`<section class="packing-slip-page" style="page-break-after:always;">${slipHtml}</section>`);

            // Persist packing slip HTML to MJ: Files if not yet stored
            if (!s.PackingSlipFileID) {
                try {
                    const storedSlip = await activeFileStorage.storeBase64({
                        FileName: `packing-slip-${orderNumByID.get(s.OrderHeaderID.toLowerCase()) ?? s.OrderHeaderID}-box${s.PackageSequence}.html`,
                        ContentType: 'text/html',
                        Base64Content: encodeUtf8Base64(slipHtml),
                        Description: `Packing slip for OrderShipment ${s.ID}`,
                        Provider: provider,
                        User: user,
                    });
                    s.PackingSlipFileID = storedSlip.FileID;
                    await s.Save();
                } catch (err) {
                    const msg = SanitizeShippingError(err);
                    LogError(`[Shipping] Could not persist packing slip MJ: Files row for ${s.ID}: ${msg}`);
                    failures.push({ OrderShipmentID: s.ID, Error: `Could not persist packing slip: ${msg}` });
                }
            }
        }

        docs.push({
            OrderShipmentID: s.ID,
            Format: format,
            LabelFileID: s.LabelFileID ?? null,
            LabelURL: s.LabelURL ?? null,
            LabelContentBase64: labelContentBase64,
            LabelContentType: labelContentType,
            PackingSlipFileID: s.PackingSlipFileID ?? null,
            RawZPL: rawZpl,
            PackingSlipHTML: slipHtml,
        });
    }

    // Store combined labels + packing slips HTML packet; report storage failures instead of swallowing!
    let mergedFileID: string | null = null;
    if (mergedHtmlParts.length > 0) {
        try {
            const combined = `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8" /><title>Merged Shipment Packet</title></head><body>${mergedHtmlParts.join('\n')}</body></html>`;
            const storedMerged = await activeFileStorage.storeBase64({
                FileName: `shipment-packet-${Date.now()}.html`,
                ContentType: 'text/html',
                Base64Content: encodeUtf8Base64(combined),
                Description: `Merged labels and packing slips packet for ${docs.length} shipment(s)`,
                Provider: provider,
                User: user,
            });
            mergedFileID = storedMerged.FileID;
        } catch (err) {
            const msg = SanitizeShippingError(err);
            LogError(`[Shipping] Could not persist merged shipment packet: ${msg}`);
            failures.push({ OrderShipmentID: null, Error: `Could not store merged shipment packet: ${msg}` });
        }
    }

    return {
        Success: failures.length === 0,
        Message: failures.length > 0 ? failures.map((f) => f.Error).join('; ') : undefined,
        MergedFileID: mergedFileID,
        Documents: docs,
        Failures: failures.length > 0 ? failures : undefined,
    };
}

/**
 * Creates (or updates links on) an `ORDERS_SHIPMENT_EXCEPTION` Task linked to both the
 * `OrderShipment` and its `OrderHeader` via `Task Links` (v2 §6).
 * Gracefully returns `null` on hosts where bizapps-tasks is not installed.
 */
export async function RaiseShipmentExceptionTask(
    shipment: Pick<mjBizAppsOrdersOrderShipmentEntity, 'ID' | 'OrderHeaderID' | 'TrackingNumber' | 'PackageSequence'>,
    description: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    if (!provider.EntityByName(TASK_LINK_ENTITY) || !provider.EntityByName(TASK_ENTITY)) {
        return null;
    }

    const shipmentEntity = provider.EntityByName(ORDER_SHIPMENT_ENTITY);
    const orderEntity = provider.EntityByName(ORDER_HEADER_ENTITY);
    if (!shipmentEntity || !orderEntity) return null;

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const typeRes = await rv.RunView<{ ID: string }>(
        {
            EntityName: TASK_TYPE_ENTITY,
            ExtraFilter: `Code = '${SHIPMENT_EXCEPTION_TASK_TYPE_CODE}'`,
            Fields: ['ID'],
            MaxRows: 1,
            ResultType: 'simple',
        },
        user,
    );
    const typeID = typeRes.Results?.[0]?.ID;
    if (!typeID) return null;

    const ctx: ApprovalTaskContext = { Provider: provider, User: user };

    const existingLinks = await rv.RunView<{ TaskID: string }>(
        {
            EntityName: TASK_LINK_ENTITY,
            ExtraFilter: `EntityID = '${RequireUUID(shipmentEntity.ID, 'EntityID')}' AND RecordID = '${RequireUUID(shipment.ID, 'RecordID')}'`,
            Fields: ['TaskID'],
            ResultType: 'simple',
        },
        user,
    );
    const candidateTaskIDs = [...new Set((existingLinks.Results ?? []).map((l) => l.TaskID))];
    if (candidateTaskIDs.length > 0) {
        const quoted = candidateTaskIDs.map((id) => `'${RequireUUID(id, 'TaskID')}'`).join(',');
        const openTasks = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASK_ENTITY,
                ExtraFilter: `ID IN (${quoted}) AND TypeID = '${RequireUUID(typeID, 'TypeID')}' AND Status NOT IN ('Complete', 'Cancelled')`,
                Fields: ['ID'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        const existingID = openTasks.Results?.[0]?.ID;
        if (existingID) {
            await EnsureTaskLink(existingID, orderEntity.ID, shipment.OrderHeaderID, ctx);
            return existingID;
        }
    }

    const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, user);
    task.NewRecord();
    task.TypeID = typeID;
    task.Name = `Shipment exception: Box #${shipment.PackageSequence} (${shipment.TrackingNumber ?? shipment.ID.slice(0, 8)})`;
    task.Description = description;
    task.Priority = 'High';
    task.Status = 'Open';
    if (!(await task.Save())) return null;

    await CreateTaskLink(task.ID, shipmentEntity.ID, shipment.ID, 'Shipment with exception', ctx);
    await CreateTaskLink(task.ID, orderEntity.ID, shipment.OrderHeaderID, 'Order for shipment exception', ctx);
    return task.ID;
}
