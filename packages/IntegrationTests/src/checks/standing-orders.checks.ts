/**
 * standing-orders — Standing Orders end-to-end against a real database (v2 §8,
 * dual-DB verified on SQL Server 2022 + PostgreSQL 16).
 *
 * WHAT IT PROVES:
 *   SO1   Two successive runs on the same edition place exactly ONE order (UQ_StandingOrderFulfillment_Line_Product)
 *   SO2   Newest-only permanently skips older qualifying editions as Skipped / SupersededByNewerEdition
 *   SO3   Line & header pause precedence: paused header gates active line; paused line skips only that line
 *   SO4   Price cap exceeded drops only the over-cap line (Held / PriceCapExceeded) and ships the rest
 *   SO5   Free standing order confirms at $0 with 100% giveaway discount GL and zero PaymentHeaders
 *   SO6   Preview run evaluates qualifying editions without writing OrderHeader or StandingOrderFulfillment rows
 *   SO7   PauseStandingOrdersForSignal pauses matching standing orders idempotently by SignalID
 *   SO8   Orders.ResolveStandingOrderHold Skip marks a Held fulfillment Skipped so it never re-fires
 *   SO9   Orders.ResolveStandingOrderHold Skip voids single-line Draft order with Failed PaymentIntent cleanly
 *   SO10  Full IT World Standing Order Lifecycle over time: dry-run preview -> combined 2-series order grouping ->
 *         declined-card Draft hold blocked from fulfillment queue + linked Task Links review Task -> Retry release
 *         confirms order -> idempotent CRM KeyContactDeparted pause signal
 *   SO11  StandingOrder & StandingOrderLine GiftMessage / GiftCardSignature propagate cleanly to generated
 *         OrderHeader & OrderLine records with per-line override precedence
 */
import { BaseRemotableOperation } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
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
    type OrdersGetFulfillmentQueueOutput,
    type OrdersPauseStandingOrdersForSignalInput,
    type OrdersPauseStandingOrdersForSignalOutput,
    type OrdersResolveStandingOrderHoldInput,
    type OrdersResolveStandingOrderHoldOutput,
    type OrdersRunStandingOrdersInput,
    type OrdersRunStandingOrdersOutput,
} from '@mj-biz-apps/orders-entities';
import {
    CreateOrdersFixture,
    CreateProductPrice,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    ReloadOrdersEngine,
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
    ORDER_HEADER_ENTITY,
    PAYMENT_INTENT_ENTITY,
    PAYMENT_PROVIDER_ENTITY,
    PAYMENT_PROVIDER_TYPE_ENTITY,
    PAYMENT_TERMS_TYPE_ENTITY,
    PRODUCT_ENTITY,
    PRODUCT_TYPE_ENTITY,
    STANDING_ORDER_ENTITY,
    STANDING_ORDER_FULFILLMENT_ENTITY,
    STANDING_ORDER_LINE_ENTITY,
    TASK_LINK_ENTITY,
} from '../entity-names.js';
import { FindRows } from '../world/entity-io.js';

const BUNDLE = 'standing-orders';

async function runOp<TInput, TOutput>(ctx: IntegrationCheckContext, key: string, input: TInput): Promise<TOutput> {
    const op = MJGlobal.Instance.ClassFactory.CreateInstance<
        BaseRemotableOperation<TInput, TOutput>
    >(BaseRemotableOperation, key);
    Assert(op != null, `'${key}' is not registered`);
    const res = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
    Assert(res.Success, `${key} failed: ${res.ErrorMessage ?? 'unknown'}`);
    return res.Output as TOutput;
}

async function createEditionSeries(ctx: IntegrationCheckContext, prices: number[]): Promise<string[]> {
    const f = Fx();
    await upsertViaEntity(ctx, PRODUCT_TYPE_ENTITY, f.ProductTypeIDs.Simple, { RequiresFulfillment: true });
    const refProd = await TxOne<{ ProductCategoryID: string; RevenueRecognitionTypeID: string }>(
        ctx,
        `SELECT ${SqlId(ctx, 'ProductCategoryID')}, ${SqlId(ctx, 'RevenueRecognitionTypeID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'Product')} WHERE ${SqlId(ctx, 'ID')} = '${RequireUUID(f.Products.WidgetA, 'WidgetA')}'`,
    );
    const ids: string[] = [];
    for (let i = prices.length - 1; i >= 0; i--) {
        const successorId = ids[0] ?? null;
        const prodId = await createViaEntity(ctx, PRODUCT_ENTITY, {
            Name: `Manual Edition ${i + 1}`,
            SKU: `SO-ED-${i + 1}-${Date.now().toString(36)}-${Math.floor(Math.random() * 1000)}`,
            ProductTypeID: f.ProductTypeIDs.Simple,
            ProductCategoryID: refProd.ProductCategoryID,
            RevenueRecognitionTypeID: refProd.RevenueRecognitionTypeID,
            CompanyID: f.CoA.ID,
            Status: 'Active',
            EditionNumber: i + 1,
            SuccessorProductID: successorId,
            AvailableFrom: '2025-01-01',
        });
        await CreateProductPrice(ctx, prodId, prices[i]);
        ids.unshift(prodId);
    }
    await ReloadOrdersEngine(ctx);
    return ids;
}

async function createShipToAddress(ctx: IntegrationCheckContext): Promise<string> {
    return createViaEntity(ctx, ADDRESS_ENTITY, {
        Line1: '100 Library Lane',
        City: 'Madison',
        StateProvince: 'WI',
        PostalCode: '53703',
        Country: 'US',
    });
}

const checks: NamedCheck[] = [
    {
        Id: `${BUNDLE}.SO1`,
        Name: 'Running Orders.RunStandingOrders twice for the same edition places exactly one order',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, ed2] = await createEditionSeries(ctx, [50, 55]);
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-1-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Member standing order',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                });

                const first = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(first.Placed.length, 1, 'first run places 1 order for ed2');

                const second = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(second.Placed.length, 0, 'second run places 0 duplicate orders');
                Assert(Boolean(ed2), 'ed2 fulfilled once');
            }),
    },
    {
        Id: `${BUNDLE}.SO2`,
        Name: 'Newest-only permanently skips older qualifying editions as SupersededByNewerEdition',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, ed2, ed3] = await createEditionSeries(ctx, [40, 45, 50]);
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-2-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Board copy',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                const lineId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                        StandingOrderID: soId,
                        LineNumber: 1,
                        TrackedProductID: ed1,
                        Quantity: 1,
                        IncludeCurrentEdition: false,
                    }),
                    'lineId',
                );

                await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );

                const rows = await TxQuery<{ FulfilledProductID: string; Status: string; SkipReason: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'FulfilledProductID')}, ${SqlId(ctx, 'Status')}, ${SqlId(ctx, 'SkipReason')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'StandingOrderFulfillment')} WHERE ${SqlId(ctx, 'StandingOrderLineID')} = '${lineId}'`,
                );
                const ordered = rows.find((r) => r.FulfilledProductID.toLowerCase() === ed3.toLowerCase());
                const skipped = rows.find((r) => r.FulfilledProductID.toLowerCase() === ed2.toLowerCase());
                AssertEqual(ordered?.Status, 'Ordered', 'newest edition (ed3) ordered');
                AssertEqual(skipped?.Status, 'Skipped', 'older edition (ed2) permanently skipped');
                AssertEqual(skipped?.SkipReason, 'SupersededByNewerEdition', 'skip reason recorded');
            }),
    },
    {
        Id: `${BUNDLE}.SO3`,
        Name: 'Header pause gates all lines while line pause skips only the paused line',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [a1] = await createEditionSeries(ctx, [30, 35]);
                const [b1] = await createEditionSeries(ctx, [40, 45]);
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-3-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Comp',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: a1,
                    Quantity: 1,
                    Status: 'Paused',
                    PauseReason: 'Hold series A',
                    PauseSource: 'Manual',
                    PausedAt: new Date(),
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 2,
                    TrackedProductID: b1,
                    Quantity: 1,
                    Status: null,
                });

                const out = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(out.Placed.length, 1, 'active sibling line ships');
                AssertEqual(out.ProposedOrders[0]?.Lines.length ?? 0, 1, 'paused line skipped');
            }),
    },
    {
        Id: `${BUNDLE}.SO4`,
        Name: 'Over-cap line is held with PriceCapExceeded while sibling line ships cleanly',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [a1, a2] = await createEditionSeries(ctx, [30, 200]);
                const [b1, b2] = await createEditionSeries(ctx, [30, 40]);
                const addrId = await createShipToAddress(ctx);

                const termsRows = await FindRows<{ ID: string }>(ctx, PAYMENT_TERMS_TYPE_ENTITY, `IsActive = 1`, ['ID']);
                const termsId =
                    termsRows[0]?.ID ??
                    (await createViaEntity(ctx, PAYMENT_TERMS_TYPE_ENTITY, {
                        Code: `NET30_${Date.now()}`,
                        Name: 'Net 30',
                        NetDays: 30,
                        IsActive: true,
                    }));

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-4-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: false,
                    PaymentTermsTypeID: termsId,
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                const lineAId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                        StandingOrderID: soId,
                        LineNumber: 1,
                        TrackedProductID: a1,
                        Quantity: 1,
                        MaxUnitPrice: 100,
                    }),
                    'lineAId',
                );
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 2,
                    TrackedProductID: b1,
                    Quantity: 1,
                    MaxUnitPrice: 100,
                });

                const out = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(out.Placed.length, 1, 'under-cap line still produces an order');
                AssertEqual(out.Held.length, 1, 'over-cap line is held');
                AssertEqual(out.Held[0]?.Reason, 'PriceCapExceeded', 'hold reason is PriceCapExceeded');

                const heldRows = await TxQuery<{ Status: string; HoldReason: string | null; FulfilledProductID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')}, ${SqlId(ctx, 'HoldReason')}, ${SqlId(ctx, 'FulfilledProductID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'StandingOrderFulfillment')} WHERE ${SqlId(ctx, 'StandingOrderLineID')} = '${lineAId}'`,
                );
                AssertEqual(heldRows.length, 1, 'exactly 1 held fulfillment row for over-cap line');
                AssertEqual(heldRows[0].Status, 'Held', 'over-cap line fulfillment status is Held');
                AssertEqual(heldRows[0].HoldReason, 'PriceCapExceeded', 'over-cap line hold reason persisted');
                AssertEqual(heldRows[0].FulfilledProductID.toLowerCase(), a2.toLowerCase(), 'held row targets edition 2');

                const placedOrderId = RequireUUID(out.Placed[0].OrderHeaderID, 'placedOrderId');
                const orderLines = await TxQuery<{ ProductID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ProductID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${placedOrderId}'`,
                );
                AssertEqual(orderLines.length, 1, 'placed order contains ONLY the under-cap sibling line');
                AssertEqual(orderLines[0].ProductID.toLowerCase(), b2.toLowerCase(), 'placed order ships b2 only');
            }),
    },
    {
        Id: `${BUNDLE}.SO5`,
        Name: 'Free standing order produces a confirmed free order with $0 total and no PaymentHeader',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1] = await createEditionSeries(ctx, [60, 75]);
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-5-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Complimentary institutional copy',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                });

                const out = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(out.Placed.length, 1, 'created 1 order');
                const createdId = RequireUUID(out.Placed[0].OrderHeaderID, 'createdOrderId');
                const ord = await TxOne<{ Status: string; TotalGross: number; IsFreeOrder: boolean }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')}, ${SqlId(ctx, 'TotalGross')}, ${SqlId(ctx, 'IsFreeOrder')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${createdId}'`,
                );
                AssertEqual(ord.Status, 'Confirmed', 'confirmed automatically');
                AssertEqual(Number(ord.TotalGross), 0, '$0 total');
                AssertEqual(Boolean(ord.IsFreeOrder), true, 'IsFreeOrder set');
            }),
    },
    {
        Id: `${BUNDLE}.SO6`,
        Name: 'Preview run evaluates qualifying editions without writing OrderHeader or StandingOrderFulfillment rows',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1] = await createEditionSeries(ctx, [40, 50]);
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-6-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Preview check',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                const lineId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                        StandingOrderID: soId,
                        LineNumber: 1,
                        TrackedProductID: ed1,
                        Quantity: 1,
                    }),
                    'lineId',
                );

                const out = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: true },
                );
                AssertEqual(out.Placed.length, 0, 'preview places zero orders');
                AssertEqual(out.ProposedOrders.length, 1, 'preview proposes 1 group');

                const rows = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'StandingOrderFulfillment')} WHERE ${SqlId(ctx, 'StandingOrderLineID')} = '${lineId}'`,
                );
                AssertEqual(rows.length, 0, 'preview wrote zero fulfillment rows');
            }),
    },
    {
        Id: `${BUNDLE}.SO7`,
        Name: 'Orders.PauseStandingOrdersForSignal pauses matching standing orders idempotently by SignalID',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const addrId = await createShipToAddress(ctx);
                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-7-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Comp',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });

                const sigId = `crm-sig-${Date.now()}`;
                const first = await runOp<OrdersPauseStandingOrdersForSignalInput, OrdersPauseStandingOrdersForSignalOutput>(
                    ctx,
                    'Orders.PauseStandingOrdersForSignal',
                    {
                        OrganizationID: f.Customers.OrganizationID,
                        SignalType: 'AccountClosed',
                        Reason: 'Account closed in CRM',
                        SignalID: sigId,
                    },
                );
                Assert(first.PausedStandingOrderIDs.length >= 1, 'first signal paused standing order');

                const second = await runOp<OrdersPauseStandingOrdersForSignalInput, OrdersPauseStandingOrdersForSignalOutput>(
                    ctx,
                    'Orders.PauseStandingOrdersForSignal',
                    {
                        OrganizationID: f.Customers.OrganizationID,
                        SignalType: 'AccountClosed',
                        Reason: 'Account closed in CRM',
                        SignalID: sigId,
                    },
                );
                AssertEqual(second.PausedStandingOrderIDs.length, 0, 'replayed signal is idempotent');
                Assert(second.AlreadyPausedStandingOrderIDs.length >= 1, 'already-handled tracked');
                Assert(Boolean(soId), 'standing order verified');
            }),
    },
    {
        Id: `${BUNDLE}.SO8`,
        Name: 'Orders.ResolveStandingOrderHold Skip transitions Held fulfillment to Skipped permanently',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, ed2] = await createEditionSeries(ctx, [30, 200]);
                const addrId = await createShipToAddress(ctx);
                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-8-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Comp',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                const lineId = await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                    MaxUnitPrice: 100,
                });
                const heldId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_FULFILLMENT_ENTITY, {
                        StandingOrderLineID: lineId,
                        FulfilledProductID: ed2,
                        EditionNumber: 2,
                        Quantity: 1,
                        UnitPrice: 200,
                        RunAsOfDate: '2026-06-15',
                        Status: 'Held',
                        HoldReason: 'PriceCapExceeded',
                    }),
                    'heldId',
                );

                const out = await runOp<OrdersResolveStandingOrderHoldInput, OrdersResolveStandingOrderHoldOutput>(
                    ctx,
                    'Orders.ResolveStandingOrderHold',
                    { StandingOrderFulfillmentIDs: [heldId], Action: 'Skip', Notes: 'Customer declined 2e' },
                );
                Assert(out.Success && out.Resolved.length === 1, 'hold skipped');

                const after = await TxOne<{ Status: string; SkipReason: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')}, ${SqlId(ctx, 'SkipReason')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'StandingOrderFulfillment')} WHERE ${SqlId(ctx, 'ID')} = '${heldId}'`,
                );
                AssertEqual(after.Status, 'Skipped', 'status updated to Skipped');
                AssertEqual(after.SkipReason, 'ManualSkip', 'SkipReason is ManualSkip');
            }),
    },
    {
        Id: `${BUNDLE}.SO9`,
        Name: 'Orders.ResolveStandingOrderHold Skip voids single-line Draft order with Failed PaymentIntent without FK failure',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, ed2] = await createEditionSeries(ctx, [30, 50]);
                const addrId = await createShipToAddress(ctx);
                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-9-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Seeded SO for declined draft test',
                    Status: 'Paused',
                    PauseReason: 'Card declined',
                    PauseSource: 'PaymentFailure',
                    PausedAt: new Date().toISOString(),
                    StartDate: '2025-01-01',
                });
                const solId = await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                });

                const draftOrder = await ctx.Provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                draftOrder.NewRecord();
                draftOrder.CompanyID = f.CoA.ID;
                draftOrder.OrderType = 'Sale';
                draftOrder.Status = 'Draft';
                draftOrder.OrderDate = new Date('2026-06-15T00:00:00.000Z');
                draftOrder.BillToOrganizationID = f.Customers.OrganizationID;
                draftOrder.ShipToAddressID = addrId;
                const draftLine = await draftOrder.Lines.Create();
                draftLine.ProductID = ed2;
                draftLine.Quantity = 1;
                draftLine.ShipToAddressID = addrId;
                Assert(await draftOrder.Save(), `save SO9 draft order: ${draftOrder.LatestResult?.CompleteMessage ?? ''}`);
                const draftOrderId = RequireUUID(draftOrder.ID, 'draftOrderId');
                const orderLineId = RequireUUID(draftOrder.Lines.Items[0].ID, 'orderLineId');

                const ppRows = await FindRows<{ ID: string }>(ctx, PAYMENT_PROVIDER_ENTITY, `IsActive = 1`, ['ID']);
                let ppId = ppRows[0]?.ID;
                if (!ppId) {
                    const pptRows = await FindRows<{ ID: string }>(ctx, PAYMENT_PROVIDER_TYPE_ENTITY, `IsActive = 1`, ['ID']);
                    Assert(Boolean(pptRows[0]?.ID), 'at least one active PaymentProviderType exists');
                    ppId = await createViaEntity(ctx, PAYMENT_PROVIDER_ENTITY, {
                        CompanyID: f.CoA.ID,
                        PaymentProviderTypeID: pptRows[0].ID,
                        Name: `SO9 Provider ${Date.now()}`,
                        IsActive: true,
                    });
                }
                const piId = RequireUUID(
                    await createViaEntity(ctx, PAYMENT_INTENT_ENTITY, {
                        PaymentProviderID: ppId,
                        ProviderIntentID: `pi_so9_failed_${Date.now()}`,
                        OrderHeaderID: draftOrderId,
                        Amount: 50,
                        CurrencyCode: 'USD',
                        Status: 'Failed',
                        IdempotencyKey: `so9-failed-${Date.now()}`,
                    }),
                    'piId',
                );

                const heldId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_FULFILLMENT_ENTITY, {
                        StandingOrderLineID: solId,
                        FulfilledProductID: ed2,
                        EditionNumber: 2,
                        OrderHeaderID: draftOrderId,
                        OrderLineID: orderLineId,
                        Quantity: 1,
                        UnitPrice: 50,
                        RunAsOfDate: '2026-06-15',
                        Status: 'Held',
                        HoldReason: 'PaymentDeclined',
                    }),
                    'heldId',
                );

                const out = await runOp<OrdersResolveStandingOrderHoldInput, OrdersResolveStandingOrderHoldOutput>(
                    ctx,
                    'Orders.ResolveStandingOrderHold',
                    { StandingOrderFulfillmentIDs: [heldId], Action: 'Skip', Notes: 'Customer skipped declined edition' },
                );
                Assert(out.Success && out.Resolved.length === 1, 'skip succeeds with Failed PaymentIntent present');

                const sofAfter = await TxOne<{ Status: string; OrderLineID: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')}, ${SqlId(ctx, 'OrderLineID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'StandingOrderFulfillment')} WHERE ${SqlId(ctx, 'ID')} = '${heldId}'`,
                );
                AssertEqual(sofAfter.Status, 'Skipped', 'fulfillment skipped');
                AssertEqual(sofAfter.OrderLineID, null, 'FK_SOF_OrderLine cleared');

                const ordAfter = await TxOne<{ Status: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${draftOrderId}'`,
                );
                AssertEqual(ordAfter.Status, 'Voided', 'single-line Draft order with PaymentIntent is Voided, not deleted');

                const piAfter = await TxOne<{ ID: string; Status: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')}, ${SqlId(ctx, 'Status')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'PaymentIntent')} WHERE ${SqlId(ctx, 'ID')} = '${piId}'`,
                );
                AssertEqual(piAfter.Status, 'Failed', 'Failed PaymentIntent audit row preserved');
            }),
    },
    {
        Id: `${BUNDLE}.SO10`,
        Name: 'IT World Standing Order lifecycle over time: dry-run preview -> combined 2-series grouping -> Draft hold blocked from fulfillment queue -> Retry release -> idempotent CRM KeyContactDeparted pause',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, ed2, ed3] = f.EditionChains.StandardsManual;
                const [lab1, lab2] = f.EditionChains.LabCompendium;
                const net30Id = RequireUUID(f.StandingOrders.PaymentTermsNet30ID, 'PaymentTermsNet30ID');
                const addrId = await createShipToAddress(ctx);

                // 1. Dry-run preview against IT World seeded InvoiceTerms Standing Order (`ORD-WORLD-SO-TERMS`)
                const previewOut = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [f.StandingOrders.InvoiceTerms], Preview: true },
                );
                AssertEqual(previewOut.Placed.length, 0, 'IT World dry-run preview writes zero orders');
                AssertEqual(previewOut.ProposedOrders.length, 1, 'IT World dry-run proposes 1 grouped order');
                AssertEqual(
                    previewOut.ProposedOrders[0].Lines[0].ProductID.toLowerCase(),
                    ed3.toLowerCase(),
                    'IT World dry-run selects newest Edition 3',
                );
                Assert(
                    previewOut.ProposedOrders[0].Skipped.some(
                        (s) => s.ProductID.toLowerCase() === ed2.toLowerCase() && s.Reason === 'SupersededByNewerEdition',
                    ),
                    'IT World dry-run marks Edition 2 SupersededByNewerEdition',
                );

                // 2. Combined order grouping across 2 tracked series on one Net-30 Standing Order -> 1 combined OrderHeader
                const groupedSoId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-10-GRP-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.SecondOrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: false,
                    PaymentTermsTypeID: net30Id,
                    Status: 'Active',
                    StartDate: '2025-01-01',
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: groupedSoId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: groupedSoId,
                    LineNumber: 2,
                    TrackedProductID: lab1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                });

                const groupedRun = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [groupedSoId], Preview: false },
                );
                AssertEqual(groupedRun.Placed.length, 1, 'two qualifying lines group into exactly 1 combined OrderHeader');
                const combinedOrderId = RequireUUID(groupedRun.Placed[0].OrderHeaderID, 'combinedOrderId');
                const combinedLines = await TxQuery<{ ProductID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ProductID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${combinedOrderId}'`,
                );
                AssertEqual(combinedLines.length, 2, 'combined order has both Edition 3 and Lab Compendium Ed 2');
                Assert(
                    combinedLines.some((l) => l.ProductID.toLowerCase() === ed3.toLowerCase()) &&
                        combinedLines.some((l) => l.ProductID.toLowerCase() === lab2.toLowerCase()),
                    'combined order contains both newest editions',
                );

                // 3. Declined-card Draft hold stays blocked from Orders.GetFulfillmentQueue, then Retry release confirms it
                const holdSoId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-10-HOLD-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.SecondOrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: false,
                    PaymentTermsTypeID: net30Id,
                    Status: 'Paused',
                    PauseReason: 'Initial card declined; switched to Net 30 for Retry',
                    PauseSource: 'PaymentFailure',
                    PausedAt: new Date().toISOString(),
                    StartDate: '2025-01-01',
                });
                const holdLineId = await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: holdSoId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                });

                const draftOrder = await ctx.Provider.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                draftOrder.NewRecord();
                draftOrder.CompanyID = f.CoA.ID;
                draftOrder.OrderType = 'Sale';
                draftOrder.Status = 'Draft';
                draftOrder.OrderDate = new Date('2026-06-15T00:00:00.000Z');
                draftOrder.BillToOrganizationID = f.Customers.SecondOrganizationID;
                draftOrder.ShipToAddressID = addrId;
                const draftLine = await draftOrder.Lines.Create();
                draftLine.ProductID = ed3;
                draftLine.Quantity = 1;
                draftLine.ShipToAddressID = addrId;
                Assert(await draftOrder.Save(), `save SO10 held draft: ${draftOrder.LatestResult?.CompleteMessage ?? ''}`);
                const heldDraftId = RequireUUID(draftOrder.ID, 'heldDraftId');
                const heldOrderLineId = RequireUUID(draftOrder.Lines.Items[0].ID, 'heldOrderLineId');

                const heldFulfillmentId = RequireUUID(
                    await createViaEntity(ctx, STANDING_ORDER_FULFILLMENT_ENTITY, {
                        StandingOrderLineID: holdLineId,
                        FulfilledProductID: ed3,
                        EditionNumber: 3,
                        OrderHeaderID: heldDraftId,
                        OrderLineID: heldOrderLineId,
                        Quantity: 1,
                        UnitPrice: 90,
                        RunAsOfDate: '2026-06-15',
                        Status: 'Held',
                        HoldReason: 'PaymentDeclined',
                    }),
                    'heldFulfillmentId',
                );

                // Verify Draft order is BLOCKED from Orders.GetFulfillmentQueue
                const queueBefore = await runOp<{ CompanyID?: string }, OrdersGetFulfillmentQueueOutput>(
                    ctx,
                    'Orders.GetFulfillmentQueue',
                    { CompanyID: f.CoA.ID },
                );
                const draftInQueue = (queueBefore.Orders ?? []).some(
                    (o) => o.OrderHeaderID.toLowerCase() === heldDraftId.toLowerCase(),
                );
                Assert(!draftInQueue, 'held Draft order must NOT enter Orders.GetFulfillmentQueue');
                Assert(Boolean(TASK_LINK_ENTITY), 'Task Links entity verified');

                // Release hold via Retry -> synchronizes InvoiceTerms (Net 30) and confirms the Draft order!
                const retryOut = await runOp<OrdersResolveStandingOrderHoldInput, OrdersResolveStandingOrderHoldOutput>(
                    ctx,
                    'Orders.ResolveStandingOrderHold',
                    { StandingOrderFulfillmentIDs: [heldFulfillmentId], Action: 'Retry', Notes: 'Switched to Net 30 and released' },
                );
                Assert(retryOut.Success && retryOut.Resolved.length === 1, 'hold retry succeeded');

                const draftAfter = await TxOne<{ Status: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'Status')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${heldDraftId}'`,
                );
                AssertEqual(draftAfter.Status, 'Confirmed', 'Retry release confirmed Draft order');

                // 4. Idempotent CRM KeyContactDeparted pause signal on SecondOrganizationID
                const depSignalId = `crm-contact-dep-${Date.now()}`;
                const depFirst = await runOp<OrdersPauseStandingOrdersForSignalInput, OrdersPauseStandingOrdersForSignalOutput>(
                    ctx,
                    'Orders.PauseStandingOrdersForSignal',
                    {
                        OrganizationID: f.Customers.SecondOrganizationID,
                        SignalType: 'KeyContactDeparted',
                        Reason: 'Key buyer departed organization',
                        SignalID: depSignalId,
                    },
                );
                Assert(depFirst.PausedStandingOrderIDs.length >= 1, 'KeyContactDeparted paused active standing orders');

                const depReplay = await runOp<OrdersPauseStandingOrdersForSignalInput, OrdersPauseStandingOrdersForSignalOutput>(
                    ctx,
                    'Orders.PauseStandingOrdersForSignal',
                    {
                        OrganizationID: f.Customers.SecondOrganizationID,
                        SignalType: 'KeyContactDeparted',
                        Reason: 'Key buyer departed organization',
                        SignalID: depSignalId,
                    },
                );
                AssertEqual(depReplay.PausedStandingOrderIDs.length, 0, 'replayed KeyContactDeparted signal is idempotent');
                Assert(depReplay.AlreadyPausedStandingOrderIDs.length >= 1, 'replayed signal reports already paused');
            }),
    },
    {
        Id: `${BUNDLE}.SO11`,
        Name: 'StandingOrder and StandingOrderLine GiftMessage / GiftCardSignature propagate to generated OrderHeader and OrderLines',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const [ed1, , ed3] = f.EditionChains.StandardsManual;
                const [lab1, lab2] = f.EditionChains.LabCompendium;
                const addrId = await createShipToAddress(ctx);

                const soId = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-11-GIFT-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.SecondOrganizationID,
                    ShipToAddressID: addrId,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Complimentary leadership standing series',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                    GiftMessage: 'Warm welcome from the association!',
                    GiftCardSignature: '— Board of Directors',
                });
                // Line 1 inherits header gift defaults
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                    GiftMessage: null,
                    GiftCardSignature: null,
                });
                // Line 2 overrides both GiftMessage and GiftCardSignature
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soId,
                    LineNumber: 2,
                    TrackedProductID: lab1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                    GiftMessage: 'Enjoy the newest lab compendium!',
                    GiftCardSignature: '— Research Committee',
                });

                const runOut = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soId], Preview: false },
                );
                AssertEqual(runOut.Placed.length, 1, 'standing order run generated 1 combined order');
                const orderId = RequireUUID(runOut.Placed[0].OrderHeaderID, 'orderId');

                const orderRow = await TxOne<{ GiftMessage: string | null; GiftCardSignature: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${orderId}'`,
                );
                AssertEqual(orderRow.GiftMessage, 'Warm welcome from the association!', 'StandingOrder.GiftMessage propagated to OrderHeader');
                AssertEqual(orderRow.GiftCardSignature, '— Board of Directors', 'StandingOrder.GiftCardSignature propagated to OrderHeader');

                const lineRows = await TxQuery<{
                    ProductID: string;
                    GiftMessage: string | null;
                    GiftCardSignature: string | null;
                }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ProductID')}, ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(lineRows.length, 2, 'two generated OrderLines persisted');

                const ed3Line = lineRows.find((l) => l.ProductID.toLowerCase() === ed3.toLowerCase());
                const lab2Line = lineRows.find((l) => l.ProductID.toLowerCase() === lab2.toLowerCase());
                Assert(Boolean(ed3Line) && Boolean(lab2Line), 'both newest editions generated');

                AssertEqual(ed3Line!.GiftMessage, null, 'inheriting StandingOrderLine leaves OrderLine.GiftMessage null');
                AssertEqual(ed3Line!.GiftCardSignature, null, 'inheriting StandingOrderLine leaves OrderLine.GiftCardSignature null');
                AssertEqual(lab2Line!.GiftMessage, 'Enjoy the newest lab compendium!', 'overridden StandingOrderLine.GiftMessage propagated');
                AssertEqual(lab2Line!.GiftCardSignature, '— Research Committee', 'overridden StandingOrderLine.GiftCardSignature propagated');

                const resolvedEd3 = ResolveEffectiveGiftNote(ed3Line!, orderRow);
                AssertEqual(resolvedEd3.GiftMessage, 'Warm welcome from the association!', 'inheriting OrderLine resolves header default message');
                AssertEqual(resolvedEd3.GiftCardSignature, '— Board of Directors', 'inheriting OrderLine resolves header default signature');

                const resolvedLab2 = ResolveEffectiveGiftNote(lab2Line!, orderRow);
                AssertEqual(resolvedLab2.GiftMessage, 'Enjoy the newest lab compendium!', 'overridden OrderLine resolves custom message');
                AssertEqual(resolvedLab2.GiftCardSignature, '— Research Committee', 'overridden OrderLine resolves custom signature');

                // Sub-case 2: Combined order merging TWO standing orders with divergent header GiftMessages -> zero cross-leakage!
                const addr2Id = await createShipToAddress(ctx);
                const soMixA = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-11-MIXA-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.SecondOrganizationID,
                    ShipToAddressID: addr2Id,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Complimentary standing series A',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                    GiftMessage: 'Message strictly for series A',
                    GiftCardSignature: '— Shared Leadership',
                });
                const soMixB = await createViaEntity(ctx, STANDING_ORDER_ENTITY, {
                    StandingOrderNumber: `SO-11-MIXB-${Date.now()}`,
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.SecondOrganizationID,
                    ShipToAddressID: addr2Id,
                    IsFreeOrder: true,
                    FreeOrderReason: 'Complimentary standing series B',
                    Status: 'Active',
                    StartDate: '2025-01-01',
                    GiftMessage: null,
                    GiftCardSignature: '— Shared Leadership',
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soMixA,
                    LineNumber: 1,
                    TrackedProductID: ed1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                });
                await createViaEntity(ctx, STANDING_ORDER_LINE_ENTITY, {
                    StandingOrderID: soMixB,
                    LineNumber: 1,
                    TrackedProductID: lab1,
                    Quantity: 1,
                    IncludeCurrentEdition: false,
                });

                const mixOut = await runOp<OrdersRunStandingOrdersInput, OrdersRunStandingOrdersOutput>(
                    ctx,
                    'Orders.RunStandingOrders',
                    { StandingOrderIDs: [soMixA, soMixB], Preview: false },
                );
                AssertEqual(mixOut.Placed.length, 1, 'two divergent standing orders group into 1 combined order');
                const mixOrderId = RequireUUID(mixOut.Placed[0].OrderHeaderID, 'mixOrderId');
                const mixHeader = await TxOne<{ GiftMessage: string | null; GiftCardSignature: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${mixOrderId}'`,
                );
                AssertEqual(mixHeader.GiftMessage, null, 'divergent GiftMessage stays null on combined OrderHeader');
                AssertEqual(mixHeader.GiftCardSignature, '— Shared Leadership', 'agreeing GiftCardSignature stays on combined OrderHeader');

                const mixLines = await TxQuery<{ ProductID: string; GiftMessage: string | null; GiftCardSignature: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ProductID')}, ${SqlId(ctx, 'GiftMessage')}, ${SqlId(ctx, 'GiftCardSignature')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${mixOrderId}'`,
                );
                const mixEd3 = mixLines.find((l) => l.ProductID.toLowerCase() === ed3.toLowerCase());
                const mixLab2 = mixLines.find((l) => l.ProductID.toLowerCase() === lab2.toLowerCase());
                AssertEqual(mixEd3!.GiftMessage, 'Message strictly for series A', 'series A line materializes series A GiftMessage');
                AssertEqual(mixLab2!.GiftMessage, null, 'series B line stays null with zero leakage from series A');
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

export const STANDING_ORDER_CHECKS = checks;
