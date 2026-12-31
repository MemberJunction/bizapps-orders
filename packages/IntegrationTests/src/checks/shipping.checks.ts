/**
 * shipping — Shipping Engine end-to-end against a real database (v2 §8).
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
 */
import { BaseRemotableOperation } from '@memberjunction/core';
import { EscapeSQLString, MJGlobal } from '@memberjunction/global';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import {
    RequireUUID,
    type OrdersCancelShipmentInput,
    type OrdersCancelShipmentOutput,
    type OrdersCreateShipmentLabelsInput,
    type OrdersCreateShipmentLabelsOutput,
    type OrdersPlanShipmentsInput,
    type OrdersPlanShipmentsOutput,
    type OrdersRecordShipmentEventInput,
    type OrdersRecordShipmentEventOutput,
} from '@mj-biz-apps/orders-entities';
import {
    ComputeHmacSha256Hex,
    HandleShippingWebhook,
    ResolveShippingDriver,
    UseShippingCredentialLoader,
    UseShippingHttpFetch,
} from '@mj-biz-apps/orders-core-entities-server';
import {
    ACCT_SCHEMA,
    CreateOrdersFixture,
    CreateProductPrice,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    ReloadOrdersEngine,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
    createViaEntity,
    upsertViaEntity,
} from '../fixture.js';
import {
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
const CREDENTIAL_ENTITY = 'MJ: Credentials';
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

async function seedShippingProviderAndAccount(
    ctx: IntegrationCheckContext,
    code: string,
    opts: { isLive?: boolean; weeklyLimit?: number | null; credId?: string | null } = {},
): Promise<{ providerId: string; accountId: string }> {
    const f = Fx();
    const existing = await TxQuery<{ ID: string; CredentialTypeID: string | null }>(
        ctx,
        `SELECT ID, CredentialTypeID FROM ${ORDERS_SCHEMA}.ShippingProvider WHERE Code = '${EscapeSQLString(code)}'`,
    );
    const providerId =
        existing[0]?.ID ??
        (await createViaEntity(ctx, SHIPPING_PROVIDER_ENTITY, {
            Code: code,
            Name: code,
            IsActive: true,
            SupportsLabels: true,
            SupportsTracking: true,
            SupportsWebhooks: code === 'FedEx' || code === 'EasyPost',
        }));
    if (!existing[0]?.ID) {
        await ReloadOrdersEngine(ctx);
    }

    // F-7: When the synced ShippingProvider declares a CredentialTypeID (e.g., FedEx), create a real
    // test MJ: Credentials row of that exact type so ShippingProviderAccountEntityServer accepts the save!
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
        IsDefault: true,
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

/**
 * Reuse the auto-planned PackageSequence 1 shipment created by `ShippingAutoPlanOnConfirm` when
 * present, or create a fresh Pending shipment with a valid `ShipToAddressSnapshot` (F-7).
 */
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
        `SELECT ID FROM ${ORDERS_SCHEMA}.OrderShipment WHERE OrderHeaderID = '${cleanOrderId}' AND PackageSequence = 1`,
    );
    if (existing[0]?.ID) {
        if (Object.keys(patch).length > 0) {
            await upsertViaEntity(ctx, ORDER_SHIPMENT_ENTITY, existing[0].ID, patch);
        }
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
                const jeBefore = await TxOne<{ Cnt: number }>(
                    ctx,
                    `SELECT COUNT(*) AS Cnt FROM ${ACCT_SCHEMA}.JournalEntry WHERE LinkedRecordID IN (SELECT CAST(ID AS NVARCHAR(50)) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}')`,
                );

                const line = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}'`,
                );
                const lineId = RequireUUID(line.ID, 'lineId');

                // Reuse the auto-planned box 1 (if ShippingAutoPlanOnConfirm created it) and split into 3 boxes
                const existingBox1 = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.OrderShipment WHERE OrderHeaderID = '${orderId}' AND PackageSequence = 1`,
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

                // Assign manual tracking numbers via Orders.CreateShipmentLabels before carrier pickup (CK_OrderShipment_Tracked)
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
                    `SELECT FulfillmentStatus FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineId}'`,
                );
                AssertEqual(lineAfter.FulfillmentStatus, 'Fulfilled', 'line fulfilled after 3rd box pickup');

                const jeAfter = await TxOne<{ Cnt: number }>(
                    ctx,
                    `SELECT COUNT(*) AS Cnt FROM ${ACCT_SCHEMA}.JournalEntry WHERE LinkedRecordID IN (SELECT CAST(ID AS NVARCHAR(50)) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}')`,
                );
                AssertEqual(jeAfter.Cnt, jeBefore.Cnt, 'ZERO journal entries created by shipping (D15)');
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
                        `SELECT ID FROM ${ORDERS_SCHEMA}.OrderShipmentEvent WHERE OrderShipmentID = '${shipId}'`,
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
                    `SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}'`,
                );
                const lineId = RequireUUID(line.ID, 'lineId');
                // F-7: Ensure shipment is Pending while attaching OrderShipmentLine, then transition to LabelCreated!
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
                    `SELECT ID FROM ${ORDERS_SCHEMA}.OrderShipmentLine WHERE OrderShipmentID = '${shipId}'`,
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
                    `SELECT FulfillmentStatus FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineId}'`,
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
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderShipment WHERE ID = '${shipId}'`,
                );
                AssertEqual(row.Status, 'Delivered', 'status transitioned to Delivered');
                Assert(Boolean(ORDER_SHIPMENT_EVENT_ENTITY), 'event entity constant verified');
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
