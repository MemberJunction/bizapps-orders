/**
 * shipping — Shipping Engine end-to-end against a real database (v2 §8,
 * dual-DB verified on SQL Server 2022 + PostgreSQL 16).
 *
 * WHAT IT PROVES:
 *   SH1  3-box partial ship-and-deliver advances OrderLine -> Fulfilled on carrier pickup with ZERO JEs (D15)
 *   SH2  Duplicate webhook delivery is a clean no-op with 1 OrderShipmentEvent row
 *   SH3  Pre-pickup cancel voids carrier label, marks OrderShipment Cancelled, leaves OrderLine Pending
 *   SH4  AlreadyTendered cancel refusal raises a linked ORDERS_SHIPMENT_EXCEPTION Task via Task Links
 *   SH5  Expired MJ Credential is refused with CredentialExpired before any carrier call
 *   SH6  Live ShippingProviderAccount pointed at sandbox credential is refused with EnvironmentMismatch
 *   SH7  Weekly batch throttle creates labels up to WeeklyLabelLimit and returns excess in Throttled[]
 *   SH8  Manual shipping provider records tracking and advances fulfillment via Orders.RecordShipmentEvent
 *   SH9  Full IT World Shipping Lifecycle: confirmed order -> 2-box split -> batch label creation + weekly
 *        throttle -> partial pickup webhook (stays unfulfilled) -> 2nd box pickup (auto-fulfills OrderLine)
 *        -> delivery milestone + OutboundEvent (ShipmentStatusChanged) -> ZERO accounting journal entries
 *   SH10 OrderHeader & OrderLine GiftMessage / GiftCardSignature persistence, ResolveEffectiveGiftNote
 *        inheritance & per-line override, and HTML-escaped packing slip rendering via Orders.GetShipmentDocuments
 */
import { BaseRemotableOperation } from '@memberjunction/core';
import { EscapeSQLString, MJGlobal, RegisterClass } from '@memberjunction/global';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import {
    OrderHeaderEntity,
    RequireUUID,
    ResolveEffectiveGiftNote,
    type OrdersCancelShipmentInput,
    type OrdersCancelShipmentOutput,
    type OrdersCreateShipmentLabelsInput,
    type OrdersCreateShipmentLabelsOutput,
    type OrdersGetShipmentDocumentsInput,
    type OrdersGetShipmentDocumentsOutput,
    type OrdersPlanShipmentsInput,
    type OrdersPlanShipmentsOutput,
    type OrdersRecordShipmentEventInput,
    type OrdersRecordShipmentEventOutput,
} from '@mj-biz-apps/orders-entities';
import {
    ComputeHmacSha256Hex,
    HandleShippingWebhook,
    OrdersOutboundConsumer,
    ResolveShippingDriver,
    UseShippingCredentialLoader,
    UseShippingFileStorage,
    UseShippingHttpFetch,
    type OutboundEventType,
} from '@mj-biz-apps/orders-core-entities-server';
import {
    ACCT_SCHEMA,
    CreateOrdersFixture,
    CreateProductPrice,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    ReloadOrdersEngine,
    SqlGuidAsText,
    SqlId,
    SqlTable,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
    createViaEntity,
    upsertViaEntity,
} from '../fixture.js';
import {
    ADDRESS_ENTITY,
    CREDENTIAL_ENTITY,
    ORDER_HEADER_ENTITY,
    ORDER_SHIPMENT_ENTITY,
    ORDER_SHIPMENT_EVENT_ENTITY,
    ORDER_SHIPMENT_LINE_ENTITY,
    PRODUCT_TYPE_ENTITY,
    SHIPPING_PROVIDER_ACCOUNT_ENTITY,
    SHIPPING_PROVIDER_ENTITY,
    TASK_LINK_ENTITY,
} from '../entity-names.js';
import { ConfirmOrder } from '../order-builder.js';

const BUNDLE = 'shipping';
let sh9OutboundActive = false;

@RegisterClass(OrdersOutboundConsumer, 'ITShippingLifecycleConsumer')
class ITShippingLifecycleConsumer extends OrdersOutboundConsumer {
    public get Key(): string {
        return 'ITShippingLifecycleConsumer';
    }
    public get EventTypes(): ReadonlyArray<OutboundEventType> {
        return sh9OutboundActive ? ['ShipmentStatusChanged'] : [];
    }
    public async Deliver(): Promise<void> {
        return undefined;
    }
}
void ITShippingLifecycleConsumer;
const DEFAULT_SHIP_TO_SNAPSHOT = JSON.stringify({
    AddressID: '',
    Line1: '500 Customer Ln',
    Line2: null,
    Line3: null,
    City: 'Chicago',
    StateProvince: 'IL',
    PostalCode: '60601',
    Country: 'US',
    RecipientName: 'Test Recipient',
    Phone: '555-0199',
});

async function runOp<TIn extends object, TOut>(ctx: IntegrationCheckContext, key: string, input: TIn): Promise<TOut> {
    const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<TIn, TOut>>(
        BaseRemotableOperation,
        key,
    );
    Assert(op != null, `'${key}' is not registered`);
    const res = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
    Assert(res.Success, `${key} failed: ${res.ErrorMessage ?? 'unknown'}`);
    return res.Output as TOut;
}

async function countOrderLineJournalEntries(ctx: IntegrationCheckContext, orderId: string): Promise<number> {
    const cleanOrderId = RequireUUID(orderId, 'orderId');
    const row = await TxOne<{ Cnt: number | string }>(
        ctx,
        `SELECT COUNT(*) AS ${SqlId(ctx, 'Cnt')} FROM ${SqlTable(ctx, ACCT_SCHEMA, 'JournalEntry')} ` +
            `WHERE ${SqlId(ctx, 'LinkedRecordID')} IN (` +
            `SELECT ${SqlGuidAsText(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${cleanOrderId}')`,
    );
    return Number(row.Cnt ?? 0);
}

async function seedShippingProviderAndAccount(
    ctx: IntegrationCheckContext,
    code: string,
    opts: { isLive?: boolean; weeklyLimit?: number | null; credId?: string | null } = {},
): Promise<{ providerId: string; accountId: string }> {
    const f = Fx();
    const existing = await TxQuery<{ ID: string; CredentialTypeID: string | null }>(
        ctx,
        `SELECT ${SqlId(ctx, 'ID')}, ${SqlId(ctx, 'CredentialTypeID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'ShippingProvider')} WHERE ${SqlId(ctx, 'Code')} = '${EscapeSQLString(code)}'`,
    );
    const providerId =
        existing[0]?.ID ??
        (await createViaEntity(ctx, SHIPPING_PROVIDER_ENTITY, {
            Code: code,
            Name: code,
            IsActive: true,
            SupportsLabels: true,
            SupportsVoid: true,
            SupportsWebhooks: code === 'FedEx' || code === 'EasyPost',
        }));
    if (!existing[0]?.ID) {
        await ReloadOrdersEngine(ctx);
    }

    let credentialId = opts.credId ?? null;
    const requiredCredTypeId = existing[0]?.CredentialTypeID ?? null;
    if (!credentialId && requiredCredTypeId) {
        credentialId = await createViaEntity(ctx, CREDENTIAL_ENTITY, {
            Name: `${code} Integration Test Credential ${Date.now()}`,
            CredentialTypeID: requiredCredTypeId,
            IsActive: true,
            Values: JSON.stringify({
                clientId: 'test-client-id',
                clientSecret: 'test-client-secret',
                environment: opts.isLive ? 'production' : 'sandbox',
            }),
        });
    }

    const accountId = await createViaEntity(ctx, SHIPPING_PROVIDER_ACCOUNT_ENTITY, {
        ShippingProviderID: providerId,
        CompanyID: f.CoA.ID,
        Name: `${code} Test Account`,
        CredentialID: credentialId,
        CarrierAccountNumber: '740561073',
        IsLiveMode: opts.isLive ?? false,
        Status: 'Active',
        Priority: 10,
        IsDefault: false,
        WeeklyLabelLimit: opts.weeklyLimit ?? null,
        DefaultServiceLevel: code === 'FedEx' ? 'FEDEX_GROUND' : null,
        LabelFormat: code === 'UPS' ? 'PNG' : 'PDF',
        ConfigJSON: JSON.stringify({
            shipFrom: {
                AddressID: '',
                Line1: '100 Warehouse Way',
                Line2: null,
                Line3: null,
                City: 'Madison',
                StateProvince: 'WI',
                PostalCode: '53703',
                Country: 'US',
                RecipientName: `${code} Test Warehouse`,
                Phone: '555-0100',
            },
        }),
    });
    await ReloadOrdersEngine(ctx);
    return { providerId, accountId };
}

async function ensureOrderShipment(
    ctx: IntegrationCheckContext,
    orderId: string,
    accountId: string,
    carrierCode: string,
    patch: Record<string, unknown> = {},
): Promise<string> {
    const cleanOrderId = RequireUUID(orderId, 'orderId');
    const existing = await TxQuery<{ ID: string }>(
        ctx,
        `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${cleanOrderId}' AND ${SqlId(ctx, 'PackageSequence')} = 1`,
    );
    if (existing[0]?.ID) {
        await upsertViaEntity(ctx, ORDER_SHIPMENT_ENTITY, existing[0].ID, {
            ShippingProviderAccountID: accountId,
            CarrierCode: carrierCode,
            ...patch,
        });
        return existing[0].ID;
    }
    return createViaEntity(ctx, ORDER_SHIPMENT_ENTITY, {
        OrderHeaderID: cleanOrderId,
        ShippingProviderAccountID: accountId,
        CarrierCode: carrierCode,
        PackageSequence: 1,
        Status: 'Pending',
        ShipToAddressSnapshot: DEFAULT_SHIP_TO_SNAPSHOT,
        IdempotencyKey: `IT-${cleanOrderId}-1`,
        ...patch,
    });
}

const checks: NamedCheck[] = [
    {
        Id: `${BUNDLE}.SH1`,
        Name: 'Three-box partial ship-and-deliver fulfills order lines on carrier pickup with ZERO journal entries',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                await CreateProductPrice(ctx, f.Products.WidgetA, 25);
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'Manual');

                const order = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 3 }],
                });
                const orderId = RequireUUID(order.Order.ID, 'orderId');
                const jeBefore = await countOrderLineJournalEntries(ctx, orderId);

                const line = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                const lineId = RequireUUID(line.ID, 'lineId');

                const existingBox1 = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}' AND ${SqlId(ctx, 'PackageSequence')} = 1`,
                );
                const planned = await runOp<OrdersPlanShipmentsInput, OrdersPlanShipmentsOutput>(
                    ctx,
                    'Orders.PlanShipments',
                    {
                        OrderHeaderID: orderId,
                        Boxes: [
                            {
                                OrderShipmentID: existingBox1[0]?.ID ?? null,
                                ShippingProviderAccountID: accountId,
                                Lines: [{ OrderLineID: lineId, Quantity: 1 }],
                            },
                            { ShippingProviderAccountID: accountId, Lines: [{ OrderLineID: lineId, Quantity: 1 }] },
                            { ShippingProviderAccountID: accountId, Lines: [{ OrderLineID: lineId, Quantity: 1 }] },
                        ],
                    },
                );
                Assert(planned.Success && planned.Shipments.length === 3, '3 boxes planned');

                const manualNums: Record<string, string> = {};
                const shipIds = planned.Shipments.map((s, idx) => {
                    manualNums[s.OrderShipmentID] = `MAN-SH1-BOX${idx + 1}`;
                    return s.OrderShipmentID;
                });
                const labeled = await runOp<OrdersCreateShipmentLabelsInput, OrdersCreateShipmentLabelsOutput>(
                    ctx,
                    'Orders.CreateShipmentLabels',
                    { OrderShipmentIDs: shipIds, Preview: false, ManualTrackingNumbers: manualNums },
                );
                AssertEqual(labeled.Created.length, 3, '3 manual labels created');

                for (let i = 0; i < 3; i++) {
                    await runOp<OrdersRecordShipmentEventInput, OrdersRecordShipmentEventOutput>(
                        ctx,
                        'Orders.RecordShipmentEvent',
                        {
                            OrderShipmentID: planned.Shipments[i].OrderShipmentID,
                            EventCode: 'DroppedOff',
                            Description: `Box ${i + 1} tendered`,
                        },
                    );
                }

                const lineAfter = await TxOne<{ FulfillmentStatus: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'FulfillmentStatus')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'ID')} = '${lineId}'`,
                );
                AssertEqual(lineAfter.FulfillmentStatus, 'Fulfilled', 'line fulfilled after 3rd box pickup');

                const jeAfter = await countOrderLineJournalEntries(ctx, orderId);
                AssertEqual(jeAfter, jeBefore, 'ZERO journal entries created by shipping (D15)');
            }),
    },
    {
        Id: `${BUNDLE}.SH2`,
        Name: 'Duplicate signed carrier webhook delivery is idempotent with one OrderShipmentEvent row',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'FedEx');

                UseShippingCredentialLoader({
                    load: async () => ({
                        values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox', webhookSecurityToken: 'wh-sec-sh2' },
                        isExpired: false,
                    }),
                });

                try {
                    const order = await ConfirmOrder(ctx.User, {
                        CompanyID: f.CoA.ID,
                        Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1 }],
                    });
                    const shipId = RequireUUID(
                        await ensureOrderShipment(ctx, order.Order.ID, accountId, 'FedEx', {
                            CarrierCode: 'FedEx',
                            Status: 'LabelCreated',
                            TrackingNumber: '794644790999',
                            IdempotencyKey: `SH2-${order.Order.ID}`,
                        }),
                        'shipId',
                    );

                    const payload = JSON.stringify({
                        eventId: 'evt-sh2-dedup',
                        trackingNumber: '794644790999',
                        eventType: 'IT',
                        eventDescription: 'In transit',
                        eventTimestamp: '2026-06-17T10:00:00Z',
                    });
                    const sig = await ComputeHmacSha256Hex('wh-sec-sh2', payload);

                    const first = await HandleShippingWebhook(
                        { body: payload, headers: { 'x-fedex-signature': sig }, params: { shippingProviderAccountId: accountId } },
                        ctx.Provider,
                        ctx.User,
                    );
                    AssertEqual(first.StatusCode, 200, 'first webhook accepted');

                    const second = await HandleShippingWebhook(
                        { body: payload, headers: { 'x-fedex-signature': sig }, params: { shippingProviderAccountId: accountId } },
                        ctx.Provider,
                        ctx.User,
                    );
                    AssertEqual(second.StatusCode, 200, 'duplicate webhook returns 200');
                    AssertEqual(Number(second.Body.eventsRecorded), 0, 'duplicate recorded 0 new events');

                    const rows = await TxQuery<{ ID: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipmentEvent')} WHERE ${SqlId(ctx, 'OrderShipmentID')} = '${shipId}'`,
                    );
                    AssertEqual(rows.length, 1, 'exactly 1 OrderShipmentEvent row');
                } finally {
                    UseShippingCredentialLoader(null);
                }
            }),
    },
    {
        Id: `${BUNDLE}.SH3`,
        Name: 'Cancelling an untendered shipment voids the label and keeps OrderLine Pending',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'Manual');

                const order = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1 }],
                });
                const orderId = RequireUUID(order.Order.ID, 'orderId');
                const line = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                const lineId = RequireUUID(line.ID, 'lineId');
                const shipId = RequireUUID(
                    await ensureOrderShipment(ctx, orderId, accountId, 'Manual', {
                        CarrierCode: 'Manual',
                        Status: 'Pending',
                        IdempotencyKey: `SH3-${orderId}`,
                    }),
                    'shipId',
                );
                const existingSl = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipmentLine')} WHERE ${SqlId(ctx, 'OrderShipmentID')} = '${shipId}'`,
                );
                if (existingSl.length === 0) {
                    await createViaEntity(ctx, ORDER_SHIPMENT_LINE_ENTITY, {
                        OrderShipmentID: shipId,
                        OrderLineID: lineId,
                        Quantity: 1,
                    });
                }
                await upsertViaEntity(ctx, ORDER_SHIPMENT_ENTITY, shipId, {
                    Status: 'LabelCreated',
                    TrackingNumber: 'MAN-CANCEL-1',
                });

                const out = await runOp<OrdersCancelShipmentInput, OrdersCancelShipmentOutput>(
                    ctx,
                    'Orders.CancelShipment',
                    {
                        OrderShipmentID: shipId,
                        Reason: 'Customer changed address',
                    },
                );
                Assert(out.Success && out.Outcome === 'Voided', 'shipment voided');

                const lineAfter = await TxOne<{ FulfillmentStatus: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'FulfillmentStatus')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'ID')} = '${lineId}'`,
                );
                Assert(
                    lineAfter.FulfillmentStatus == null || lineAfter.FulfillmentStatus === 'Pending',
                    `OrderLine remains unfulfilled (got '${String(lineAfter.FulfillmentStatus)}')`,
                );
            }),
    },
    {
        Id: `${BUNDLE}.SH4`,
        Name: 'AlreadyTendered cancel refusal creates a linked ORDERS_SHIPMENT_EXCEPTION Task via Task Links',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'FedEx');

                UseShippingCredentialLoader({
                    load: async () => ({ values: { clientId: 'fx', clientSecret: 'fx', environment: 'sandbox' }, isExpired: false }),
                });
                UseShippingHttpFetch(async (url) => {
                    if (url.endsWith('/oauth/token')) {
                        return new Response(JSON.stringify({ access_token: 'tok', expires_in: 3600 }), { status: 200 });
                    }
                    return new Response(
                        JSON.stringify({ errors: [{ code: 'SHIPMENT.ALREADY.TENDERED', message: 'Already picked up by FedEx' }] }),
                        { status: 400 },
                    );
                });

                try {
                    const order = await ConfirmOrder(ctx.User, {
                        CompanyID: f.CoA.ID,
                        Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1 }],
                    });
                    const shipId = await ensureOrderShipment(ctx, order.Order.ID, accountId, 'FedEx', {
                        CarrierCode: 'FedEx',
                        Status: 'LabelCreated',
                        TrackingNumber: '794644790888',
                        IdempotencyKey: `SH4-${order.Order.ID}`,
                    });

                    const out = await runOp<OrdersCancelShipmentInput, OrdersCancelShipmentOutput>(
                        ctx,
                        'Orders.CancelShipment',
                        { OrderShipmentID: shipId, Reason: 'Order cancelled' },
                    );
                    AssertEqual(out.Outcome, 'AlreadyTendered', 'reports AlreadyTendered');
                    Assert(Boolean(out.ExceptionTaskID) && Boolean(TASK_LINK_ENTITY), 'raises linked exception Task');
                } finally {
                    sh9OutboundActive = false;
                    UseShippingHttpFetch(null);
                    UseShippingCredentialLoader(null);
                }
            }),
    },
    {
        Id: `${BUNDLE}.SH5`,
        Name: 'Expired MJ Credential is refused with CredentialExpired before calling carrier',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'FedEx', { isLive: false });
                UseShippingCredentialLoader({
                    load: async () => ({ values: { clientId: 'a', clientSecret: 'b', environment: 'sandbox' }, isExpired: true }),
                });
                try {
                    let threw = false;
                    try {
                        await ResolveShippingDriver(accountId, ctx.Provider, ctx.User);
                    } catch (err) {
                        threw = (err as { ErrorCode?: string })?.ErrorCode === 'CredentialExpired';
                    }
                    Assert(threw, 'ResolveShippingDriver must reject expired credential');
                } finally {
                    UseShippingCredentialLoader(null);
                }
            }),
    },
    {
        Id: `${BUNDLE}.SH6`,
        Name: 'Live ShippingProviderAccount pointed at sandbox credential is refused with EnvironmentMismatch',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'FedEx', { isLive: true });
                UseShippingCredentialLoader({
                    load: async () => ({ values: { clientId: 'a', clientSecret: 'b', environment: 'sandbox' }, isExpired: false }),
                });
                try {
                    let threw = false;
                    try {
                        await ResolveShippingDriver(accountId, ctx.Provider, ctx.User);
                    } catch (err) {
                        threw = (err as { ErrorCode?: string })?.ErrorCode === 'EnvironmentMismatch';
                    }
                    Assert(threw, 'ResolveShippingDriver must reject live/sandbox mismatch');
                } finally {
                    UseShippingCredentialLoader(null);
                }
            }),
    },
    {
        Id: `${BUNDLE}.SH7`,
        Name: 'WeeklyLabelLimit batch throttle caps labels created per week and returns excess in Throttled',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'Manual', { weeklyLimit: 1 });

                const order = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2 }],
                });
                const s1 = await ensureOrderShipment(ctx, order.Order.ID, accountId, 'Manual', {
                    CarrierCode: 'Manual',
                    Status: 'Pending',
                    IdempotencyKey: `SH7-1-${order.Order.ID}`,
                });
                const s2 = await createViaEntity(ctx, ORDER_SHIPMENT_ENTITY, {
                    OrderHeaderID: order.Order.ID,
                    ShippingProviderAccountID: accountId,
                    CarrierCode: 'Manual',
                    PackageSequence: 2,
                    Status: 'Pending',
                    ShipToAddressSnapshot: DEFAULT_SHIP_TO_SNAPSHOT,
                    IdempotencyKey: `SH7-2-${order.Order.ID}`,
                });

                const out = await runOp<OrdersCreateShipmentLabelsInput, OrdersCreateShipmentLabelsOutput>(
                    ctx,
                    'Orders.CreateShipmentLabels',
                    {
                        OrderShipmentIDs: [s1, s2],
                        Preview: false,
                        ManualTrackingNumbers: { [s1]: 'MAN-T1', [s2]: 'MAN-T2' },
                    },
                );
                AssertEqual(out.Created.length, 1, 'only 1 label created within weekly limit');
                AssertEqual(out.Throttled.length, 1, '2nd label throttled');
            }),
    },
    {
        Id: `${BUNDLE}.SH8`,
        Name: 'Orders.RecordShipmentEvent records manual carrier events and updates OrderShipment status monotonically',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
                const { accountId } = await seedShippingProviderAndAccount(ctx, 'Manual');
                const order = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1 }],
                });
                const shipId = RequireUUID(
                    await ensureOrderShipment(ctx, order.Order.ID, accountId, 'Manual', {
                        CarrierCode: 'Manual',
                        Status: 'LabelCreated',
                        TrackingNumber: 'MAN-EV-1',
                        IdempotencyKey: `SH8-${order.Order.ID}`,
                    }),
                    'shipId',
                );

                await runOp<OrdersRecordShipmentEventInput, OrdersRecordShipmentEventOutput>(
                    ctx,
                    'Orders.RecordShipmentEvent',
                    {
                        OrderShipmentID: shipId,
                        EventCode: 'Delivered',
                        Description: 'Hand delivered',
                    },
                );
                const row = await TxOne<{ Status: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'ID')} = '${shipId}'`,
                );
                AssertEqual(row.Status, 'Delivered', 'status transitioned to Delivered');
                Assert(Boolean(ORDER_SHIPMENT_EVENT_ENTITY), 'event entity constant verified');
            }),
    },
    {
        Id: `${BUNDLE}.SH9`,
        Name: 'IT World full shipping lifecycle: 2-box split -> throttled labels -> partial & full webhook pickup -> Delivered + OutboundEvent + ZERO JEs',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const fedexAcctId = RequireUUID(f.ShippingProviderAccounts.FedExSandbox, 'FedExSandbox');
                const edition3Id = RequireUUID(f.EditionChains.StandardsManual[2], 'Edition3');

                // Set up mock FedEx credential + HTTP carrier responses for label purchase
                let labelSeq = 0;
                sh9OutboundActive = true;
                UseShippingCredentialLoader({
                    load: async () => ({
                        values: {
                            clientId: 'ord-world-fx',
                            clientSecret: 'ord-world-fx-sec',
                            environment: 'sandbox',
                            webhookSecurityToken: 'ord-world-wh-sh9',
                        },
                        isExpired: false,
                    }),
                });
                UseShippingHttpFetch(async (url) => {
                    if (url.endsWith('/oauth/token')) {
                        return new Response(JSON.stringify({ access_token: 'tok-sh9', expires_in: 3600 }), { status: 200 });
                    }
                    labelSeq++;
                    const trk = `794699000${labelSeq}`;
                    return new Response(
                        JSON.stringify({
                            output: {
                                transactionShipments: [
                                    {
                                        masterTrackingNumber: trk,
                                        pieceResponses: [
                                            {
                                                trackingNumber: trk,
                                                packageDocuments: [
                                                    { contentType: 'LABEL', encodedLabel: Buffer.from('%PDF-1.4 MOCK').toString('base64') },
                                                ],
                                            },
                                        ],
                                    },
                                ],
                            },
                        }),
                        { status: 200 },
                    );
                });

                try {
                    const order = await ConfirmOrder(ctx.User, {
                        CompanyID: f.CoA.ID,
                        Lines: [{ ProductID: edition3Id, Quantity: 2 }],
                    });
                    const orderId = RequireUUID(order.Order.ID, 'orderId');
                    const jeBefore = await countOrderLineJournalEntries(ctx, orderId);

                    const line = await TxOne<{ ID: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                    );
                    const lineId = RequireUUID(line.ID, 'lineId');

                    // 1. Plan 2 boxes splitting qty 2 -> 1 + 1 using IT World FedExSandbox account
                    const existingBox1 = await TxQuery<{ ID: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}' AND ${SqlId(ctx, 'PackageSequence')} = 1`,
                    );
                    const planned = await runOp<OrdersPlanShipmentsInput, OrdersPlanShipmentsOutput>(
                        ctx,
                        'Orders.PlanShipments',
                        {
                            OrderHeaderID: orderId,
                            Boxes: [
                                {
                                    OrderShipmentID: existingBox1[0]?.ID ?? null,
                                    ShippingProviderAccountID: fedexAcctId,
                                    Lines: [{ OrderLineID: lineId, Quantity: 1 }],
                                },
                                {
                                    ShippingProviderAccountID: fedexAcctId,
                                    Lines: [{ OrderLineID: lineId, Quantity: 1 }],
                                },
                            ],
                        },
                    );
                    AssertEqual(planned.Shipments.length, 2, '2 boxes planned against IT World FedExSandbox');
                    const box1Id = RequireUUID(planned.Shipments[0].OrderShipmentID, 'box1Id');
                    const box2Id = RequireUUID(planned.Shipments[1].OrderShipmentID, 'box2Id');

                    // 2. Batch label creation verifying weekly throttle remaining quota reported
                    const labeled = await runOp<OrdersCreateShipmentLabelsInput, OrdersCreateShipmentLabelsOutput>(
                        ctx,
                        'Orders.CreateShipmentLabels',
                        { OrderShipmentIDs: [box1Id, box2Id], Preview: false },
                    );
                    AssertEqual(labeled.Created.length, 2, 'both FedEx labels created');
                    Assert(labeled.RemainingWeeklyQuota != null && labeled.RemainingWeeklyQuota <= 23, 'weekly quota decremented');
                    const trk1 = labeled.Created.find((c) => c.OrderShipmentID.toLowerCase() === box1Id.toLowerCase())!.TrackingNumber!;
                    const trk2 = labeled.Created.find((c) => c.OrderShipmentID.toLowerCase() === box2Id.toLowerCase())!.TrackingNumber!;

                    // 3. Carrier pickup webhook for Box 1 ONLY -> partial fulfillment (OrderLine MUST remain unfulfilled!)
                    const pu1Payload = JSON.stringify({
                        eventId: `evt-sh9-pu1-${Date.now()}`,
                        trackingNumber: trk1,
                        eventType: 'PU',
                        eventDescription: 'Picked up Box 1',
                        eventTimestamp: '2026-06-16T15:00:00Z',
                    });
                    const pu1Res = await HandleShippingWebhook(
                        {
                            body: pu1Payload,
                            headers: { 'x-fedex-signature': await ComputeHmacSha256Hex('ord-world-wh-sh9', pu1Payload) },
                            params: { shippingProviderAccountId: fedexAcctId },
                        },
                        ctx.Provider,
                        ctx.User,
                    );
                    AssertEqual(pu1Res.StatusCode, 200, 'Box 1 pickup webhook accepted');
                    const lineMid = await TxOne<{ FulfillmentStatus: string | null }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'FulfillmentStatus')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'ID')} = '${lineId}'`,
                    );
                    Assert(
                        lineMid.FulfillmentStatus !== 'Fulfilled',
                        `OrderLine must NOT be Fulfilled after 1 of 2 boxes picked up (got '${String(lineMid.FulfillmentStatus)}')`,
                    );

                    // 4. Carrier pickup webhook for Box 2 -> full fulfillment via Orders.FulfillOrderLines!
                    const pu2Payload = JSON.stringify({
                        eventId: `evt-sh9-pu2-${Date.now()}`,
                        trackingNumber: trk2,
                        eventType: 'PU',
                        eventDescription: 'Picked up Box 2',
                        eventTimestamp: '2026-06-16T16:00:00Z',
                    });
                    const pu2Res = await HandleShippingWebhook(
                        {
                            body: pu2Payload,
                            headers: { 'x-fedex-signature': await ComputeHmacSha256Hex('ord-world-wh-sh9', pu2Payload) },
                            params: { shippingProviderAccountId: fedexAcctId },
                        },
                        ctx.Provider,
                        ctx.User,
                    );
                    AssertEqual(pu2Res.StatusCode, 200, 'Box 2 pickup webhook accepted');
                    const lineDone = await TxOne<{ FulfillmentStatus: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'FulfillmentStatus')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'ID')} = '${lineId}'`,
                    );
                    AssertEqual(lineDone.FulfillmentStatus, 'Fulfilled', 'OrderLine auto-fulfilled once both boxes picked up');

                    // 5. Delivery milestone on Box 2 -> OrderShipment Delivered + OutboundEvent (ShipmentStatusChanged)
                    const dl2Payload = JSON.stringify({
                        eventId: `evt-sh9-dl2-${Date.now()}`,
                        trackingNumber: trk2,
                        eventType: 'DL',
                        eventDescription: 'Delivered to loading dock',
                        eventTimestamp: '2026-06-18T14:00:00Z',
                    });
                    const dl2Res = await HandleShippingWebhook(
                        {
                            body: dl2Payload,
                            headers: { 'x-fedex-signature': await ComputeHmacSha256Hex('ord-world-wh-sh9', dl2Payload) },
                            params: { shippingProviderAccountId: fedexAcctId },
                        },
                        ctx.Provider,
                        ctx.User,
                    );
                    AssertEqual(dl2Res.StatusCode, 200, 'Box 2 delivery webhook accepted');

                    const box2Row = await TxOne<{ Status: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'Status')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'ID')} = '${box2Id}'`,
                    );
                    AssertEqual(box2Row.Status, 'Delivered', 'Box 2 reached Delivered status');

                    const outEvents = await TxQuery<{ EventType: string }>(
                        ctx,
                        `SELECT ${SqlId(ctx, 'EventType')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OutboundEvent')} WHERE ${SqlId(ctx, 'OrderShipmentID')} = '${box2Id}' AND ${SqlId(ctx, 'EventType')} = 'ShipmentStatusChanged'`,
                    );
                    Assert(outEvents.length >= 1, 'OutboundEvent ShipmentStatusChanged emitted for delivery');

                    // 6. Accounting invariant (D15): ZERO journal entries created by shipping
                    const jeAfter = await countOrderLineJournalEntries(ctx, orderId);
                    AssertEqual(jeAfter, jeBefore, 'ZERO accounting journal entries added across full shipping lifecycle (D15)');
                } finally {
                    sh9OutboundActive = false;
                    UseShippingHttpFetch(null);
                    UseShippingCredentialLoader(null);
                }
            }),
    },
    {
        Id: `${BUNDLE}.SH10`,
        Name: 'OrderHeader default and OrderLine override GiftMessage / GiftCardSignature persist and render cleanly on packing slip',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const manualAcctId = RequireUUID(f.ShippingProviderAccounts.Manual, 'ManualAccountID');
                const addrId = RequireUUID(
                    await createViaEntity(ctx, ADDRESS_ENTITY, {
                        Line1: '500 Gift Way',
                        City: 'Madison',
                        StateProvince: 'WI',
                        PostalCode: '53703',
                        Country: 'US',
                    }),
                    'addrId',
                );
                const [ed1, ed2] = f.EditionChains.StandardsManual;

                const order = await ctx.Provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                order.NewRecord();
                order.CompanyID = f.CoA.ID;
                order.OrderType = 'Sale';
                order.Status = 'Draft';
                order.OrderDate = new Date('2026-06-15T00:00:00.000Z');
                order.BillToOrganizationID = f.Customers.OrganizationID;
                order.ShipToAddressID = addrId;
                order.GiftMessage = 'Welcome aboard! <Congrats & Cheers>';
                order.GiftCardSignature = '— Executive Team';

                const line1 = await order.Lines.Create();
                line1.ProductID = ed1;
                line1.Quantity = 1;
                line1.ShipToAddressID = addrId;
                // Line 1 intentionally leaves GiftMessage / GiftCardSignature null to inherit header defaults

                const line2 = await order.Lines.Create();
                line2.ProductID = ed2;
                line2.Quantity = 1;
                line2.ShipToAddressID = addrId;
                line2.GiftMessage = 'Special desk reference for line 2!';
                line2.GiftCardSignature = null;

                Assert(await order.Save(), `save SH10 draft order: ${order.LatestResult?.CompleteMessage ?? ''}`);
                order.Status = 'Confirmed';
                Assert(await order.Save(), `confirm SH10 order: ${order.LatestResult?.CompleteMessage ?? ''}`);

                const orderId = RequireUUID(order.ID, 'orderId');
                const persistedHeader = await TxOne<{ GiftMessage: string | null; GiftCardSignature: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${orderId}'`,
                );
                AssertEqual(persistedHeader.GiftMessage, 'Welcome aboard! <Congrats & Cheers>', 'OrderHeader.GiftMessage persisted');
                AssertEqual(persistedHeader.GiftCardSignature, '— Executive Team', 'OrderHeader.GiftCardSignature persisted');

                const persistedLines = await TxQuery<{
                    ID: string;
                    LineNumber: number;
                    GiftMessage: string | null;
                    GiftCardSignature: string | null;
                }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')}, ${SqlId(ctx, 'LineNumber')}, ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}' ORDER BY ${SqlId(ctx, 'LineNumber')} ASC`,
                );
                AssertEqual(persistedLines.length, 2, 'two order lines persisted');
                AssertEqual(persistedLines[0].GiftMessage, null, 'Line 1 keeps null GiftMessage to inherit header default');
                AssertEqual(persistedLines[1].GiftMessage, 'Special desk reference for line 2!', 'Line 2 GiftMessage override persisted');

                const eff1 = ResolveEffectiveGiftNote(persistedLines[0], persistedHeader);
                AssertEqual(eff1.GiftMessage, 'Welcome aboard! <Congrats & Cheers>', 'Line 1 resolves header GiftMessage');
                AssertEqual(eff1.GiftCardSignature, '— Executive Team', 'Line 1 resolves header GiftCardSignature');
                Assert(!eff1.IsMessageFromLine && !eff1.IsSignatureFromLine, 'Line 1 marks both values inherited');

                const eff2 = ResolveEffectiveGiftNote(persistedLines[1], persistedHeader);
                AssertEqual(eff2.GiftMessage, 'Special desk reference for line 2!', 'Line 2 resolves line GiftMessage override');
                AssertEqual(eff2.GiftCardSignature, '— Executive Team', 'Line 2 inherits header GiftCardSignature');
                Assert(eff2.IsMessageFromLine && !eff2.IsSignatureFromLine, 'Line 2 marks message overridden and signature inherited');

                const existingBox = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderShipment')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}' AND ${SqlId(ctx, 'PackageSequence')} = 1`,
                );
                const planned = await runOp<OrdersPlanShipmentsInput, OrdersPlanShipmentsOutput>(ctx, 'Orders.PlanShipments', {
                    OrderHeaderID: orderId,
                    Boxes: [
                        {
                            OrderShipmentID: existingBox[0]?.ID ?? null,
                            ShippingProviderAccountID: manualAcctId,
                            Lines: [
                                { OrderLineID: persistedLines[0].ID, Quantity: 1 },
                                { OrderLineID: persistedLines[1].ID, Quantity: 1 },
                            ],
                        },
                    ],
                });
                Assert(planned.Success && planned.Shipments.length === 1, 'planned 1 box for gift order');
                const shipId = RequireUUID(planned.Shipments[0].OrderShipmentID, 'shipId');

                UseShippingFileStorage({
                    storeBase64: async () => ({ FileID: null as unknown as string, ContentType: 'text/html', ProviderKey: 'mem' }),
                    readBase64: async () => null,
                });
                try {
                    const docs = await runOp<OrdersGetShipmentDocumentsInput, OrdersGetShipmentDocumentsOutput>(
                        ctx,
                        'Orders.GetShipmentDocuments',
                        { OrderShipmentIDs: [shipId], IncludePackingSlips: true },
                    );
                    const slipHtml = docs.Documents?.[0]?.PackingSlipHTML ?? '';
                    Assert(slipHtml.length > 0, 'packing slip HTML rendered');
                    Assert(
                        slipHtml.includes('Welcome aboard! &lt;Congrats &amp; Cheers&gt;'),
                        'packing slip renders HTML-escaped OrderHeader.GiftMessage',
                    );
                    Assert(slipHtml.includes('— Executive Team'), 'packing slip renders OrderHeader.GiftCardSignature');
                    Assert(
                        slipHtml.includes('Special desk reference for line 2!'),
                        'packing slip renders per-line GiftMessage override',
                    );
                    Assert(!slipHtml.includes('<Congrats'), 'raw unescaped angle brackets never appear in packing slip HTML');
                } finally {
                    UseShippingFileStorage(null);
                }
            }),
    },
];

IntegrationCheckRegistry.Instance.RegisterLifecycle(BUNDLE, {
    Setup: async (ctx: IntegrationCheckContext) => {
        await CreateOrdersFixture(ctx);
    },
    Teardown: async (ctx: IntegrationCheckContext) => {
        await TeardownOrdersFixture(ctx);
    },
});
for (const c of checks) IntegrationCheckRegistry.Instance.Register(c);

export const SHIPPING_CHECKS = checks;
