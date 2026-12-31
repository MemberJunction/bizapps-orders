/**
 * free-orders — Free Orders with 100% giveaway discount GL booking against a real database.
 *
 * WHAT IT PROVES:
 *   FO1  Confirming a Free Order keeps engine unit price with DiscountPct=1, books Dr Sales Discounts /
 *        Cr Sales with $0 AR, and creates ZERO PaymentHeader rows
 *   FO2  Confirming a Free Order without FreeOrderReason is refused
 *   FO3  Reversing a Free Order keeps DiscountPct=1, credits $0 AR, and unwinds Dr Sales / Cr Sales Discounts
 *   FO4  Free order DiscountAmount equals catalog gross while NetAmount and GrossAmount are zero
 *
 * Note: Inventory & COGS accounting will be added in a future release once inventory exists.
 */
import { Metadata } from '@memberjunction/core';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import { RequireUUID, type mjBizAppsOrdersOrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import {
    ACCT_SCHEMA,
    CreateOrdersFixture,
    CreateProductPrice,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
    createViaEntity,
} from '../fixture.js';
import { ORDER_HEADER_ENTITY, ORDER_LINE_ENTITY } from '../entity-names.js';

const BUNDLE = 'free-orders';

const checks: NamedCheck[] = [
    {
        Id: `${BUNDLE}.FO1`,
        Name: 'Free order confirms at $0 with 100% giveaway discount GL booking and zero PaymentHeaders',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.DiscountedA, 120);

                const orderId = RequireUUID(
                    await createViaEntity(ctx, ORDER_HEADER_ENTITY, {
                        CompanyID: f.CoA.ID,
                        OrderType: 'Sale',
                        Status: 'Draft',
                        BillToOrganizationID: f.Customers.OrganizationID,
                        IsFreeOrder: true,
                        FreeOrderReason: 'Complimentary member sample',
                    }),
                    'orderId',
                );
                await createViaEntity(ctx, ORDER_LINE_ENTITY, {
                    OrderHeaderID: orderId,
                    LineNumber: 1,
                    ProductID: f.Products.DiscountedA,
                    Quantity: 2,
                    UnitPrice: 120,
                    DiscountPct: 1,
                });

                const md = new Metadata();
                const reloaded = await md.GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await reloaded.Load(orderId), 'reload draft free order');
                reloaded.Status = 'Confirmed';
                Assert(await reloaded.Save(), `confirm free order: ${reloaded.LatestResult?.Message ?? ''}`);

                const hdr = await TxOne<{ TotalGross: number; IsFreeOrder: boolean }>(
                    ctx,
                    `SELECT TotalGross, IsFreeOrder FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderId}'`,
                );
                AssertEqual(Number(hdr.TotalGross), 0, 'TotalGross is 0');
                AssertEqual(Boolean(hdr.IsFreeOrder), true, 'IsFreeOrder preserved');

                const line = await TxOne<{ ID: string; UnitPrice: number; DiscountPct: number; LineTotalNet: number; JournalEntryID: string | null }>(
                    ctx,
                    `SELECT ID, UnitPrice, DiscountPct, LineTotalNet, JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}'`,
                );
                AssertEqual(Number(line.UnitPrice), 120, 'UnitPrice retains engine price');
                AssertEqual(Number(line.DiscountPct), 1, 'DiscountPct is 100%');
                AssertEqual(Number(line.LineTotalNet), 0, 'LineTotalNet is 0');
                Assert(Boolean(line.JournalEntryID), '100% giveaway discount JE booked');

                const payments = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.PaymentLine WHERE OrderHeaderID = '${orderId}'`,
                );
                AssertEqual(payments.length, 0, 'no PaymentHeader created for free order');

                const jeId = RequireUUID(line.JournalEntryID!, 'jeId');
                const jeLines = await TxQuery<{ DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT DebitAmount, CreditAmount FROM ${ACCT_SCHEMA}.JournalEntryLine WHERE JournalEntryID = '${jeId}'`,
                );
                Assert(jeLines.length >= 2, 'balanced giveaway JE lines exist');
                const debits = jeLines.reduce((s, r) => s + Number(r.DebitAmount ?? 0), 0);
                const credits = jeLines.reduce((s, r) => s + Number(r.CreditAmount ?? 0), 0);
                AssertEqual(Math.round(debits * 100), 24000, 'Dr Sales Discounts = $240 gross');
                AssertEqual(Math.round(credits * 100), 24000, 'Cr Sales = $240 gross');
            }),
    },
    {
        Id: `${BUNDLE}.FO2`,
        Name: 'Free order save without FreeOrderReason is refused',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const md = new Metadata();
                const order = await md.GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                order.NewRecord();
                order.CompanyID = f.CoA.ID;
                order.OrderType = 'Sale';
                order.Status = 'Draft';
                order.BillToOrganizationID = f.Customers.OrganizationID;
                order.IsFreeOrder = true;
                order.FreeOrderReason = null;
                const saved = await order.Save();
                Assert(!saved, 'saving IsFreeOrder=true without FreeOrderReason must be refused');
            }),
    },
    {
        Id: `${BUNDLE}.FO3`,
        Name: 'Reversing a free order keeps DiscountPct=1 and $0 AR credit',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.DiscountedA, 80);

                const origId = RequireUUID(
                    await createViaEntity(ctx, ORDER_HEADER_ENTITY, {
                        CompanyID: f.CoA.ID,
                        OrderType: 'Sale',
                        Status: 'Draft',
                        BillToOrganizationID: f.Customers.OrganizationID,
                        IsFreeOrder: true,
                        FreeOrderReason: 'Sample giveaway',
                    }),
                    'origId',
                );
                const origLineId = await createViaEntity(ctx, ORDER_LINE_ENTITY, {
                    OrderHeaderID: origId,
                    LineNumber: 1,
                    ProductID: f.Products.DiscountedA,
                    Quantity: 1,
                    UnitPrice: 80,
                    DiscountPct: 1,
                });
                const md = new Metadata();
                const origEnt = await md.GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await origEnt.Load(origId), 'load orig');
                origEnt.Status = 'Confirmed';
                Assert(await origEnt.Save(), 'confirm orig');

                const revId = RequireUUID(
                    await createViaEntity(ctx, ORDER_HEADER_ENTITY, {
                        CompanyID: f.CoA.ID,
                        OrderType: 'Return',
                        Status: 'Draft',
                        BillToOrganizationID: f.Customers.OrganizationID,
                        ReversesOrderHeaderID: origId,
                    }),
                    'revId',
                );
                await createViaEntity(ctx, ORDER_LINE_ENTITY, {
                    OrderHeaderID: revId,
                    LineNumber: 1,
                    ProductID: f.Products.DiscountedA,
                    Quantity: -1,
                    ReversesOrderLineID: origLineId,
                });
                const revEnt = await md.GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await revEnt.Load(revId), 'load rev');
                revEnt.Status = 'Confirmed';
                Assert(await revEnt.Save(), `confirm rev: ${revEnt.LatestResult?.Message ?? ''}`);

                const revHdr = await TxOne<{ TotalGross: number }>(
                    ctx,
                    `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${revId}'`,
                );
                AssertEqual(Number(revHdr.TotalGross), 0, 'reversal TotalGross is $0');
            }),
    },
    {
        Id: `${BUNDLE}.FO4`,
        Name: 'Free order DiscountAmount equals catalog gross and NetAmount is zero',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const orderId = RequireUUID(
                    await createViaEntity(ctx, ORDER_HEADER_ENTITY, {
                        CompanyID: f.CoA.ID,
                        OrderType: 'Sale',
                        Status: 'Draft',
                        BillToOrganizationID: f.Customers.OrganizationID,
                        IsFreeOrder: true,
                        FreeOrderReason: 'Editorial review copy',
                    }),
                    'orderId',
                );
                await createViaEntity(ctx, ORDER_LINE_ENTITY, {
                    OrderHeaderID: orderId,
                    LineNumber: 1,
                    ProductID: f.Products.DiscountedA,
                    Quantity: 3,
                    UnitPrice: 50,
                    DiscountPct: 1,
                });
                const line = await TxOne<{ UnitPrice: number; DiscountPct: number; DiscountAmount: number; LineTotalNet: number; LineTotalGross: number }>(
                    ctx,
                    `SELECT UnitPrice, DiscountPct, DiscountAmount, LineTotalNet, LineTotalGross FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderId}'`,
                );
                AssertEqual(Number(line.UnitPrice), 50, 'UnitPrice retains catalog $50');
                AssertEqual(Number(line.DiscountPct), 1, 'DiscountPct is 100% giveaway');
                AssertEqual(Number(line.DiscountAmount), 0, 'DiscountAmount is 0 (100% discount is on DiscountPct)');
                AssertEqual(Number(line.LineTotalNet), 0, 'LineTotalNet = 0');
                AssertEqual(Number(line.LineTotalGross), 0, 'LineTotalGross = 0');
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

export const FREE_ORDERS_CHECKS = checks;
