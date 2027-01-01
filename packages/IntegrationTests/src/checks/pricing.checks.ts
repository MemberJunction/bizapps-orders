/**
 * pricing — price resolution, the walk, and the dry run (D69).
 *
 * WHAT THESE ARE FOR
 * Until now `OrderLine.UnitPrice` was typed by hand on every line: the pricing tables existed and
 * nothing read them. These checks cover the engine that changed that — and, more importantly, the
 * places it must REFUSE rather than produce a number.
 *
 * THE ONES THAT EARN THEIR KEEP
 *   - PC5 (ambiguity refused) and PC12 (refused at write time). Two applicable rules with equal
 *     priority would otherwise resolve by whatever order the database returned: arbitrary, stable
 *     in a test, and liable to flip in production. Every wrong answer here still LOOKS like a price.
 *   - PC9/PC10 (Volume vs Tiered against the ledger). The unit tests pin the arithmetic; these
 *     prove the number that reaches the journal entry is the same one.
 *   - PC14 (the dry run agrees with the order). A preview that diverges from what is actually
 *     charged is worse than no preview, because people trust it.
 *
 * CONNECTS TO:
 *   CODE: PriceResolver · PricingBehavior · ProductPriceEntityServer · PreviewPriceOperation
 *   DOC:  plans/archive/pricing-charges-and-promotions.md
 */
import { randomUUID } from "crypto";
import { BaseRemotableOperation, Metadata } from "@memberjunction/core";
import { MJGlobal } from "@memberjunction/global";
import {
  Assert,
  AssertEqual,
  IntegrationCheckRegistry,
  type IntegrationCheckContext,
  type NamedCheck,
} from "@memberjunction/testing-integration";
import {
  CreateOrdersFixture,
  createViaEntity,
  Fx,
  InRolledBackTransaction,
  ORDERS_SCHEMA,
  ReloadOrdersEngine,
  TeardownOrdersFixture,
  TxOne,
  TxQuery,
  upsertViaEntity,
} from "../fixture.js";
import { FindRows, Quote } from "../world/entity-io.js";
import {
  ORDER_HEADER_ENTITY,
  PRICE_LIST_ASSIGNMENT_ENTITY,
  PRICE_LIST_ENTITY,
  PRICE_TIER_ENTITY,
  PRODUCT_ENTITY,
  PRODUCT_PRICE_ENTITY,
} from "../entity-names.js";
import { BuildOrder, ConfirmOrder } from "../order-builder.js";
import type { mjBizAppsOrdersProductPriceEntity } from "@mj-biz-apps/orders-entities";
import type { OrderEntityServer } from "@mj-biz-apps/orders-core-entities-server";

interface PreviewOutput {
  Success: boolean;
  Message?: string;
  UnitPrice?: number;
  ExtendedAmount?: number;
  PriceListID?: string | null;
  PriceListName?: string | null;
  ProductPriceID?: string | null;
  ResolvedBy?: string;
  Components?: Array<{ ComponentType: string; Label: string; Amount: number; RunningTotal: number }>;
}

/** Insert a price rule and return its ID. */
async function addPrice(
  ctx: IntegrationCheckContext,
  productID: string,
  opts: {
    amount: number;
    model?: string;
    priceListID?: string | null;
    minQty?: number | null;
    maxQty?: number | null;
    from?: string;
    to?: string | null;
    priority?: number;
    months?: string | null;
    daysOfWeek?: string | null;
    packageQty?: number | null;
    description?: string;
  },
): Promise<string> {
  const feeType = "Standard";
  const priority = opts.priority ?? 0;
  const listClause = opts.priceListID
    ? `PriceListID = '${Quote(opts.priceListID)}'`
    : "PriceListID IS NULL";
  const minClause = opts.minQty != null ? `MinQuantity = ${opts.minQty}` : "MinQuantity IS NULL";
  const maxClause = opts.maxQty != null ? `MaxQuantity = ${opts.maxQty}` : "MaxQuantity IS NULL";
  const monthsClause = opts.months != null ? `RecurrenceMonths = '${Quote(opts.months)}'` : "RecurrenceMonths IS NULL";

  const existing = await FindRows<{ ID: string }>(
    ctx,
    PRODUCT_PRICE_ENTITY,
    `ProductID = '${Quote(productID)}' AND Status = 'Active' AND FeeType = '${feeType}' AND Priority = ${priority} AND ${listClause} AND ${minClause} AND ${maxClause} AND ${monthsClause}`,
    ["ID"],
  );
  if (existing.length) {
    await upsertViaEntity(ctx, PRODUCT_PRICE_ENTITY, existing[0].ID, {
      Amount: opts.amount,
      PricingModel: opts.model ?? "PerUnit",
      Description: opts.description ?? null,
      RecurrenceMonths: opts.months ?? null,
      RecurrenceDaysOfWeek: opts.daysOfWeek ?? null,
      PackageQuantity: opts.packageQty ?? null,
    });
    return existing[0].ID;
  }

  // Name is required and unique per product. It labels the price breakdown, so the caller's description
  // leads when there is one; otherwise it is built from what tells the rule apart, as the shared fixture does.
  const name = [
    opts.description ?? (opts.priceListID ? "List" : "Base"),
    opts.minQty != null ? `qty${opts.minQty}` : null,
    priority ? `p${priority}` : null,
    opts.months ? `m${opts.months}` : null,
    String(opts.amount),
    // Names are unique per product, and two rules can share everything above.
    randomUUID().slice(0, 6),
  ].filter(Boolean).join(" ").slice(0, 100);

  return createViaEntity(ctx, PRODUCT_PRICE_ENTITY, {
    ProductID: productID,
    Name: name,
    PriceListID: opts.priceListID ?? null,
    PricingModel: opts.model ?? "PerUnit",
    FeeType: "Standard",
    Amount: opts.amount,
    PackageQuantity: opts.packageQty ?? null,
    MinQuantity: opts.minQty ?? null,
    MaxQuantity: opts.maxQty ?? null,
    EffectiveFrom: opts.from ?? "2020-01-01",
    EffectiveTo: opts.to ?? null,
    RecurrenceMonths: opts.months ?? null,
    RecurrenceDaysOfWeek: opts.daysOfWeek ?? null,
    Priority: opts.priority ?? 0,
    Status: "Active",
    Description: opts.description ?? null,
  });
}

async function addTier(
  ctx: IntegrationCheckContext,
  productPriceID: string,
  min: number,
  max: number | null,
  amount: number,
  sort = 0,
): Promise<void> {
  await createViaEntity(ctx, PRICE_TIER_ENTITY, {
    ProductPriceID: productPriceID,
    MinQuantity: min,
    MaxQuantity: max,
    Amount: amount,
    SortOrder: sort,
  });
}

/** Create a price list and assign it to an organization. */
async function addListFor(
  ctx: IntegrationCheckContext,
  organizationID: string,
  code: string,
): Promise<string> {
  const listID = await createViaEntity(ctx, PRICE_LIST_ENTITY, {
    Code: code,
    Name: `${code} list`,
    Status: "Active",
  });
  await createViaEntity(ctx, PRICE_LIST_ASSIGNMENT_ENTITY, {
    PriceListID: listID,
    OrganizationID: organizationID,
    Priority: 0,
    Status: "Active",
  });
  return listID;
}


/**
 * Write a price rule DIRECTLY, bypassing ProductPriceEntityServer's ambiguity guard.
 *
 * Used by exactly two checks, and only to construct a state the application now REFUSES to create.
 * PC12 proves the guard rejects a colliding rule at write time; PC5 and PC15 prove what the
 * RESOLVER does if a collision exists anyway — which matters because the guard is not the only way
 * rows arrive. A migration, a bulk load, or a rule whose window later widens can all produce a tie
 * the writer never saw. Routing these through the object model would make the setup fail with the
 * guard's message and the resolver's own defence would never run.
 */
async function addCollidingPriceRaw(
  ctx: IntegrationCheckContext,
  productID: string,
  opts: { amount: number; priority: number; description: string },
): Promise<void> {
  await TxQuery(ctx,
    `INSERT INTO ${ORDERS_SCHEMA}.ProductPrice
       (ID, ProductID, Name, PricingModel, FeeType, Amount, EffectiveFrom, Priority, Status, Description)
     VALUES ('${randomUUID()}','${productID}','${opts.description}','PerUnit','Standard',${opts.amount},'2020-01-01',
             ${opts.priority},'Active','${opts.description}')`);
  // A raw INSERT fires no entity event, so `OrdersEngine` would price the line from the rules it
  // already holds and never see the collision.
  await ReloadOrdersEngine(ctx);
}

/** Confirm a one-line order WITHOUT stating a price, so the engine must resolve it. */
async function confirmUnpriced(
  ctx: IntegrationCheckContext,
  productID: string,
  quantity: number,
  orderDate?: Date,
) {
  const f = Fx();
  return ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    BillToOrganizationID: f.Customers.OrganizationID,
    OrderDate: orderDate,
    Lines: [{ ProductID: productID, Quantity: quantity }],
  });
}

/**
 * Confirm a one-line order, stating its price or not.
 *
 * The sellability checks run both ways because a stated price used to skip the check entirely: the
 * engine path refused a retired product while a typed price on the same line booked it.
 */
async function confirmLine(
  ctx: IntegrationCheckContext,
  productID: string,
  opts: { unitPrice?: number; orderDate?: Date },
) {
  const f = Fx();
  return ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    BillToOrganizationID: f.Customers.OrganizationID,
    OrderDate: opts.orderDate,
    Lines: [{ ProductID: productID, Quantity: 1, UnitPrice: opts.unitPrice }],
  });
}

/** Change the product's sale status or window, and make sure the catalog cache sees it. */
async function setSellability(
  ctx: IntegrationCheckContext,
  productID: string,
  fields: { Status?: string; AvailableFrom?: Date | null; AvailableTo?: Date | null },
): Promise<void> {
  await upsertViaEntity(ctx, PRODUCT_ENTITY, productID, fields);
  await ReloadOrdersEngine(ctx);
}

/** A local calendar day `n` days from today, at noon so no time zone moves it across midnight. */
function daysFromToday(n: number): Date {
  const d = new Date();
  d.setHours(12, 0, 0, 0);
  d.setDate(d.getDate() + n);
  return d;
}

const lineOf = (ctx: IntegrationCheckContext, orderID: string) =>
  TxOne<{ UnitPrice: number; LineTotalGross: number; ProductPriceID: string | null; ID: string }>(
    ctx,
    `SELECT TOP 1 ID, UnitPrice, LineTotalGross, ProductPriceID
       FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${orderID}'`,
  );

const extendedOf = (ctx: IntegrationCheckContext, orderID: string) =>
  TxOne<{ ExtendedAmount: number | null; LineTotalNet: number }>(
    ctx,
    `SELECT TOP 1 ExtendedAmount, LineTotalNet FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${orderID}'`,
  );

/** Send `quantity` units of an order's only line back, through the ordinary confirm path. */
async function returnFlat(ctx: IntegrationCheckContext, saleOrderID: string, productID: string, quantity: number) {
  const f = Fx();
  const origin = await TxOne<{ ID: string }>(
    ctx,
    `SELECT TOP 1 ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${saleOrderID}'`,
  );
  return ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    OrderType: "Return",
    BillToOrganizationID: f.Customers.OrganizationID,
    Lines: [{ ProductID: productID, Quantity: -Math.abs(quantity), ReversesOrderLineID: origin.ID }],
  });
}

async function preview(
  ctx: IntegrationCheckContext,
  input: Record<string, unknown>,
): Promise<PreviewOutput> {
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<
    BaseRemotableOperation<Record<string, unknown>, PreviewOutput>
  >(BaseRemotableOperation, "Orders.PreviewPrice");
  Assert(op != null, "'Orders.PreviewPrice' is not registered");
  const result = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
  Assert(result.Success, `the operation did not execute: ${result.ErrorMessage ?? "unknown"}`);
  return result.Output as PreviewOutput;
}

export const PricingChecks: NamedCheck[] = [
  {
    Id: "pricing.PC1",
    Name: "PC1: a line with no stated price resolves from the product's base price",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 25 });
        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 4);
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.UnitPrice), 25, "the base price was stamped");
        AssertEqual(Number(line.LineTotalGross), 100, "4 x 25 reached the line total");
      }),
  },
  {
    Id: "pricing.PC2",
    Name: "PC2: a stated price WINS over the engine and is never overwritten",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 25 });
        // D21: a stated price is a decision somebody made. Resolution fills a blank, never argues.
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 99 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.UnitPrice), 99, "the stated price survived");
        Assert(line.ProductPriceID == null, "a stated price records no rule provenance");
      }),
  },
  {
    Id: "pricing.PC3",
    Name: "PC3: the customer's price list beats the product's base price",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 25, description: "base" });
        const listID = await addListFor(ctx, f.Customers.OrganizationID, `WS-${randomUUID().slice(0, 6)}`);
        await addPrice(ctx, f.Products.WidgetA, { amount: 18, priceListID: listID, description: "wholesale" });

        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 10);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.UnitPrice), 18, "the assigned list won");
      }),
  },
  {
    Id: "pricing.PC4",
    Name: "PC4: a list that does not price a SKU falls back to base rather than failing",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // A wholesale list covering ONE product. The other must stay orderable — loading only the
        // list's rows would make it unpriceable for exactly the customers who buy the most.
        const listID = await addListFor(ctx, f.Customers.OrganizationID, `PART-${randomUUID().slice(0, 6)}`);
        await addPrice(ctx, f.Products.WidgetA, { amount: 18, priceListID: listID });
        await addPrice(ctx, f.Products.WidgetB, { amount: 40, description: "base only" });

        const order = await confirmUnpriced(ctx, f.Products.WidgetB, 2);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.UnitPrice), 40, "the unlisted SKU fell back to base");
      }),
  },
  {
    Id: "pricing.PC5",
    Name: "PC5: two applicable rules of equal priority REFUSE rather than pick one",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // Written with raw SQL so the write-time guard (PC12) does not stop us setting up the very
        // state the ORDER-time refusal exists to catch.
        await addCollidingPriceRaw(ctx, f.Products.WidgetA, { amount: 25, priority: 5, description: "rule A" });
        await addCollidingPriceRaw(ctx, f.Products.WidgetA, { amount: 30, priority: 5, description: "rule B" });

        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 3);
        Assert(!order.Saved, "an ambiguous rule set must refuse the confirm");
        Assert(
          /ambiguous/i.test(order.Message),
          `the refusal should say it is ambiguous, got: ${order.Message}`,
        );
        Assert(
          /rule A|rule B/.test(order.Message),
          `the refusal should NAME the colliding rules, got: ${order.Message}`,
        );
      }),
  },
  {
    Id: "pricing.PC6",
    Name: "PC6: higher priority wins when rules overlap",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 25, priority: 1 });
        await addPrice(ctx, f.Products.WidgetA, { amount: 12, priority: 99, description: "promo week" });

        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 2);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.UnitPrice), 12, "the higher-priority rule won");
      }),
  },
  {
    Id: "pricing.PC7",
    Name: "PC7: quantity bands select the rule",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 10, minQty: 1, maxQty: 9, priority: 10 });
        await addPrice(ctx, f.Products.WidgetA, { amount: 7, minQty: 10, maxQty: null, priority: 10 });

        const small = await confirmUnpriced(ctx, f.Products.WidgetA, 5);
        Assert(small.Saved, `confirm failed: ${small.Message}`);
        AssertEqual(Number((await lineOf(ctx, small.Order.ID as string)).UnitPrice), 10, "small order at 10");

        const bulk = await confirmUnpriced(ctx, f.Products.WidgetA, 25);
        Assert(bulk.Saved, `confirm failed: ${bulk.Message}`);
        AssertEqual(Number((await lineOf(ctx, bulk.Order.ID as string)).UnitPrice), 7, "bulk order at 7");
      }),
  },
  {
    Id: "pricing.PC8",
    Name: "PC8: a seasonal rule applies only in its months",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 20, description: "standard", priority: 5 });
        await addPrice(ctx, f.Products.WidgetA, { amount: 14, months: "12", priority: 10, description: "december" });

        const december = await confirmUnpriced(ctx, f.Products.WidgetA, 1, new Date(2026, 11, 10));
        Assert(december.Saved, `confirm failed: ${december.Message}`);
        AssertEqual(Number((await lineOf(ctx, december.Order.ID as string)).UnitPrice), 14, "December rate applied");

        const july = await confirmUnpriced(ctx, f.Products.WidgetA, 1, new Date(2026, 6, 10));
        Assert(july.Saved, `confirm failed: ${july.Message}`);
        AssertEqual(Number((await lineOf(ctx, july.Order.ID as string)).UnitPrice), 20, "July fell back to standard");
      }),
  },
  {
    Id: "pricing.PC9",
    Name: "PC9: VOLUME prices the whole quantity at the band it lands in",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const pid = await addPrice(ctx, f.Products.WidgetA, { amount: 10, model: "Volume", priority: 10 });
        await addTier(ctx, pid, 1, 50, 10, 0);
        await addTier(ctx, pid, 51, null, 8, 1);

        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 100);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(Number(line.LineTotalGross), 800, "100 x 8 — the whole quantity at the 51+ rate");
      }),
  },
  {
    Id: "pricing.PC10",
    Name: "PC10: TIERED prices each band separately, and differs from Volume",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const pid = await addPrice(ctx, f.Products.WidgetA, { amount: 10, model: "Tiered", priority: 10 });
        await addTier(ctx, pid, 1, 50, 10, 0);
        await addTier(ctx, pid, 51, null, 8, 1);

        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 100);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        // (50 x 10) + (50 x 8) = 900 — NOT the 800 the identical Volume bands produced in PC9.
        AssertEqual(Number(line.LineTotalGross), 900, "graduated tiers summed to 900");
      }),
  },
  {
    Id: "pricing.PC11",
    Name: "PC11: an unpriceable line is REFUSED, not booked at zero",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const widgetARow = await TxOne<{ ProductCategoryID: string; RevenueRecognitionTypeID: string }>(
          ctx,
          `SELECT ProductCategoryID, RevenueRecognitionTypeID FROM ${ORDERS_SCHEMA}.Product WHERE ID='${f.Products.WidgetA}'`,
        );
        const unpricedProduct = await createViaEntity(ctx, PRODUCT_ENTITY, {
          CompanyID: f.CoA.ID,
          Name: "Unpriced Product",
          SKU: `UNPRICED-${randomUUID().slice(0, 6)}`,
          ProductTypeID: f.ProductTypeIDs.Simple,
          ProductCategoryID: widgetARow.ProductCategoryID,
          RevenueRecognitionTypeID: widgetARow.RevenueRecognitionTypeID,
          Status: "Active",
        });
        const order = await confirmUnpriced(ctx, unpricedProduct, 3);
        Assert(!order.Saved, "a line nobody can price must be refused");
        Assert(
          /cannot be priced|no price/i.test(order.Message),
          `the refusal should explain, got: ${order.Message}`,
        );

        const count = await TxOne<{ N: number }>(
          ctx,
          `SELECT COUNT(*) AS N FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${order.Order.ID}'`,
        );
        AssertEqual(Number(count.N), 0, "the whole order rolled back, leaving no residue");
      }),
  },
  {
    Id: "pricing.PC12",
    Name: "PC12: a colliding price rule is refused when it is WRITTEN",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 25, priority: 5, description: "first" });

        // Through the ENTITY this time — the guard belongs to the person creating the collision,
        // while they still have the context to fix it.
        const { Metadata } = await import("@memberjunction/core");
        const md = new Metadata();
        const rule = await md.GetEntityObject<mjBizAppsOrdersProductPriceEntity>(PRODUCT_PRICE_ENTITY, ctx.User);
        rule.NewRecord();
        rule.ProductID = f.Products.WidgetA;
        rule.Name = "second";
        rule.PricingModel = "PerUnit";
        rule.FeeType = "Standard";
        rule.Amount = 30;
        rule.EffectiveFrom = new Date("2020-01-01");
        rule.Priority = 5;
        rule.Status = "Active";
        rule.Description = "second";

        const saved = await rule.Save();
        Assert(!saved, "a rule colliding with an existing one must be refused");
        Assert(
          /collides|priority/i.test(rule.LatestResult?.CompleteMessage ?? ""),
          `the refusal should explain the collision, got: ${rule.LatestResult?.CompleteMessage}`,
        );
      }),
  },
  {
    Id: "pricing.PC13",
    Name: "PC13: non-overlapping bands may share a priority — ambiguity is relative, not absolute",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // The write-time guard must NOT forbid this: disjoint quantity bands can never both apply,
        // so a blanket uniqueness rule would outlaw a great deal of correct configuration.
        await addPrice(ctx, f.Products.WidgetA, { amount: 10, priority: 5, minQty: 1, maxQty: 9 });

        const { Metadata } = await import("@memberjunction/core");
        const md = new Metadata();
        const rule = await md.GetEntityObject<mjBizAppsOrdersProductPriceEntity>(PRODUCT_PRICE_ENTITY, ctx.User);
        rule.NewRecord();
        rule.ProductID = f.Products.WidgetA;
        rule.Name = "Base qty10 p5 7";
        rule.PricingModel = "PerUnit";
        rule.FeeType = "Standard";
        rule.Amount = 7;
        rule.MinQuantity = 10;
        rule.EffectiveFrom = new Date("2020-01-01");
        rule.Priority = 5;
        rule.Status = "Active";

        const saved = await rule.Save();
        Assert(saved, `disjoint bands at the same priority must be allowed: ${rule.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "pricing.PC14",
    Name: "PC14: the dry run agrees with what the order actually charges",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const listID = await addListFor(ctx, f.Customers.OrganizationID, `DR-${randomUUID().slice(0, 6)}`);
        await addPrice(ctx, f.Products.WidgetA, { amount: 25, description: "base" });
        await addPrice(ctx, f.Products.WidgetA, { amount: 19, priceListID: listID, description: "member" });

        const quoted = await preview(ctx, {
          ProductID: f.Products.WidgetA,
          Quantity: 6,
          OrganizationID: f.Customers.OrganizationID,
        });
        Assert(quoted.Success, `preview failed: ${quoted.Message}`);
        AssertEqual(Number(quoted.UnitPrice), 19, "the preview used the member list");
        AssertEqual(Number(quoted.ExtendedAmount), 114, "6 x 19");

        // The whole point of a dry run: the same pipeline, so the same number.
        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 6);
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(
          Number(line.LineTotalGross),
          Number(quoted.ExtendedAmount),
          "the quote and the invoice agree",
        );
      }),
  },
  {
    Id: "pricing.PC15",
    Name: "PC15: the dry run reports ambiguity as a refusal, not a crash",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addCollidingPriceRaw(ctx, f.Products.WidgetA, { amount: 25, priority: 3, description: "one" });
        await addCollidingPriceRaw(ctx, f.Products.WidgetA, { amount: 31, priority: 3, description: "two" });

        // A configuration problem the caller can fix is a refusal WITH a reason. Reporting it as a
        // thrown fault would make the preview look broken when it is working and telling the truth.
        const out = await preview(ctx, { ProductID: f.Products.WidgetA, Quantity: 1 });
        Assert(!out.Success, "an ambiguous rule set must come back as Success:false");
        Assert(/ambiguous/i.test(out.Message ?? ""), `expected an ambiguity message, got: ${out.Message}`);
      }),
  },
  {
    Id: "pricing.PC16",
    Name: "PC16: the price breakdown is recorded against the line",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const priceID = await addPrice(ctx, f.Products.WidgetA, { amount: 15, description: "list rate", priority: 10 });
        const order = await confirmUnpriced(ctx, f.Products.WidgetA, 3);
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const line = await lineOf(ctx, order.Order.ID as string);
        AssertEqual(String(line.ProductPriceID).toLowerCase(), priceID.toLowerCase(), "the line records WHICH rule priced it");

        const comp = await TxOne<{ N: number; Total: number; Label: string }>(
          ctx,
          `SELECT COUNT(*) AS N, SUM(Amount) AS Total, MIN(Label) AS Label
             FROM ${ORDERS_SCHEMA}.OrderLinePriceComponent WHERE OrderLineID='${line.ID}'`,
        );
        AssertEqual(Number(comp.N), 1, "one component for a plain base price");
        AssertEqual(Number(comp.Total), 45, "the component carries the extended amount");
        Assert(/list rate/.test(comp.Label), `the component is labelled from the rule: ${comp.Label}`);
      }),
  },
  {
    Id: "pricing.PC17",
    Name: "PC17: a product that is not Active is refused, whether the line's price is stated or not",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await setSellability(ctx, f.Products.WidgetA, { Status: "Discontinued" });

        // The stated price is above any engine price, so no concession is involved: the concession gate
        // runs before pricing and would otherwise refuse the confirm first, for a reason this check is not about.
        for (const unitPrice of [undefined, 1000]) {
          const how = unitPrice === undefined ? "engine-priced" : "hand-priced";
          const order = await confirmLine(ctx, f.Products.WidgetA, { unitPrice });
          Assert(!order.Saved, `a ${how} line of a Discontinued product must refuse the confirm`);
          Assert(
            /status is 'Discontinued', not 'Active'/.test(order.Message),
            `the ${how} refusal should name the status, got: ${order.Message}`,
          );
        }
      }),
  },
  {
    Id: "pricing.PC18",
    Name: "PC18: a hand-priced line is refused before the product's AvailableFrom",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await setSellability(ctx, f.Products.WidgetA, { AvailableFrom: daysFromToday(30) });

        const order = await confirmLine(ctx, f.Products.WidgetA, { unitPrice: 85 });
        Assert(!order.Saved, "a typed price must not sell a product before its window opens");
        Assert(/not available until/.test(order.Message), `the refusal should name the window, got: ${order.Message}`);
      }),
  },
  {
    Id: "pricing.PC19",
    Name: "PC19: a hand-priced line is refused after AvailableTo, and books when back-dated into the window",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await setSellability(ctx, f.Products.WidgetA, { AvailableTo: daysFromToday(-2) });

        const late = await confirmLine(ctx, f.Products.WidgetA, { unitPrice: 80 });
        Assert(!late.Saved, "a typed price must not sell a product after its window closed");
        Assert(/was available until/.test(late.Message), `the refusal should name the window, got: ${late.Message}`);

        // The order's own date is the test, not today: an order dated while the product was on sale
        // is legitimate.
        const backDated = await confirmLine(ctx, f.Products.WidgetA, { unitPrice: 80, orderDate: daysFromToday(-3) });
        Assert(backDated.Saved, `an order dated inside the window should book: ${backDated.Message}`);
      }),
  },
  {
    Id: "pricing.PC20",
    Name: "PC20: a Flat price stores the rule's figure, and the line totals the flat amount at any quantity",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // 100/3 → 33.33 → 99.99 and 100/7 → 14.29 → 100.03 when re-multiplied (#579).
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 100, model: "Flat", priority: 10 });
        for (const qty of [3, 7]) {
          const order = await confirmUnpriced(ctx, f.Products.WidgetA, qty);
          Assert(order.Saved, `confirm failed at qty ${qty}: ${order.Message}`);
          const line = await extendedOf(ctx, order.Order.ID as string);
          AssertEqual(Number(line.ExtendedAmount), 100, `the rule's figure is stored at qty ${qty}`);
          AssertEqual(Number(line.LineTotalNet), 100, `the line totals the flat amount at qty ${qty}`);
        }
      }),
  },
  {
    Id: "pricing.PC21",
    Name: "PC21: a Flat-priced draft reloaded and confirmed keeps the flat amount",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // A reloaded line has a unit price, so pricing treats it as stated and does not run the rule
        // again. Before the figure was stored, the line then recomputed 3 × 33.33 = 99.99 (#579).
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 100, model: "Flat", priority: 10 });
        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 3 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage ?? "unknown error"}`);
        const orderID = built.Order.ID as string;

        const fresh = await new Metadata().GetEntityObject<OrderEntityServer>(ORDER_HEADER_ENTITY, ctx.User);
        Assert(await fresh.Load(orderID), "the draft did not reload");
        fresh.Status = "Confirmed";
        Assert(await fresh.Save(), `confirm failed: ${fresh.LatestResult?.CompleteMessage ?? "unknown error"}`);

        const line = await extendedOf(ctx, orderID);
        AssertEqual(Number(line.ExtendedAmount), 100, "the figure survived the reload");
        AssertEqual(Number(line.LineTotalNet), 100, "the confirmed line still totals 100.00, not 99.99");
      }),
  },
  {
    Id: "pricing.PC22",
    Name: "PC22: a full return of a Flat-priced line credits the flat amount, not quantity × unit price",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // The return copies the unit price, 33.33 at qty 3 and 14.29 at qty 7; without the origin's
        // exact amount it credited −99.99 and −100.03 (#651).
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 100, model: "Flat", priority: 10 });
        for (const qty of [3, 7]) {
          const sale = await confirmUnpriced(ctx, f.Products.WidgetA, qty);
          Assert(sale.Saved, `the sale did not confirm at qty ${qty}: ${sale.Message}`);
          const back = await returnFlat(ctx, sale.Order.ID as string, f.Products.WidgetA, qty);
          Assert(back.Saved, `the return did not confirm at qty ${qty}: ${back.Message}`);
          const line = await extendedOf(ctx, back.Order.ID as string);
          AssertEqual(Number(line.ExtendedAmount), -100, `the return carries the exact amount at qty ${qty}`);
          AssertEqual(Number(line.LineTotalNet), -100, `the return credits −100.00 at qty ${qty}`);
        }
      }),
  },
  {
    Id: "pricing.PC23",
    Name: "PC23: partial returns of a Flat-priced line credit exactly the flat amount between them",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Each return takes its rounded share through its end less the share before it, as returned
        // tax does: 33.33, 33.34, 33.33. Three × 33.33 would leave a cent unreturned (#651).
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, { amount: 100, model: "Flat", priority: 10 });
        const sale = await confirmUnpriced(ctx, f.Products.WidgetA, 3);
        Assert(sale.Saved, `the sale did not confirm: ${sale.Message}`);
        const credited: number[] = [];
        for (let i = 0; i < 3; i++) {
          const back = await returnFlat(ctx, sale.Order.ID as string, f.Products.WidgetA, 1);
          Assert(back.Saved, `return ${i + 1} did not confirm: ${back.Message}`);
          credited.push(Number((await extendedOf(ctx, back.Order.ID as string)).LineTotalNet));
        }
        AssertEqual(credited.join(","), "-33.33,-33.34,-33.33", "each return's share");
        AssertEqual(Math.round(credited.reduce((a, b) => a + b, 0) * 100) / 100, -100, "the returns credit the whole amount");
      }),
  },
];

for (const check of PricingChecks) {
  IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle("pricing", {
  Setup: async (ctx) => {
    await CreateOrdersFixture(ctx);
  },
  Teardown: TeardownOrdersFixture,
});
