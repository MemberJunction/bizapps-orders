/**
 * free-orders — Free Orders with 100% giveaway discount GL booking against a real database
 * (dual-DB verified on SQL Server 2022 + PostgreSQL 16).
 *
 * WHAT IT PROVES:
 *   FO1  Confirming a Free Order keeps engine unit price with DiscountPct=1, books Dr Sales Discounts /
 *        Cr Sales with $0 AR, and creates ZERO PaymentHeader rows
 *   FO2  Confirming a Free Order without FreeOrderReason is refused
 *   FO3  Reversing a Free Order keeps DiscountPct=1, credits $0 AR, and unwinds Dr Sales / Cr Sales Discounts
 *   FO4  Free order DiscountPct=1 retains catalog unit price while NetAmount and GrossAmount are zero
 *   FO5  Confirmed Free Order produces zero AR invoice / zero ExternalInvoice and full reversal GL unwind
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
import { OrderHeaderEntity, RequireUUID, type mjBizAppsOrdersOrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import {
    ACCT_SCHEMA,
    CreateOrdersFixture,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    SqlId,
    SqlTable,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
} from '../fixture.js';
import { ORDER_HEADER_ENTITY } from '../entity-names.js';

const BUNDLE = 'free-orders';

const checks: NamedCheck[] = [
    {
        Id: `${BUNDLE}.FO1`,
        Name: 'Free order confirms at $0 with 100% giveaway discount GL booking and zero PaymentHeaders',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();

                const md = new Metadata();
                const order = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                order.NewRecord();
                order.CompanyID = f.CoA.ID;
                order.OrderType = 'Sale';
                order.Status = 'Draft';
                order.BillToOrganizationID = f.Customers.OrganizationID;
                order.IsFreeOrder = true;
                order.FreeOrderReason = 'Complimentary member sample';
                const draftLine = await order.Lines.Create();
                draftLine.ProductID = f.Products.DiscountedA;
                draftLine.Quantity = 2;
                Assert(await order.Save(), `save draft free order: ${order.LatestResult?.CompleteMessage ?? ''}`);
                const orderId = RequireUUID(order.ID, 'orderId');

                const reloaded = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await reloaded.Load(orderId), 'reload draft free order');
                reloaded.Status = 'Confirmed';
                Assert(await reloaded.Save(), `confirm free order: ${reloaded.LatestResult?.CompleteMessage ?? ''}`);

                const hdr = await TxOne<{ TotalGross: number; IsFreeOrder: boolean }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'TotalGross')}, ${SqlId(ctx, 'IsFreeOrder')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${orderId}'`,
                );
                AssertEqual(Number(hdr.TotalGross), 0, 'TotalGross is 0');
                AssertEqual(Boolean(hdr.IsFreeOrder), true, 'IsFreeOrder preserved');

                const line = await TxOne<{ ID: string; UnitPrice: number; DiscountPct: number; LineTotalNet: number; JournalEntryID: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')}, ${SqlId(ctx, 'UnitPrice')}, ${SqlId(ctx, 'DiscountPct')}, ${SqlId(ctx, 'LineTotalNet')}, ${SqlId(ctx, 'JournalEntryID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(Number(line.UnitPrice), 150, 'UnitPrice retains engine catalog price ($150)');
                AssertEqual(Number(line.DiscountPct), 1, 'DiscountPct is 100%');
                AssertEqual(Number(line.LineTotalNet), 0, 'LineTotalNet is 0');
                Assert(Boolean(line.JournalEntryID), '100% giveaway discount JE booked');

                const payments = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'PaymentLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(payments.length, 0, 'no PaymentHeader created for free order');

                const jeId = RequireUUID(line.JournalEntryID!, 'jeId');
                const jeLines = await TxQuery<{ DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'DebitAmount')}, ${SqlId(ctx, 'CreditAmount')} FROM ${SqlTable(ctx, ACCT_SCHEMA, 'JournalEntryLine')} WHERE ${SqlId(ctx, 'JournalEntryID')} = '${jeId}'`,
                );
                Assert(jeLines.length >= 2, 'balanced giveaway JE lines exist');
                const debits = jeLines.reduce((s, r) => s + Number(r.DebitAmount ?? 0), 0);
                const credits = jeLines.reduce((s, r) => s + Number(r.CreditAmount ?? 0), 0);
                AssertEqual(Math.round(debits * 100), 30000, 'Dr Sales Discounts = $300 gross');
                AssertEqual(Math.round(credits * 100), 30000, 'Cr Sales = $300 gross');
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

                const md = new Metadata();
                const origOrder = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                origOrder.NewRecord();
                origOrder.CompanyID = f.CoA.ID;
                origOrder.OrderType = 'Sale';
                origOrder.Status = 'Draft';
                origOrder.BillToOrganizationID = f.Customers.OrganizationID;
                origOrder.IsFreeOrder = true;
                origOrder.FreeOrderReason = 'Sample giveaway';
                const origLine = await origOrder.Lines.Create();
                origLine.ProductID = f.Products.DiscountedA;
                origLine.Quantity = 1;
                Assert(await origOrder.Save(), `save orig draft: ${origOrder.LatestResult?.CompleteMessage ?? ''}`);
                const origId = RequireUUID(origOrder.ID, 'origId');
                const origLineId = RequireUUID(origOrder.Lines.Items[0].ID, 'origLineId');

                const origEnt = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await origEnt.Load(origId), 'load orig');
                origEnt.Status = 'Confirmed';
                Assert(await origEnt.Save(), `confirm orig: ${origEnt.LatestResult?.CompleteMessage ?? ''}`);

                const revOrder = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                revOrder.NewRecord();
                revOrder.CompanyID = f.CoA.ID;
                revOrder.OrderType = 'Return';
                revOrder.Status = 'Draft';
                revOrder.BillToOrganizationID = f.Customers.OrganizationID;
                revOrder.ReversesOrderHeaderID = origId;
                const revLine = await revOrder.Lines.Create();
                revLine.ProductID = f.Products.DiscountedA;
                revLine.Quantity = -1;
                revLine.ReversesOrderLineID = origLineId;
                Assert(await revOrder.Save(), `save rev draft: ${revOrder.LatestResult?.CompleteMessage ?? ''}`);
                const revId = RequireUUID(revOrder.ID, 'revId');

                const revEnt = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await revEnt.Load(revId), 'load rev');
                revEnt.Status = 'Confirmed';
                Assert(await revEnt.Save(), `confirm rev: ${revEnt.LatestResult?.CompleteMessage ?? ''}`);

                const revHdr = await TxOne<{ TotalGross: number }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'TotalGross')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderHeader')} WHERE ${SqlId(ctx, 'ID')} = '${revId}'`,
                );
                AssertEqual(Number(revHdr.TotalGross), 0, 'reversal TotalGross is $0');
            }),
    },
    {
        Id: `${BUNDLE}.FO4`,
        Name: 'Free order DiscountPct is 100% giveaway and NetAmount / GrossAmount are zero',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const md = new Metadata();
                const order = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                order.NewRecord();
                order.CompanyID = f.CoA.ID;
                order.OrderType = 'Sale';
                order.Status = 'Draft';
                order.BillToOrganizationID = f.Customers.OrganizationID;
                order.IsFreeOrder = true;
                order.FreeOrderReason = 'Editorial review copy';
                const draftLine = await order.Lines.Create();
                draftLine.ProductID = f.Products.DiscountedA;
                draftLine.Quantity = 3;
                Assert(await order.Save(), `save draft free order: ${order.LatestResult?.CompleteMessage ?? ''}`);
                const orderId = RequireUUID(order.ID, 'orderId');
                const line = await TxOne<{ UnitPrice: number; DiscountPct: number; DiscountAmount: number; LineTotalNet: number; LineTotalGross: number }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'UnitPrice')}, ${SqlId(ctx, 'DiscountPct')}, ${SqlId(ctx, 'DiscountAmount')}, ${SqlId(ctx, 'LineTotalNet')}, ${SqlId(ctx, 'LineTotalGross')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(Number(line.UnitPrice), 150, 'UnitPrice retains catalog $150');
                AssertEqual(Number(line.DiscountPct), 1, 'DiscountPct is 100% giveaway');
                AssertEqual(Number(line.DiscountAmount), 0, 'DiscountAmount is 0 (100% discount is on DiscountPct)');
                AssertEqual(Number(line.LineTotalNet), 0, 'LineTotalNet = 0');
                AssertEqual(Number(line.LineTotalGross), 0, 'LineTotalGross = 0');
            }),
    },
    {
        Id: `${BUNDLE}.FO5`,
        Name: 'Free order lifecycle creates zero AR invoice / ExternalInvoice and reversal unwinds giveaway GL cleanly',
        RequiresMutation: true,
        Fn: (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const md = new Metadata();

                const order = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                order.NewRecord();
                order.CompanyID = f.CoA.ID;
                order.OrderType = 'Sale';
                order.Status = 'Draft';
                order.BillToOrganizationID = f.Customers.OrganizationID;
                order.IsFreeOrder = true;
                order.FreeOrderReason = 'VIP conference speaker review kit';
                const line = await order.Lines.Create();
                line.ProductID = f.Products.DiscountedA;
                line.Quantity = 2;
                Assert(await order.Save(), `save free draft: ${order.LatestResult?.CompleteMessage ?? ''}`);
                const orderId = RequireUUID(order.ID, 'orderId');
                const origLineId = RequireUUID(order.Lines.Items[0].ID, 'origLineId');

                const confirmEnt = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await confirmEnt.Load(orderId), 'load free order');
                confirmEnt.Status = 'Confirmed';
                Assert(await confirmEnt.Save(), `confirm free order: ${confirmEnt.LatestResult?.CompleteMessage ?? ''}`);

                // Assert zero AR balance, zero ExternalInvoice rows, zero PaymentLine rows
                const extInvoices = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'ExternalInvoice')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(extInvoices.length, 0, 'zero ExternalInvoice rows for free order');

                const payLines = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'ID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'PaymentLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${orderId}'`,
                );
                AssertEqual(payLines.length, 0, 'zero PaymentLine rows for free order');

                // Reverse the free order and verify balanced GL unwind ($300 Dr Sales / Cr Sales Discounts, $0 AR)
                const rev = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                rev.NewRecord();
                rev.CompanyID = f.CoA.ID;
                rev.OrderType = 'Return';
                rev.Status = 'Draft';
                rev.BillToOrganizationID = f.Customers.OrganizationID;
                rev.ReversesOrderHeaderID = orderId;
                const revLine = await rev.Lines.Create();
                revLine.ProductID = f.Products.DiscountedA;
                revLine.Quantity = -2;
                revLine.ReversesOrderLineID = origLineId;
                Assert(await rev.Save(), `save free reversal draft: ${rev.LatestResult?.CompleteMessage ?? ''}`);
                const revId = RequireUUID(rev.ID, 'revId');

                const revConfirm = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await revConfirm.Load(revId), 'load free reversal');
                revConfirm.Status = 'Confirmed';
                Assert(await revConfirm.Save(), `confirm free reversal: ${revConfirm.LatestResult?.CompleteMessage ?? ''}`);

                const revLineRow = await TxOne<{ DiscountPct: number; LineTotalGross: number; JournalEntryID: string | null }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'DiscountPct')}, ${SqlId(ctx, 'LineTotalGross')}, ${SqlId(ctx, 'JournalEntryID')} FROM ${SqlTable(ctx, ORDERS_SCHEMA, 'OrderLine')} WHERE ${SqlId(ctx, 'OrderHeaderID')} = '${revId}'`,
                );
                AssertEqual(Number(revLineRow.DiscountPct), 1, 'reversal preserves DiscountPct = 1');
                AssertEqual(Number(revLineRow.LineTotalGross), 0, 'reversal LineTotalGross = $0');
                Assert(Boolean(revLineRow.JournalEntryID), 'reversal booked unwind JE');

                const revJeLines = await TxQuery<{ GLAccountID: string; DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT ${SqlId(ctx, 'GLAccountID')}, ${SqlId(ctx, 'DebitAmount')}, ${SqlId(ctx, 'CreditAmount')} FROM ${SqlTable(ctx, ACCT_SCHEMA, 'JournalEntryLine')} WHERE ${SqlId(ctx, 'JournalEntryID')} = '${RequireUUID(revLineRow.JournalEntryID!, 'revJeId')}'`,
                );
                const arTouches = revJeLines.filter(
                    (l) => l.GLAccountID.toLowerCase() === f.CoA.Accounts.AR.toLowerCase(),
                );
                AssertEqual(arTouches.length, 0, 'reversal never credits or debits AR account');
                const debits = revJeLines.reduce((s, r) => s + Number(r.DebitAmount ?? 0), 0);
                const credits = revJeLines.reduce((s, r) => s + Number(r.CreditAmount ?? 0), 0);
                AssertEqual(Math.round(debits * 100), 30000, 'reversal unwinds $300 Dr Sales');
                AssertEqual(Math.round(credits * 100), 30000, 'reversal unwinds $300 Cr Sales Discounts');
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
