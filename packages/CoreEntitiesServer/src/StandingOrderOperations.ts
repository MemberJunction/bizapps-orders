/**
 * @fileoverview Remote Operations for Standing Orders:
 *   - `Orders.RunStandingOrders` (weekly cron + biweekly interval, Preview=true default, 3 payment modes)
 *   - `Orders.ResolveStandingOrderHold` (Retry / Skip / Cancel held fulfillments)
 *   - `Orders.PauseStandingOrdersForSignal` (idempotent CRM signal hook + linked review Tasks)
 *
 * Review Tasks use `ORDERS_STANDING_ORDER_REVIEW` linked via `Task Links` (`CreateTaskLink` /
 * `EnsureTaskLink`) to the `StandingOrder`, Draft `OrderHeader`, held `StandingOrderFulfillment`s,
 * and optional CRM signal source record (v2 §6).
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import {
    BaseRemotableOperation,
    LogError,
    RunView,
    type DatabaseProviderBase,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { EscapeSQLString, RegisterClass } from '@memberjunction/global';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    LoadOrdersEngine,
    OrderHeaderEntity,
    OrderPricingService,
    OrdersEngine,
    OrdersPauseStandingOrdersForSignalOperation as OrdersPauseStandingOrdersForSignalOperationBase,
    OrdersResolveStandingOrderHoldOperation as OrdersResolveStandingOrderHoldOperationBase,
    OrdersRunStandingOrdersOperation as OrdersRunStandingOrdersOperationBase,
    PropagateStandingOrderGiftNotes,
    type OrdersPauseStandingOrdersForSignalInput,
    type OrdersPauseStandingOrdersForSignalOutput,
    type OrdersResolveStandingOrderHoldInput,
    type OrdersResolveStandingOrderHoldOutput,
    type OrdersRunStandingOrdersInput,
    type OrdersRunStandingOrdersOutput,
    type ProposedStandingOrderGroup,
    type mjBizAppsOrdersOrderLineEntity,
    type mjBizAppsOrdersStandingOrderEntity,
    type mjBizAppsOrdersStandingOrderFulfillmentEntity,
    type mjBizAppsOrdersStandingOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { CapturePaymentOperation } from './CapturePaymentOperation.js';
import {
    CreateTaskAssignment,
    CreateTaskLink,
    EnsureTaskLink,
    type ApprovalTaskContext,
} from './ConcessionApprovalTask.js';
import { MarkSystemFreeOrder, WithSystemFreeOrder } from './FreeOrderAuthority.js';
import { OrdersSettings } from './OrdersSettings.js';
import { OpenPaymentIntent, SUPPORTED_PAYMENT_CURRENCY } from './PaymentIntentService.js';
import { RunViewsBatch } from './run-views-batch.js';
import {
    StandingOrderBehavior,
    ValidateStandingOrderPaymentMode,
    type EditionProductFacts,
    type StandingOrderHoldReason,
    type StandingOrderPaymentMode,
    type StandingOrderStatus,
} from './StandingOrderBehavior.js';
import {
    STANDING_ORDER_ENTITY,
    STANDING_ORDER_FULFILLMENT_ENTITY,
    STANDING_ORDER_LINE_ENTITY,
} from './StandingOrderEntityServers.js';
import { SetSystemOrderOrigin } from './SystemOrderOrigin.js';
import { CalendarDayOrToday } from './calendar-day.js';
import { RequireOptionalDay, RequireUUID } from './sql-guards.js';

const ORDER_HEADER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const ADDRESS_LINK_ENTITY = 'MJ_BizApps_Common: Address Links';
const PERSON_ENTITY = 'MJ_BizApps_Common: People';
const ORGANIZATION_ENTITY = 'MJ_BizApps_Common: Organizations';
const CUSTOMER_PAYMENT_METHOD_ENTITY = 'MJ_BizApps_Orders: Customer Payment Methods';
const PAYMENT_DETAIL_ENTITY = 'MJ_BizApps_Orders: Payment Details';
const PAYMENT_INTENT_ENTITY = 'MJ_BizApps_Orders: Payment Intents';
const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';

export const STANDING_ORDER_REVIEW_TASK_TYPE_CODE = 'ORDERS_STANDING_ORDER_REVIEW';

/**
 * Create or reuse an open `ORDERS_STANDING_ORDER_REVIEW` Task linked via `Task Links` to:
 *   - `StandingOrder` (always)
 *   - Draft `OrderHeader` (when present)
 *   - Each held `StandingOrderFulfillment` (when present)
 *   - Optional CRM signal source record (when present)
 */
export async function RaiseStandingOrderReviewTask(
    params: {
        StandingOrder: Pick<mjBizAppsOrdersStandingOrderEntity, 'ID' | 'StandingOrderNumber' | 'OwnerUserID'>;
        Title: string;
        Description: string;
        OrderHeaderID?: string | null;
        FulfillmentIDs?: readonly string[];
        SourceEntityID?: string | null;
        SourceRecordID?: string | null;
    },
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    if (!provider.EntityByName(TASK_LINK_ENTITY) || !provider.EntityByName(TASK_ENTITY)) {
        return null;
    }

    const soEntity = provider.EntityByName(STANDING_ORDER_ENTITY);
    const orderEntity = provider.EntityByName(ORDER_HEADER_ENTITY);
    const sofEntity = provider.EntityByName(STANDING_ORDER_FULFILLMENT_ENTITY);
    if (!soEntity) return null;

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const typeRes = await rv.RunView<{ ID: string }>(
        {
            EntityName: TASK_TYPE_ENTITY,
            ExtraFilter: `Code = '${STANDING_ORDER_REVIEW_TASK_TYPE_CODE}'`,
            Fields: ['ID'],
            MaxRows: 1,
            ResultType: 'simple',
        },
        user,
    );
    const typeID = typeRes.Results?.[0]?.ID;
    if (!typeID) return null;

    const ctx: ApprovalTaskContext = { Provider: provider, User: user };

    // Dedupe: reuse any open ORDERS_STANDING_ORDER_REVIEW Task already linked to this StandingOrder
    let taskID: string | null = null;
    const existingLinks = await rv.RunView<{ TaskID: string }>(
        {
            EntityName: TASK_LINK_ENTITY,
            ExtraFilter: `EntityID = '${RequireUUID(soEntity.ID, 'EntityID')}' AND RecordID = '${RequireUUID(params.StandingOrder.ID, 'RecordID')}'`,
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
        taskID = openTasks.Results?.[0]?.ID ?? null;
    }

    if (!taskID) {
        const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, user);
        task.NewRecord();
        task.TypeID = typeID;
        task.Name = params.Title;
        task.Description = params.Description;
        task.Priority = 'High';
        task.Status = 'Open';
        if (!(await task.Save())) return null;
        taskID = task.ID;

        await CreateTaskLink(taskID, soEntity.ID, params.StandingOrder.ID, `Standing Order ${params.StandingOrder.StandingOrderNumber}`, ctx);

        // Assign to Person linked to OwnerUserID (fallback: StandingOrderReviewRole holders)
        await assignReviewTask(taskID, params.StandingOrder.OwnerUserID ?? null, provider, user, ctx);
    }

    if (params.OrderHeaderID && orderEntity) {
        await EnsureTaskLink(taskID, orderEntity.ID, params.OrderHeaderID, ctx);
    }
    if (params.FulfillmentIDs?.length && sofEntity) {
        for (const fid of params.FulfillmentIDs) {
            await EnsureTaskLink(taskID, sofEntity.ID, fid, ctx);
        }
    }
    if (params.SourceEntityID && params.SourceRecordID) {
        await EnsureTaskLink(taskID, params.SourceEntityID, params.SourceRecordID, ctx);
    }

    return taskID;
}

async function assignReviewTask(
    taskID: string,
    ownerUserID: string | null,
    provider: IMetadataProvider,
    user: UserInfo,
    ctx: ApprovalTaskContext,
): Promise<void> {
    const personEntity = provider.EntityByName(PERSON_ENTITY);
    if (!personEntity) return;
    const rv = new RunView(provider as unknown as IRunViewProvider);

    const userIDsToAssign: string[] = [];
    if (ownerUserID) {
        userIDsToAssign.push(ownerUserID);
    } else {
        const fallbackRole = OrdersSettings.StandingOrderReviewRole;
        if (fallbackRole) {
            const roleUsers = await rv.RunView<{ UserID: string }>(
                {
                    EntityName: 'MJ: User Roles',
                    ExtraFilter: `Role = '${EscapeSQLString(fallbackRole)}'`,
                    Fields: ['UserID'],
                    ResultType: 'simple',
                },
                user,
            );
            for (const ru of roleUsers.Results ?? []) {
                if (ru.UserID) userIDsToAssign.push(ru.UserID);
            }
        }
    }
    if (userIDsToAssign.length === 0) return;

    // F-12: People links to MJ User via LinkedUserID (not UserID), and we verify query Success!
    const quoted = [...new Set(userIDsToAssign)].map((id) => `'${RequireUUID(id, 'UserID')}'`).join(',');
    const people = await rv.RunView<{ ID: string }>(
        {
            EntityName: PERSON_ENTITY,
            ExtraFilter: `LinkedUserID IN (${quoted})`,
            Fields: ['ID'],
            ResultType: 'simple',
        },
        user,
    );
    if (!people.Success) {
        LogError(`[StandingOrders] Failed to query People by LinkedUserID for task ${taskID}: ${people.ErrorMessage}`);
        return;
    }
    for (const p of people.Results ?? []) {
        try {
            await CreateTaskAssignment(taskID, personEntity.ID, p.ID, ctx);
        } catch (err) {
            LogError(`[StandingOrders] Could not assign task ${taskID} to person ${p.ID}: ${err}`);
        }
    }
}

/** Resolve default shipping AddressID via bizapps-common Address Links (Rule 5 first-class RunView). */
async function resolveShipToAddressID(
    so: mjBizAppsOrdersStandingOrderEntity,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    if (so.ShipToAddressID) return so.ShipToAddressID;
    const rv = new RunView(provider as unknown as IRunViewProvider);

    const candidates: Array<{ entityName: string; recordID: string }> = [];
    if (so.ShipToPersonID) candidates.push({ entityName: PERSON_ENTITY, recordID: so.ShipToPersonID });
    if (so.ShipToOrganizationID) candidates.push({ entityName: ORGANIZATION_ENTITY, recordID: so.ShipToOrganizationID });
    if (so.BillToPersonID) candidates.push({ entityName: PERSON_ENTITY, recordID: so.BillToPersonID });
    if (so.BillToOrganizationID) candidates.push({ entityName: ORGANIZATION_ENTITY, recordID: so.BillToOrganizationID });

    for (const c of candidates) {
        const entity = provider.EntityByName(c.entityName);
        if (!entity) continue;
        const linkRes = await rv.RunView<{ AddressID: string; IsPrimary: boolean }>(
            {
                EntityName: ADDRESS_LINK_ENTITY,
                ExtraFilter: `EntityID = '${RequireUUID(entity.ID, 'EntityID')}' AND RecordID = '${RequireUUID(c.recordID, 'RecordID')}'`,
                OrderBy: 'IsPrimary DESC',
                Fields: ['AddressID', 'IsPrimary'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        const addrID = linkRes.Results?.[0]?.AddressID;
        if (addrID) return addrID;
    }
    return null;
}

@RegisterClass(BaseRemotableOperation, 'Orders.RunStandingOrders')
export class RunStandingOrdersOperation extends OrdersRunStandingOrdersOperationBase {
    protected async InternalExecute(
        input: OrdersRunStandingOrdersInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersRunStandingOrdersOutput> {
        const preview = Boolean(input?.Preview);
        const maxCount = input?.MaxCount != null ? Math.max(1, Number(input.MaxCount)) : Number.MAX_SAFE_INTEGER;
        const requestedDay = RequireOptionalDay(input?.AsOfDate, 'AsOfDate');
        const resolvedDate = await CalendarDayOrToday(requestedDay, provider, user);
        const asOfDay = resolvedDate.toISOString().slice(0, 10);

        await LoadOrdersEngine(provider, user);
        const rv = new RunView(provider as unknown as IRunViewProvider);

        // 1. Load active standing orders
        let soFilter = `Status = 'Active'`;
        if (input?.StandingOrderIDs?.length) {
            const quoted = input.StandingOrderIDs.map((id) => `'${RequireUUID(id, 'StandingOrderID')}'`).join(',');
            soFilter = `ID IN (${quoted}) AND Status = 'Active'`;
        }
        const soRes = await rv.RunView<mjBizAppsOrdersStandingOrderEntity>(
            {
                EntityName: STANDING_ORDER_ENTITY,
                ExtraFilter: soFilter,
                OrderBy: 'StandingOrderNumber ASC',
                IgnoreMaxRows: true,
                ResultType: 'entity_object',
            },
            user,
        );
        if (!soRes.Success) {
            return {
                Success: false,
                Message: `Could not load active standing orders: ${soRes.ErrorMessage}`,
                ProposedOrders: [],
                Placed: [],
                Held: [],
                Failures: [],
            };
        }

        const allActiveOrders = soRes.Results ?? [];
        if (allActiveOrders.length === 0) {
            return {
                Success: true,
                Message: 'No active standing orders found.',
                ProposedOrders: [],
                Placed: [],
                Held: [],
                Failures: [],
            };
        }

        // F-28: Evaluate StandingOrderRunIntervalDays PER standing order (skipped on targeted StandingOrderIDs runs)
        // so that a MaxCount-truncated pass or an individual order run never blocks unrelated orders for a full interval!
        const intervalDays = OrdersSettings.StandingOrderRunIntervalDays;
        const activeOrders = input?.StandingOrderIDs?.length
            ? allActiveOrders
            : allActiveOrders.filter((o) => StandingOrderBehavior.IsIntervalElapsed(o.LastRunAt, asOfDay, intervalDays));

        if (activeOrders.length === 0) {
            return {
                Success: true,
                Message: `Skipped: StandingOrderRunIntervalDays (${intervalDays}) has not elapsed for any active standing order.`,
                IntervalSkipped: true,
                ProposedOrders: [],
                Placed: [],
                Held: [],
                Failures: [],
            };
        }

        // 2. Batch-load all StandingOrderLines and StandingOrderFulfillments (Rule 3)
        const soIDsQuoted = activeOrders.map((o) => `'${RequireUUID(o.ID, 'StandingOrderID')}'`).join(',');
        const linesRes = await rv.RunView<mjBizAppsOrdersStandingOrderLineEntity>(
            {
                EntityName: STANDING_ORDER_LINE_ENTITY,
                ExtraFilter: `StandingOrderID IN (${soIDsQuoted})`,
                OrderBy: 'LineNumber ASC',
                IgnoreMaxRows: true,
                ResultType: 'entity_object',
            },
            user,
        );
        const allLines = linesRes.Results ?? [];
        const lineIDs = allLines.map((l) => l.ID);
        const allFulfillments: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
        if (lineIDs.length > 0) {
            const lineIDsQuoted = lineIDs.map((id) => `'${RequireUUID(id, 'StandingOrderLineID')}'`).join(',');
            const fRes = await rv.RunView<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                {
                    EntityName: STANDING_ORDER_FULFILLMENT_ENTITY,
                    ExtraFilter: `StandingOrderLineID IN (${lineIDsQuoted})`,
                    IgnoreMaxRows: true,
                    ResultType: 'entity_object',
                },
                user,
            );
            allFulfillments.push(...(fRes.Results ?? []));
        }

        const linesBySO = new Map<string, mjBizAppsOrdersStandingOrderLineEntity[]>();
        for (const l of allLines) {
            const k = l.StandingOrderID.toLowerCase();
            const bucket = linesBySO.get(k) ?? [];
            bucket.push(l);
            linesBySO.set(k, bucket);
        }
        const fulfillmentsByLine = new Map<string, mjBizAppsOrdersStandingOrderFulfillmentEntity[]>();
        for (const f of allFulfillments) {
            const k = f.StandingOrderLineID.toLowerCase();
            const bucket = fulfillmentsByLine.get(k) ?? [];
            bucket.push(f);
            fulfillmentsByLine.set(k, bucket);
        }

        // Build edition lookup map from OrdersEngine (Rule 1)
        const productsByID = new Map<string, EditionProductFacts>(
            OrdersEngine.Instance.Products.map((p) => [
                p.ID.toLowerCase(),
                {
                    ID: p.ID,
                    Name: p.Name,
                    Status: p.Status,
                    EditionNumber: p.EditionNumber ?? null,
                    SuccessorProductID: p.SuccessorProductID ?? null,
                    AvailableFrom: p.AvailableFrom ?? null,
                    AvailableTo: p.AvailableTo ?? null,
                    IsSellableNew: Boolean(p.IsSellableNew),
                },
            ]),
        );

        interface WorkItem {
            StandingOrder: mjBizAppsOrdersStandingOrderEntity;
            Line: mjBizAppsOrdersStandingOrderLineEntity;
            Product: EditionProductFacts;
            Superseded: EditionProductFacts[];
            ShipToAddressID: string;
            PaymentMode: StandingOrderPaymentMode;
        }

        const groups = new Map<
            string,
            {
                Key: string;
                CompanyID: string;
                BillToPersonID: string | null;
                BillToOrganizationID: string | null;
                ShipToPersonID: string | null;
                ShipToOrganizationID: string | null;
                ShipToAddressID: string;
                BillToAddressID: string | null;
                PaymentMode: StandingOrderPaymentMode;
                IsFreeOrder: boolean;
                FreeOrderReason: string | null;
                CustomerPaymentMethodID: string | null;
                PaymentTermsTypeID: string | null;
                SalesRepUserID: string | null;
                Items: WorkItem[];
                Skipped: Array<{ StandingOrderLineID: string; ProductID: string; Reason: string }>;
            }
        >();

        const held: OrdersRunStandingOrdersOutput['Held'] = [];
        const failures: OrdersRunStandingOrdersOutput['Failures'] = [];

        // 3. Evaluate each standing order and qualify editions
        for (const so of activeOrders) {
            try {
                const soLines = linesBySO.get(so.ID.toLowerCase()) ?? [];
                const autoEnd = StandingOrderBehavior.ShouldAutoEndHeader(
                    {
                        Status: so.Status as StandingOrderStatus,
                        StartDate: so.StartDate,
                        EndDate: so.EndDate,
                        MaxEditions: so.MaxEditions ?? null,
                    },
                    soLines.map((l) => ({
                        Status: (l.Status as StandingOrderStatus | null) ?? null,
                        StartDate: l.StartDate ?? null,
                        EndDate: l.EndDate ?? null,
                        MaxEditions: l.MaxEditions ?? null,
                        OrderedCount: (fulfillmentsByLine.get(l.ID.toLowerCase()) ?? []).filter((f) => f.Status === 'Ordered').length,
                    })),
                    asOfDay,
                );
                if (autoEnd.ShouldEnd) {
                    if (!preview) {
                        so.Status = 'Ended';
                        so.EndedAt = new Date();
                        so.EndReason = autoEnd.Reason ?? 'Ended automatically';
                        if (!(await so.Save())) {
                            failures.push({
                                StandingOrderID: so.ID,
                                Error: `Failed to auto-end standing order: ${so.LatestResult?.CompleteMessage ?? 'save failed'}`,
                            });
                        }
                    }
                    continue;
                }

                const modeCheck = ValidateStandingOrderPaymentMode({
                    IsFreeOrder: Boolean(so.IsFreeOrder),
                    FreeOrderReason: so.FreeOrderReason ?? null,
                    CustomerPaymentMethodID: so.CustomerPaymentMethodID ?? null,
                    PaymentTermsTypeID: so.PaymentTermsTypeID ?? null,
                });
                if (modeCheck.Valid === false) {
                    failures.push({ StandingOrderID: so.ID, Error: modeCheck.Error });
                    continue;
                }

                const resolvedAddrID = await resolveShipToAddressID(so, provider, user);
                for (const line of soLines) {
                    const eff = StandingOrderBehavior.EffectiveLine(
                        {
                            Status: so.Status as StandingOrderStatus,
                            StartDate: so.StartDate,
                            EndDate: so.EndDate,
                            MaxEditions: so.MaxEditions ?? null,
                        },
                        {
                            Status: (line.Status as StandingOrderStatus | null) ?? null,
                            StartDate: line.StartDate ?? null,
                            EndDate: line.EndDate ?? null,
                            MaxEditions: line.MaxEditions ?? null,
                        },
                        asOfDay,
                    );
                    if (!eff.Eligible) continue;

                    const existing = fulfillmentsByLine.get(line.ID.toLowerCase()) ?? [];
                    const qual = StandingOrderBehavior.QualifyingEditions(
                        {
                            TrackedProductID: line.TrackedProductID,
                            IncludeCurrentEdition: Boolean(line.IncludeCurrentEdition),
                            EffectiveMaxEditions: eff.EffectiveMaxEditions,
                        },
                        productsByID,
                        existing,
                        asOfDay,
                    );

                    // Record permanent skips for MaxEditionsReached
                    if (!preview && qual.MaxEditionsSkipped.length > 0) {
                        for (const skippedProd of qual.MaxEditionsSkipped) {
                            await this.recordSkipFulfillment(line, skippedProd, 'MaxEditionsReached', asOfDay, provider, user);
                        }
                    }

                    if (!qual.Chosen) continue;

                    // Missing ship-to address -> Held / NoShipToAddress (+ F-11 persist superseded skips!)
                    if (!resolvedAddrID) {
                        let taskID: string | null = null;
                        if (!preview) {
                            for (const sup of qual.Superseded) {
                                await this.recordSkipFulfillment(line, sup, 'SupersededByNewerEdition', asOfDay, provider, user);
                            }
                            const fID = await this.recordHoldFulfillment(
                                line,
                                qual.Chosen,
                                'NoShipToAddress',
                                null,
                                null,
                                null,
                                asOfDay,
                                provider,
                                user,
                            );
                            taskID = await RaiseStandingOrderReviewTask(
                                {
                                    StandingOrder: so,
                                    Title: `Standing Order ${so.StandingOrderNumber}: missing ship-to address`,
                                    Description: `Edition '${qual.Chosen.Name}' could not be shipped because no Ship-To address could be resolved.`,
                                    FulfillmentIDs: fID ? [fID] : [],
                                },
                                provider,
                                user,
                            );
                        }
                        held.push({
                            StandingOrderID: so.ID,
                            StandingOrderLineID: line.ID,
                            OrderHeaderID: null,
                            Reason: 'NoShipToAddress',
                            TaskID: taskID,
                        });
                        continue;
                    }

                    const groupKey = StandingOrderBehavior.GroupKey({
                        CompanyID: so.CompanyID,
                        BillToPersonID: so.BillToPersonID ?? null,
                        BillToOrganizationID: so.BillToOrganizationID ?? null,
                        ShipToAddressID: resolvedAddrID,
                        PaymentMode: modeCheck.Mode,
                        CustomerPaymentMethodID: so.CustomerPaymentMethodID ?? null,
                        PaymentTermsTypeID: so.PaymentTermsTypeID ?? null,
                    });

                    let g = groups.get(groupKey);
                    if (!g) {
                        g = {
                            Key: groupKey,
                            CompanyID: so.CompanyID,
                            BillToPersonID: so.BillToPersonID ?? null,
                            BillToOrganizationID: so.BillToOrganizationID ?? null,
                            ShipToPersonID: so.ShipToPersonID ?? null,
                            ShipToOrganizationID: so.ShipToOrganizationID ?? null,
                            ShipToAddressID: resolvedAddrID,
                            BillToAddressID: so.BillToAddressID ?? null,
                            PaymentMode: modeCheck.Mode,
                            IsFreeOrder: modeCheck.Mode === 'Free',
                            FreeOrderReason: so.FreeOrderReason ?? null,
                            CustomerPaymentMethodID: so.CustomerPaymentMethodID ?? null,
                            PaymentTermsTypeID: so.PaymentTermsTypeID ?? null,
                            SalesRepUserID: so.SalesRepUserID ?? null,
                            Items: [],
                            Skipped: [],
                        };
                        groups.set(groupKey, g);
                    }
                    g.Items.push({
                        StandingOrder: so,
                        Line: line,
                        Product: qual.Chosen,
                        Superseded: qual.Superseded,
                        ShipToAddressID: resolvedAddrID,
                        PaymentMode: modeCheck.Mode,
                    });
                    for (const sup of qual.Superseded) {
                        g.Skipped.push({
                            StandingOrderLineID: line.ID,
                            ProductID: sup.ID,
                            Reason: 'SupersededByNewerEdition',
                        });
                    }
                }
            } catch (err) {
                failures.push({ StandingOrderID: so.ID, Error: err instanceof Error ? err.message : String(err) });
            }
        }

        // 4. Price each group via OrderPricingService (NO stated UnitPrice!) and apply MaxUnitPrice cap
        const proposedOrders: ProposedStandingOrderGroup[] = [];
        const placed: OrdersRunStandingOrdersOutput['Placed'] = [];
        let placedCount = 0;

        for (const [, g] of groups) {
            if (placedCount >= maxCount) break;
            try {
                // Build unsaved stub lines for engine pricing
                const pricingLines: mjBizAppsOrdersOrderLineEntity[] = [];
                for (let idx = 0; idx < g.Items.length; idx++) {
                    const item = g.Items[idx];
                    const ol = await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, user);
                    ol.NewRecord();
                    ol.LineNumber = idx + 1;
                    ol.ProductID = item.Product.ID;
                    ol.Quantity = Number(item.Line.Quantity);
                    ol.ShipToAddressID = g.ShipToAddressID;
                    pricingLines.push(ol);
                }

                await new OrderPricingService({ Provider: provider, User: user }).Price({
                    OrderHeaderID: null,
                    CompanyID: g.CompanyID,
                    BillToPersonID: g.BillToPersonID,
                    BillToOrganizationID: g.BillToOrganizationID,
                    OrderDate: asOfDay,
                    ShipToAddressID: g.ShipToAddressID,
                    Lines: pricingLines,
                    PromotionCodes: [],
                    ManualDiscounts: [],
                    Charges: [],
                    IsFreeOrder: g.IsFreeOrder,
                });

                const proposedLines: ProposedStandingOrderGroup['Lines'] = [];
                const shippableItems: Array<{ Item: WorkItem; UnitPrice: number }> = [];
                let estimatedTotal = 0;

                for (let idx = 0; idx < g.Items.length; idx++) {
                    const item = g.Items[idx];
                    const unitPrice = Number(pricingLines[idx].UnitPrice ?? 0);
                    const capExceeded =
                        !g.IsFreeOrder &&
                        item.Line.MaxUnitPrice != null &&
                        unitPrice > Number(item.Line.MaxUnitPrice);

                    proposedLines.push({
                        StandingOrderID: item.StandingOrder.ID,
                        StandingOrderLineID: item.Line.ID,
                        ProductID: item.Product.ID,
                        EditionNumber: item.Product.EditionNumber,
                        Quantity: Number(item.Line.Quantity),
                        UnitPrice: unitPrice,
                        CapExceeded: capExceeded,
                    });

                    if (capExceeded) {
                        // C-3(a): drop ONLY the over-cap line and ship the rest of the combined order!
                        // F-11: also permanently skip older superseded editions so next run never ships an older edition!
                        let taskID: string | null = null;
                        if (!preview) {
                            try {
                                for (const sup of item.Superseded) {
                                    await this.recordSkipFulfillment(item.Line, sup, 'SupersededByNewerEdition', asOfDay, provider, user);
                                }
                                const fID = await this.recordHoldFulfillment(
                                    item.Line,
                                    item.Product,
                                    'PriceCapExceeded',
                                    null,
                                    null,
                                    unitPrice,
                                    asOfDay,
                                    provider,
                                    user,
                                );
                                taskID = await RaiseStandingOrderReviewTask(
                                    {
                                        StandingOrder: item.StandingOrder,
                                        Title: `Standing Order ${item.StandingOrder.StandingOrderNumber}: price cap exceeded`,
                                        Description: `Engine price ${unitPrice.toFixed(2)} for '${item.Product.Name}' exceeds line MaxUnitPrice ${Number(item.Line.MaxUnitPrice).toFixed(2)}.`,
                                        FulfillmentIDs: [fID],
                                    },
                                    provider,
                                    user,
                                );
                            } catch (err) {
                                failures.push({
                                    StandingOrderID: item.StandingOrder.ID,
                                    Error: err instanceof Error ? err.message : String(err),
                                });
                                continue;
                            }
                        }
                        held.push({
                            StandingOrderID: item.StandingOrder.ID,
                            StandingOrderLineID: item.Line.ID,
                            OrderHeaderID: null,
                            Reason: 'PriceCapExceeded',
                            TaskID: taskID,
                        });
                    } else {
                        shippableItems.push({ Item: item, UnitPrice: unitPrice });
                        if (!g.IsFreeOrder) {
                            estimatedTotal += unitPrice * Number(item.Line.Quantity);
                        }
                    }
                }

                proposedOrders.push({
                    GroupKey: g.Key,
                    CompanyID: g.CompanyID,
                    BillToPersonID: g.BillToPersonID,
                    BillToOrganizationID: g.BillToOrganizationID,
                    ShipToAddressID: g.ShipToAddressID,
                    PaymentMode: g.PaymentMode,
                    IsFreeOrder: g.IsFreeOrder,
                    Lines: proposedLines,
                    Skipped: g.Skipped,
                    EstimatedTotal: Math.round(estimatedTotal * 100) / 100,
                });

                if (preview || shippableItems.length === 0) continue;

                // 5. Place combined order inside a transaction so UQ_StandingOrderFulfillment_Line_Product guarantees single delivery!
                const orderResult = await this.placeGroupOrder(g, shippableItems, asOfDay, provider, user);
                if (orderResult.Placed) {
                    placed.push(orderResult.Placed);
                    placedCount++;
                }
                if (orderResult.Held) {
                    held.push(...orderResult.Held);
                }
                if (orderResult.Failures) {
                    failures.push(...orderResult.Failures);
                }

                // Update LastRunAt on participating standing orders (non-preview only)
                const touchedSOs = new Map(shippableItems.map((si) => [si.Item.StandingOrder.ID.toLowerCase(), si.Item.StandingOrder]));
                for (const so of touchedSOs.values()) {
                    so.LastRunAt = new Date();
                    if (!(await so.Save())) {
                        LogError(`[StandingOrders] Failed to stamp LastRunAt on ${so.ID}: ${so.LatestResult?.CompleteMessage}`);
                    }
                }
            } catch (err) {
                const firstSO = g.Items[0]?.StandingOrder.ID ?? 'unknown';
                failures.push({ StandingOrderID: firstSO, Error: err instanceof Error ? err.message : String(err) });
            }
        }

        return {
            Success: failures.length === 0,
            Message: preview
                ? `Preview complete: ${proposedOrders.length} proposed order(s).`
                : `Standing order run complete: ${placed.length} placed, ${held.length} held, ${failures.length} failed.`,
            ProposedOrders: proposedOrders,
            Placed: placed,
            Held: held,
            Failures: failures,
        };
    }

    private async placeGroupOrder(
        g: {
            CompanyID: string;
            BillToPersonID: string | null;
            BillToOrganizationID: string | null;
            ShipToPersonID: string | null;
            ShipToOrganizationID: string | null;
            ShipToAddressID: string;
            BillToAddressID: string | null;
            PaymentMode: StandingOrderPaymentMode;
            IsFreeOrder: boolean;
            FreeOrderReason: string | null;
            CustomerPaymentMethodID: string | null;
            PaymentTermsTypeID: string | null;
            SalesRepUserID: string | null;
        },
        shippableItems: Array<{
            Item: {
                StandingOrder: mjBizAppsOrdersStandingOrderEntity;
                Line: mjBizAppsOrdersStandingOrderLineEntity;
                Product: EditionProductFacts;
                Superseded: EditionProductFacts[];
            };
            UnitPrice: number;
        }>,
        asOfDay: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<{
        Placed?: OrdersRunStandingOrdersOutput['Placed'][number];
        Held?: OrdersRunStandingOrdersOutput['Held'];
        Failures?: OrdersRunStandingOrdersOutput['Failures'];
    }> {
        const dbProvider = provider as unknown as DatabaseProviderBase;
        const hasTx = typeof dbProvider.BeginTransaction === 'function';

        // Create Draft OrderHeader + OrderLines + StandingOrderFulfillment rows inside ONE transaction
        if (hasTx) await dbProvider.BeginTransaction();
        let order: OrderHeaderEntity;
        const createdFulfillments: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];

        try {
            order = await provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, user);
            order.NewRecord();
            order.CompanyID = g.CompanyID;
            order.OrderType = 'Sale';
            order.Status = 'Draft';
            order.OrderDate = new Date(`${asOfDay}T00:00:00.000Z`);
            order.BillToPersonID = g.BillToPersonID;
            order.BillToOrganizationID = g.BillToOrganizationID;
            order.ShipToPersonID = g.ShipToPersonID;
            order.ShipToOrganizationID = g.ShipToOrganizationID;
            order.ShipToAddressID = g.ShipToAddressID;
            order.BillToAddressID = g.BillToAddressID;
            order.SalesRepUserID = g.SalesRepUserID;
            SetSystemOrderOrigin(order, 'StandingOrder');

            if (g.PaymentMode === 'Free') {
                MarkSystemFreeOrder(order, g.FreeOrderReason ?? 'Standing order complimentary edition');
            } else if (g.PaymentMode === 'InvoiceTerms') {
                order.PaymentTermsTypeID = g.PaymentTermsTypeID;
            }

            const propagatedGiftNotes = PropagateStandingOrderGiftNotes(
                shippableItems.map(({ Item }) => ({
                    Header: Item.StandingOrder,
                    Line: Item.Line,
                })),
            );
            order.GiftMessage = propagatedGiftNotes.OrderHeader.GiftMessage;
            order.GiftCardSignature = propagatedGiftNotes.OrderHeader.GiftCardSignature;

            for (let idx = 0; idx < shippableItems.length; idx++) {
                const { Item } = shippableItems[idx];
                const lineGift = propagatedGiftNotes.OrderLines[idx];
                const line = await order.Lines.Create();
                line.ProductID = Item.Product.ID;
                line.Quantity = Number(Item.Line.Quantity);
                line.ShipToAddressID = g.ShipToAddressID;
                line.GiftMessage = lineGift.GiftMessage;
                line.GiftCardSignature = lineGift.GiftCardSignature;
            }

            if (!(await order.Save())) {
                throw new Error(`Could not save Draft standing order: ${order.LatestResult?.CompleteMessage ?? 'unknown error'}`);
            }

            // Insert StandingOrderFulfillment inside the SAME transaction (UQ_StandingOrderFulfillment_Line_Product!)
            for (let i = 0; i < shippableItems.length; i++) {
                const { Item, UnitPrice } = shippableItems[i];
                const savedLine = order.Lines.Items[i];

                // Permanently skip older superseded editions
                for (const sup of Item.Superseded) {
                    await this.recordSkipFulfillment(Item.Line, sup, 'SupersededByNewerEdition', asOfDay, provider, user);
                }

                const sof = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                    STANDING_ORDER_FULFILLMENT_ENTITY,
                    user,
                );
                sof.NewRecord();
                sof.StandingOrderLineID = Item.Line.ID;
                sof.FulfilledProductID = Item.Product.ID;
                sof.EditionNumber = Item.Product.EditionNumber ?? null;
                sof.Status = 'Ordered';
                sof.OrderHeaderID = order.ID;
                sof.OrderLineID = savedLine?.ID ?? null;
                sof.Quantity = Number(Item.Line.Quantity);
                sof.UnitPrice = UnitPrice;
                sof.RunAsOfDate = new Date(`${asOfDay}T00:00:00.000Z`);
                sof.ProcessedAt = new Date();
                if (!(await sof.Save())) {
                    throw new Error(
                        `Could not claim StandingOrderFulfillment slot (possible concurrent run): ${sof.LatestResult?.CompleteMessage}`,
                    );
                }
                createdFulfillments.push(sof);
            }

            if (hasTx) await dbProvider.CommitTransaction();
        } catch (err) {
            if (hasTx) {
                try {
                    await dbProvider.RollbackTransaction();
                } catch {
                    // ignore rollback failure
                }
            }
            throw err;
        }

        // Mode 1 (Free) and Mode 3 (InvoiceTerms): confirm immediately!
        // F-6 & F-9: Use HoldReason 'OrderConfirmFailed' (not 'PaymentOutcomeUnknown') so Retry can
        // re-confirm cleanly without attempting a gateway charge!
        if (g.PaymentMode === 'Free' || g.PaymentMode === 'InvoiceTerms') {
            order.Status = 'Confirmed';
            if (!(await order.Save())) {
                const msg = order.LatestResult?.CompleteMessage ?? 'Order confirmation failed';
                const heldList = await this.holdDraftOrderOnly(
                    order,
                    createdFulfillments,
                    shippableItems.map((s) => s.Item.StandingOrder),
                    'OrderConfirmFailed',
                    `Order confirmation failed (${g.PaymentMode}): ${msg}`,
                    provider,
                    user,
                );
                return { Held: heldList, Failures: [{ StandingOrderID: shippableItems[0].Item.StandingOrder.ID, Error: msg }] };
            }
            return {
                Placed: {
                    OrderHeaderID: order.ID,
                    OrderNumber: order.OrderNumber,
                    Status: 'Confirmed',
                    Charged: false,
                    PaymentMode: g.PaymentMode,
                },
            };
        }

        // Mode 2 (SavedCard): off-session charge FIRST, then confirm & capture (nothing ships unpaid!)
        const chargeTotal = Number(order.TotalGross ?? 0);
        if (chargeTotal <= 0) {
            order.Status = 'Confirmed';
            if (!(await order.Save())) {
                const msg = order.LatestResult?.CompleteMessage ?? 'Zero-total SavedCard order confirmation failed';
                const heldList = await this.holdDraftOrderOnly(
                    order,
                    createdFulfillments,
                    shippableItems.map((s) => s.Item.StandingOrder),
                    'OrderConfirmFailed',
                    msg,
                    provider,
                    user,
                );
                return { Held: heldList, Failures: [{ StandingOrderID: shippableItems[0].Item.StandingOrder.ID, Error: msg }] };
            }
            return {
                Placed: {
                    OrderHeaderID: order.ID,
                    OrderNumber: order.OrderNumber,
                    Status: 'Confirmed',
                    Charged: false,
                    PaymentMode: 'SavedCard',
                },
            };
        }

        // Verify saved payment method is still active and load its PaymentDetail gateway token
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const cpmRes = await rv.RunView<{ ID: string; IsActive: boolean; PaymentDetailID: string }>(
            {
                EntityName: CUSTOMER_PAYMENT_METHOD_ENTITY,
                ExtraFilter: `ID = '${RequireUUID(g.CustomerPaymentMethodID!, 'CustomerPaymentMethodID')}'`,
                Fields: ['ID', 'IsActive', 'PaymentDetailID'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        const cpm = cpmRes.Results?.[0];
        if (!cpm || !cpm.IsActive) {
            const heldList = await this.holdDraftOrderAndPauseSOs(
                order,
                createdFulfillments,
                shippableItems.map((s) => s.Item.StandingOrder),
                'CardInactive',
                'Saved payment method is inactive.',
                provider,
                user,
            );
            return { Held: heldList };
        }

        const pdRes = await rv.RunView<{
            ID: string;
            PaymentProviderID: string | null;
            ProviderCustomerRef: string | null;
            ProviderInstrumentRef: string | null;
        }>(
            {
                EntityName: PAYMENT_DETAIL_ENTITY,
                ExtraFilter: `ID = '${RequireUUID(cpm.PaymentDetailID, 'PaymentDetailID')}'`,
                Fields: ['ID', 'PaymentProviderID', 'ProviderCustomerRef', 'ProviderInstrumentRef'],
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        const pd = pdRes.Results?.[0];
        if (!pd?.PaymentProviderID || !pd.ProviderInstrumentRef) {
            const heldList = await this.holdDraftOrderAndPauseSOs(
                order,
                createdFulfillments,
                shippableItems.map((s) => s.Item.StandingOrder),
                'CardInactive',
                'Saved payment method lacks a valid PaymentProviderID or ProviderInstrumentRef.',
                provider,
                user,
            );
            return { Held: heldList };
        }

        try {
            const intentRes = await OpenPaymentIntent(
                {
                    PaymentProviderID: pd.PaymentProviderID,
                    Amount: chargeTotal,
                    CurrencyCode: SUPPORTED_PAYMENT_CURRENCY,
                    OrderHeaderID: order.ID,
                    BillToPersonID: g.BillToPersonID,
                    BillToOrganizationID: g.BillToPersonID ? null : g.BillToOrganizationID,
                    ProviderCustomerRef: pd.ProviderCustomerRef,
                    ProviderInstrumentRef: pd.ProviderInstrumentRef,
                    IdempotencyKey: `so:${order.ID}:${asOfDay}`,
                    Description: `Standing order ${order.OrderNumber}`,
                },
                provider,
                user,
            );

            if (intentRes.Success && intentRes.Status === 'Succeeded' && intentRes.PaymentIntentID) {
                order.Status = 'Confirmed';
                if (!(await order.Save())) {
                    const confirmErr = order.LatestResult?.CompleteMessage ?? 'Order confirm failed after charge succeeded';
                    const heldList = await this.holdDraftOrderOnly(
                        order,
                        createdFulfillments,
                        shippableItems.map((s) => s.Item.StandingOrder),
                        'PaymentOutcomeUnknown',
                        `CRITICAL: Gateway charge ${intentRes.PaymentIntentID} succeeded ${formatChargedCpmTag(g.CustomerPaymentMethodID, intentRes.PaymentIntentID)}, but order confirmation failed: ${confirmErr}`,
                        provider,
                        user,
                    );
                    return { Held: heldList, Failures: [{ StandingOrderID: shippableItems[0].Item.StandingOrder.ID, Error: confirmErr }] };
                }
                const cap = new CapturePaymentOperation();
                const capRes = await cap.ExecuteServer(
                    {
                        Amount: chargeTotal,
                        ReceivingCompanyID: g.CompanyID,
                        BillToOrganizationID: g.BillToOrganizationID ?? undefined,
                        BillToPersonID: g.BillToPersonID ?? undefined,
                        PaymentIntentID: intentRes.PaymentIntentID,
                        TenderCode: 'CreditCard',
                        PaymentDate: asOfDay,
                        Reference: `Standing order ${order.OrderNumber}`,
                        Allocations: [{ OrderHeaderID: order.ID, Amount: chargeTotal }],
                        PaymentDetail: {
                            PaymentProviderID: pd.PaymentProviderID,
                            ProviderInstrumentRef: pd.ProviderInstrumentRef,
                            SourceCustomerPaymentMethodID: g.CustomerPaymentMethodID!,
                        },
                        IdempotencyKey: `so-capture:${intentRes.PaymentIntentID}`,
                    },
                    { provider, user, emitProgress: () => undefined },
                );
                // F-8: Check CapturePaymentOperation result! Never report Charged=true if capture failed!
                if (!capRes.Success || !capRes.Output?.Success) {
                    const capErr = capRes.ErrorMessage ?? capRes.Output?.Message ?? 'CapturePayment failed after gateway charge succeeded';
                    const heldList = await this.holdDraftOrderOnly(
                        order,
                        createdFulfillments,
                        shippableItems.map((s) => s.Item.StandingOrder),
                        'PaymentOutcomeUnknown',
                        `CRITICAL: Money taken on PaymentIntent ${intentRes.PaymentIntentID} ${formatChargedCpmTag(g.CustomerPaymentMethodID, intentRes.PaymentIntentID)}, but CapturePayment failed: ${capErr}`,
                        provider,
                        user,
                    );
                    return {
                        Held: heldList,
                        Failures: [{ StandingOrderID: shippableItems[0].Item.StandingOrder.ID, Error: capErr }],
                    };
                }
                return {
                    Placed: {
                        OrderHeaderID: order.ID,
                        OrderNumber: order.OrderNumber,
                        Status: 'Confirmed',
                        Charged: true,
                        PaymentMode: 'SavedCard',
                    },
                };
            }

            // F-8 & F-3 (Cycle 5): Processing (e.g., ACH settlement) is IN-FLIGHT — tag [PendingPaymentIntent:<id>]
            // so Retry can distinguish a settled-Failed ACH from an unrecorded gateway timeout!
            if (intentRes.Success && intentRes.Status === 'Processing') {
                const piTag = intentRes.PaymentIntentID ? `[PendingPaymentIntent:${intentRes.PaymentIntentID}]` : '';
                const heldList = await this.holdDraftOrderOnly(
                    order,
                    createdFulfillments,
                    shippableItems.map((s) => s.Item.StandingOrder),
                    'PaymentOutcomeUnknown',
                    `PaymentIntent ${intentRes.PaymentIntentID ?? ''} is Processing at gateway ${piTag} ${formatChargedCpmTag(g.CustomerPaymentMethodID, intentRes.PaymentIntentID)} (in-flight settlement; standing order remains Active).`.trim(),
                    provider,
                    user,
                );
                return { Held: heldList };
            }

            // F-5 (Cycle 5): Do NOT tag [ChargedCPM] on declines — only succeeded / in-flight charges get tagged!
            const holdReason: StandingOrderHoldReason =
                intentRes.RequiresAuthentication
                    ? 'AuthenticationRequired'
                    : intentRes.Success === false && !intentRes.Reason
                    ? 'PaymentOutcomeUnknown'
                    : 'PaymentDeclined';
            const declineNote =
                holdReason === 'PaymentOutcomeUnknown'
                    ? `${intentRes.Reason ?? 'Off-session charge returned unknown outcome.'} [UnrecordedGatewayAttempt:so:${order.ID}:${asOfDay}]`
                    : (intentRes.Reason ?? `Off-session charge failed (${holdReason}).`);
            const heldList = await this.holdDraftOrderAndPauseSOs(
                order,
                createdFulfillments,
                shippableItems.map((s) => s.Item.StandingOrder),
                holdReason,
                declineNote,
                provider,
                user,
            );
            return { Held: heldList };
        } catch (err) {
            const heldList = await this.holdDraftOrderAndPauseSOs(
                order,
                createdFulfillments,
                shippableItems.map((s) => s.Item.StandingOrder),
                'PaymentOutcomeUnknown',
                `Gateway error (do not auto-retry) [UnrecordedGatewayAttempt:so:${order.ID}:${asOfDay}]: ${err instanceof Error ? err.message : String(err)}`,
                provider,
                user,
            );
            return { Held: heldList };
        }
    }

    /**
     * Hold fulfillments and raise a linked review Task WITHOUT pausing the StandingOrder
     * (used for in-flight ACH Processing, capture-failed-after-charge, or confirm failures).
     */
    private async holdDraftOrderOnly(
        draftOrder: OrderHeaderEntity,
        fulfillments: readonly mjBizAppsOrdersStandingOrderFulfillmentEntity[],
        standingOrders: readonly mjBizAppsOrdersStandingOrderEntity[],
        holdReason: StandingOrderHoldReason,
        detail: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersRunStandingOrdersOutput['Held']> {
        for (const f of fulfillments) {
            f.Status = 'Held';
            f.HoldReason = holdReason;
            f.Notes = detail;
            if (!(await f.Save())) {
                LogError(`[StandingOrders] Failed to save Held fulfillment ${f.ID}: ${f.LatestResult?.CompleteMessage}`);
            }
        }
        const held: OrdersRunStandingOrdersOutput['Held'] = [];
        const uniqueSOs = new Map(standingOrders.map((s) => [s.ID.toLowerCase(), s]));
        for (const so of uniqueSOs.values()) {
            const taskID = await RaiseStandingOrderReviewTask(
                {
                    StandingOrder: so,
                    Title: `Standing Order ${so.StandingOrderNumber}: ${holdReason} (${draftOrder.OrderNumber})`,
                    Description: detail,
                    OrderHeaderID: draftOrder.ID,
                    FulfillmentIDs: fulfillments.map((f) => f.ID),
                },
                provider,
                user,
            );
            held.push({
                StandingOrderID: so.ID,
                OrderHeaderID: draftOrder.ID,
                Reason: holdReason,
                TaskID: taskID,
            });
        }
        return held;
    }

    /**
     * C-3(b)/(c) hold rule for declined / SCA / unknown-outcome / inactive cards:
     *   - Keep OrderHeader in `Draft` (cannot enter `GetFulfillmentQueue`).
     *   - Move StandingOrderFulfillments to `Held` with `HoldReason`.
     *   - Pause the StandingOrder(s) with `PauseSource = 'PaymentFailure'` (checking Save!).
     *   - Create/dedupe `ORDERS_STANDING_ORDER_REVIEW` Task linked via `Task Links`.
     */
    private async holdDraftOrderAndPauseSOs(
        draftOrder: OrderHeaderEntity,
        fulfillments: readonly mjBizAppsOrdersStandingOrderFulfillmentEntity[],
        standingOrders: readonly mjBizAppsOrdersStandingOrderEntity[],
        holdReason: StandingOrderHoldReason,
        detail: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersRunStandingOrdersOutput['Held']> {
        for (const f of fulfillments) {
            f.Status = 'Held';
            f.HoldReason = holdReason;
            f.Notes = detail;
            if (!(await f.Save())) {
                LogError(`[StandingOrders] Failed to save Held fulfillment ${f.ID}: ${f.LatestResult?.CompleteMessage}`);
            }
        }

        const held: OrdersRunStandingOrdersOutput['Held'] = [];
        const uniqueSOs = new Map(standingOrders.map((s) => [s.ID.toLowerCase(), s]));
        for (const so of uniqueSOs.values()) {
            so.Status = 'Paused';
            so.PauseSource = 'PaymentFailure';
            so.PauseReason = `${holdReason}: ${detail}`.slice(0, 500);
            so.PausedAt = new Date();
            so.PausedByUserID = user.ID;
            if (!(await so.Save())) {
                LogError(`[StandingOrders] Failed to pause StandingOrder ${so.ID} on ${holdReason}: ${so.LatestResult?.CompleteMessage}`);
            }

            const taskID = await RaiseStandingOrderReviewTask(
                {
                    StandingOrder: so,
                    Title: `Standing Order ${so.StandingOrderNumber}: ${holdReason} (Draft ${draftOrder.OrderNumber})`,
                    Description: `Order ${draftOrder.OrderNumber} remains Draft (not in fulfillment queue). ${detail}`,
                    OrderHeaderID: draftOrder.ID,
                    FulfillmentIDs: fulfillments.map((f) => f.ID),
                },
                provider,
                user,
            );

            held.push({
                StandingOrderID: so.ID,
                OrderHeaderID: draftOrder.ID,
                Reason: holdReason,
                TaskID: taskID,
            });
        }
        return held;
    }

    private async recordSkipFulfillment(
        line: mjBizAppsOrdersStandingOrderLineEntity,
        product: EditionProductFacts,
        skipReason: 'SupersededByNewerEdition' | 'MaxEditionsReached' | 'ManualSkip',
        asOfDay: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<void> {
        const sof = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
            STANDING_ORDER_FULFILLMENT_ENTITY,
            user,
        );
        sof.NewRecord();
        sof.StandingOrderLineID = line.ID;
        sof.FulfilledProductID = product.ID;
        sof.EditionNumber = product.EditionNumber ?? null;
        sof.Status = 'Skipped';
        sof.SkipReason = skipReason;
        sof.Quantity = Number(line.Quantity);
        sof.RunAsOfDate = new Date(`${asOfDay}T00:00:00.000Z`);
        sof.ProcessedAt = new Date();
        // F-17: Check Save() result and throw on failure so placement transaction rolls back or caller records Failure
        if (!(await sof.Save())) {
            const msg = `Could not persist Skipped StandingOrderFulfillment (${skipReason}) for line ${line.ID}, product ${product.ID}: ${sof.LatestResult?.CompleteMessage ?? 'save failed'}`;
            LogError(`[StandingOrders] ${msg}`);
            throw new Error(msg);
        }
    }

    private async recordHoldFulfillment(
        line: mjBizAppsOrdersStandingOrderLineEntity,
        product: EditionProductFacts,
        holdReason: StandingOrderHoldReason,
        orderHeaderID: string | null,
        orderLineID: string | null,
        unitPrice: number | null,
        asOfDay: string,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<string> {
        const sof = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
            STANDING_ORDER_FULFILLMENT_ENTITY,
            user,
        );
        sof.NewRecord();
        sof.StandingOrderLineID = line.ID;
        sof.FulfilledProductID = product.ID;
        sof.EditionNumber = product.EditionNumber ?? null;
        sof.Status = 'Held';
        sof.HoldReason = holdReason;
        sof.OrderHeaderID = orderHeaderID;
        sof.OrderLineID = orderLineID;
        sof.Quantity = Number(line.Quantity);
        sof.UnitPrice = unitPrice;
        sof.RunAsOfDate = new Date(`${asOfDay}T00:00:00.000Z`);
        sof.ProcessedAt = new Date();
        // F-17: Check Save() result and throw so callers NEVER report a hold with no persisted row
        if (!(await sof.Save())) {
            const msg = `Could not persist Held StandingOrderFulfillment (${holdReason}) for line ${line.ID}, product ${product.ID}: ${sof.LatestResult?.CompleteMessage ?? 'save failed'}`;
            LogError(`[StandingOrders] ${msg}`);
            throw new Error(msg);
        }
        return sof.ID;
    }
}

const CHARGED_CPM_WITH_PI_RE = /\[ChargedCPM:([0-9a-fA-F-]{36}):([^\]]+)\]/g;
const CHARGED_CPM_LEGACY_UNSCOPED_RE = /\[ChargedCPM:([0-9a-fA-F-]{36})\]/g;
const PENDING_PI_RE = /\[PendingPaymentIntent:([^\]]+)\]/g;
const UNRECORDED_ATTEMPT_RE = /\[UnrecordedGatewayAttempt:([^\]]+)\]/;

function appendStandingOrderNote(existing: string | null | undefined, line: string): string {
    const clean = (existing ?? '').trim();
    return clean ? `${clean}\n${line}` : line;
}

/**
 * F-5 (Cycle 5) & F-4 (Cycle 6): Extract the CustomerPaymentMethodID that actually charged `paymentIntentID`.
 * Prefers an exact `[ChargedCPM:<cpmID>:<paymentIntentID>]` match; NEVER falls back to a tag scoped to a
 * different PaymentIntent ID! Only falls back to the last unscoped legacy `[ChargedCPM:<cpmID>]` tag.
 */
function extractChargedCpmID(notes: string | null | undefined, paymentIntentID?: string | null): string | null {
    if (!notes) return null;
    if (paymentIntentID) {
        const target = paymentIntentID.trim().toLowerCase();
        let matched: string | null = null;
        for (const m of notes.matchAll(CHARGED_CPM_WITH_PI_RE)) {
            if (m[2]?.trim().toLowerCase() === target) {
                matched = m[1];
            }
        }
        if (matched) return matched;
    }
    let lastLegacy: string | null = null;
    for (const m of notes.matchAll(CHARGED_CPM_LEGACY_UNSCOPED_RE)) {
        lastLegacy = m[1];
    }
    return lastLegacy;
}

function formatChargedCpmTag(cpmID: string | null | undefined, paymentIntentID?: string | null): string {
    if (!cpmID) return '';
    return paymentIntentID ? `[ChargedCPM:${cpmID}:${paymentIntentID}]` : `[ChargedCPM:${cpmID}]`;
}

function extractPendingPaymentIntentIDs(notes: string | null | undefined): string[] {
    if (!notes) return [];
    const out: string[] = [];
    for (const m of notes.matchAll(PENDING_PI_RE)) {
        if (m[1]) out.push(m[1].trim());
    }
    return out;
}

function hasUnrecordedGatewayAttempt(notes: string | null | undefined): boolean {
    return Boolean(notes && UNRECORDED_ATTEMPT_RE.test(notes));
}

function standingOrderModeSignature(so: mjBizAppsOrdersStandingOrderEntity): string {
    if (so.IsFreeOrder) return 'Free';
    if (so.PaymentTermsTypeID) return `InvoiceTerms:${so.PaymentTermsTypeID.toLowerCase()}`;
    return `SavedCard:${(so.CustomerPaymentMethodID ?? '').toLowerCase()}`;
}

function standingOrderModeLabel(so: mjBizAppsOrdersStandingOrderEntity): string {
    if (so.IsFreeOrder) return 'Free';
    if (so.PaymentTermsTypeID) return 'InvoiceTerms';
    return 'SavedCard';
}

@RegisterClass(BaseRemotableOperation, 'Orders.ResolveStandingOrderHold')
export class ResolveStandingOrderHoldOperation extends OrdersResolveStandingOrderHoldOperationBase {
    protected async InternalExecute(
        input: OrdersResolveStandingOrderHoldInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersResolveStandingOrderHoldOutput> {
        const ids = [...new Set((input.StandingOrderFulfillmentIDs ?? []).map((id) => RequireUUID(id, 'StandingOrderFulfillmentID')))];
        const out: OrdersResolveStandingOrderHoldOutput = { Success: true, Resolved: [], Failures: [] };
        if (ids.length === 0) return out;

        const newCpmID = input.NewCustomerPaymentMethodID
            ? RequireUUID(input.NewCustomerPaymentMethodID, 'NewCustomerPaymentMethodID')
            : null;

        const handledOrderRetries = new Set<string>();
        const failedOrderRetryErrors = new Map<string, string>();
        const rv = new RunView(provider as unknown as IRunViewProvider);

        for (const id of ids) {
            try {
                const sof = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                    STANDING_ORDER_FULFILLMENT_ENTITY,
                    user,
                );
                if (!(await sof.Load(id))) {
                    out.Failures.push({ StandingOrderFulfillmentID: id, Error: 'StandingOrderFulfillment not found.' });
                    continue;
                }
                if (sof.Status !== 'Held') {
                    out.Failures.push({
                        StandingOrderFulfillmentID: id,
                        Error: `Fulfillment is in status '${sof.Status}', not 'Held'.`,
                    });
                    continue;
                }

                if (input.Action === 'Skip' || input.Action === 'Cancel') {
                    // F-2 & F-5: Check existing PaymentIntents on the Draft order FIRST!
                    // Refuse Skip/Cancel if any intent is Succeeded or Processing (even if ConfirmNoExistingCharge is set!);
                    // track whether ANY intent (e.g. Failed) exists because FK_PaymentIntent_OrderHeader blocks Draft delete.
                    let hasAnyPaymentIntent = false;
                    if (sof.OrderHeaderID) {
                        const piRes = await rv.RunView<{ ID: string; Status: string }>(
                            {
                                EntityName: PAYMENT_INTENT_ENTITY,
                                ExtraFilter: `OrderHeaderID = '${RequireUUID(sof.OrderHeaderID, 'OrderHeaderID')}'`,
                                Fields: ['ID', 'Status'],
                                ResultType: 'simple',
                            },
                            user,
                        );
                        if (!piRes.Success) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Could not verify payment intents before ${input.Action}: ${piRes.ErrorMessage}`,
                            });
                            continue;
                        }
                        const intents = piRes.Results ?? [];
                        hasAnyPaymentIntent = intents.length > 0;
                        const blocking = intents.find(
                            (pi) => pi.Status === 'Succeeded' || pi.Status === 'Processing',
                        );
                        if (blocking) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Cannot ${input.Action} held fulfillment because PaymentIntent ${blocking.ID} is '${blocking.Status}' on order ${sof.OrderHeaderID}.`,
                            });
                            continue;
                        }
                    }

                    // F-2 (Cycle 4): Never silently delete/skip a PaymentOutcomeUnknown hold without explicit
                    // operator confirmation that the gateway was checked and no charge exists!
                    const isUnknownPaymentOutcome = sof.HoldReason === 'PaymentOutcomeUnknown';
                    if (isUnknownPaymentOutcome && !input.ConfirmNoExistingCharge) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `Cannot ${input.Action} a PaymentOutcomeUnknown hold without ConfirmNoExistingCharge: true confirming the payment gateway has no charge for this order.`,
                        });
                        continue;
                    }

                    // F-2 & F-5: Execute inside ONE transaction: clear OrderLineID & save final fulfillment status FIRST
                    // so FK_SOF_OrderLine is released BEFORE modifying/voiding/deleting the Draft OrderHeader!
                    const newStatus = input.Action === 'Skip' ? 'Skipped' : 'Cancelled';
                    const draftOrderID = sof.OrderHeaderID;
                    const targetOrderLineID = sof.OrderLineID;
                    const dbProvider = provider as unknown as DatabaseProviderBase;
                    const hasTx = typeof dbProvider.BeginTransaction === 'function';

                    if (hasTx) await dbProvider.BeginTransaction();
                    try {
                        let draftOrder: OrderHeaderEntity | null = null;
                        let isLastLineOnDraft = false;
                        if (draftOrderID && targetOrderLineID) {
                            const order = await provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, user);
                            if ((await order.Load(draftOrderID)) && order.Status === 'Draft') {
                                if (!order.Lines.IsLoaded) await order.Lines.Load();
                                const targetLine = order.Lines.Items.find(
                                    (l) => l.ID.toLowerCase() === targetOrderLineID.toLowerCase(),
                                );
                                if (targetLine) {
                                    draftOrder = order;
                                    isLastLineOnDraft = order.Lines.Items.length <= 1;
                                }
                            }
                        }

                        // F-2 (Cycle 4): When resolving a confirmed PaymentOutcomeUnknown hold, ALWAYS void the Draft
                        // order instead of deleting it so the order record remains intact if a charge later surfaces!
                        // Also preserve failed PaymentIntent FK by voiding instead of deleting when any PaymentIntent exists.
                        const mustVoidDraft = hasAnyPaymentIntent || isUnknownPaymentOutcome;
                        const deleteWholeDraft = isLastLineOnDraft && !mustVoidDraft;

                        sof.Status = newStatus;
                        sof.SkipReason = input.Action === 'Skip' ? 'ManualSkip' : null;
                        sof.HoldReason = null;
                        sof.OrderLineID = null;
                        if (deleteWholeDraft) {
                            sof.OrderHeaderID = null;
                        }
                        sof.ResolvedAt = new Date();
                        sof.ResolvedByUserID = user.ID;
                        const confirmTag = isUnknownPaymentOutcome
                            ? `[Operator confirmed no gateway charge exists${input.OperatorConfirmationNote?.trim() ? `: ${input.OperatorConfirmationNote.trim()}` : ''}]`
                            : '';
                        const combinedNotes = [input.Notes?.trim(), confirmTag].filter(Boolean).join(' ');
                        if (combinedNotes) {
                            sof.Notes = appendStandingOrderNote(sof.Notes, combinedNotes);
                        }
                        if (!(await sof.Save())) {
                            throw new Error(`Could not save ${newStatus} fulfillment: ${sof.LatestResult?.CompleteMessage ?? 'save failed'}`);
                        }

                        if (draftOrder && targetOrderLineID) {
                            if (deleteWholeDraft) {
                                // Last line and zero PaymentIntents and not unknown outcome: delete the empty Draft order cleanly
                                if (!(await draftOrder.Delete())) {
                                    throw new Error(
                                        `Could not delete empty Draft order ${draftOrder.OrderNumber}: ${draftOrder.LatestResult?.CompleteMessage ?? 'delete failed'}`,
                                    );
                                }
                            } else if (isLastLineOnDraft && mustVoidDraft) {
                                // F-2: Preserve audit trail / failed PaymentIntent FK by voiding the Draft order instead of deleting it!
                                draftOrder.Status = 'Voided';
                                if (!(await draftOrder.Save())) {
                                    throw new Error(
                                        `Could not void Draft order ${draftOrder.OrderNumber}: ${draftOrder.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                    );
                                }
                            } else {
                                const targetLine = draftOrder.Lines.Items.find(
                                    (l) => l.ID.toLowerCase() === targetOrderLineID.toLowerCase(),
                                );
                                if (targetLine) {
                                    draftOrder.Lines.Remove(targetLine);
                                    if (!(await draftOrder.Save())) {
                                        throw new Error(
                                            `Could not remove skipped/cancelled line from Draft order ${draftOrder.OrderNumber}: ${draftOrder.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                        );
                                    }
                                }
                            }
                        }

                        if (hasTx) await dbProvider.CommitTransaction();
                        out.Resolved.push({
                            StandingOrderFulfillmentID: id,
                            NewStatus: newStatus,
                            OrderHeaderID: sof.OrderHeaderID,
                        });
                    } catch (txErr) {
                        if (hasTx) {
                            try {
                                await dbProvider.RollbackTransaction();
                            } catch {
                                // ignore rollback error
                            }
                        }
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: txErr instanceof Error ? txErr.message : String(txErr),
                        });
                    }
                    continue;
                }

                // Action === 'Retry' (F-5, F-6, F-7, F-10 & F-26)
                if (sof.OrderHeaderID) {
                    const orderKey = sof.OrderHeaderID.toLowerCase();
                    if (handledOrderRetries.has(orderKey)) {
                        // F-5 (Cycle 6): If an earlier fulfillment on this combined order already attempted and failed
                        // within this same call, propagate the failure WITHOUT charging the gateway a second time!
                        const priorErr = failedOrderRetryErrors.get(orderKey);
                        if (priorErr) {
                            out.Failures.push({ StandingOrderFulfillmentID: id, Error: priorErr });
                        }
                        continue;
                    }

                    const order = await provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, user);
                    if (!(await order.Load(sof.OrderHeaderID))) {
                        out.Failures.push({ StandingOrderFulfillmentID: id, Error: `Order ${sof.OrderHeaderID} not found.` });
                        continue;
                    }

                    // Load ALL Held fulfillments pointing at this combined order so they resolve atomically together
                    const siblingHeldRes = await rv.RunView<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                        {
                            EntityName: STANDING_ORDER_FULFILLMENT_ENTITY,
                            ExtraFilter: `OrderHeaderID = '${RequireUUID(order.ID, 'OrderHeaderID')}' AND Status = 'Held'`,
                            ResultType: 'entity_object',
                        },
                        user,
                    );
                    const orderHeldRows = siblingHeldRes.Success && siblingHeldRes.Results?.length ? siblingHeldRes.Results : [sof];

                    const sol = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderLineEntity>(STANDING_ORDER_LINE_ENTITY, user);
                    await sol.Load(sof.StandingOrderLineID);
                    const so = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderEntity>(STANDING_ORDER_ENTITY, user);
                    await so.Load(sol.StandingOrderID);

                    // F-5, F-6 & F-7: Reconcile existing PaymentIntents on this order FIRST (before any payment-mode
                    // conflict check — F-1 Cycle 6: once a Succeeded PaymentIntent exists, the customer has ALREADY paid,
                    // so later standing-order card/mode edits MUST NOT block confirm + capture recovery!).
                    const existingIntentsRes = await rv.RunView<{
                        ID: string;
                        Status: string;
                        PaymentProviderID: string | null;
                        ProviderIntentID: string | null;
                    }>(
                        {
                            EntityName: PAYMENT_INTENT_ENTITY,
                            ExtraFilter: `OrderHeaderID = '${RequireUUID(order.ID, 'OrderHeaderID')}'`,
                            Fields: ['ID', 'Status', 'PaymentProviderID', 'ProviderIntentID'],
                            ResultType: 'simple',
                        },
                        user,
                    );
                    if (!existingIntentsRes.Success) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `Could not reconcile existing payment intents for order ${order.OrderNumber}: ${existingIntentsRes.ErrorMessage}`,
                        });
                        continue;
                    }
                    const existingIntents = existingIntentsRes.Results ?? [];
                    const processingIntent = existingIntents.find((pi) => pi.Status === 'Processing');
                    if (processingIntent) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `PaymentIntent ${processingIntent.ID} is still Processing at the gateway; cannot retry charge.`,
                        });
                        continue;
                    }
                    const succeededIntent = existingIntents.find((pi) => pi.Status === 'Succeeded');
                    const failedIntentIDs = new Set(
                        existingIntents.filter((pi) => pi.Status === 'Failed').map((pi) => pi.ID.toLowerCase()),
                    );

                    // F-1 (Cycle 5 & Cycle 6): Load all parent StandingOrders on a combined Draft and check for
                    // payment-mode conflicts ONLY when no PaymentIntent has succeeded yet!
                    const parentStandingOrders = new Map<string, mjBizAppsOrdersStandingOrderEntity>();
                    parentStandingOrders.set(so.ID.toLowerCase(), so);
                    if (!succeededIntent) {
                        const uniqueSolIDs = [...new Set(orderHeldRows.map((r) => r.StandingOrderLineID).filter(Boolean))];
                        for (const heldSolID of uniqueSolIDs) {
                            if (heldSolID.toLowerCase() === sol.ID.toLowerCase()) continue;
                            const otherSol = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderLineEntity>(STANDING_ORDER_LINE_ENTITY, user);
                            if (!(await otherSol.Load(heldSolID))) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: `Could not load sibling StandingOrderLine ${heldSolID} on combined order ${order.OrderNumber}.`,
                                });
                                parentStandingOrders.clear();
                                break;
                            }
                            const otherSoKey = otherSol.StandingOrderID.toLowerCase();
                            if (!parentStandingOrders.has(otherSoKey)) {
                                const otherSo = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderEntity>(STANDING_ORDER_ENTITY, user);
                                if (!(await otherSo.Load(otherSol.StandingOrderID))) {
                                    out.Failures.push({
                                        StandingOrderFulfillmentID: id,
                                        Error: `Could not load sibling StandingOrder ${otherSol.StandingOrderID} on combined order ${order.OrderNumber}.`,
                                    });
                                    parentStandingOrders.clear();
                                    break;
                                }
                                parentStandingOrders.set(otherSoKey, otherSo);
                            }
                        }
                        if (parentStandingOrders.size === 0) continue;

                        const distinctModeSignatures = new Set(
                            [...parentStandingOrders.values()].map((parent) => standingOrderModeSignature(parent)),
                        );
                        if (distinctModeSignatures.size > 1) {
                            const summary = [...parentStandingOrders.values()]
                                .map((parent) => `${parent.StandingOrderNumber || parent.ID} (${standingOrderModeLabel(parent)})`)
                                .join(' vs ');
                            const errMsg = `Combined Draft order ${order.OrderNumber} spans standing orders with conflicting payment modes (${summary}); align their payment modes or resolve each held line separately via Skip/Cancel.`;
                            handledOrderRetries.add(orderKey);
                            failedOrderRetryErrors.set(orderKey, errMsg);
                            out.Failures.push({ StandingOrderFulfillmentID: id, Error: errMsg });
                            continue;
                        }
                    }

                    // F-6: Allow order.Status === 'Confirmed' ONLY when a Succeeded intent exists that needs
                    // idempotent CapturePayment completion (the charge-succeeded-but-capture-failed recovery path)!
                    const isCaptureOnlyRecovery = order.Status === 'Confirmed' && Boolean(succeededIntent);
                    if (order.Status !== 'Draft' && !isCaptureOnlyRecovery) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `Order ${order.OrderNumber} is in status '${order.Status}' without an unbooked Succeeded PaymentIntent; cannot retry.`,
                        });
                        continue;
                    }

                    // F-2 (Cycle 5): Only skip charging on OrderConfirmFailed when the standing order's CURRENT mode
                    // does NOT require a card charge (i.e. Free or InvoiceTerms). Switching Free/Invoice -> SavedCard
                    // must charge the card!
                    const isConfirmOnlyRecovery =
                        !succeededIntent &&
                        orderHeldRows.every((r) => r.HoldReason === 'OrderConfirmFailed') &&
                        (so.IsFreeOrder || Boolean(so.PaymentTermsTypeID));

                    // F-1 (Cycle 4) & F-3 (Cycle 5): Distinguish two PaymentOutcomeUnknown cases cleanly:
                    //   (a) Known in-flight PaymentIntent (`[PendingPaymentIntent:<id>]`) that settled `Failed` with NO
                    //       `[UnrecordedGatewayAttempt:...]` -> known decline, safe to Retry automatically!
                    //   (b) Gateway timeout / unrecorded attempt (or untagged PaymentOutcomeUnknown) -> refuse blind
                    //       recharge UNLESS operator explicitly supplies `ConfirmNoExistingCharge: true`!
                    const unknownRows = orderHeldRows.filter((r) => r.HoldReason === 'PaymentOutcomeUnknown');
                    let retryUnknownConfirmedNote: string | null = null;
                    if (!isConfirmOnlyRecovery && !succeededIntent && unknownRows.length > 0) {
                        const allResolvedFailedPendingIntent = unknownRows.every((r) => {
                            if (hasUnrecordedGatewayAttempt(r.Notes)) return false;
                            const pendingIDs = extractPendingPaymentIntentIDs(r.Notes);
                            return (
                                pendingIDs.length > 0 &&
                                pendingIDs.every((piId) => failedIntentIDs.has(piId.toLowerCase()))
                            );
                        });
                        if (!allResolvedFailedPendingIntent) {
                            if (!input.ConfirmNoExistingCharge) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: 'PaymentOutcomeUnknown cannot be automatically re-charged; verify the payment gateway and either pass ConfirmNoExistingCharge: true (if no charge exists) or record the settled PaymentIntent so Retry can run capture recovery.',
                                });
                                continue;
                            }
                            const noteSuffix = input.OperatorConfirmationNote?.trim()
                                ? `: ${input.OperatorConfirmationNote.trim()}`
                                : '';
                            retryUnknownConfirmedNote = `[Operator confirmed no gateway charge exists before Retry${noteSuffix}]`;
                        }
                    }

                    // Preserve the original card before optionally updating SO for a fresh charge (F-5)
                    const originalCpmID = so.CustomerPaymentMethodID;
                    const cpmID = newCpmID ?? originalCpmID;
                    if (newCpmID && !succeededIntent) {
                        for (const parentSo of parentStandingOrders.values()) {
                            parentSo.CustomerPaymentMethodID = newCpmID;
                            if (!(await parentSo.Save())) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: `Could not update StandingOrder payment method: ${parentSo.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                });
                                parentStandingOrders.clear();
                                break;
                            }
                        }
                        if (parentStandingOrders.size === 0) continue;
                    }

                    // F-3 (Cycle 4) & F-2 (Cycle 5): Synchronize Draft order with StandingOrder's CURRENT payment mode
                    // across ALL three modes (Free, InvoiceTerms, AND SavedCard) when no charge has succeeded yet!
                    if (order.Status === 'Draft' && !succeededIntent) {
                        if (so.IsFreeOrder) {
                            order.IsFreeOrder = true;
                            order.FreeOrderReason = so.FreeOrderReason?.trim() || 'Standing order switched to free';
                            order.PaymentTermsTypeID = null;
                            if (order.Lines) {
                                if (!order.Lines.IsLoaded) await order.Lines.Load();
                                for (const line of order.Lines.Items) {
                                    line.DiscountPct = 1;
                                    line.DiscountAmount = 0;
                                    line.LineTotalNet = 0;
                                    line.LineTax = 0;
                                    line.LineTotalGross = 0;
                                }
                            }
                            order.TotalGross = 0;
                            const syncedFreeOk = await WithSystemFreeOrder(async () => order.Save());
                            if (!syncedFreeOk) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: `Could not convert Draft order ${order.OrderNumber} to Free mode: ${order.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                });
                                continue;
                            }
                        } else if (so.PaymentTermsTypeID) {
                            const wasFree = Boolean(order.IsFreeOrder);
                            order.PaymentTermsTypeID = so.PaymentTermsTypeID;
                            if (wasFree) {
                                order.IsFreeOrder = false;
                                order.FreeOrderReason = null;
                                if (order.Lines) {
                                    if (!order.Lines.IsLoaded) await order.Lines.Load();
                                    let recomputedGross = 0;
                                    for (const line of order.Lines.Items) {
                                        const gross = Number(line.UnitPrice ?? 0) * Number(line.Quantity ?? 1);
                                        line.DiscountPct = 0;
                                        line.DiscountAmount = 0;
                                        line.LineTotalNet = gross;
                                        line.LineTotalGross = gross + Number(line.LineTax ?? 0);
                                        recomputedGross += Number(line.LineTotalGross);
                                    }
                                    order.TotalGross = recomputedGross;
                                }
                            }
                            if (!(await order.Save())) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: `Could not apply Invoice PaymentTermsTypeID to Draft order ${order.OrderNumber}: ${order.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                });
                                continue;
                            }
                        } else if (cpmID && (order.IsFreeOrder || order.PaymentTermsTypeID != null)) {
                            // F-2 (Cycle 5): Switched Free -> SavedCard or InvoiceTerms -> SavedCard!
                            const wasFree = Boolean(order.IsFreeOrder);
                            order.IsFreeOrder = false;
                            order.FreeOrderReason = null;
                            order.PaymentTermsTypeID = null;
                            if (wasFree && order.Lines) {
                                if (!order.Lines.IsLoaded) await order.Lines.Load();
                                let recomputedGross = 0;
                                for (const line of order.Lines.Items) {
                                    const gross = Number(line.UnitPrice ?? 0) * Number(line.Quantity ?? 1);
                                    line.DiscountPct = 0;
                                    line.DiscountAmount = 0;
                                    line.LineTotalNet = gross;
                                    line.LineTotalGross = gross + Number(line.LineTax ?? 0);
                                    recomputedGross += Number(line.LineTotalGross);
                                }
                                order.TotalGross = recomputedGross;
                            }
                            if (!(await order.Save())) {
                                out.Failures.push({
                                    StandingOrderFulfillmentID: id,
                                    Error: `Could not convert Draft order ${order.OrderNumber} to SavedCard mode: ${order.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                });
                                continue;
                            }
                        }
                    }

                    const today = (await CalendarDayOrToday(null, provider, user)).toISOString().slice(0, 10);
                    let intentIdToCapture: string | null = succeededIntent?.ID ?? null;
                    let captureDetail: {
                        PaymentProviderID: string;
                        ProviderInstrumentRef?: string;
                        SourceCustomerPaymentMethodID?: string;
                    } | null = null;

                    if (succeededIntent) {
                        // F-5 & F-7: A Succeeded PaymentIntent ALREADY took money -> ALWAYS build captureDetail from
                        // the exact card recorded for THIS PaymentIntent (`[ChargedCPM:<id>:<piId>]`, or last tag).
                        // If no charged CPM was recorded, leave instrument fields omitted rather than substituting
                        // the standing order's *current* CustomerPaymentMethodID!
                        let providerID = succeededIntent.PaymentProviderID ?? null;
                        let instrumentRef: string | undefined;
                        let sourceCpmID: string | undefined;
                        const recordedChargedCpmID =
                            orderHeldRows
                                .map((r) => extractChargedCpmID(r.Notes, succeededIntent.ID))
                                .find((v) => Boolean(v)) ?? null;
                        if (recordedChargedCpmID) {
                            const origCpmRes = await rv.RunView<{ ID: string; PaymentDetailID: string }>(
                                {
                                    EntityName: CUSTOMER_PAYMENT_METHOD_ENTITY,
                                    ExtraFilter: `ID = '${RequireUUID(recordedChargedCpmID, 'CustomerPaymentMethodID')}'`,
                                    Fields: ['ID', 'PaymentDetailID'],
                                    MaxRows: 1,
                                    ResultType: 'simple',
                                },
                                user,
                            );
                            const origPdID = origCpmRes.Success ? origCpmRes.Results?.[0]?.PaymentDetailID : undefined;
                            if (origPdID) {
                                const origPdRes = await rv.RunView<{
                                    PaymentProviderID: string | null;
                                    ProviderInstrumentRef: string | null;
                                }>(
                                    {
                                        EntityName: PAYMENT_DETAIL_ENTITY,
                                        ExtraFilter: `ID = '${RequireUUID(origPdID, 'PaymentDetailID')}'`,
                                        Fields: ['PaymentProviderID', 'ProviderInstrumentRef'],
                                        MaxRows: 1,
                                        ResultType: 'simple',
                                    },
                                    user,
                                );
                                const origPd = origPdRes.Success ? origPdRes.Results?.[0] : undefined;
                                if (!providerID && origPd?.PaymentProviderID) providerID = origPd.PaymentProviderID;
                                if (origPd?.ProviderInstrumentRef) instrumentRef = origPd.ProviderInstrumentRef;
                                sourceCpmID = recordedChargedCpmID;
                            }
                        }
                        if (!providerID) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Succeeded PaymentIntent ${succeededIntent.ID} has no PaymentProviderID; cannot book capture.`,
                            });
                            continue;
                        }
                        captureDetail = {
                            PaymentProviderID: providerID,
                            ...(instrumentRef ? { ProviderInstrumentRef: instrumentRef } : {}),
                            ...(sourceCpmID ? { SourceCustomerPaymentMethodID: sourceCpmID } : {}),
                        };
                    } else if (!isConfirmOnlyRecovery && !so.IsFreeOrder && !so.PaymentTermsTypeID && cpmID && Number(order.TotalGross ?? 0) > 0) {
                        const cpmRes = await rv.RunView<{ ID: string; IsActive: boolean; PaymentDetailID: string }>(
                            {
                                EntityName: CUSTOMER_PAYMENT_METHOD_ENTITY,
                                ExtraFilter: `ID = '${RequireUUID(cpmID, 'CustomerPaymentMethodID')}'`,
                                Fields: ['ID', 'IsActive', 'PaymentDetailID'],
                                MaxRows: 1,
                                ResultType: 'simple',
                            },
                            user,
                        );
                        const cpmRow = cpmRes.Results?.[0];
                        if (!cpmRow || !cpmRow.IsActive) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: 'CustomerPaymentMethod is inactive; provide an active NewCustomerPaymentMethodID.',
                            });
                            continue;
                        }
                        const pdID = cpmRow.PaymentDetailID;
                        const pdRes = pdID
                            ? await rv.RunView<{
                                  PaymentProviderID: string | null;
                                  ProviderCustomerRef: string | null;
                                  ProviderInstrumentRef: string | null;
                              }>(
                                  {
                                      EntityName: PAYMENT_DETAIL_ENTITY,
                                      ExtraFilter: `ID = '${RequireUUID(pdID, 'PaymentDetailID')}'`,
                                      Fields: ['PaymentProviderID', 'ProviderCustomerRef', 'ProviderInstrumentRef'],
                                      MaxRows: 1,
                                      ResultType: 'simple',
                                  },
                                  user,
                              )
                            : null;
                        const pd = pdRes?.Results?.[0];
                        if (!pd?.PaymentProviderID || !pd.ProviderInstrumentRef) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: 'CustomerPaymentMethod is missing PaymentProviderID or ProviderInstrumentRef.',
                            });
                            continue;
                        }
                        captureDetail = {
                            PaymentProviderID: pd.PaymentProviderID,
                            ProviderInstrumentRef: pd.ProviderInstrumentRef,
                            SourceCustomerPaymentMethodID: cpmID,
                        };

                        // F-5 (Cycle 6): Mark this order handled BEFORE invoking the gateway so passing multiple
                        // fulfillments from one combined Draft NEVER charges the customer's card twice in one call!
                        handledOrderRetries.add(orderKey);

                        // F-1 (Cycle 4) & F-3 (Cycle 5): Wrap Retry OpenPaymentIntent in its own try/catch so a gateway
                        // timeout/exception transitions ALL held rows to PaymentOutcomeUnknown with
                        // [UnrecordedGatewayAttempt:<key>] in Notes and raises the linked review Task!
                        const attemptNumber = existingIntents.length + 1;
                        const retryIdempotencyKey = `so-retry:${order.ID}:${cpmID}:${attemptNumber}`;
                        let intentRes: Awaited<ReturnType<typeof OpenPaymentIntent>>;
                        try {
                            intentRes = await OpenPaymentIntent(
                                {
                                    PaymentProviderID: pd.PaymentProviderID,
                                    Amount: Number(order.TotalGross),
                                    CurrencyCode: SUPPORTED_PAYMENT_CURRENCY,
                                    OrderHeaderID: order.ID,
                                    BillToPersonID: order.BillToPersonID,
                                    BillToOrganizationID: order.BillToPersonID ? null : order.BillToOrganizationID,
                                    ProviderCustomerRef: pd.ProviderCustomerRef,
                                    ProviderInstrumentRef: pd.ProviderInstrumentRef,
                                    IdempotencyKey: retryIdempotencyKey,
                                    Description: `Retry standing order ${order.OrderNumber}`,
                                },
                                provider,
                                user,
                            );
                        } catch (gwErr) {
                            const gwMsg = gwErr instanceof Error ? gwErr.message : String(gwErr);
                            const unknownDetail = `Retry gateway error (do not auto-retry) [UnrecordedGatewayAttempt:${retryIdempotencyKey}]: ${gwMsg}`;
                            for (const hRow of orderHeldRows) {
                                hRow.Status = 'Held';
                                hRow.HoldReason = 'PaymentOutcomeUnknown';
                                hRow.Notes = appendStandingOrderNote(hRow.Notes, unknownDetail);
                                if (!(await hRow.Save())) {
                                    throw new Error(
                                        `Retry gateway call errored and persisting PaymentOutcomeUnknown failed: ${hRow.LatestResult?.CompleteMessage ?? 'save failed'}`,
                                    );
                                }
                            }
                            await RaiseStandingOrderReviewTask(
                                {
                                    StandingOrder: so,
                                    Title: `Standing Order ${so.StandingOrderNumber}: PaymentOutcomeUnknown on Retry (${order.OrderNumber})`,
                                    Description: unknownDetail,
                                    OrderHeaderID: order.ID,
                                    FulfillmentIDs: orderHeldRows.map((r) => r.ID),
                                },
                                provider,
                                user,
                            );
                            const errMsg = `Retry payment outcome unknown (${retryIdempotencyKey}); held as PaymentOutcomeUnknown for reconciliation: ${gwMsg}`;
                            failedOrderRetryErrors.set(orderKey, errMsg);
                            out.Failures.push({ StandingOrderFulfillmentID: id, Error: errMsg });
                            continue;
                        }
                        // F-4 (Cycle 6): If Retry returns in-flight `Processing` (e.g., ACH), tag every held row with
                        // `[PendingPaymentIntent:<id>]` + `[ChargedCPM:<cpmID>:<id>]` and hold as PaymentOutcomeUnknown
                        // so subsequent settlement captures with THIS payment method (never an earlier failed one)!
                        if (intentRes.Success && intentRes.Status === 'Processing' && intentRes.PaymentIntentID) {
                            const procNote = `Retry PaymentIntent ${intentRes.PaymentIntentID} is Processing at gateway [PendingPaymentIntent:${intentRes.PaymentIntentID}] ${formatChargedCpmTag(cpmID, intentRes.PaymentIntentID)}`;
                            for (const hRow of orderHeldRows) {
                                hRow.Status = 'Held';
                                hRow.HoldReason = 'PaymentOutcomeUnknown';
                                hRow.Notes = appendStandingOrderNote(hRow.Notes, procNote);
                                await hRow.Save();
                            }
                            const errMsg = `Retry PaymentIntent ${intentRes.PaymentIntentID} is Processing at the gateway; waiting for settlement.`;
                            failedOrderRetryErrors.set(orderKey, errMsg);
                            out.Failures.push({ StandingOrderFulfillmentID: id, Error: errMsg });
                            continue;
                        }
                        if (!intentRes.Success || intentRes.Status !== 'Succeeded' || !intentRes.PaymentIntentID) {
                            const errMsg = intentRes.Reason ?? `Retry card charge returned status '${intentRes.Status}'.`;
                            failedOrderRetryErrors.set(orderKey, errMsg);
                            out.Failures.push({ StandingOrderFulfillmentID: id, Error: errMsg });
                            continue;
                        }
                        intentIdToCapture = intentRes.PaymentIntentID;
                    }

                    // F-3 (Cycle 4): Invariant guard — NEVER confirm a non-free, positive-total Draft order
                    // without a captured payment unless the standing order is in InvoiceTerms mode!
                    if (
                        order.Status === 'Draft' &&
                        !order.IsFreeOrder &&
                        Number(order.TotalGross ?? 0) > 0 &&
                        !intentIdToCapture &&
                        !so.PaymentTermsTypeID
                    ) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `Refused to confirm non-free positive-total Draft order ${order.OrderNumber} ($${Number(order.TotalGross ?? 0).toFixed(2)}) without a payment charge or Invoice PaymentTermsTypeID.`,
                        });
                        continue;
                    }

                    // Confirm order ONLY when still Draft (skip on F-6 capture-only recovery for already-Confirmed orders!)
                    // F-10: If parent standing order is free, confirm inside WithSystemFreeOrder so operators resolving
                    // an OrderConfirmFailed hold are not blocked by the interactive FreeOrder authorization gate!
                    if (order.Status === 'Draft') {
                        order.Status = 'Confirmed';
                        const confirmedOk = so.IsFreeOrder
                            ? await WithSystemFreeOrder(async () => order.Save())
                            : await order.Save();
                        if (!confirmedOk) {
                            if (intentIdToCapture && captureDetail?.SourceCustomerPaymentMethodID) {
                                // Persist exact [ChargedCPM:<cpmID>:<piID>] tag so follow-up Retry recovers the exact card (F-5 Cycle 5)
                                const tagNote = `Gateway charge ${intentIdToCapture} succeeded ${formatChargedCpmTag(captureDetail.SourceCustomerPaymentMethodID, intentIdToCapture)}, confirm failed.`;
                                for (const hRow of orderHeldRows) {
                                    hRow.HoldReason = 'PaymentOutcomeUnknown';
                                    hRow.Notes = appendStandingOrderNote(hRow.Notes, tagNote);
                                    await hRow.Save();
                                }
                            }
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Order confirmation failed: ${order.LatestResult?.CompleteMessage ?? 'save failed'}`,
                            });
                            continue;
                        }
                    }

                    // F-5: When ANY intent succeeded (prior or just-charged), CapturePayment is MANDATORY!
                    if (intentIdToCapture) {
                        if (!captureDetail) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Cannot resolve hold for order ${order.OrderNumber}: PaymentIntent ${intentIdToCapture} succeeded but capture metadata is missing.`,
                            });
                            continue;
                        }
                        const cap = new CapturePaymentOperation();
                        const capRes = await cap.ExecuteServer(
                            {
                                Amount: Number(order.TotalGross),
                                ReceivingCompanyID: order.CompanyID,
                                BillToOrganizationID: order.BillToOrganizationID ?? undefined,
                                BillToPersonID: order.BillToPersonID ?? undefined,
                                PaymentIntentID: intentIdToCapture,
                                TenderCode: 'CreditCard',
                                PaymentDate: today,
                                Reference: `Retry standing order ${order.OrderNumber}`,
                                Allocations: [{ OrderHeaderID: order.ID, Amount: Number(order.TotalGross) }],
                                PaymentDetail: captureDetail,
                                IdempotencyKey: `so-capture:${intentIdToCapture}`,
                            },
                            { provider, user, emitProgress: () => undefined },
                        );
                        if (!capRes.Success || !capRes.Output?.Success) {
                            if (captureDetail.SourceCustomerPaymentMethodID) {
                                const tagNote = `Gateway charge ${intentIdToCapture} succeeded ${formatChargedCpmTag(captureDetail.SourceCustomerPaymentMethodID, intentIdToCapture)}, capture failed.`;
                                for (const hRow of orderHeldRows) {
                                    hRow.HoldReason = 'PaymentOutcomeUnknown';
                                    hRow.Notes = appendStandingOrderNote(hRow.Notes, tagNote);
                                    await hRow.Save();
                                }
                            }
                            out.Failures.push({
                                StandingOrderFulfillmentID: id,
                                Error: `Order confirmed, but CapturePayment failed: ${capRes.ErrorMessage ?? capRes.Output?.Message ?? 'capture failed'}`,
                            });
                            continue;
                        }
                    }

                    // Mark ALL held rows for this combined order as Ordered together
                    handledOrderRetries.add(orderKey);
                    for (const hRow of orderHeldRows) {
                        hRow.Status = 'Ordered';
                        hRow.HoldReason = null;
                        hRow.ResolvedAt = new Date();
                        hRow.ResolvedByUserID = user.ID;
                        const combinedRetryNotes = [input.Notes?.trim(), retryUnknownConfirmedNote].filter(Boolean).join(' ');
                        if (combinedRetryNotes) hRow.Notes = appendStandingOrderNote(hRow.Notes, combinedRetryNotes);
                        if (!(await hRow.Save())) {
                            out.Failures.push({
                                StandingOrderFulfillmentID: hRow.ID,
                                Error: `Order ${order.OrderNumber} confirmed, but saving Ordered status failed: ${hRow.LatestResult?.CompleteMessage ?? 'save failed'}`,
                            });
                            continue;
                        }
                        out.Resolved.push({
                            StandingOrderFulfillmentID: hRow.ID,
                            NewStatus: 'Ordered',
                            OrderHeaderID: order.ID,
                            Message: `Order ${order.OrderNumber} confirmed.`,
                        });
                    }
                } else {
                    // F-26: Held without a draft order (e.g. PriceCapExceeded or NoShipToAddress)
                    // Check StandingOrder is Active BEFORE deleting the held row so a paused SO never loses its hold!
                    const sol = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderLineEntity>(STANDING_ORDER_LINE_ENTITY, user);
                    if (!(await sol.Load(sof.StandingOrderLineID))) {
                        out.Failures.push({ StandingOrderFulfillmentID: id, Error: 'Parent StandingOrderLine not found.' });
                        continue;
                    }
                    const so = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderEntity>(STANDING_ORDER_ENTITY, user);
                    if (!(await so.Load(sol.StandingOrderID))) {
                        out.Failures.push({ StandingOrderFulfillmentID: id, Error: 'Parent StandingOrder not found.' });
                        continue;
                    }
                    if (so.Status !== 'Active') {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `StandingOrder ${so.StandingOrderNumber} is '${so.Status}'; resume it to Active before retrying this hold.`,
                        });
                        continue;
                    }

                    if (!(await sof.Delete())) {
                        out.Failures.push({
                            StandingOrderFulfillmentID: id,
                            Error: `Could not clear held slot prior to retry: ${sof.LatestResult?.CompleteMessage ?? 'delete failed'}`,
                        });
                        continue;
                    }
                    const runOp = new RunStandingOrdersOperation();
                    const rerun = await runOp.ExecuteServer(
                        { StandingOrderIDs: [sol.StandingOrderID], Preview: false },
                        { provider, user, emitProgress: () => undefined },
                    );
                    out.Resolved.push({
                        StandingOrderFulfillmentID: id,
                        NewStatus: rerun.Output?.Placed?.length ? 'Ordered' : 'Held',
                        OrderHeaderID: rerun.Output?.Placed?.[0]?.OrderHeaderID ?? null,
                        Message: rerun.Output?.Message ?? null,
                    });
                }
            } catch (err) {
                out.Failures.push({
                    StandingOrderFulfillmentID: id,
                    Error: err instanceof Error ? err.message : String(err),
                });
            }
        }

        out.Success = out.Failures.length === 0;
        return out;
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.PauseStandingOrdersForSignal')
export class PauseStandingOrdersForSignalOperation extends OrdersPauseStandingOrdersForSignalOperationBase {
    protected async InternalExecute(
        input: OrdersPauseStandingOrdersForSignalInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersPauseStandingOrdersForSignalOutput> {
        const orgID = input.OrganizationID ? RequireUUID(input.OrganizationID, 'OrganizationID') : null;
        const personID = input.PersonID ? RequireUUID(input.PersonID, 'PersonID') : null;
        const signalID = (input.SignalID ?? '').trim();

        if (!orgID && !personID) {
            return {
                Success: false,
                Message: 'Either OrganizationID or PersonID is required.',
                PausedStandingOrderIDs: [],
                AlreadyPausedStandingOrderIDs: [],
                TaskIDs: [],
            };
        }
        if (!signalID) {
            return {
                Success: false,
                Message: 'SignalID is required for idempotency.',
                PausedStandingOrderIDs: [],
                AlreadyPausedStandingOrderIDs: [],
                TaskIDs: [],
            };
        }

        const partyClauses: string[] = [];
        if (orgID) {
            partyClauses.push(`BillToOrganizationID = '${orgID}'`, `ShipToOrganizationID = '${orgID}'`);
        }
        if (personID) {
            partyClauses.push(`BillToPersonID = '${personID}'`, `ShipToPersonID = '${personID}'`);
        }

        const rv = new RunView(provider as unknown as IRunViewProvider);
        const res = await rv.RunView<mjBizAppsOrdersStandingOrderEntity>(
            {
                EntityName: STANDING_ORDER_ENTITY,
                ExtraFilter: `Status IN ('Active', 'Paused') AND (${partyClauses.join(' OR ')})`,
                ResultType: 'entity_object',
            },
            user,
        );
        if (!res.Success) {
            return {
                Success: false,
                Message: `Could not query standing orders: ${res.ErrorMessage}`,
                PausedStandingOrderIDs: [],
                AlreadyPausedStandingOrderIDs: [],
                TaskIDs: [],
            };
        }

        const signalTag = `[Signal:${signalID}]`;
        const handledTag = `[HandledSignal:${signalID}]`;
        const pauseReason = `${signalTag} ${input.SignalType}: ${input.Reason}${input.EvidenceURL ? ` (${input.EvidenceURL})` : ''}`.slice(0, 500);

        const pausedIDs: string[] = [];
        const alreadyPausedIDs: string[] = [];
        const taskIDs: string[] = [];
        const saveErrors: string[] = [];

        for (const so of res.Results ?? []) {
            // F-27: Persistent idempotency on SignalID across pause -> manual resume -> replay!
            if ((so.Notes ?? '').includes(handledTag) || (so.PauseReason ?? '').includes(signalTag)) {
                alreadyPausedIDs.push(so.ID);
                continue;
            }
            if (so.Status !== 'Active') continue;

            so.Status = 'Paused';
            so.PauseSource = 'CRMSignal';
            so.PauseReason = pauseReason;
            so.PausedAt = new Date();
            so.PausedByUserID = user.ID;
            so.Notes = so.Notes ? `${so.Notes}\n${handledTag}` : handledTag;
            // F-10: Check Save() result explicitly and report failures!
            if (!(await so.Save())) {
                saveErrors.push(`Could not pause StandingOrder ${so.StandingOrderNumber}: ${so.LatestResult?.CompleteMessage ?? 'save failed'}`);
                continue;
            }
            pausedIDs.push(so.ID);

            const taskID = await RaiseStandingOrderReviewTask(
                {
                    StandingOrder: so,
                    Title: `Standing Order ${so.StandingOrderNumber}: paused by ${input.SignalType}`,
                    Description: `Paused automatically by CRM signal ${signalID} (${input.SignalType}): ${input.Reason}.${input.EvidenceURL ? ` Evidence: ${input.EvidenceURL}` : ''} Review and manually resume if appropriate.`,
                    SourceEntityID: input.SourceEntityID ?? null,
                    SourceRecordID: input.SourceRecordID ?? null,
                },
                provider,
                user,
            );
            if (taskID) taskIDs.push(taskID);
        }

        return {
            Success: saveErrors.length === 0,
            Message:
                saveErrors.length > 0
                    ? `Paused ${pausedIDs.length}; errors: ${saveErrors.join('; ')}`
                    : `Paused ${pausedIDs.length} standing order(s); ${alreadyPausedIDs.length} already handled for signal ${signalID}.`,
            PausedStandingOrderIDs: pausedIDs,
            AlreadyPausedStandingOrderIDs: alreadyPausedIDs,
            TaskIDs: taskIDs,
        };
    }
}

export function LoadStandingOrderOperations(): void {
    // tree-shaking anchor
}
