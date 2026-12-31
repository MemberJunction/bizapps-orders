/**
 * @fileoverview ShipmentService — owns all shipping state transitions, label creation with
 * weekly batch throttle, deduplicated tracking event ingestion, carrier-pickup -> FulfillOrderLines
 * bridge (ZERO accounting journal entries per D15), pre-ship cancel/void, and linked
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
    type EntitySaveOptions,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { EscapeSQLString } from '@memberjunction/global';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    BuildAddressSnapshot,
    LoadOrdersEngine,
    OrdersEngine,
    ParseAddressSnapshot,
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
    BuildTrackingUrl,
    ComputeWeeklyRemaining,
    DeterministicEventKey,
    LinesNowFulfilled,
    NextShipmentStatus,
    ParseCarrierEventTimestamp,
    SanitizeShippingError,
    ShippingAccountSelector,
    StartOfISOWeekUTC,
    TERMINAL_SHIPMENT_STATUSES,
    type OrderShipmentStatus,
} from './ShippingBehavior.js';
import {
    ORDER_SHIPMENT_ENTITY,
    ORDER_SHIPMENT_LINE_ENTITY,
} from './ShippingEntityServers.js';
import { ResolveShippingDriver, ShippingProviderNotConfiguredError } from './ShippingProviderResolver.js';
import { RequireUUID } from './sql-guards.js';

const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const ORDER_SHIPMENT_EVENT_ENTITY = 'MJ_BizApps_Orders: Order Shipment Events';
const ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';
const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';

export const SHIPMENT_EXCEPTION_TASK_TYPE_CODE = 'ORDERS_SHIPMENT_EXCEPTION';
const LABEL_LEASE_MS = 5 * 60 * 1000;
const REPEATED_FAILURE_TASK_THRESHOLD = 3;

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

    // Group lines by distinct ship-to address (line override wins over header address)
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

    // Load any line-override addresses in one read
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
        const snapshotJson = JSON.stringify({
            ...baseSnap,
            RecipientName:
                (order as unknown as { ShipToPerson?: string | null; ShipToOrganization?: string | null; BillToPerson?: string | null; BillToOrganization?: string | null }).ShipToPerson ??
                (order as unknown as { ShipToOrganization?: string | null }).ShipToOrganization ??
                (order as unknown as { BillToPerson?: string | null }).BillToPerson ??
                (order as unknown as { BillToOrganization?: string | null }).BillToOrganization ??
                'Recipient',
        });

        const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
        shipment.NewRecord();
        shipment.OrderHeaderID = order.ID;
        shipment.ShippingProviderAccountID = account.ID;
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
 * `Orders.PlanShipments` implementation: creates or edits Pending boxes for a Confirmed order.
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
    const [orderRes, existingShipsRes] = await RunViewsBatch(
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
                EntityName: ORDER_SHIPMENT_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'PackageSequence', 'Status'],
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

    const existingShips = (existingShipsRes?.Success ? existingShipsRes.Results ?? [] : []) as Array<{
        ID: string;
        PackageSequence: number;
        Status: string;
    }>;
    let nextSeq = existingShips.reduce((max, s) => Math.max(max, Number(s.PackageSequence ?? 0)), 0) + 1;

    const providersByID = new Map(
        OrdersEngine.Instance.ShippingProviders.map((p) => [p.ID.toLowerCase(), { ID: p.ID, Code: p.Code, IsActive: Boolean(p.IsActive) }]),
    );

    const planned: OrdersPlanShipmentsOutput['Shipments'] = [];

    for (const box of input.Boxes) {
        if (!box.Lines?.length) {
            return { Success: false, Message: 'Each planned box must contain at least one OrderLine.', Shipments: [] };
        }
        let accountID = box.ShippingProviderAccountID ? RequireUUID(box.ShippingProviderAccountID, 'ShippingProviderAccountID') : null;
        if (!accountID) {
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
        const acct = OrdersEngine.Instance.ShippingProviderAccountByID(accountID);

        const shipment = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentEntity>(ORDER_SHIPMENT_ENTITY, user);
        if (box.OrderShipmentID) {
            const loaded = await shipment.Load(RequireUUID(box.OrderShipmentID, 'OrderShipmentID'));
            if (!loaded) {
                return { Success: false, Message: `OrderShipment ${box.OrderShipmentID} was not found.`, Shipments: [] };
            }
            if (shipment.Status !== 'Pending') {
                return {
                    Success: false,
                    Message: `OrderShipment ${shipment.ID} has status '${shipment.Status}' and cannot be re-planned.`,
                    Shipments: [],
                };
            }
            // Clear existing lines before writing updated box contents
            const oldLines = await rv.RunView<mjBizAppsOrdersOrderShipmentLineEntity>(
                {
                    EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                    ExtraFilter: `OrderShipmentID = '${RequireUUID(shipment.ID, 'OrderShipmentID')}'`,
                    ResultType: 'entity_object',
                },
                user,
            );
            for (const ol of oldLines.Results ?? []) {
                await ol.Delete();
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

        shipment.ShippingProviderAccountID = accountID;
        shipment.CarrierCode = box.CarrierCode ?? null;
        shipment.ServiceLevel = box.ServiceLevel ?? acct?.DefaultServiceLevel ?? null;
        shipment.LabelFormat = (acct?.LabelFormat as ShippingLabelFormat | undefined) ?? 'PDF';
        shipment.WeightValue = box.WeightValue ?? null;
        shipment.WeightUnit = box.WeightUnit ?? null;
        shipment.DimensionsJSON = box.DimensionsJSON ?? null;
        shipment.Notes = box.Notes ?? null;

        if (!(await shipment.Save())) {
            return {
                Success: false,
                Message: `Could not save OrderShipment: ${shipment.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                Shipments: [],
            };
        }

        for (const lineInput of box.Lines) {
            const sl = await provider.GetEntityObject<mjBizAppsOrdersOrderShipmentLineEntity>(ORDER_SHIPMENT_LINE_ENTITY, user);
            sl.NewRecord();
            sl.OrderShipmentID = shipment.ID;
            sl.OrderLineID = RequireUUID(lineInput.OrderLineID, 'OrderLineID');
            sl.Quantity = Number(lineInput.Quantity);
            if (!(await sl.Save())) {
                return {
                    Success: false,
                    Message: `Could not save OrderShipmentLine for line ${lineInput.OrderLineID}: ${sl.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                    Shipments: [],
                };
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

    return { Success: true, Shipments: planned };
}

/**
 * Count how many labels an account has created in the current ISO week for weekly throttle enforcement.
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
    return res.Success ? Number(res.TotalRowCount ?? 0) : 0;
}

/**
 * `Orders.CreateShipmentLabels`: purchases labels for a batch of shipments with weekly throttle
 * and per-shipment atomic lease.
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

    // Load parent order numbers for carrier reference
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

        const acctID = shipment.ShippingProviderAccountID;
        const acct = OrdersEngine.Instance.ShippingProviderAccountByID(acctID);
        const weeklyLimit = acct?.WeeklyLabelLimit ?? defaultWeeklyLimit;
        if (!usedByAccount.has(acctID.toLowerCase())) {
            usedByAccount.set(acctID.toLowerCase(), await countWeeklyLabelsUsed(acctID, provider, user));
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

        const now = new Date();
        // Claim lease before calling carrier
        shipment.Status = 'LabelRequested';
        shipment.LeaseUntil = new Date(now.getTime() + LABEL_LEASE_MS);
        shipment.LastAttemptAt = now;
        shipment.Attempts = (shipment.Attempts ?? 0) + 1;
        await shipment.Save();

        try {
            const { Driver, Account } = await ResolveShippingDriver(acctID, provider, user);
            const shipToRaw = JSON.parse(shipment.ShipToAddressSnapshot) as OrderAddressSnapshot & {
                RecipientName?: string;
                Phone?: string | null;
            };
            const shipFrom = Account.ShipFrom ?? {
                AddressID: '',
                Line1: '100 Warehouse Way',
                Line2: null,
                Line3: null,
                City: 'Madison',
                StateProvince: 'WI',
                PostalCode: '53703',
                Country: 'US',
                RecipientName: Account.Name,
                Phone: null,
            };

            let Dimensions: { L: number; W: number; H: number; Unit: 'IN' | 'CM' } | undefined;
            if (shipment.DimensionsJSON) {
                try {
                    Dimensions = JSON.parse(shipment.DimensionsJSON) as { L: number; W: number; H: number; Unit: 'IN' | 'CM' };
                } catch {
                    Dimensions = undefined;
                }
            }

            const res = await Driver.CreateLabel({
                IdempotencyKey: shipment.IdempotencyKey,
                ServiceLevel: shipment.ServiceLevel ?? Account.DefaultServiceLevel ?? '',
                LabelFormat: (shipment.LabelFormat as ShippingLabelFormat | null) ?? Account.LabelFormat,
                CarrierCode: shipment.CarrierCode ?? null,
                ShipTo: {
                    ...shipToRaw,
                    RecipientName: shipToRaw.RecipientName ?? 'Recipient',
                    Phone: shipToRaw.Phone ?? null,
                },
                ShipFrom: shipFrom,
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

            if (!res.Success) {
                // Definite carrier refusal: increment LabelAttempt so the next fixed attempt gets a new IdempotencyKey; do NOT auto-retry.
                shipment.Status = 'LabelFailed';
                shipment.LeaseUntil = null;
                shipment.NextAttemptAt = null;
                shipment.LabelAttempt = (shipment.LabelAttempt ?? 0) + 1;
                shipment.IdempotencyKey = `shp:${shipment.ID}:${shipment.LabelAttempt}`;
                shipment.LastErrorCode = res.ErrorCode ?? 'CarrierRefused';
                shipment.LastError = SanitizeShippingError(res.Reason ?? 'Carrier refused label creation.');
                await shipment.Save();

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

            shipment.Status = 'LabelCreated';
            shipment.LeaseUntil = null;
            shipment.NextAttemptAt = null;
            shipment.LastErrorCode = null;
            shipment.LastError = null;
            shipment.TrackingNumber = res.TrackingNumber ?? null;
            shipment.MasterTrackingNumber = res.MasterTrackingNumber ?? null;
            shipment.CarrierShipmentRef = res.CarrierShipmentRef ?? null;
            shipment.CarrierCode = res.CarrierCode ?? Account.ProviderCode;
            shipment.LabelFormat = res.Label?.Format ?? Account.LabelFormat;
            shipment.LabelURL = res.Label?.Url ?? null;
            shipment.CarrierChargeAmount = res.CarrierChargeAmount ?? null;
            shipment.EstimatedDeliveryAt = res.EstimatedDeliveryAt ?? null;
            shipment.LabelCreatedAt = new Date();
            await shipment.Save();

            usedByAccount.set(acctID.toLowerCase(), used + 1);
            if (remaining !== null) out.RemainingWeeklyQuota = Math.max(0, remaining - 1);

            // Record LabelCreated canonical event (Source='System')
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
            // Infrastructure/transient failure: keep the SAME IdempotencyKey and schedule backoff retry
            const sanitized = SanitizeShippingError(err);
            const errorCode = err instanceof ShippingProviderNotConfiguredError ? err.ErrorCode : 'CarrierUnavailable';
            const retryMins =
                OUTBOUND_RETRY_MINUTES[Math.min(Math.max(shipment.Attempts ?? 1, 1), OUTBOUND_RETRY_MINUTES.length) - 1];
            shipment.Status = 'LabelFailed';
            shipment.LeaseUntil = null;
            shipment.LastErrorCode = errorCode;
            shipment.LastError = sanitized;
            shipment.NextAttemptAt =
                errorCode === 'CredentialExpired' || errorCode === 'EnvironmentMismatch'
                    ? null
                    : new Date(Date.now() + retryMins * 60 * 1000);
            await shipment.Save();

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
                Status: 'LabelFailed',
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
 * - Deduplicates on `UQ_OrderShipmentEvent_Dedup (OrderShipmentID, CarrierEventKey)`.
 * - Enforces monotonic `NextShipmentStatus`.
 * - On first `IsCarrierPossession` event (`CarrierAcceptedAt IS NULL`), sets `CarrierAcceptedAt`
 *   and `ShippedAt`, computes `LinesNowFulfilled`, and invokes `Orders.FulfillOrderLines` (ZERO JEs).
 * - Emits `ShipmentStatusChanged` `OutboundEvent` when `RaisesOutboundEvent = 1`.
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
    // UPS Track Alert shared-header push: re-confirm terminal events via GetTracking before applying!
    if (options?.RequiresPollConfirmation) {
        const hasTerminal = effectiveEvents.some((ev) => {
            const code = driver.MapCarrierEventToStandardType(ev);
            const et = code ? OrdersEngine.Instance.ShipmentEventTypeByCode(code) : undefined;
            return Boolean(et?.IsTerminal);
        });
        if (hasTerminal && shipment.TrackingNumber) {
            const polled = await driver.GetTracking(shipment.TrackingNumber);
            if (polled.Success && polled.Events.length > 0) {
                effectiveEvents = polled.Events;
            }
        }
    }

    // Read existing CarrierEventKeys for this shipment in one query for clean idempotency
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

    // Sort chronologically so monotonic transitions apply in scan order
    effectiveEvents.sort((a, b) => a.EventAt.getTime() - b.EventAt.getTime());

    let eventsRecorded = 0;
    let statusChanged = false;
    let triggeredCarrierPossession = false;
    const fulfilledLineIDs: string[] = [];

    for (const ev of effectiveEvents) {
        if (seenKeys.has(ev.CarrierEventKey)) continue;

        const canonicalCode = driver.MapCarrierEventToStandardType(ev);
        if (!canonicalCode) continue; // Unknown unmapped carrier code without exception flag is ignored

        const eventType = OrdersEngine.Instance.ShipmentEventTypeByCode(canonicalCode);
        if (!eventType) continue;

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
            // Unique constraint race on UQ_OrderShipmentEvent_Dedup -> treat as already applied (idempotent!)
            const msg = row.LatestResult?.CompleteMessage ?? '';
            if (/UQ_OrderShipmentEvent_Dedup|unique|duplicate/i.test(msg)) {
                seenKeys.add(ev.CarrierEventKey);
                continue;
            }
            throw new Error(`Could not save OrderShipmentEvent: ${msg}`);
        }

        seenKeys.add(ev.CarrierEventKey);
        eventsRecorded++;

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
            triggeredCarrierPossession = true;
        }
        if (nextStatus === 'Delivered') {
            if (!shipment.DeliveredAt) shipment.DeliveredAt = ev.EventAt;
            if (ev.SignedBy) shipment.SignedBy = ev.SignedBy;
        }
        if (nextStatus !== prevStatus) {
            shipment.Status = nextStatus;
            statusChanged = true;
        }

        await shipment.Save();

        if (eventType.RaisesOutboundEvent && (statusChanged || canonicalCode === 'Exception')) {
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
    }

    // Carrier pickup -> Orders.FulfillOrderLines (ZERO journal entries per D15)
    if (triggeredCarrierPossession) {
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
 * `Orders.CancelShipment`: cancels a Pending/LabelFailed shipment locally, or voids a LabelCreated
 * label at the carrier. If the carrier reports `AlreadyTendered`, reverts status and raises a
 * linked `ORDERS_SHIPMENT_EXCEPTION` Task via `Task Links`.
 */
export async function CancelShipment(
    orderShipmentID: string,
    reason: string | null | undefined,
    provider: IMetadataProvider,
    user: UserInfo,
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

    if (shipment.Status === 'Pending' || shipment.Status === 'LabelFailed') {
        shipment.Status = 'Cancelled';
        shipment.CancelledAt = new Date();
        shipment.CancelReason = reason ?? 'Cancelled prior to label creation';
        shipment.NextAttemptAt = null;
        shipment.LeaseUntil = null;
        await shipment.Save();
        await recordSystemShipmentEvent(shipment, 'Cancelled', 'System', shipment.CancelReason, provider, user);
        return { Success: true, OrderShipmentID: id, Status: 'Cancelled', Outcome: 'Cancelled' };
    }

    const priorStatus = shipment.Status;
    shipment.Status = 'CancelRequested';
    shipment.CancelReason = reason ?? 'Pre-ship cancellation';
    await shipment.Save();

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
            await shipment.Save();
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
 * Called when an Order is Voided or a Cancellation order reverses specific lines (v1 A-3.3).
 * Never auto-cancels shipments that already have `CarrierAcceptedAt`.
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
            ExtraFilter: `OrderHeaderID = '${orderID}' AND CarrierAcceptedAt IS NULL AND Status IN ('Pending', 'LabelFailed', 'LabelCreated')`,
            Fields: ['ID', 'OrderHeaderID', 'ShippingProviderAccountID', 'Status', 'CarrierAcceptedAt', 'TrackingNumber', 'PackageSequence'],
            ResultType: 'simple',
        },
        user,
    );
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
 * `Orders.RetryShipmentLabels`: sweeps due `LabelFailed` shipments AND expired `LabelRequested`
 * leases (running carrier reference lookup first to adopt orphan labels per C-2).
 */
export async function RetryShipmentLabels(
    input: OrdersRetryShipmentLabelsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersRetryShipmentLabelsOutput> {
    const preview = Boolean(input.Preview);
    const maxCount = input.MaxCount != null ? Math.max(1, Number(input.MaxCount)) : 50;
    const nowIso = new Date().toISOString();

    const rv = new RunView(provider as unknown as IRunViewProvider);
    let filter = `(Status = 'LabelFailed' AND NextAttemptAt IS NOT NULL AND NextAttemptAt <= '${EscapeSQLString(nowIso)}') OR (Status = 'LabelRequested' AND LeaseUntil IS NOT NULL AND LeaseUntil < '${EscapeSQLString(nowIso)}')`;
    if (input.OrderShipmentIDs?.length) {
        const quoted = input.OrderShipmentIDs.map((id) => `'${RequireUUID(id, 'OrderShipmentID')}'`).join(',');
        filter = `ID IN (${quoted}) AND (${filter})`;
    }

    const dueRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: filter,
            MaxRows: maxCount,
            ResultType: 'entity_object',
        },
        user,
    );
    const due = dueRes.Results ?? [];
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
    const toRetryIDs: string[] = [];

    for (const s of due) {
        if (s.Status === 'LabelRequested') {
            // C-2 orphan-label mitigation: look up by IdempotencyKey before creating a second label!
            try {
                const { Driver, Account } = await ResolveShippingDriver(s.ShippingProviderAccountID, provider, user);
                const found = await Driver.LookupByReference(s.IdempotencyKey);
                if (found.Found && found.TrackingNumber) {
                    s.Status = 'LabelCreated';
                    s.TrackingNumber = found.TrackingNumber;
                    s.MasterTrackingNumber = found.MasterTrackingNumber ?? found.TrackingNumber;
                    s.CarrierShipmentRef = found.CarrierShipmentRef ?? found.TrackingNumber;
                    s.CarrierCode = found.CarrierCode ?? Account.ProviderCode;
                    s.LabelCreatedAt = new Date();
                    s.LeaseUntil = null;
                    s.NextAttemptAt = null;
                    await s.Save();
                    await recordSystemShipmentEvent(s, 'LabelCreated', 'System', 'Adopted carrier label via reference lookup', provider, user);
                    adopted++;
                    continue;
                }
            } catch (err) {
                LogError(`[Shipping] Reference lookup failed for shipment ${s.ID}: ${SanitizeShippingError(err)}`);
            }
            // No orphan found -> move to LabelFailed with SAME IdempotencyKey and retry
            s.Status = 'LabelFailed';
            s.LeaseUntil = null;
            await s.Save();
        }
        toRetryIDs.push(s.ID);
    }

    const batch = toRetryIDs.length
        ? await CreateShipmentLabels({ OrderShipmentIDs: toRetryIDs, Preview: false }, provider, user)
        : { Created: [], Failed: [], Throttled: [] };

    return {
        Success: true,
        Preview: false,
        Attempted: due.length,
        Succeeded: batch.Created.length,
        Adopted: adopted,
        Failed: batch.Failed.length,
        Throttled: batch.Throttled.length,
    };
}

/**
 * `Orders.RecordShipmentEvent`: records a manual milestone on a Manual shipment.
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

    const eventAt = ParseCarrierEventTimestamp(input.EventAt);
    if (Number.isNaN(eventAt.getTime())) {
        return { Success: false, Message: `Invalid EventAt timestamp '${input.EventAt}'.`, FulfilledOrderLineIDs: [] };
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
 * `Orders.GetShipmentDocuments`: renders packing slip HTML and returns label File IDs or raw ZPL.
 */
export async function GetShipmentDocuments(
    input: OrdersGetShipmentDocumentsInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersGetShipmentDocumentsOutput> {
    const ids = [...new Set((input.OrderShipmentIDs ?? []).map((id) => RequireUUID(id, 'OrderShipmentID')))];
    if (ids.length === 0) return { Success: true, Documents: [] };

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const shipsRes = await rv.RunView<mjBizAppsOrdersOrderShipmentEntity>(
        {
            EntityName: ORDER_SHIPMENT_ENTITY,
            ExtraFilter: `ID IN (${ids.map((id) => `'${id}'`).join(',')})`,
            ResultType: 'entity_object',
        },
        user,
    );
    const shipments = shipsRes.Results ?? [];
    const includeSlips = input.IncludePackingSlips !== false;

    const docs: OrdersGetShipmentDocumentsOutput['Documents'] = [];
    for (const s of shipments) {
        const format = (s.LabelFormat as ShippingLabelFormat | null) ?? 'PDF';
        const snap = ParseAddressSnapshot(s.ShipToAddressSnapshot);
        const slipHtml = includeSlips
            ? `<html><body><h1>Packing Slip</h1><p>Shipment: ${s.ID} · Box #${s.PackageSequence}</p><p>Tracking: ${s.TrackingNumber ?? 'Pending'}</p><p>Ship To: ${snap?.Line1 ?? ''} ${snap?.City ?? ''} ${snap?.StateProvince ?? ''} ${snap?.PostalCode ?? ''}</p></body></html>`
            : null;
        docs.push({
            OrderShipmentID: s.ID,
            Format: format,
            LabelFileID: s.LabelFileID ?? null,
            PackingSlipFileID: s.PackingSlipFileID ?? null,
            RawZPL: format === 'ZPL' ? `^XA^FO50,50^FDTracking: ${s.TrackingNumber ?? s.ID}^FS^XZ` : null,
            PackingSlipHTML: slipHtml,
        });
    }

    return {
        Success: true,
        MergedFileID: docs[0]?.LabelFileID ?? null,
        Documents: docs,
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

    // Dedupe: check if an open exception Task is already linked to this shipment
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
