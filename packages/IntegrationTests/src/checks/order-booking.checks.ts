/**
 * order-booking.checks.ts — the `order-booking` bundle (OB1–OB32).
 *
 * The core promise of this app: confirming an order writes correct, balanced double-entry into
 * accounting's ledger, atomically. Graduated from `test-harnesses/booking-live.mjs` tests 1–2.
 *
 * WHAT IT PROVES
 *   OB1  a confirmed order books ONE journal entry PER LINE (D10)
 *   OB2  each entry is single-company, resolved through product → category → company (D5/D12)
 *   OB3  the D25 origin pair points at the ORDER LINE that caused the entry
 *   OB4  every entry balances
 *   OB5  a deferred product credits Deferred Revenue, not Sales (D11/D14)
 *   OB6  a discount with no linked contra account NETS INTO the sales credit (D11 fallback)
 *   OB7  an unresolvable GL account REJECTS the confirm (all-or-none, D12)
 *   OB8  …and leaves no journal entries behind
 *   OB9  …and leaves the order unconfirmed
 *   OB10 the booking debits reconcile against the order's own totals
 *   OB11 a confirm with NO CUSTOMER is refused, and books nothing
 *   OB12 a confirm with NO LINES is refused
 *   OB13 ExpectedGrossTotal guards the price — a repriced order is refused, not booked
 *   OB14 a back-dated order is booked on the date it states
 *   OB15 confirm-after-draft with lines not loaded still books memberships
 *   OB16 a Draft with no lines saves (lines are required only at confirm)
 *   OB17 a draft line can be removed and replaced — the removed row actually leaves the database
 *   OB18 an order with NO payment schedule debits AR alone — no contract-asset line exists (D89)
 *   OB19 confirming a non-scheduled line sets BilledToDate to its NET, not net + charges (D92)
 *   OB20 recognition on such a line relieves Deferred, never opening a contract asset (D92)
 *   OB21 a booked header refuses its frozen columns through the entity, naming the field, and still
 *        saves an unfrozen one (golive #262)
 *   OB22 the database refuses a booked header's OrderDate change, however it is reached (51013)
 *   OB23 the database refuses a booked order leaving Confirmed (51014)
 *   OB24 the database refuses a booked line's CompanyID change (51003)
 *   OB25 the database refuses clearing a booked line's JournalEntryID (51008, #262)
 *   OB26 the database refuses re-pointing a booked line at another journal entry (51008, #262)
 *   OB27 a draft line for a product this process never cached (written by raw SQL, so no entity
 *        event) saves with the product's company instead of failing on a null CompanyID (golive #301)
 *   OB28 …and an order of such a product confirms and books under the product's company (golive #301)
 *   OB29 a taxed order saved as a draft and then confirmed books balanced entries whose receivable is
 *        the order's gross, with one set of tax rows per line (#484)
 *   OB30 …and keeps one price breakdown per line, not one per save
 *   OB31 a paid line beside a line at its $0 catalog price is refused at the confirm checklist and by
 *        the save, before journal booking, naming the line once (golive #328)
 *   OB32 a checkout order is not held by that rule; the same lines entered by hand are
 *   OB33 a draft order deleted as one record takes its lines, their dimension tags, choices and price
 *        components, and a bundle's component lines (#843, #1247)
 *   OB34 a saved draft line deleted on its own takes the rows that point at it; the order and its
 *        other lines stay (#1247: it used to fail on FK_OrderLineDimension_OrderLine)
 *   OB35 a bundle line deleted on its own takes its component lines first (FK_OrderLine_ParentOrderLine)
 *   OB36 a line on a Confirmed order deleted on its own is refused, and nothing changes
 *   OB37 a refusal midway through a bundle line's delete rolls every row back
 *
 * Deterministic (no model calls). Every check runs inside a rolled-back transaction.
 */
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import {
    ACCT_SCHEMA,
    CreateBundleItem,
    CreateOrdersFixture,
    CreateProductPrice,
    Fx,
    InRolledBackTransaction,
    NormID,
    ORDERS_SCHEMA,
    SameID,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
} from '../fixture.js';
import { randomUUID } from 'node:crypto';
import { Metadata, type BaseEntity } from '@memberjunction/core';
import { OrderHeaderEntity, OrdersEngine, RegisterOrderLineEditVeto, type mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';
import { World } from '../world/world.js';
import { BuildOrder, ConfirmOrder } from '../order-builder.js';
import { ORDER_HEADER_ENTITY, ORDER_LINE_ENTITY } from '../entity-names.js';

/** `11300 Unbilled Revenue (Contract Asset)` — the D89 role's account in the world fixture. */
const UNBILLED_CODE = '11300';

/** The three-line multi-company order OB1–OB6 all read from — built once per check, inside its tx. */
async function confirmMultiCompanyOrder(ctx: IntegrationCheckContext) {
    const f = Fx();
    // WidgetB's engine price, so its stated 50 is not a concession the confirm gate would hold.
    await CreateProductPrice(ctx, f.Products.WidgetB, 50);
    const result = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 100 },
            {
                ProductID: f.Products.EventA,
                Quantity: 1,
                UnitPrice: 1200,
                ServicePeriodStart: '2026-08-01',
                ServicePeriodEnd: '2026-08-31',
            },
            { ProductID: f.Products.WidgetB, Quantity: 3, UnitPrice: 50, DiscountPct: 0.1 },
        ],
    });
    Assert(result.Saved, `confirm failed: ${result.Message}`);
    return result;
}

/** A confirmed single-line order in company A — the subject of the database-guard checks. */
async function confirmedOrderID(ctx: IntegrationCheckContext): Promise<string> {
    const f = Fx();
    const sale = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 100 }],
    });
    Assert(sale.Saved, `confirm failed: ${sale.Message}`);
    return sale.Order.ID as string;
}

/** Run a write the database must refuse, and return the refusal's message. */
async function refusedBy(ctx: IntegrationCheckContext, sql: string): Promise<string> {
    try {
        await TxQuery(ctx, sql);
    } catch (e) {
        return (e as Error).message;
    }
    throw new Error(`the database accepted a write it must refuse: ${sql}`);
}

interface LineJoinRow {
    OrderLineID: string;
    CompanyID: string;
    JournalEntryID: string | null;
    JECompany: string;
    LinkedRecordID: string;
    EntryType: string;
}

/** Every order line joined to the journal entry it produced. */
async function lineEntries(ctx: IntegrationCheckContext, orderID: string) {
    return TxQuery<LineJoinRow>(
        ctx,
        `SELECT ol.ID AS OrderLineID, p.CompanyID, ol.JournalEntryID,
                je.CompanyID AS JECompany, je.LinkedRecordID, (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) AS EntryType
         FROM ${ORDERS_SCHEMA}.OrderLine ol
         JOIN ${ORDERS_SCHEMA}.Product p ON p.ID = ol.ProductID
         LEFT JOIN ${ACCT_SCHEMA}.vwJournalEntries je ON je.ID = ol.JournalEntryID
         WHERE ol.OrderHeaderID = '${orderID}'`,
    );
}

/**
 * A product written the way a catalog loader or another process writes one: a raw INSERT, which
 * fires no entity event, so this process's `OrdersEngine` never hears of it (golive #301). Copies
 * the classification of `like` so booking resolves the same GL accounts, and its status and availability
 * window so the sellability check treats it as `like` (the column default is Draft), and adds NO price row.
 */
async function productCachedNowhere(ctx: IntegrationCheckContext, like: string): Promise<{ ID: string; CompanyID: string }> {
    // Warm the cache FIRST, as MJAPI does at startup. A cache that first loads after the INSERT
    // simply reads the new row, and the check would pass without exercising the stale cache at all.
    await OrdersEngine.Instance.Config(false, ctx.User, ctx.Provider);
    Assert(OrdersEngine.Instance.Products.length > 0, 'precondition: the engine cache is loaded');
    const id = randomUUID();
    const sku = `G301-${id.slice(0, 8)}`;
    await TxQuery(
        ctx,
        `INSERT INTO ${ORDERS_SCHEMA}.Product (ID, Name, SKU, ProductTypeID, ProductCategoryID, CompanyID, RevenueRecognitionTypeID,
                                               Status, AvailableFrom, AvailableTo)
         SELECT '${id}', '${sku}', '${sku}', ProductTypeID, ProductCategoryID, CompanyID, RevenueRecognitionTypeID,
                Status, AvailableFrom, AvailableTo
           FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${like}'`,
    );
    Assert(!OrdersEngine.Instance.ProductByID(id), 'precondition: the raw INSERT must not reach the engine cache');
    const row = await TxOne<{ CompanyID: string }>(ctx, `SELECT CompanyID FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${id}'`);
    return { ID: id, CompanyID: row.CompanyID };
}

/**
 * Run a check that pulls an uncommitted product into the engine, then drop it from the cache again:
 * the rollback removes the row, and the shared rollback helper only reloads prices.
 */
async function withUncachedProduct(ctx: IntegrationCheckContext, body: () => Promise<void>): Promise<void> {
    try {
        await InRolledBackTransaction(ctx, body);
    } finally {
        await OrdersEngine.Instance.RefreshItem('_products');
    }
}

// ─── Deleting a draft (OB33–OB37) ────────────────────────────────────────────────────────────────

/** Row counts that matter to a draft's delete, for one order or one line. */
interface DeleteRows {
    Header: number;
    Lines: number;
    Components: number;
    Dimensions: number;
    Choices: number;
    PriceComponents: number;
}

async function draftRows(ctx: IntegrationCheckContext, orderID: string): Promise<DeleteRows> {
    const r = await TxOne<DeleteRows>(
        ctx,
        `SELECT (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}') AS Header,
                (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}') AS Lines,
                (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLine
                  WHERE OrderHeaderID = '${orderID}' AND ParentOrderLineID IS NOT NULL) AS Components,
                (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLineDimension d
                   JOIN ${ORDERS_SCHEMA}.OrderLine l ON l.ID = d.OrderLineID WHERE l.OrderHeaderID = '${orderID}') AS Dimensions,
                (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLineChoice c
                   JOIN ${ORDERS_SCHEMA}.OrderLine l ON l.ID = c.OrderLineID WHERE l.OrderHeaderID = '${orderID}') AS Choices,
                (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLinePriceComponent pc
                   JOIN ${ORDERS_SCHEMA}.OrderLine l ON l.ID = pc.OrderLineID WHERE l.OrderHeaderID = '${orderID}') AS PriceComponents`,
    );
    return {
        Header: Number(r.Header),
        Lines: Number(r.Lines),
        Components: Number(r.Components),
        Dimensions: Number(r.Dimensions),
        Choices: Number(r.Choices),
        PriceComponents: Number(r.PriceComponents),
    };
}

/** How many rows still point at, or are, one line. */
async function lineRowCount(ctx: IntegrationCheckContext, lineID: string): Promise<number> {
    const r = await TxOne<{ N: number }>(
        ctx,
        `SELECT (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}')
              + (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLineDimension WHERE OrderLineID = '${lineID}')
              + (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLineChoice WHERE OrderLineID = '${lineID}')
              + (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLinePriceComponent WHERE OrderLineID = '${lineID}') AS N`,
    );
    return Number(r.N);
}

/** The ids of a saved draft's lines, by role. */
interface DraftForDelete {
    OrderID: string;
    /** WidgetA, tagged with a dimension and carrying a buyer's choice. */
    TaggedLineID: string;
    /** WidgetB, the line that must survive the others' deletes. */
    PlainLineID: string;
    /** BundleA's rollup parent, and its expanded component lines. */
    BundleLineID: string;
    ComponentLineIDs: string[];
}

/**
 * A draft built through the real save path, carrying every row a draft line's delete has to take:
 * a dimension tag (the line's own DimensionID, reconciled into OrderLineDimension on save), a buyer's
 * choice (OrderLineChoice, through the line's Choices collection) and a bundle that expands into
 * component lines (FK_OrderLine_ParentOrderLine). Price components are counted too, but a draft at
 * stated prices may carry none, so their presence is not required.
 *
 * The setup is asserted, not assumed: a delete check over a draft with no dimension rows would pass
 * on the code that failed in production.
 */
async function savedDraftForDelete(ctx: IntegrationCheckContext): Promise<DraftForDelete> {
    const f = Fx();
    const world = World();
    await CreateProductPrice(ctx, f.Products.WidgetA, 100);
    await CreateProductPrice(ctx, f.Products.WidgetB, 40);
    await CreateProductPrice(ctx, f.Products.BundlePartX, 75);
    await CreateProductPrice(ctx, f.Products.BundlePartY, 25);
    await CreateProductPrice(ctx, f.Products.BundleA, 100);
    await CreateBundleItem(ctx, f.Products.BundleA, f.Products.BundlePartX, { SortOrder: 10 });
    await CreateBundleItem(ctx, f.Products.BundleA, f.Products.BundlePartY, { SortOrder: 20 });

    const built = await BuildOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [
            {
                ProductID: f.Products.WidgetA,
                Quantity: 1,
                UnitPrice: 100,
                Choices: [{ GroupKey: 'department', GroupLabel: 'Department', OptionValue: 'marketing', OptionLabel: 'Marketing' }],
            },
            { ProductID: f.Products.WidgetB, Quantity: 1, UnitPrice: 40 },
            { ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 100 },
        ],
    });
    const tagged = built.Lines[0];
    const deptID = world.Dimensions['DEPT'];
    const editID = world.DimensionValues['DEPT:EDIT'];
    Assert(!!deptID && !!editID, 'the world carries the DEPT dimension and its EDIT value');
    tagged.DimensionID = deptID;
    tagged.DimensionValueID = editID;
    Assert(await built.Order.Save(), `the draft must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`);

    const orderID = built.Order.ID as string;
    const lines = await TxQuery<{ ID: string; ProductID: string; ParentOrderLineID: string | null }>(
        ctx,
        `SELECT ID, ProductID, ParentOrderLineID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`,
    );
    const byProduct = (productID: string) => lines.find((l) => SameID(l.ProductID, productID) && !l.ParentOrderLineID);
    const bundle = byProduct(f.Products.BundleA);
    const taggedRow = byProduct(f.Products.WidgetA);
    const plainRow = byProduct(f.Products.WidgetB);
    Assert(!!bundle && !!taggedRow && !!plainRow, `the three lines the spec named are saved: ${JSON.stringify(lines)}`);
    const components = lines.filter((l) => SameID(l.ParentOrderLineID, bundle!.ID)).map((l) => l.ID);

    const rows = await draftRows(ctx, orderID);
    AssertEqual(rows.Components, 2, 'the bundle expanded into its two component lines');
    Assert(rows.Dimensions >= 1, `the tagged line carries a dimension row (setup): ${JSON.stringify(rows)}`);
    AssertEqual(rows.Choices, 1, "the tagged line carries the buyer's choice (setup)");

    return {
        OrderID: orderID,
        TaggedLineID: taggedRow!.ID,
        PlainLineID: plainRow!.ID,
        BundleLineID: bundle!.ID,
        ComponentLineIDs: components,
    };
}

/** A line loaded fresh, as the GraphQL delete resolver loads it: no collections, no order graph. */
async function loadLine(ctx: IntegrationCheckContext, lineID: string): Promise<BaseEntity> {
    const line = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, ctx.User);
    Assert(await line.Load(lineID), `line ${lineID} must load`);
    return line;
}

export const OrderBookingChecks: NamedCheck[] = [
    {
        Id: 'order-booking.OB1',
        Name: 'OB1: a confirmed order books one journal entry per line',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { Order } = await confirmMultiCompanyOrder(ctx);
                const rows = await lineEntries(ctx, Order.ID as string);
                AssertEqual(rows.length, 3, 'order line count');
                Assert(
                    rows.every((r) => r.JournalEntryID != null),
                    `some lines were never stamped with a journal entry: ${JSON.stringify(rows)}`,
                );
                Assert(
                    rows.every((r) => r.EntryType === 'OrderBooking'),
                    `every line's entry must be an OrderBooking entry: ${JSON.stringify(rows.map((r) => r.EntryType))}`,
                );
            }),
    },
    {
        Id: 'order-booking.OB2',
        Name: "OB2: each entry's company comes from its own line, not the order header",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const { Order } = await confirmMultiCompanyOrder(ctx);
                const rows = await lineEntries(ctx, Order.ID as string);

                Assert(
                    rows.every((r) => SameID(r.JECompany, r.CompanyID)),
                    `journal entry company must match its line's product company: ${JSON.stringify(rows)}`,
                );
                // The order header is Co A, but one line's product belongs to Co B — if the header
                // were the source of truth this would be 1, and the multi-company promise a lie.
                const distinct = new Set(rows.map((r) => NormID(r.JECompany)));
                AssertEqual(distinct.size, 2, 'distinct companies across the entries');
                Assert(distinct.has(NormID(f.CoB.ID)), 'the Co B line did not book into Co B');
                Assert(distinct.has(NormID(f.CoA.ID)), 'the Co A lines did not book into Co A');
            }),
    },
    {
        Id: 'order-booking.OB3',
        Name: 'OB3: the polymorphic origin pair points at the order line that caused the entry',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { Order } = await confirmMultiCompanyOrder(ctx);
                const rows = await lineEntries(ctx, Order.ID as string);
                Assert(
                    rows.every((r) => SameID(r.LinkedRecordID, r.OrderLineID)),
                    `LinkedRecordID must be the OrderLineID: ${JSON.stringify(rows)}`,
                );

                const entityName = await TxOne<{ Name: string }>(
                    ctx,
                    `SELECT TOP 1 e.Name FROM ${ACCT_SCHEMA}.vwJournalEntries je
                     JOIN __mj.Entity e ON e.ID = je.LinkedEntityID
                     JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.JournalEntryID = je.ID
                     WHERE ol.OrderHeaderID = '${Order.ID}'`,
                );
                AssertEqual(entityName.Name, ORDER_LINE_ENTITY, 'LinkedEntityID resolves to');
            }),
    },
    {
        Id: 'order-booking.OB4',
        Name: 'OB4: every journal entry balances',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { Order } = await confirmMultiCompanyOrder(ctx);
                const balances = await TxQuery<{ JournalEntryID: string; D: number; C: number }>(
                    ctx,
                    `SELECT jel.JournalEntryID,
                            SUM(jel.DebitAmount) AS D, SUM(jel.CreditAmount) AS C
                     FROM ${ACCT_SCHEMA}.JournalEntryLine jel
                     -- QUALIFIED deliberately. OrderLine does have JournalEntryID so this one was
                     -- correct, but an unqualified name in a subquery silently binds to the OUTER
                     -- query when the inner table lacks the column, and the IN then matches
                     -- everything. That exact mistake made composition's CX8 sum the whole database.
                     WHERE jel.JournalEntryID IN (
                         SELECT ol.JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine ol
                         WHERE ol.OrderHeaderID = '${Order.ID}' AND ol.JournalEntryID IS NOT NULL)
                     GROUP BY jel.JournalEntryID`,
                );
                AssertEqual(balances.length, 3, 'entries with lines');
                Assert(
                    balances.every((b) => Number(b.D) === Number(b.C)),
                    `unbalanced entry: ${JSON.stringify(balances)}`,
                );
                Assert(
                    balances.every((b) => Number(b.D) > 0),
                    `an entry with zero debits is not a real entry: ${JSON.stringify(balances)}`,
                );
            }),
    },
    {
        Id: 'order-booking.OB10',
        Name: 'OB10: the booking debits reconcile against the ORDER\'s own totals',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // WHY THIS IS NOT OB4. OB4 proves each entry balances INTERNALLY — debits equal
                // credits. An entry can balance perfectly and be for the wrong AMOUNT: book 90
                // against a 100 line and Dr 90 / Cr 90 is still a balanced entry, still posted,
                // still plausible. Nothing in OB1-OB9 would notice, because every one of them asks
                // about the entry's shape rather than its size.
                //
                // The receivable is the anchor. What the order says the customer owes must equal
                // what the ledger says we are owed, or the two records of the same fact disagree —
                // which is the one thing a general ledger exists to prevent.
                const f = Fx();
                // The lower of the two stated prices, so neither is a concession the confirm gate holds.
                await CreateProductPrice(ctx, f.Products.WidgetA, 50);
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: f.Tax.AddressIDs.get('SantaClara'),
                    Lines: [
                        { ProductID: f.Products.WidgetA, Quantity: 3, UnitPrice: 100 },
                        { ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 50, DiscountPct: 0.2 },
                    ],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const header = await TxOne<{ TotalGross: number }>(
                    ctx,
                    `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${result.Order.ID}'`,
                );

                // AR is debited for net + tax + charges on every line, so the receivable across the
                // order's booking entries IS the order's gross. Deliberately an order carrying a
                // discount AND tax: on a plain undiscounted line the wrong number and the right one
                // coincide, which is exactly why a defect here survives ordinary fixtures.
                const ar = await TxOne<{ Net: number }>(
                    ctx,
                    `SELECT ISNULL(SUM(jel.DebitAmount),0) - ISNULL(SUM(jel.CreditAmount),0) AS Net
                       FROM ${ACCT_SCHEMA}.JournalEntryLine jel
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE gl.Code = '11201'
                        AND jel.JournalEntryID IN (
                            SELECT ol.JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine ol
                             WHERE ol.OrderHeaderID = '${result.Order.ID}' AND ol.JournalEntryID IS NOT NULL)`,
                );

                AssertEqual(
                    Math.round(Number(ar.Net) * 100) / 100,
                    Math.round(Number(header.TotalGross) * 100) / 100,
                    'the receivable the ledger raised must equal what the order says is owed',
                );
                Assert(Number(header.TotalGross) > 0, 'and the order is actually worth something');
            }),
    },
    {
        Id: 'order-booking.OB5',
        Name: 'OB5: a deferred product credits Deferred Revenue instead of Sales',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const { Order } = await confirmMultiCompanyOrder(ctx);
                const credits = await TxQuery<{ Code: string; CreditAmount: number }>(
                    ctx,
                    `SELECT gl.Code, jel.CreditAmount
                     FROM ${ORDERS_SCHEMA}.OrderLine ol
                     JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = ol.JournalEntryID
                     JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                     WHERE ol.OrderHeaderID = '${Order.ID}'
                       AND ol.ProductID = '${f.Products.EventA}'
                       AND jel.CreditAmount > 0`,
                );
                AssertEqual(credits.length, 1, 'credit lines on the deferred entry');
                AssertEqual(credits[0].Code, '21301', 'the deferred line credits account');
                AssertEqual(Number(credits[0].CreditAmount), 1200, 'deferred credit amount');
            }),
    },
    {
        Id: 'order-booking.OB6',
        Name: 'OB6: a discount with no contra account nets into the sales credit',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const { Order } = await confirmMultiCompanyOrder(ctx);
                // 3 × $50 less 10% = $135. With no 'Sales Discounts' link on Co B, the $15 must
                // disappear INTO the sales credit rather than becoming its own contra line.
                const lines = await TxQuery<{ Code: string; DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT gl.Code, jel.DebitAmount, jel.CreditAmount
                     FROM ${ORDERS_SCHEMA}.OrderLine ol
                     JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = ol.JournalEntryID
                     JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                     WHERE ol.OrderHeaderID = '${Order.ID}' AND ol.ProductID = '${f.Products.WidgetB}'`,
                );
                AssertEqual(lines.length, 2, `discounted entry line count: ${JSON.stringify(lines)}`);

                const sales = lines.find((l) => l.Code === '40100');
                const ar = lines.find((l) => l.Code === '11201');
                Assert(sales != null, `no sales credit found: ${JSON.stringify(lines)}`);
                Assert(ar != null, `no AR debit found: ${JSON.stringify(lines)}`);
                AssertEqual(Number(sales!.CreditAmount), 135, 'sales credit is NET of the discount');
                AssertEqual(Number(ar!.DebitAmount), 135, 'AR debit');
            }),
    },
    {
        Id: 'order-booking.OB7',
        Name: 'OB7: an unresolvable GL account rejects the confirm',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Co C has GL accounts but NO GLAccountLink rows, so the Sales role cannot resolve.
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [
                        { ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 100 },
                        { ProductID: f.Products.WidgetC, Quantity: 1, UnitPrice: 100 },
                    ],
                });
                Assert(!result.Saved, 'confirm must be REJECTED when a line has no resolvable account');
                // Assert the REASON, not just the rejection. Any broken save also returns false —
                // including a run where the entity subclasses were never registered and no booking
                // logic ran at all — so a bare `!Saved` is a check that can pass while proving
                // nothing. The message must name the account resolution that actually failed.
                Assert(
                    /no gl account is linked for role/i.test(result.Message),
                    `the rejection should name the unresolvable GL role, got: ${result.Message}`,
                );
            }),
    },
    {
        Id: 'order-booking.OB8',
        Name: 'OB8: a rejected confirm leaves no journal entries behind',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const companies = [f.CoA.ID, f.CoB.ID, f.CoC.ID].map((c) => `'${c}'`).join(',');
                const before = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.vwJournalEntries WHERE CompanyID IN (${companies})`,
                );

                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [
                        // The GOOD line comes first, so it is booked before the bad one fails —
                        // if the rollback were partial, this is the entry that would survive.
                        { ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 100 },
                        { ProductID: f.Products.WidgetC, Quantity: 1, UnitPrice: 100 },
                    ],
                });
                Assert(!result.Saved, 'precondition: the confirm must have been rejected');
                Assert(
                    /no gl account is linked for role/i.test(result.Message),
                    `precondition: rejected for the RIGHT reason, got: ${result.Message}`,
                );

                const after = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.vwJournalEntries WHERE CompanyID IN (${companies})`,
                );
                AssertEqual(Number(after.N), Number(before.N), 'journal entry count after a rejected confirm');
            }),
    },
    {
        Id: 'order-booking.OB9',
        Name: 'OB9: a rejected confirm leaves the order unconfirmed',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [{ ProductID: f.Products.WidgetC, Quantity: 1, UnitPrice: 100 }],
                });
                Assert(!result.Saved, 'precondition: the confirm must have been rejected');
                Assert(
                    /no gl account is linked for role/i.test(result.Message),
                    `precondition: rejected for the RIGHT reason, got: ${result.Message}`,
                );

                const persisted = await TxQuery<{ Status: string }>(
                    ctx,
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${result.Order.ID}'`,
                );
                Assert(
                    persisted.length === 0 || persisted[0].Status !== 'Confirmed',
                    `a rejected order must not persist as Confirmed: ${JSON.stringify(persisted)}`,
                );
            }),
    },
    {
        Id: 'order-booking.OB11',
        Name: 'OB11: a confirm with NO CUSTOMER is refused, and books nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A confirmed order IS the receivable here — there is no separate invoice — so one
                // with neither a bill-to person nor a bill-to organization is a receivable owed by
                // nobody: it debits A/R, sits in the balance, and can never be aged or collected,
                // because every collections surface groups by the payer key that is null on it.
                //
                // This was reachable. Before the rule existed, this exact order confirmed and posted
                // Dr 11201 A/R 99 / Cr 40100 Sales 99. The order screen did block it, but a screen
                // is not a rule — the entity is.
                //
                // `null` on both payer fields is the deliberate opt-out from the fixture's default
                // buyer (see BuildOrder); every other check gets a customer precisely because a real
                // order always has one.
                const f = Fx();
                const before = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.JournalEntry`,
                );

                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: null,
                    BillToPersonID: null,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 99 }],
                });

                Assert(!result.Saved, 'a confirm with no customer must be refused');
                Assert(
                    /without a customer/i.test(result.Message),
                    `refused for the RIGHT reason, got: ${result.Message}`,
                );

                // Refused is not enough — it must also be all-or-none.
                const after = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.JournalEntry`,
                );
                AssertEqual(
                    Number(after.N),
                    Number(before.N),
                    'journal entry count after a customer-less confirm',
                );
            }),
    },
    {
        Id: 'order-booking.OB12',
        Name: 'OB12: a confirm with NO LINES is refused',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The rule this asserts was WRITTEN long before this check and never once ran.
                // `OrderEntityServer.ValidateAsync` was skipped entirely (BaseEntity opts out of
                // async validation by default), and even once enabled it asked
                // `willBookOnThisSave()`, which `Save()` had already falsified by stamping
                // `ConfirmedAt` three lines earlier. Two defects, each masking the other.
                //
                // So this check exists as much for the plumbing as for the rule: if either defect
                // returns, an order with nothing on it confirms again, and this is what says so.
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [],
                });

                Assert(!result.Saved, 'a confirm with no lines must be refused');
                Assert(
                    /no lines/i.test(result.Message),
                    `refused for the RIGHT reason, got: ${result.Message}`,
                );

                const persisted = await TxQuery<{ Status: string }>(
                    ctx,
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${result.Order.ID}'`,
                );
                Assert(
                    persisted.length === 0 || persisted[0].Status !== 'Confirmed',
                    `an empty order must not persist as Confirmed: ${JSON.stringify(persisted)}`,
                );
            }),
    },
    {
        Id: 'order-booking.OB13',
        Name: 'OB13: ExpectedGrossTotal guards the price — a repriced order is refused',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // WHY THIS GUARD EXISTS. Prices are RESOLVED at confirm, not trusted from the caller.
                // For a migration or a quote accepted last quarter that means the order can silently
                // book at today's rates rather than what the customer was actually charged — a defect
                // that looks exactly like a successful import, because every figure agrees with every
                // other figure and only the customer knows the number is wrong.
                const f = Fx();
                const built = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 200 }],
                });
                built.Order.ExpectedGrossTotal = 999;
                built.Order.Status = 'Confirmed';

                Assert(!(await built.Order.Save()), 'the mismatch must stop the confirm');
                const message = built.Order.LatestResult?.CompleteMessage ?? '';
                Assert(
                    /999|expected/i.test(message),
                    `refused for the RIGHT reason, got: ${message}`,
                );

                // All-or-none: a guard that refused the status but left the ledger behind would be
                // worse than no guard, because the revenue would exist with no order claiming it.
                const persisted = await TxQuery<{ Status: string }>(
                    ctx,
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${built.Order.ID}'`,
                );
                Assert(
                    persisted.length === 0 || persisted[0].Status !== 'Confirmed',
                    `it must not persist as Confirmed: ${JSON.stringify(persisted)}`,
                );
                const entries = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT je.ID FROM ${ACCT_SCHEMA}.vwJournalEntries je
                      WHERE je.LinkedRecordID IN
                            (SELECT CAST(ID AS NVARCHAR(400)) FROM ${ORDERS_SCHEMA}.OrderLine
                              WHERE OrderHeaderID = '${built.Order.ID}')`,
                );
                AssertEqual(entries.length, 0, 'and books nothing');
            }),
    },
    {
        Id: 'order-booking.OB14',
        Name: 'OB14: a back-dated order is booked on the date it states',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Back-dating is the NORMAL case for back-office entry: the event preceded the record.
                // Defaulting to today would file last quarter's sale in this one, and the ledger would
                // balance either way.
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-03-15T00:00:00Z'),
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 200 }],
                });
                Assert(result.Saved, `the back-dated confirm must succeed: ${result.Message}`);

                const header = await TxOne<{ OrderDate: string }>(
                    ctx,
                    `SELECT OrderDate FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${result.Order.ID}'`,
                );
                AssertEqual(
                    new Date(header.OrderDate).toISOString().slice(0, 10),
                    '2026-03-15',
                    'the order carries the stated date',
                );
            }),
    },
    {
        Id: 'order-booking.OB15',
        Name: 'OB15: confirm-after-draft still books when Lines were not reloaded',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // THE FORM PATH. Save a draft with a membership, then Load ONLY the header
                // (what GraphQL does after save) and confirm. Two defects hid here:
                //   · an unloaded Lines collection created no term → EvenOverTime refused
                //   · writing prorated qty AFTER Status=Confirmed hit trigger 51003
                //     (ROLLBACK inside INSERT-EXEC)
                const f = Fx();
                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 1, UnitPrice: 1200 }],
                });
                Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);

                const md = new Metadata();
                const reloaded = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await reloaded.Load(draft.Order.ID), 'header reload must succeed');
                Assert(!reloaded.Lines.IsLoaded, 'the collection must still be unloaded — that is the case');

                reloaded.Status = 'Confirmed';
                Assert(
                    await reloaded.Save(),
                    `confirm-after-draft must succeed: ${reloaded.LatestResult?.CompleteMessage ?? ''}`,
                );
                AssertEqual(reloaded.Status, 'Confirmed', 'the order is booked');

                const term = await TxQuery<{ ID: string }>(
                    ctx,
                    `SELECT t.ID FROM ${ORDERS_SCHEMA}.SubscriptionTerm t
                      INNER JOIN ${ORDERS_SCHEMA}.OrderLine l ON l.ID = t.OrderLineID
                     WHERE l.OrderHeaderID = '${reloaded.ID}'`,
                );
                Assert(term.length > 0, 'the membership must have a term — that is the service period');
            }),
    },
    {
        Id: 'order-booking.OB16',
        Name: 'OB16: a Draft with no lines saves',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Draft is a real persisted status. You take an order before you know the lines —
                // same exemption as a Pending payment with no allocations (D68). Confirm is the
                // gate that requires something to book (OB12). This check is the other half of
                // that pair: an empty Draft must actually land on disk.
                const f = Fx();
                const built = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [],
                });

                Assert(
                    await built.Order.Save(),
                    `draft with no lines must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`,
                );
                AssertEqual(built.Order.Status, 'Draft', 'status stays Draft');
                AssertEqual(built.Order.Lines.Count, 0, 'no lines were invented');

                const persisted = await TxOne<{ Status: string; N: number }>(
                    ctx,
                    `SELECT h.Status,
                            (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = h.ID) AS N
                       FROM ${ORDERS_SCHEMA}.OrderHeader h
                      WHERE h.ID = '${built.Order.ID}'`,
                );
                AssertEqual(persisted.Status, 'Draft', 'persisted as Draft');
                AssertEqual(Number(persisted.N), 0, 'still zero lines on disk');
            }),
    },
    {
        Id: 'order-booking.OB17',
        Name: 'OB17: removing a draft line deletes the row, so a replacement can take its number',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // golive #187, both halves in one check. The order save takes line persistence over
                // from MJ's standard collection pass, and that pass is what issues the queued
                // deletes. Without them the removed row stays on disk holding LineNumber 1 — which
                // makes the replacement's insert violate UQ_OrderLine_OrderHeader_LineNumber, and
                // makes a removal with no replacement succeed while changing nothing.
                const f = Fx();
                const built = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1 }],
                });
                Assert(
                    await built.Order.Save(),
                    `draft must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`,
                );

                built.Order.Lines.Remove(built.Order.Lines.Items[0]);
                const replacement = await built.Order.Lines.Create();
                replacement.ProductID = f.Products.WidgetA;
                replacement.Quantity = 2;

                Assert(
                    await built.Order.Save(),
                    `removing and replacing a draft line must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`,
                );

                const persisted = await TxOne<{ N: number; Qty: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N, MAX(Quantity) AS Qty
                       FROM ${ORDERS_SCHEMA}.OrderLine
                      WHERE OrderHeaderID = '${built.Order.ID}'`,
                );
                AssertEqual(Number(persisted.N), 1, 'the removed row is gone, not orphaned alongside its replacement');
                AssertEqual(Number(persisted.Qty), 2, 'the surviving row is the replacement');

                // AND THE HEADER AGREES WITH THE LINES. The delete fires the rollup trigger, which
                // recalculates these on the row; writing the header from what the caller still held
                // would put the pre-delete figures back. Removing to EMPTY is the case that proves
                // it, because nothing is inserted afterwards to fire the trigger a second time.
                built.Order.Lines.Remove(built.Order.Lines.Items[0]);
                Assert(
                    await built.Order.Save(),
                    `removing the last line must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`,
                );

                const emptied = await TxOne<{ N: number; TotalGross: number }>(
                    ctx,
                    `SELECT (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = h.ID) AS N,
                            h.TotalGross
                       FROM ${ORDERS_SCHEMA}.OrderHeader h
                      WHERE h.ID = '${built.Order.ID}'`,
                );
                AssertEqual(Number(emptied.N), 0, 'the last line is gone too');
                AssertEqual(Number(emptied.TotalGross ?? 0), 0, 'an order with no lines must not still carry a total');
            }),
    },
    {
        Id: 'order-booking.OB18',
        Name: 'OB18: an order with NO payment schedule debits AR alone — no contract-asset line exists',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // THE REGRESSION FENCE FOR D89. Splitting the booking debit between Unbilled
                // Receivable and AR must be INVISIBLE to every order that has no instalments —
                // which is every order that exists today. PS2 proves the AR amount is unchanged;
                // this proves the SHAPE is: one debit, to AR, and not a second line anywhere in the
                // entry pointing at the contract asset. A split that merely happened to sum right
                // would pass an amount check and fail here.
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-07-01T00:00:00Z'),
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const lines = await TxQuery<{ Code: string; DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT gl.Code, jel.DebitAmount, jel.CreditAmount
                       FROM ${ORDERS_SCHEMA}.OrderLine ol
                       JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = ol.JournalEntryID
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE ol.OrderHeaderID = '${result.Order.ID}'`,
                );
                AssertEqual(lines.length, 2, `exactly the two lines it booked before D89: ${JSON.stringify(lines)}`);
                AssertEqual(
                    lines.filter((l) => l.Code === UNBILLED_CODE).length,
                    0,
                    `no contract-asset line on an unscheduled order: ${JSON.stringify(lines)}`,
                );
                const debits = lines.filter((l) => Number(l.DebitAmount ?? 0) !== 0);
                AssertEqual(debits.length, 1, `ONE debit line, not a split: ${JSON.stringify(lines)}`);
                AssertEqual(debits[0].Code, '11201', 'and it is Accounts Receivable');
                AssertEqual(Number(debits[0].DebitAmount), 300, 'for the whole order value');
            }),
    },
    {
        Id: 'order-booking.OB19',
        Name: 'OB19: confirming a non-scheduled line sets BilledToDate to its NET, not net + charges',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // BOOKING IS THE INVOICE for an order with no schedule, so confirm has to advance
                // BilledToDate itself — nothing else ever will. Left at zero, rule 2 would read "no
                // deferred balance" and every monthly release on an ordinary subscription would
                // debit Unbilled Receivable instead of relieving the Deferred booking created.
                //
                // THE CHARGE IS WHAT MAKES THIS CHECK ABLE TO SEE ANYTHING. Without it net and the
                // AR debit are the same number and the assertion passes on either basis. With a 10%
                // charge they separate, and BilledToDate must follow NET — the same basis as
                // RecognizedToDate, because tax and charges credit their own accounts and never
                // touch Deferred.
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-07-01T00:00:00Z'),
                    Lines: [{ ProductID: f.Products.DeferredA, Quantity: 1, UnitPrice: 1200, ServicePeriodStart: '2026-07-01', ServicePeriodEnd: '2027-06-30' }],
                    Charges: [{ Code: 'SalesTax', Rate: 0.1 }],
                } as Parameters<typeof ConfirmOrder>[1]);
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const line = await TxOne<{ LineTotalNet: number; LineTax: number; ChargeAmount: number; BilledToDate: number; RecognizedToDate: number }>(
                    ctx,
                    `SELECT LineTotalNet, LineTax, ChargeAmount, BilledToDate, RecognizedToDate
                       FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${result.Order.ID}'`,
                );
                const charged = Number(line.LineTax ?? 0) + Number(line.ChargeAmount ?? 0);
                Assert(charged > 0, `the fixture must actually charge something, or this proves nothing: ${JSON.stringify(line)}`);
                AssertEqual(Number(line.BilledToDate), Number(line.LineTotalNet), 'BilledToDate is the line NET');
                Assert(
                    Number(line.BilledToDate) !== Number(line.LineTotalNet) + charged,
                    'and is NOT net + tax + charges — those credit their own accounts, never Deferred',
                );
            }),
    },
    {
        Id: 'order-booking.OB20',
        Name: 'OB20: recognition on a non-scheduled line relieves Deferred and opens no contract asset',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The consequence of OB19, stated on the ledger. A deferred product books
                // Dr AR / Cr Deferred at confirm and stages its releases; each release must debit
                // the Deferred that booking created. If BilledToDate were zero the rule would read
                // recognition as running ahead of billing and debit Unbilled instead — a contract
                // asset invented on the commonest order in the system, with the entry balancing.
                const f = Fx();
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-07-01T00:00:00Z'),
                    Lines: [{ ProductID: f.Products.DeferredA, Quantity: 1, UnitPrice: 1200, ServicePeriodStart: '2026-07-01', ServicePeriodEnd: '2027-06-30' }],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const lines = await TxQuery<{ Code: string; DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT gl.Code, jel.DebitAmount, jel.CreditAmount
                       FROM ${ORDERS_SCHEMA}.OrderLine ol
                       JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = ol.JournalEntryID
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE ol.OrderHeaderID = '${result.Order.ID}'`,
                );
                AssertEqual(
                    lines.filter((l) => l.Code === UNBILLED_CODE).length,
                    0,
                    `no contract-asset line on an ordinary order: ${JSON.stringify(lines)}`,
                );

                const totals = await TxOne<{ BilledToDate: number }>(
                    ctx,
                    `SELECT BilledToDate FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${result.Order.ID}'`,
                );
                Assert(
                    Number(totals.BilledToDate) > 0,
                    'BilledToDate is non-zero, which is what makes the releases relieve Deferred rather than open Unbilled',
                );
            }),
    },
    {
        Id: 'order-booking.OB21',
        Name: 'OB21: a booked header refuses its frozen columns through the entity, and saves the rest',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The entity refuses FIRST so the user reads which field and why. The trigger behind
                // it (OB22) is the backstop, but a trigger rollback under the CRUD procedure's
                // INSERT-EXEC names neither the column nor the rule (golive #262).
                const f = Fx();
                const sale = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 100 }],
                });
                Assert(sale.Saved, `confirm failed: ${sale.Message}`);

                const md = new Metadata();
                const header = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await header.Load(sale.Order.ID as string), 'the booked order reloads');

                const booked = new Date(header.OrderDate);
                header.OrderDate = new Date(booked.getTime() + 24 * 60 * 60 * 1000);
                AssertEqual(await header.Save(), false, 'moving a booked order to another day is refused');
                const message = header.LatestResult?.CompleteMessage ?? '';
                Assert(/booked/i.test(message) && message.includes('OrderDate'), `the refusal names the field: ${message}`);

                // An unfrozen column still saves, and the DATE column round-trips through the trigger
                // unchanged — every post-confirm header write now passes through it.
                header.OrderDate = booked;
                header.Notes = 'OB21 unfrozen edit';
                Assert(await header.Save(), `an unfrozen edit on a booked order saves: ${header.LatestResult?.CompleteMessage ?? ''}`);
                const row = await TxOne<{ Notes: string; OrderDate: Date }>(
                    ctx,
                    `SELECT Notes, OrderDate FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${header.ID}'`,
                );
                AssertEqual(row.Notes, 'OB21 unfrozen edit', 'the note landed');
                AssertEqual(new Date(row.OrderDate).toISOString(), booked.toISOString(), 'and the booked date did not move');
            }),
    },
    {
        Id: 'order-booking.OB22',
        Name: "OB22: the database refuses a booked header's OrderDate change (51013)",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Direct SQL, because the point is that the DATABASE refuses it however it is reached.
                // One guard per check: the trigger's refusal dooms the enclosing transaction.
                const orderID = await confirmedOrderID(ctx);
                const refusal = await refusedBy(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderHeader SET OrderDate = DATEADD(day, 1, OrderDate) WHERE ID = '${orderID}'`);
                Assert(/cannot be changed once the order is Confirmed/.test(refusal), `refused by 51013: ${refusal}`);
            }),
    },
    {
        Id: 'order-booking.OB23',
        Name: 'OB23: the database refuses a booked order leaving Confirmed (51014)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await confirmedOrderID(ctx);
                const refusal = await refusedBy(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderHeader SET Status = 'Draft' WHERE ID = '${orderID}'`);
                Assert(/Status cannot leave Confirmed/.test(refusal), `refused by 51014: ${refusal}`);
            }),
    },
    {
        Id: 'order-booking.OB24',
        Name: "OB24: the database refuses a booked line's CompanyID change (51003)",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const orderID = await confirmedOrderID(ctx);
                const refusal = await refusedBy(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderLine SET CompanyID = '${f.CoB.ID}' WHERE OrderHeaderID = '${orderID}'`);
                Assert(/selling company cannot be changed/.test(refusal), `refused by 51003: ${refusal}`);
            }),
    },
    {
        Id: 'order-booking.OB25',
        Name: "OB25: the database refuses clearing a booked line's JournalEntryID (51008)",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await confirmedOrderID(ctx);
                const refusal = await refusedBy(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderLine SET JournalEntryID = NULL WHERE OrderHeaderID = '${orderID}'`);
                Assert(/JournalEntryID cannot be cleared or replaced/.test(refusal), `refused by 51008: ${refusal}`);
            }),
    },
    {
        Id: 'order-booking.OB26',
        Name: 'OB26: the database refuses re-pointing a booked line at another journal entry (51008)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The replacement is a real entry, booked by a second order, so the foreign key
                // accepts it and only the trigger stands in the way.
                const orderID = await confirmedOrderID(ctx);
                const otherOrderID = await confirmedOrderID(ctx);
                const refusal = await refusedBy(
                    ctx,
                    `UPDATE ${ORDERS_SCHEMA}.OrderLine
                        SET JournalEntryID = (SELECT TOP 1 JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine
                                               WHERE OrderHeaderID = '${otherOrderID}' AND JournalEntryID IS NOT NULL)
                      WHERE OrderHeaderID = '${orderID}'`,
                );
                Assert(/JournalEntryID cannot be cleared or replaced/.test(refusal), `refused by 51008: ${refusal}`);
            }),
    },
    {
        Id: 'order-booking.OB27',
        Name: "OB27: a draft line for a product the engine never cached saves with the product's company (golive #301)",
        RequiresMutation: true,
        Fn: async (ctx) =>
            withUncachedProduct(ctx, async () => {
                const f = Fx();
                // The header's company is not the product's, so the line's company can only have come
                // from the product. A stated price stands in for the custom amount: there is no price row.
                const product = await productCachedNowhere(ctx, f.Products.WidgetB);
                const header = SameID(product.CompanyID, f.CoA.ID) ? f.CoB.ID : f.CoA.ID;
                const built = await BuildOrder(ctx.User, {
                    CompanyID: header,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: product.ID, Quantity: 1, UnitPrice: 250 }],
                });
                built.Order.Status = 'Draft';
                const saved = await built.Order.Save();
                Assert(saved, `the draft should save: ${built.Order.LatestResult?.CompleteMessage}`);
                const line = await TxOne<{ CompanyID: string }>(
                    ctx,
                    `SELECT CompanyID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${built.Order.ID}'`,
                );
                Assert(SameID(line.CompanyID, product.CompanyID), `the line takes the product's company, got ${line.CompanyID}`);
            }),
    },
    {
        Id: 'order-booking.OB28',
        Name: "OB28: an order of a product the engine never cached confirms and books under the product's company (golive #301)",
        RequiresMutation: true,
        Fn: async (ctx) =>
            withUncachedProduct(ctx, async () => {
                const f = Fx();
                const product = await productCachedNowhere(ctx, f.Products.WidgetA);
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: product.ID, Quantity: 1, UnitPrice: 250 }],
                });
                Assert(result.Saved, `the confirm should book: ${result.Message}`);
                const line = await TxOne<{ CompanyID: string; JournalEntryID: string | null }>(
                    ctx,
                    `SELECT CompanyID, JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${result.Order.ID}'`,
                );
                Assert(SameID(line.CompanyID, product.CompanyID), `the line takes the product's company, got ${line.CompanyID}`);
                Assert(!!line.JournalEntryID, 'the line is booked');
            }),
    },
    {
        Id: 'order-booking.OB29',
        Name: 'OB29: a taxed draft, then confirmed, books balanced entries for the order\'s gross (#484)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // THE PATH A REP TAKES whenever something has to be recorded before confirm: save the
                // draft, then confirm it. Both saves run the pricing walk and both resolve the tax.
                // The confirm used to ADD its tax rows beside the draft's, so booking credited the
                // tax twice against a receivable that carried it once and refused the entry. OB10
                // takes this path too, because its discounted line needs a concession before
                // confirm; this check covers it without a discount or a concession.
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.WidgetA, 50);
                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    ShipToAddressID: f.Tax.AddressIDs.get('SantaClara'),
                    Lines: [
                        { ProductID: f.Products.WidgetA, Quantity: 3, UnitPrice: 100 },
                        { ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 50 },
                    ],
                });
                Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
                draft.Order.Status = 'Confirmed';
                Assert(
                    await draft.Order.Save(),
                    `confirm-after-draft must book: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`,
                );
                const orderID = draft.Order.ID;

                // One set of tax rows: each line's tax allocations add up to its LineTax, once.
                const lines = await TxQuery<{ LineNumber: number; LineTax: number; Allocated: number }>(
                    ctx,
                    `SELECT ol.LineNumber, ol.LineTax,
                            (SELECT ISNULL(SUM(a.Amount),0)
                               FROM ${ORDERS_SCHEMA}.OrderChargeAllocation a
                               JOIN ${ORDERS_SCHEMA}.OrderCharge c ON c.ID = a.OrderChargeID
                               JOIN ${ORDERS_SCHEMA}.ChargeType t ON t.ID = c.ChargeTypeID
                              WHERE a.OrderLineID = ol.ID AND t.Category = 'Tax') AS Allocated
                       FROM ${ORDERS_SCHEMA}.OrderLine ol WHERE ol.OrderHeaderID = '${orderID}'`,
                );
                AssertEqual(lines.length, 2, 'order lines');
                Assert(lines.every((l) => Number(l.LineTax) > 0), `the fixture address taxes both lines: ${JSON.stringify(lines)}`);
                Assert(
                    lines.every((l) => Number(l.Allocated) === Number(l.LineTax)),
                    `each line's tax rows must sum to its LineTax once: ${JSON.stringify(lines)}`,
                );

                const balances = await TxQuery<{ D: number; C: number }>(
                    ctx,
                    `SELECT SUM(jel.DebitAmount) AS D, SUM(jel.CreditAmount) AS C
                       FROM ${ACCT_SCHEMA}.JournalEntryLine jel
                      WHERE jel.JournalEntryID IN (
                            SELECT ol.JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine ol
                             WHERE ol.OrderHeaderID = '${orderID}' AND ol.JournalEntryID IS NOT NULL)
                      GROUP BY jel.JournalEntryID`,
                );
                AssertEqual(balances.length, 2, 'one entry per line');
                Assert(
                    balances.every((b) => Number(b.D) === Number(b.C)),
                    `unbalanced entry: ${JSON.stringify(balances)}`,
                );

                const header = await TxOne<{ TotalGross: number }>(
                    ctx,
                    `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${orderID}'`,
                );
                const ar = await TxOne<{ Net: number }>(
                    ctx,
                    `SELECT ISNULL(SUM(jel.DebitAmount),0) - ISNULL(SUM(jel.CreditAmount),0) AS Net
                       FROM ${ACCT_SCHEMA}.JournalEntryLine jel
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE gl.Code = '11201'
                        AND jel.JournalEntryID IN (
                            SELECT ol.JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine ol
                             WHERE ol.OrderHeaderID = '${orderID}' AND ol.JournalEntryID IS NOT NULL)`,
                );
                AssertEqual(
                    Math.round(Number(ar.Net) * 100) / 100,
                    Math.round(Number(header.TotalGross) * 100) / 100,
                    'the receivable the ledger raised must equal what the order says is owed',
                );
            }),
    },
    {
        Id: 'order-booking.OB30',
        Name: 'OB30: a draft, then confirmed, keeps one price breakdown per line',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The breakdown is written after every pricing walk, like the tax rows OB29 covers.
                // A second set on the line would describe the price twice to whoever audits it.
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.WidgetA, 100);
                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2 }],
                });
                Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
                const count = async () =>
                    (
                        await TxOne<{ N: number }>(
                            ctx,
                            `SELECT COUNT(*) AS N FROM ${ORDERS_SCHEMA}.OrderLinePriceComponent pc
                               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = pc.OrderLineID
                              WHERE ol.OrderHeaderID = '${draft.Order.ID}'`,
                        )
                    ).N;
                const afterDraft = Number(await count());
                Assert(afterDraft > 0, 'the draft save records a breakdown');

                draft.Order.Status = 'Confirmed';
                Assert(
                    await draft.Order.Save(),
                    `confirm-after-draft must book: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`,
                );
                AssertEqual(Number(await count()), afterDraft, 'price breakdown rows after the confirm');
            }),
    },
    {
        Id: 'order-booking.OB31',
        Name: 'OB31: a paid line beside a line at its $0 catalog price is refused at the confirm checklist and by the save, booking nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A negotiated-price product sits in the catalog at 0, and the person entering the
                // order must type the price. Left at 0, the deferred line used to reach accounting,
                // which refused a $0 release for every month of its term (bc-aidp-next-golive#328).
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.WidgetA, 100);
                await CreateProductPrice(ctx, f.Products.DeferredA, 0);
                const built = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: new Date('2026-07-01T00:00:00Z'),
                    Lines: [
                        { ProductID: f.Products.WidgetA, Quantity: 1 },
                        {
                            ProductID: f.Products.DeferredA,
                            Quantity: 1,
                            ServicePeriodStart: '2026-07-01',
                            ServicePeriodEnd: '2027-06-30',
                        },
                    ],
                });
                Assert(await built.Order.Save(), `the draft must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`);
                const free = built.Order.Lines.Items.find((l) => l.ProductID === f.Products.DeferredA);
                AssertEqual(Number(free?.UnitPrice), 0, 'precondition: the line took its $0 catalog price');

                const verdict = built.Order.ConfirmEligibility();
                AssertEqual(verdict.Allowed, false, 'the confirm checklist holds the order');
                Assert(
                    /^Line 2( \(.+\))? has a price of 0\. Enter the negotiated price/.test(verdict.Reason ?? ''),
                    `the checklist names the line once: ${verdict.Reason}`,
                );

                built.Order.Status = 'Confirmed';
                Assert(!(await built.Order.Save()), 'the save refuses the confirm');
                const message = built.Order.LatestResult?.CompleteMessage ?? '';
                Assert(/Line 2( \(.+\))? has a price of 0/.test(message), `the refusal is the checklist's: ${message}`);
                Assert(!/MALFORMED_DRAFT/.test(message), `the refusal comes before journal booking: ${message}`);

                const booked = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.vwJournalEntries
                      WHERE LinkedRecordID IN (SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${built.Order.ID}')`,
                );
                AssertEqual(Number(booked.N), 0, 'journal entries for the refused order');
                const persisted = await TxOne<{ Status: string }>(
                    ctx,
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${built.Order.ID}'`,
                );
                AssertEqual(persisted.Status, 'Draft', 'the order stays a draft');
            }),
    },
    {
        Id: 'order-booking.OB32',
        Name: 'OB32: a checkout order is not held by the $0-line rule; its prices come from the catalog',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.WidgetA, 100);
                await CreateProductPrice(ctx, f.Products.WidgetB, 0);
                const built = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    Lines: [
                        { ProductID: f.Products.WidgetA, Quantity: 1 },
                        { ProductID: f.Products.WidgetB, Quantity: 1 },
                    ],
                });
                Assert(await built.Order.Save(), `the draft must save: ${built.Order.LatestResult?.CompleteMessage ?? ''}`);
                AssertEqual(built.Order.UnpricedLines().length, 1, 'entered by hand, the $0 line is held');

                // Only the checkout process may save Origin 'Widget' (SystemOrderOrigin's guard), so the
                // checkout side is asked of the same priced lines in memory, without a save.
                built.Order.Origin = 'Widget';
                AssertEqual(built.Order.UnpricedLines().length, 0, 'no line is held on a checkout order');
            }),
    },
    {
        Id: 'order-booking.OB33',
        Name: 'OB33: a draft order deleted as one record takes its lines, their dimension tags, choices and price components, and its bundle components',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // #843 deleted a draft's lines with it; #1247 adds the buyer's choices to what each line
                // takes (FK_OrderLineChoice_OrderLine), which no delete path cleared before.
                const draft = await savedDraftForDelete(ctx);
                const order = await new Metadata().GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await order.Load(draft.OrderID), 'the draft must load');

                Assert(await order.Delete(), `the draft must delete: ${order.LatestResult?.CompleteMessage ?? ''}`);

                const after = await draftRows(ctx, draft.OrderID);
                AssertEqual(JSON.stringify(after), JSON.stringify({ Header: 0, Lines: 0, Components: 0, Dimensions: 0, Choices: 0, PriceComponents: 0 }), 'nothing of the order is left');
            }),
    },
    {
        Id: 'order-booking.OB34',
        Name: 'OB34: a saved draft line deleted on its own takes the rows that point at it; the order and its other lines stay',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // AIDP production, ORD-004906: deleting an order from the Orders form deleted each line
                // on its own, and the first failed on FK_OrderLineDimension_OrderLine, because only the
                // order's own delete cleared a line's rows.
                const draft = await savedDraftForDelete(ctx);
                const before = await draftRows(ctx, draft.OrderID);
                const line = await loadLine(ctx, draft.TaggedLineID);

                Assert(await line.Delete(), `the line must delete on its own: ${line.LatestResult?.CompleteMessage ?? ''}`);

                AssertEqual(await lineRowCount(ctx, draft.TaggedLineID), 0, 'the line, its dimension tag, its choice and its price components are gone');
                const after = await draftRows(ctx, draft.OrderID);
                AssertEqual(after.Header, 1, 'the order stays');
                AssertEqual(after.Lines, before.Lines - 1, 'only that line went');
                Assert((await lineRowCount(ctx, draft.PlainLineID)) >= 1, 'the other line stays');
            }),
    },
    {
        Id: 'order-booking.OB35',
        Name: 'OB35: a bundle line deleted on its own takes its component lines first',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // FK_OrderLine_ParentOrderLine does not cascade. The editor's RemoveLine and the order's
                // own delete take a bundle's components (#793); a bundle line deleted by itself failed.
                const draft = await savedDraftForDelete(ctx);
                const line = await loadLine(ctx, draft.BundleLineID);

                Assert(await line.Delete(), `the bundle line must delete on its own: ${line.LatestResult?.CompleteMessage ?? ''}`);

                AssertEqual(await lineRowCount(ctx, draft.BundleLineID), 0, 'the bundle line and its rows are gone');
                for (const id of draft.ComponentLineIDs) {
                    AssertEqual(await lineRowCount(ctx, id), 0, `component line ${id} and its rows are gone`);
                }
                const after = await draftRows(ctx, draft.OrderID);
                AssertEqual(after.Lines, 2, 'the two plain lines stay');
                AssertEqual(after.Choices, 1, "the other line's choice stays");
            }),
    },
    {
        Id: 'order-booking.OB36',
        Name: 'OB36: a line on a Confirmed order deleted on its own is refused, and nothing changes',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A booked line's rows include what booking wrote; clearing its tags would let a line
                // vanish from a booked order. A confirmed order is corrected by a reversal order.
                const f = Fx();
                await CreateProductPrice(ctx, f.Products.WidgetA, 100);
                const confirmed = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 100 }],
                });
                Assert(confirmed.Saved, `confirm failed: ${confirmed.Message}`);
                const orderID = confirmed.Order.ID as string;
                const lineRow = await TxOne<{ ID: string }>(ctx, `SELECT TOP 1 ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`);
                const before = await draftRows(ctx, orderID);
                const beforeLine = await lineRowCount(ctx, lineRow.ID);
                const line = await loadLine(ctx, lineRow.ID);

                AssertEqual(await line.Delete(), false, 'the delete is refused');

                Assert(/Confirmed/.test(line.LatestResult?.Message ?? ''), `the refusal names the status: ${line.LatestResult?.Message ?? ''}`);
                AssertEqual(await lineRowCount(ctx, lineRow.ID), beforeLine, 'the line and its rows are untouched');
                AssertEqual(JSON.stringify(await draftRows(ctx, orderID)), JSON.stringify(before), 'the order is untouched');
            }),
    },
    {
        Id: 'order-booking.OB37',
        Name: 'OB37: a refusal midway through a bundle line delete rolls every row back',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The second component's delete is refused by the external edit check, after the first
                // component and its rows are already gone inside the delete's own transaction. That
                // transaction is nested here (a savepoint), so its rollback is visible to this check.
                const draft = await savedDraftForDelete(ctx);
                const before = await draftRows(ctx, draft.OrderID);
                const refused = draft.ComponentLineIDs[draft.ComponentLineIDs.length - 1];
                let refusals = 0;
                RegisterOrderLineEditVeto({
                    MayEdit: async (edit) => {
                        if (edit.Kind !== 'delete' || !SameID(edit.OrderLineID, refused)) return null;
                        refusals++;
                        return 'Refused by the integration check.';
                    },
                });
                try {
                    const line = await loadLine(ctx, draft.BundleLineID);

                    AssertEqual(await line.Delete(), false, 'the bundle delete fails');

                    AssertEqual(refusals, 1, 'the refused component was asked once');
                    Assert(/Refused by the integration check/.test(line.LatestResult?.Message ?? ''), `the refusal is reported: ${line.LatestResult?.Message ?? ''}`);
                    AssertEqual(JSON.stringify(await draftRows(ctx, draft.OrderID)), JSON.stringify(before), 'every row is back, the first component included');
                } finally {
                    RegisterOrderLineEditVeto(null);
                }
            }),
    },
];

for (const check of OrderBookingChecks) {
    IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle('order-booking', {
    Setup: async (ctx) => {
        await CreateOrdersFixture(ctx);
    },
    Teardown: TeardownOrdersFixture,
});
