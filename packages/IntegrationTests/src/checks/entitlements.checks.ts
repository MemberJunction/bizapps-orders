/**
 * entitlements — what a purchase actually confers, and for how long (D27/D76).
 *
 * A `ProductEntitlement` is the template; an `EntitlementGrant` is the instance written inside the
 * booking transaction. Downstream apps POLL grants to provision access, so a grant is the machine-
 * readable answer to "what is this customer allowed to do?" — which makes a wrong one worse than a
 * missing one. A grant that exists says access was decided; a grant with the wrong window says it was
 * decided wrongly, and nothing downstream can tell the difference.
 *
 * WHAT THESE CHECKS ARE REALLY FOR. Four validity modes produce four windows from the same purchase,
 * and three of them can silently degrade into a fourth: `ResolveValidityWindow` falls back to
 * `Perpetual` when a mode's own inputs are missing, rather than failing the customer's order. That
 * fallback is right, and it is exactly the shape that hides a misconfiguration — a ticket that should
 * expire after the event, granting access forever. So several checks below assert
 * `ValidityModeApplied`, not just the dates: the record of WHICH rule ran is what distinguishes a
 * perpetual grant from a broken event grant.
 *
 * THE OTHER RECURRING TRAP: a grant is easy to create twice. It hangs off an order line, and lines get
 * re-saved. EN13 exists for that.
 *
 * ACCESS OVERRIDES, REQUESTED AND DECIDED (#360, #518). EN21, EN22 and EN24 write approved override
 * rows directly, because they test enforcement. EN28–EN32 drive `Orders.RequestAccessOverride` and
 * `Orders.RecordAccessOverrideDecision` themselves, on an unpaid order whose grants are held for
 * payment, so a WaivePaymentHold is the override that applies:
 *
 *   EN28  a request assigns its approval task to the person record of the company's ApprovalCFOUserID
 *   EN29  with no active company approver, the request is refused
 *   EN30  a request by the company approver is refused without a fallback role, and with one goes to
 *         its other holders
 *   EN31  the requester's decision is refused and the request stays open; the assignee's approval lands
 *   EN32  past the last day an approval is refused and a rejection is accepted
 *   EN33  in Chicago a subscription grant covers its term's last day to 00:00 Central after it (not 00:00 UTC
 *         on it), and CheckEntitlement agrees a minute either side
 *
 * CONNECTS TO:
 *   PURE:   packages/CoreEntitiesServer/src/EntitlementBehavior.ts (38 unit tests on the rules)
 *   SERVER: EntitlementEngine, OrderEntityServer.grantEntitlements
 *   DOC:    plans/archive/bizapps-orders-master.md D27, D76
 */
import { randomUUID } from "crypto";
import {
  Assert,
  AssertEqual,
  IntegrationCheckRegistry,
  type IntegrationCheckContext,
  type NamedCheck,
} from "@memberjunction/testing-integration";
import {
  ACCT_SCHEMA,
  COMMON_SCHEMA,
  CreateProductPrice,
  CreateOrdersFixture,
  createViaEntity,
  Fx,
  InRolledBackTransaction,
  ORDERS_SCHEMA,
  ReloadOrdersEngine,
  PRODUCT_ENTITLEMENT_ENTITY,
  PRODUCT_ENTITY,
  TeardownOrdersFixture,
  TxOne,
  TxQuery,
  upsertViaEntity,
  WithBusinessZone,
} from "../fixture.js";
import { ConfirmOrder } from "../order-builder.js";
import { PERSON_ENTITY } from "../entity-names.js";
import { BaseRemotableOperation, UserInfo, UserRoleInfo } from "@memberjunction/core";
import { MJGlobal } from "@memberjunction/global";
import { BusinessTimeZoneEngine } from "@mj-biz-apps/common-entities";
import { OrdersEngine } from "@mj-biz-apps/orders-entities";
import {
  EnforcePaymentGatedAccess,
  ORDERS_SETTING,
  OrdersSettings,
  TermDayEnd,
  TermDayStart,
} from "@mj-biz-apps/orders-core-entities-server";

/**
 * Price a product ONCE, however many times a check asks.
 *
 * Two rules of equal priority make pricing AMBIGUOUS, and the engine refuses rather than picking
 * whichever the database returned first (D69) — correctly, but it means a helper that prices on every
 * call breaks any check that buys twice. Guarding here beats making each check remember.
 */
async function addPrice(ctx: IntegrationCheckContext, productID: string, amount: number): Promise<void> {
  // Delegates to the shared builder so the price goes through `ProductPriceEntityServer` and its
  // ambiguity guard, rather than around it. Idempotent per product — see CreateProductPrice.
  await CreateProductPrice(ctx, productID, amount);
}

interface GrantRow {
  ID: string;
  Code: string;
  Type: string;
  Quantity: number | null;
  ValidFrom: Date | null;
  ValidTo: Date | null;
  Mode: string | null;
  Status: string;
  Person: string | null;
  Org: string | null;
  TermID: string | null;
  RevokedAt: Date | null;
  Reason: string | null;
}

/** Every grant an order produced, with the template code so a check can name what it is asserting. */
const grantsFor = (ctx: IntegrationCheckContext, orderID: string) =>
  TxQuery<GrantRow>(
    ctx,
    `SELECT g.ID, pe.Code, pe.EntitlementType AS Type, g.Quantity,
            g.ValidFrom, g.ValidTo, g.ValidityModeApplied AS Mode, g.Status,
            g.BeneficiaryPersonID AS Person, g.BeneficiaryOrganizationID AS Org,
            g.SubscriptionTermID AS TermID, g.RevokedAt, g.RevocationReason AS Reason
       FROM ${ORDERS_SCHEMA}.EntitlementGrant g
       JOIN ${ORDERS_SCHEMA}.ProductEntitlement pe ON pe.ID = g.ProductEntitlementID
       JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = g.OrderLineID
      WHERE ol.OrderHeaderID = '${orderID}'
      ORDER BY pe.Code`,
  );

/** Grants against an ORIGIN line, however they got there — used after a return. */
const grantsForLine = (ctx: IntegrationCheckContext, lineID: string) =>
  TxQuery<GrantRow>(
    ctx,
    `SELECT g.ID, pe.Code, pe.EntitlementType AS Type, g.Quantity,
            g.ValidFrom, g.ValidTo, g.ValidityModeApplied AS Mode, g.Status,
            g.BeneficiaryPersonID AS Person, g.BeneficiaryOrganizationID AS Org,
            g.SubscriptionTermID AS TermID, g.RevokedAt, g.RevocationReason AS Reason
       FROM ${ORDERS_SCHEMA}.EntitlementGrant g
       JOIN ${ORDERS_SCHEMA}.ProductEntitlement pe ON pe.ID = g.ProductEntitlementID
      WHERE g.OrderLineID = '${lineID}'
      ORDER BY pe.Code`,
  );

const byCode = (rows: GrantRow[]) => new Map(rows.map((r) => [r.Code, r]));
const days = (from: Date, to: Date) => Math.round((to.getTime() - from.getTime()) / 86400000);

/** Buy WidgetA, which carries TWO templates — a perpetual Feature and a 90-day seat count. */
async function buyWidget(ctx: IntegrationCheckContext, quantity = 1, over: Record<string, unknown> = {}) {
  const f = Fx();
  await addPrice(ctx, f.Products.WidgetA, 100);
  const order = await ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    BillToOrganizationID: f.Customers.OrganizationID,
    Lines: [{ ProductID: f.Products.WidgetA, Quantity: quantity }],
    ...over,
  });
  Assert(order.Saved, `confirm failed: ${order.Message}`);
  return order;
}

// ─── Payment-gated access (bc-aidp-next-golive#223) ─────────────────────────────────────────────

interface GateRow {
  ID: string;
  Status: string;
  GrantTimingApplied: string | null;
  SuspensionReason: string | null;
  SuspendedAt: Date | null;
}

/** The access columns of every grant an order produced. */
export const gatesFor = (ctx: IntegrationCheckContext, orderID: string) =>  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
  TxQuery<GateRow>(
    ctx,
    `SELECT g.ID, g.Status, g.GrantTimingApplied, g.SuspensionReason, g.SuspendedAt
       FROM ${ORDERS_SCHEMA}.EntitlementGrant g
       JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = g.OrderLineID
      WHERE ol.OrderHeaderID = '${orderID}'`,
  );

/**
 * Run `body` with a product's grant timing set THROUGH THE OBJECT MODEL, and the catalog engine
 * reloaded so the confirm path sees it.
 *
 * A raw `UPDATE Product` is not enough: the policy walk reads products from `OrdersEngine`'s cache,
 * so a row changed behind its back keeps its old timing. The timing is put back the same way before
 * the transaction rolls back, or the cache would carry this check's policy into the next one.
 */
export async function withGrantTiming(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
  ctx: IntegrationCheckContext,
  productID: string,
  timing: string,
  body: () => Promise<void>,
): Promise<void> {
  await upsertViaEntity(ctx, PRODUCT_ENTITY, productID, { EntitlementGrantTiming: timing });
  await OrdersEngine.Instance.Config(true, ctx.User, ctx.Provider);
  try {
    await body();
  } finally {
    await upsertViaEntity(ctx, PRODUCT_ENTITY, productID, { EntitlementGrantTiming: null });
    await OrdersEngine.Instance.Config(true, ctx.User, ctx.Provider);
  }
}

/** Capture cash against one order through `Orders.CapturePayment` — the path a finance user takes. */
export async function payOrder(ctx: IntegrationCheckContext, orderID: string, amount: number): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
  const f = Fx();
  Assert(f.PaymentTypeIDs.get("Cash") != null, "PaymentType 'Cash' missing — push the orders app metadata");
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<
    BaseRemotableOperation<Record<string, unknown>, { Success: boolean; Message?: string }>
  >(BaseRemotableOperation, "Orders.CapturePayment");
  Assert(op != null, "'Orders.CapturePayment' is not registered");
  const result = await op!.Execute(
    {
      Amount: amount,
      ReceivingCompanyID: f.CoA.ID,
      BillToOrganizationID: f.Customers.OrganizationID,
      TenderCode: "Cash",
      Allocations: [{ OrderHeaderID: orderID, Amount: amount }],
    },
    { provider: ctx.Provider, user: ctx.User },
  );
  Assert(result.Success && result.Output?.Success, `capture failed: ${result.ErrorMessage ?? result.Output?.Message ?? "unknown"}`);
}

/** Place the renewal of one subscription through `Orders.SpawnRenewals`, and return its order. */
export async function renew(ctx: IntegrationCheckContext, subscriptionID: string, asOf: string): Promise<string> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<
    BaseRemotableOperation<Record<string, unknown>, { Placed: number; Message?: string; Candidates: Array<{ OrderID?: string }> }>
  >(BaseRemotableOperation, "Orders.SpawnRenewals");
  Assert(op != null, "'Orders.SpawnRenewals' is not registered");
  const result = await op!.Execute({ SubscriptionID: subscriptionID, AsOfDate: asOf }, { provider: ctx.Provider, user: ctx.User });
  Assert(result.Success && result.Output?.Placed === 1, `expected one renewal: ${result.ErrorMessage ?? result.Output?.Message}`);
  return result.Output!.Candidates[0].OrderID!;
}

export const addDays = (iso: string, n: number): string => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
  const d = new Date(`${iso.slice(0, 10)}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

/** Ask `Orders.CheckEntitlement` / `Orders.ListEntitlements` the way a downstream app does. */
async function readAccess<TOut>(ctx: IntegrationCheckContext, key: string, input: Record<string, unknown>): Promise<TOut> {
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<Record<string, unknown>, TOut>>(
    BaseRemotableOperation,
    key,
  );
  Assert(op != null, `'${key}' is not registered`);
  const result = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
  Assert(result.Success && result.Output != null, `${key} did not execute: ${result.ResultCode ?? result.ErrorMessage ?? "unknown"}`);
  return result.Output!;
}


// ─── Access override requests and decisions (#360, #518) ───────────────────────────────────────

interface OverrideOpOutput {
  Success: boolean;
  Message?: string;
  AccessOverrideID?: string;
  ApprovalTaskID?: string;
  Status?: string;
  GrantsChanged?: number;
}

/** Run an Orders access override operation as `user`; the operation's own refusal comes back in Output. */
async function overrideOp(
  ctx: IntegrationCheckContext,
  key: "Orders.RequestAccessOverride" | "Orders.RecordAccessOverrideDecision",
  input: Record<string, unknown>,
  user: UserInfo,
): Promise<OverrideOpOutput> {
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<Record<string, unknown>, OverrideOpOutput>>(
    BaseRemotableOperation,
    key,
  );
  Assert(op != null, `'${key}' is not registered`);
  const result = await op!.Execute(input, { provider: ctx.Provider, user });
  Assert(result.Success && result.Output != null, `${key} did not execute: ${result.ErrorMessage ?? result.ResultCode ?? "unknown"}`);
  return result.Output!;
}

/**
 * The context user, also holding Account Director: the role #360 grants the request authorizations.
 * The role is added in memory, the way the request authorization is read; the user row is untouched.
 */
function requester(ctx: IntegrationCheckContext): UserInfo {
  const role = ctx.Provider.Roles.find((r) => r.Name === "Account Director");
  Assert(role != null, "role 'Account Director' is not in metadata — run mj sync push for this app");
  const roles = [...(ctx.User.UserRoles ?? []), new UserRoleInfo({ UserID: ctx.User.ID, RoleID: role!.ID, Role: role!.Name })];
  return new UserInfo(ctx.Provider, { ...ctx.User, UserRoles: roles });
}

/** Another active human user, with an active person record linked to them, as a UserInfo that can decide. */
async function otherApprover(ctx: IntegrationCheckContext): Promise<{ User: UserInfo; PersonID: string }> {
  // A human user: the one the world loader names as the company approver when that is not the
  // context user, otherwise any active human user. System and Anonymous never decide anything.
  const row = await TxOne<{ ID: string; Name: string; Email: string; FirstName: string | null; LastName: string | null; Type: string }>(ctx,
    `SELECT TOP 1 u.ID, u.Name, u.Email, u.FirstName, u.LastName, u.Type FROM __mj.[User] u
      WHERE u.IsActive = 1 AND u.Type = 'User' AND u.ID <> '${ctx.User.ID}'
      ORDER BY CASE WHEN u.ID IN (SELECT ApprovalCFOUserID FROM ${ACCT_SCHEMA}.AccountingCompanyProfile WHERE ID = '${Fx().CoA.ID}') THEN 0 ELSE 1 END, u.Name`);
  Assert(row?.ID != null, "the database has no second active user to approve");
  const personID = await activePersonFor(ctx, row.ID);
  // The approver holds the context user's roles, in memory: deciding writes a Task Decision and the
  // override, which the generated permissions grant to Developer and Integration only, not to UI.
  const roles = (ctx.User.UserRoles ?? []).map((r) => new UserRoleInfo({ UserID: row.ID, RoleID: r.RoleID, Role: r.Role }));
  return { User: new UserInfo(ctx.Provider, { ...row, IsActive: true, UserRoles: roles }), PersonID: personID };
}

/** The active person record linked to a user, created when there is none. */
async function activePersonFor(ctx: IntegrationCheckContext, userID: string): Promise<string> {
  const existing = await TxQuery<{ ID: string }>(ctx,
    `SELECT TOP 1 ID FROM ${COMMON_SCHEMA}.Person WHERE LinkedUserID = '${userID}' AND Status = 'Active'`);
  if (existing[0]?.ID) return existing[0].ID;
  return createViaEntity(ctx, PERSON_ENTITY, { FirstName: "Override", LastName: "Approver", LinkedUserID: userID, Status: "Active" });
}

/** Name the order company's approver, or clear it. Rolled back with the check. */
async function setCompanyApprover(ctx: IntegrationCheckContext, userID: string | null): Promise<void> {
  const f = Fx();
  const rows = await TxQuery<{ ID: string }>(ctx, `SELECT ID FROM ${ACCT_SCHEMA}.AccountingCompanyProfile WHERE ID = '${f.CoA.ID}'`);
  AssertEqual(rows.length, 1, "the fixture company has an accounting profile");
  await TxQuery(ctx,
    `UPDATE ${ACCT_SCHEMA}.AccountingCompanyProfile SET ApprovalCFOUserID = ${userID ? `'${userID}'` : "NULL"} WHERE ID = '${f.CoA.ID}'`);
}

/** The person records an approval task is assigned to. */
const assignedPersons = (ctx: IntegrationCheckContext, taskID: string) =>
  TxQuery<{ PersonID: string }>(ctx,
    `SELECT ta.AssigneeRecordID AS PersonID
       FROM __mj_BizAppsTasks.TaskAssignment ta JOIN __mj.Entity e ON e.ID = ta.AssigneeEntityID
      WHERE ta.TaskID = '${taskID}' AND e.Name = '${PERSON_ENTITY}'`);

const overrideRow = (ctx: IntegrationCheckContext, id: string) =>
  TxOne<{ Status: string; ApprovalTaskID: string | null; RequestedByUserID: string; DecidedByUserID: string | null }>(ctx,
    `SELECT Status, ApprovalTaskID, RequestedByUserID, DecidedByUserID FROM ${ORDERS_SCHEMA}.EntitlementAccessOverride WHERE ID = '${id}'`);

const sameID = (a: string | null | undefined, b: string | null | undefined) => !!a && !!b && a.toLowerCase() === b.toLowerCase();

/** Run `body` on an unpaid WidgetA order whose grants are held for payment, so a WaivePaymentHold applies. */
async function withHeldOrder(ctx: IntegrationCheckContext, body: (orderID: string) => Promise<void>): Promise<void> {
  const f = Fx();
  await withGrantTiming(ctx, f.Products.WidgetA, "OnFirstPayment", async () => {
    const order = await buyWidget(ctx);
    const orderID = order.Order.ID as string;
    Assert(
      (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment"),
      "unpaid, the purchase is held for payment",
    );
    await body(orderID);
  });
}

/** Request a WaivePaymentHold on the order as `user`, through `last` (default: today). */
async function requestWaiver(ctx: IntegrationCheckContext, orderID: string, user: UserInfo, last?: string): Promise<OverrideOpOutput> {
  await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
  return overrideOp(ctx, "Orders.RequestAccessOverride", {
    OrderHeaderID: orderID,
    OverrideType: "WaivePaymentHold",
    Reason: "Integration check: purchase order in progress",
    EffectiveThrough: last ?? addDays(BusinessTimeZoneEngine.Instance.Today(), 1),
  }, user);
}

/** Run `body` with the business day read as `day`, then put the engine's clock back. */
async function onBusinessDay(day: string, body: () => Promise<void>): Promise<void> {
  const engine = BusinessTimeZoneEngine.Instance;
  const today = engine.Today;
  engine.Today = () => day;
  try {
    await body();
  } finally {
    engine.Today = today;
  }
}

export const EntitlementsChecks: NamedCheck[] = [
  {
    Id: "entitlements.EN1",
    Name: "EN1: confirming an order writes the grants its products confer",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const order = await buyWidget(ctx);
        const grants = await grantsFor(ctx, order.Order.ID as string);

        // WidgetA carries two templates, so two grants — and the count is asserted before anything
        // else, because every assertion after it would pass on an empty set.
        AssertEqual(grants.length, 2, "both of WidgetA's entitlements were granted");
        AssertEqual(
          grants.map((g) => g.Code).join(","),
          "WIDGET-FORUM,WIDGET-SUPPORT",
          "and they are the two templates the fixture attached",
        );
        Assert(
          grants.every((g) => g.Status === "Active"),
          "the fixture's type grants OnConfirm, so both start Active rather than waiting for payment",
        );
      }),
  },
  {
    Id: "entitlements.EN2",
    Name: "EN2: two entitlements on ONE product get DIFFERENT windows",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const order = await buyWidget(ctx);
        const g = byCode(await grantsFor(ctx, order.Order.ID as string));

        // THE CASE THAT DECIDED WHERE ValidityMode LIVES. A course grants perpetual access to its
        // materials and ninety days in the forum; a policy resolved from the PRODUCT alone could only
        // give both the same window. So the template carries validity and the walk is the fallback.
        const support = g.get("WIDGET-SUPPORT");
        const forum = g.get("WIDGET-FORUM");
        Assert(support != null && forum != null, "both grants exist");
        AssertEqual(support!.Mode, "Perpetual", "the Feature is perpetual");
        AssertEqual(forum!.Mode, "FixedDuration", "the seat count is time-boxed");
        Assert(support!.ValidTo == null, "a perpetual grant has NO end — that is a fact, not a gap");
        Assert(forum!.ValidTo != null, "the time-boxed one does end");
        AssertEqual(
          days(new Date(forum!.ValidFrom!), new Date(forum!.ValidTo!)),
          90,
          "and it ends ninety days out, as its template says",
        );
      }),
  },
  {
    Id: "entitlements.EN3",
    Name: "EN3: PerUnit multiplies the template quantity by the line quantity",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Three of a 5-seat product is fifteen seats, which is what somebody buying three packs
        // expects. The uncountable sibling stays null rather than becoming a number.
        const order = await buyWidget(ctx, 3);
        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        AssertEqual(Number(g.get("WIDGET-FORUM")!.Quantity), 15, "3 x 5 seats");
        Assert(
          g.get("WIDGET-SUPPORT")!.Quantity == null,
          "a Feature has no quantity, and must not acquire one — zero would read as 'granted none of it'",
        );
      }),
  },
  {
    Id: "entitlements.EN4",
    Name: "EN4: Flat ignores the line quantity, and the PRODUCT can say so",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // Set the mode on the PRODUCT, overriding the type's PerUnit default. This is the walk being
        // exercised end to end rather than in a unit test: the column, the query, and the resolution.
        // Through the object model with the engine reloaded, because confirm reads the product from
        // `OrdersEngine`'s cache and a raw UPDATE would leave it holding the PerUnit row.
        await upsertViaEntity(ctx, PRODUCT_ENTITY, f.Products.WidgetA, { EntitlementQuantityMode: "Flat" });
        await ReloadOrdersEngine(ctx);

        const order = await buyWidget(ctx, 4);
        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        AssertEqual(
          Number(g.get("WIDGET-FORUM")!.Quantity),
          5,
          "Flat grants the template quantity however many units were bought",
        );
      }),
  },
  {
    Id: "entitlements.EN5",
    Name: "EN5: an EVENT ticket's access follows the event, not the order date",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.EventTicket, 450);
        // Bought today for an event whose dates the fixture set independently. Anchoring the window to
        // the purchase would open access the moment the ticket was sold.
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          OrderDate: new Date("2026-01-15"),
          Lines: [{ ProductID: f.Products.EventTicket, Quantity: 1 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        const access = g.get("TICKET-ACCESS");
        Assert(access != null, "the ticket granted access");
        AssertEqual(access!.Mode, "EventWindow", "and it did so as an event window, not as a fallback");

        // Lead and lag are separate decisions, so they are asserted separately: an hour early, a day
        // late, measured against the EVENT rather than the order.
        const from = new Date(access!.ValidFrom!);
        const to = new Date(access!.ValidTo!);
        AssertEqual(
          from.getTime(),
          f.Event.StartsAt.getTime() - 60 * 60 * 1000,
          "access opens one hour before the event starts",
        );
        AssertEqual(
          to.getTime(),
          f.Event.EndsAt.getTime() + 24 * 60 * 60 * 1000,
          "and closes twenty-four hours after it ends",
        );
        Assert(
          from.getTime() > new Date("2026-01-15").getTime(),
          "the window is in the FUTURE relative to the purchase — anchored to the event, not the sale",
        );
      }),
  },
  {
    Id: "entitlements.EN6",
    Name: "EN6: a SUBSCRIPTION grant follows its term and points at it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        const seats = g.get("SUB-SEATS");
        Assert(seats != null, "the subscription granted its seats");
        AssertEqual(seats!.Mode, "SubscriptionTerm", "validity followed the term");
        Assert(seats!.TermID != null, "and the grant POINTS at that term — one grant per term (D76)");

        // The window must be the term's own, not the order date's. Compared against the row rather
        // than a computed guess, because the term may be anchored or prorated. Each of the term's days is
        // covered in full in the business zone: from 00:00 on the first to 00:00 on the day after the last.
        const term = await TxOne<{ StartDate: Date; EndDate: Date }>(ctx,
          `SELECT StartDate, EndDate FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE ID='${seats!.TermID}'`);
        const zone = BusinessTimeZoneEngine.Instance.Zone;
        AssertEqual(
          new Date(seats!.ValidFrom!).toISOString(),
          TermDayStart(new Date(term.StartDate), zone).toISOString(),
          "the grant starts when the term's first day starts",
        );
        AssertEqual(
          new Date(seats!.ValidTo!).toISOString(),
          TermDayEnd(new Date(term.EndDate), zone).toISOString(),
          "and ends when the term's last day ends, not at its start",
        );
      }),
  },
  {
    Id: "entitlements.EN7",
    Name: "EN7: a silent template falls to the WALK, and records where it landed",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // DeferredA's template states no ValidityMode, and its type is the Subscription type — whose
        // default is SubscriptionTerm. But a plain deferred line has no term, so the engine cannot
        // honour that and falls back to Perpetual. The fallback is correct; ADMITTING it is the point.
        // DeferredA's engine price, so the stated 240 is not a concession the confirm gate holds.
        await CreateProductPrice(ctx, f.Products.DeferredA, 240);
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            {
              ProductID: f.Products.DeferredA,
              Quantity: 1,
              UnitPrice: 240,
              ServicePeriodStart: "2026-01-01",
              ServicePeriodEnd: "2026-12-31",
            },
          ],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        const access = g.get("DEFERRED-ACCESS");
        Assert(access != null, "the deferred product granted its access");
        AssertEqual(
          access!.Mode,
          "Perpetual",
          "asked to follow a term that does not exist, the grant records the mode it ACTUALLY applied — " +
            "a grant silently claiming SubscriptionTerm while lasting forever is how a misconfiguration " +
            "survives an audit",
        );
        Assert(access!.ValidTo == null, "and it has no end");
      }),
  },
  {
    Id: "entitlements.EN8",
    Name: "EN8: the beneficiary defaults to the buyer, and a LINE can name someone else",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();

        const forBuyer = await buyWidget(ctx, 1);
        const b = await grantsFor(ctx, forBuyer.Order.ID as string);
        Assert(
          b.every((g) => String(g.Org).toLowerCase() === f.Customers.OrganizationID.toLowerCase()),
          "with nothing else stated, the grant belongs to whoever is billed",
        );

        // A seat bought FOR a named colleague, a ticket for an attendee, a gift for a recipient — all
        // the same shape, and all expressed by the line's ship-to (D61).
        await addPrice(ctx, f.Products.WidgetA, 100);
        const forOther = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 1, ShipToPersonID: f.Customers.PersonID },
          ],
        });
        Assert(forOther.Saved, `confirm failed: ${forOther.Message}`);
        const o = await grantsFor(ctx, forOther.Order.ID as string);
        Assert(o.length > 0, "the order granted something");
        Assert(
          o.every((g) => String(g.Person).toLowerCase() === f.Customers.PersonID.toLowerCase()),
          "the line's named person is the beneficiary, not the payer",
        );
      }),
  },
  {
    Id: "entitlements.EN9",
    Name: "EN9: OnPaidInFull starts SUSPENDED, and Active once the balance clears",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // Through the object model with the engine reloaded, for the reason EN4 gives.
        await upsertViaEntity(ctx, PRODUCT_ENTITY, f.Products.WidgetA, { EntitlementGrantTiming: "OnPaidInFull" });
        await ReloadOrdersEngine(ctx);

        const unpaid = await buyWidget(ctx, 1);
        const u = await grantsFor(ctx, unpaid.Order.ID as string);
        Assert(u.length > 0, "the grants exist even while unpaid");
        Assert(
          u.every((g) => g.Status === "Suspended"),
          "SUSPENDED, not absent: downstream apps poll grants, and access that is coming has to be " +
            "visible before the money arrives",
        );

        // Now the same product paid in full at confirm. The rollup triggers move Balance on the ROW,
        // so this also proves the engine re-reads it rather than trusting a stale in-memory value.
        const typeID = [...f.PaymentTypeIDs.entries()].find(([c]) => c !== "AccountCredit")?.[1];
        Assert(typeID != null, "a payment type is seeded");
        const paid = await buyWidget(ctx, 1, {
          InitialPaymentTypeID: typeID,
          InitialPaymentAmount: 100,
        });
        const p = await grantsFor(ctx, paid.Order.ID as string);
        Assert(p.length > 0, "the paid order granted something");
        Assert(
          p.every((g) => g.Status === "Active"),
          "paid in full at confirm, so access is live immediately",
        );
      }),
  },
  {
    Id: "entitlements.EN10",
    Name: "EN10: a full RETURN revokes the grants, with when and why",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const sale = await buyWidget(ctx, 2);
        const lineID = sale.Lines[0].ID as string;
        AssertEqual((await grantsForLine(ctx, lineID)).length, 2, "the sale granted two");

        const ret = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderType: "Return",
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: -2, ReversesOrderLineID: lineID }],
        });
        Assert(ret.Saved, `the return must confirm: ${ret.Message}`);

        const after = await grantsForLine(ctx, lineID);
        AssertEqual(after.length, 2, "the grants are revoked in place, not deleted — history stays");
        Assert(
          after.every((g) => g.Status === "Revoked"),
          "everything came back, so all access goes",
        );
        // A revoked grant with no record of when or why is what makes an access dispute
        // unanswerable, and the database CHECK enforces the pairing.
        Assert(
          after.every((g) => g.RevokedAt != null && (g.Reason ?? "").length > 0),
          "and each one records when it was revoked and why",
        );
      }),
  },
  {
    Id: "entitlements.EN11",
    Name: "EN11: a PARTIAL return reduces the quantity but keeps the uncountable grant",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const sale = await buyWidget(ctx, 4); // 4 x 5 = 20 seats
        const lineID = sale.Lines[0].ID as string;
        AssertEqual(Number(byCode(await grantsForLine(ctx, lineID)).get("WIDGET-FORUM")!.Quantity), 20, "20 seats sold");

        const ret = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderType: "Return",
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: -1, ReversesOrderLineID: lineID }],
        });
        Assert(ret.Saved, `the return must confirm: ${ret.Message}`);

        const g = byCode(await grantsForLine(ctx, lineID));
        AssertEqual(
          Number(g.get("WIDGET-FORUM")!.Quantity),
          15,
          "one of four units returned leaves three quarters of the seats",
        );
        AssertEqual(g.get("WIDGET-FORUM")!.Status, "Active", "and the grant stands rather than being revoked");
        // A Feature is not divisible. The customer still holds three of the four things that
        // conferred it, so taking it away would be wrong.
        AssertEqual(
          g.get("WIDGET-SUPPORT")!.Status,
          "Active",
          "an uncountable grant survives a partial return — the customer still holds some of it",
        );
      }),
  },
  {
    Id: "entitlements.EN12",
    Name: "EN12: a product with NO entitlements grants nothing, and costs one query",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // WidgetB carries no templates. Most real orders look like this, which is why the engine
        // returns after a single lookup — but the assertion that matters here is that no grant is
        // invented for a product that confers nothing.
        await addPrice(ctx, f.Products.WidgetB, 100);
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoB.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.WidgetB, Quantity: 3 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        AssertEqual((await grantsFor(ctx, order.Order.ID as string)).length, 0, "no templates, no grants");
      }),
  },
  {
    Id: "entitlements.EN13",
    Name: "EN13: re-saving a confirmed order does not grant twice",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const order = await buyWidget(ctx, 1);
        const before = (await grantsFor(ctx, order.Order.ID as string)).length;
        AssertEqual(before, 2, "two grants to begin with");

        // The path a user takes when they add a note to something already confirmed. Booking keys off
        // `ConfirmedAt`, so the grant path must not run again — a second set of grants would hand the
        // customer twice the seats, and nothing on the order would show it.
        order.Order.Notes = "edited after confirm";
        Assert(
          await order.Order.Save(),
          `the re-save must succeed: ${order.Order.LatestResult?.CompleteMessage ?? "no reason"}`,
        );

        AssertEqual(
          (await grantsFor(ctx, order.Order.ID as string)).length,
          before,
          "still two — grants are not duplicated by an ordinary edit",
        );
        const notes = await TxOne<{ N: string | null }>(ctx,
          `SELECT Notes AS N FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${order.Order.ID}'`);
        AssertEqual(
          notes.N,
          "edited after confirm",
          "and the edit DID persist — otherwise this passes by having saved nothing",
        );
      }),
  },
  {
    Id: "entitlements.EN14",
    Name: "EN14: grants are written in the SAME transaction as the booking",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await addPrice(ctx, f.Products.WidgetA, 100);
        await addPrice(ctx, f.Products.WidgetC, 100);

        // WidgetC belongs to CoC, which has no GL links, so this confirm cannot book. Access and the
        // receivable are the same decision: an order that granted access without booking revenue has
        // given something away, so the grants must go back with everything else.
        const doomed = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 1 },
            { ProductID: f.Products.WidgetC, Quantity: 1 },
          ],
        });
        Assert(!doomed.Saved, "the order must fail — CoC has no GL links to resolve");

        const orphans = await TxOne<{ N: number }>(ctx,
          `SELECT COUNT(*) AS N FROM ${ORDERS_SCHEMA}.EntitlementGrant g
             WHERE NOT EXISTS (SELECT 1 FROM ${ORDERS_SCHEMA}.OrderLine ol WHERE ol.ID = g.OrderLineID)`);
        AssertEqual(
          Number(orphans.N),
          0,
          "no grant survives a rolled-back confirm — a grant pointing at a line that does not exist " +
            "is access nobody can trace to a purchase",
        );
      }),
  },
  {
    Id: "entitlements.EN15",
    Name: "EN15: a PRORATED subscription line grants its seats from the term, not the prorated quantity",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await upsertViaEntity(ctx, PRODUCT_ENTITY, f.Products.SubCalendar, { EntitlementQuantityMode: 'PerUnit' });
        // SubCalendar is Jan-1 anchored WITH proration, so buying it mid-year scales the line
        // quantity to a fraction to price the short period. The grant used to be computed from that
        // fraction: 3 subscriptions x 4 seats over half a year granted 6. A shorter period covers
        // fewer days, not fewer people, so the grant reads the seats the term records (#589).
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          OrderDate: new Date("2026-07-01"),
          Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 3, UnitPrice: 1200 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);

        const line = await TxOne<{ Q: number }>(ctx,
          `SELECT Quantity AS Q FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${order.Order.ID}'`);
        Assert(
          Number(line.Q) > 0 && Number(line.Q) < 3,
          `the line must actually be prorated for this check to mean anything (quantity ${line.Q})`,
        );

        const g = byCode(await grantsFor(ctx, order.Order.ID as string));
        const seats = g.get("PRORATED-SEATS");
        Assert(seats != null, "the prorated subscription granted its seats");
        AssertEqual(Number(seats!.Quantity), 12, `4 seats x 3 bought, whatever the proration (line quantity ${line.Q})`);
      }),
  },
  {
    Id: "entitlements.EN16",
    Name: "EN16: OnFirstPayment holds a new purchase until it is paid, and the payment releases it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.WidgetA, "OnFirstPayment", async () => {
          const order = await buyWidget(ctx, 1);
          const orderID = order.Order.ID as string;
          const held = await gatesFor(ctx, orderID);
          Assert(held.length > 0, "the grants exist while unpaid, so what is coming is visible");
          Assert(
            held.every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment" && g.SuspendedAt != null),
            "held for payment, and each one says so and says when",
          );
          Assert(
            held.every((g) => g.GrantTimingApplied === "OnFirstPayment"),
            "the grant records the rule it was written under, so a later payment re-decides by it",
          );

          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`)).TotalGross);
          await payOrder(ctx, orderID, gross);

          const live = await gatesFor(ctx, orderID);
          Assert(
            live.every((g) => g.Status === "Active" && g.SuspensionReason == null && g.SuspendedAt == null),
            "the payment that clears the first amount due makes access live, inside the same capture",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN17",
    Name: "EN17: a part-payment keeps the hold; the payment that completes it releases it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.WidgetA, "OnFirstPayment", async () => {
          const order = await buyWidget(ctx, 1);
          const orderID = order.Order.ID as string;
          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`)).TotalGross);

          await payOrder(ctx, orderID, Math.round(gross * 40) / 100);
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment"),
            "40% of the first amount due is not the first payment",
          );

          await payOrder(ctx, orderID, Math.round((gross - Math.round(gross * 40) / 100) * 100) / 100);
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Active"),
            "the rest arrives, and access goes live",
          );
        });
      }),
  },
  {
    // #296: a checkout confirms before it captures, so an OnPaidInFull grant is born Suspended and
    // only the later payment can make it live. EN9 pays at confirm; this pays afterwards.
    Id: "entitlements.EN24",
    Name: "EN24: OnPaidInFull holds an unpaid purchase through a part-payment; the payment that clears the balance releases it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.WidgetA, "OnPaidInFull", async () => {
          const order = await buyWidget(ctx, 1);
          const orderID = order.Order.ID as string;
          const held = await gatesFor(ctx, orderID);
          Assert(held.length > 0, "the grants exist while unpaid, so what is coming is visible");
          Assert(
            held.every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment" && g.SuspendedAt != null),
            "confirmed before any payment, so held for payment, and each one says so and says when",
          );
          Assert(
            held.every((g) => g.GrantTimingApplied === "OnPaidInFull"),
            "the grant records the rule it was written under, so a later payment re-decides by it",
          );

          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`)).TotalGross);
          const part = Math.round(gross * 40) / 100;
          await payOrder(ctx, orderID, part);
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment"),
            "a part-payment leaves a balance, and OnPaidInFull waits for the whole of it",
          );

          await payOrder(ctx, orderID, Math.round((gross - part) * 100) / 100);
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Active" && g.SuspensionReason == null && g.SuspendedAt == null),
            "the payment that clears the balance makes access live, inside the same capture",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN18",
    Name: "EN18: an OnFirstPayment RENEWAL keeps access at confirm, is cut off at the cutoff, and payment restores it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.SubRolling, "OnFirstPayment", async () => {
          const paymentTypeID = f.PaymentTypeIDs.get("Cash");
          Assert(paymentTypeID != null, "PaymentType 'Cash' missing — push the orders app metadata");
          const first = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderDate: new Date("2026-01-01T00:00:00Z"),
            BillToOrganizationID: f.Customers.OrganizationID,
            Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1 }],
          });
          Assert(first.Saved, `confirm failed: ${first.Message}`);
          const term = await TxOne<{ SubscriptionID: string; EndDate: Date; Gross: number }>(ctx,
            `SELECT st.SubscriptionID, st.EndDate, oh.TotalGross AS Gross
               FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
               JOIN ${ORDERS_SCHEMA}.OrderHeader oh ON oh.ID = ol.OrderHeaderID
              WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
          await payOrder(ctx, first.Order.ID as string, Number(term.Gross));

          const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -10));
          const renewed = await gatesFor(ctx, renewalID);
          Assert(renewed.length > 0, "the renewal grants the next term");
          Assert(
            renewed.every((g) => g.Status === "Active" && g.GrantTimingApplied === "OnFirstPayment"),
            "a renewal is not held for payment: the customer already has the service",
          );

          const due = await TxOne<{ NextDueDate: Date | null; Balance: number }>(ctx,
            `SELECT NextDueDate, Balance FROM ${ORDERS_SCHEMA}.vwOrderHeaders WHERE ID = '${renewalID}'`);
          Assert(due.NextDueDate != null, "the renewal carries a due date, or nothing can be measured from it");
          const dueDay = new Date(due.NextDueDate!).toISOString().slice(0, 10);
          await OrdersSettings.Load(ctx.Provider, ctx.User);
          const cutoff = OrdersSettings.RenewalAccessCutoffDaysPastDue;
          Assert(cutoff != null && cutoff > 0, "the cutoff setting is on, with a positive number of days");

          const before = await EnforcePaymentGatedAccess({ AsOfDate: addDays(dueDay, cutoff! - 1) }, ctx.Provider, ctx.User);
          Assert(before.Success, `the pass ran: ${before.Message}`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "the day before the cutoff, access stands",
          );

          const preview = await EnforcePaymentGatedAccess({ AsOfDate: addDays(dueDay, cutoff!), Preview: true }, ctx.Provider, ctx.User);
          Assert(
            preview.Changes.some((c) => c.OrderID.toLowerCase() === renewalID.toLowerCase() && c.ToReason === "PastDue"),
            "a preview on the cutoff day reports the suspension",
          );
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "and writes nothing",
          );

          const cut = await EnforcePaymentGatedAccess({ AsOfDate: addDays(dueDay, cutoff!) }, ctx.Provider, ctx.User);
          Assert(cut.Success, `the pass ran: ${cut.Message}`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "PastDue"),
            "on the cutoff day the renewal's access is suspended, and says why",
          );

          await payOrder(ctx, renewalID, Number(due.Balance));
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active" && g.SuspensionReason == null),
            "paying the renewal restores access in the same capture",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN19",
    Name: "EN19: an OnConfirm product is untouched by payment gating",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const order = await buyWidget(ctx, 1);
        const orderID = order.Order.ID as string;
        const grants = await gatesFor(ctx, orderID);
        Assert(grants.length > 0, "the order granted something");
        Assert(
          grants.every((g) => g.Status === "Active" && g.GrantTimingApplied === "OnConfirm" && g.SuspensionReason == null),
          "the default timing is live at confirm, and records that it was",
        );
      }),
  },
  {
    Id: "entitlements.EN20",
    Name: "EN20: returning and refunding one line of a paid order leaves the other line's access standing",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.WidgetA, "OnFirstPayment", async () => {
          await addPrice(ctx, f.Products.WidgetA, 100);
          const sale = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            BillToOrganizationID: f.Customers.OrganizationID,
            Lines: [
              { ProductID: f.Products.WidgetA, Quantity: 1 },
              { ProductID: f.Products.WidgetA, Quantity: 1 },
            ],
          });
          Assert(sale.Saved, `confirm failed: ${sale.Message}`);
          const orderID = sale.Order.ID as string;
          const [kept, returned] = sale.Lines.map((l) => l.ID as string);
          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`)).TotalGross);
          await payOrder(ctx, orderID, gross);
          Assert((await gatesFor(ctx, orderID)).every((g) => g.Status === "Active"), "paid in full, both lines live");

          const ret = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderType: "Return",
            BillToOrganizationID: f.Customers.OrganizationID,
            Lines: [{ ProductID: f.Products.WidgetA, Quantity: -1, ReversesOrderLineID: returned }],
          });
          Assert(ret.Saved, `the return must confirm: ${ret.Message}`);
          Assert((await grantsForLine(ctx, returned)).every((g) => g.Status === "Revoked"), "the returned line's access goes");

          const payment = await TxOne<{ ID: string }>(ctx,
            `SELECT ph.ID FROM ${ORDERS_SCHEMA}.PaymentHeader ph
               JOIN ${ORDERS_SCHEMA}.PaymentLine pl ON pl.PaymentHeaderID = ph.ID
              WHERE pl.OrderHeaderID = '${orderID}' AND ph.Status = 'Captured'`);
          const returnedGross = Number((await TxOne<{ LineTotalGross: number }>(ctx,
            `SELECT LineTotalGross FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${returned}'`)).LineTotalGross);
          const op = MJGlobal.Instance.ClassFactory.CreateInstance<
            BaseRemotableOperation<Record<string, unknown>, { Success: boolean; Message?: string; RefundPaymentHeaderID?: string }>
          >(BaseRemotableOperation, "Orders.RefundPayment");
          Assert(op != null, "'Orders.RefundPayment' is not registered");
          const refund = await op!.Execute(
            { PaymentHeaderID: payment.ID, Amount: returnedGross, Reason: "Returned line" },
            { provider: ctx.Provider, user: ctx.User },
          );
          Assert(refund.Success && refund.Output?.Success, `refund failed: ${refund.ErrorMessage ?? refund.Output?.Message}`);

          const source = await TxOne<{ ReversalSource: string | null }>(ctx,
            `SELECT ReversalSource FROM ${ORDERS_SCHEMA}.PaymentHeader WHERE ID = '${refund.Output!.RefundPaymentHeaderID}'`);
          AssertEqual(source.ReversalSource, "Refund", "the refund records that the seller chose it");

          const standing = await grantsForLine(ctx, kept);
          Assert(standing.length > 0, "the kept line granted something");
          Assert(
            standing.every((g) => g.Status === "Active"),
            "a refund the seller chose does not take away access the customer paid for",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN21",
    Name: "EN21: an approved DeferCutoff override keeps a renewal live past the cutoff until its last day, then expires",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.SubRolling, "OnFirstPayment", async () => {
          const first = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderDate: new Date("2026-01-01T00:00:00Z"),
            BillToOrganizationID: f.Customers.OrganizationID,
            Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1 }],
          });
          Assert(first.Saved, `confirm failed: ${first.Message}`);
          const term = await TxOne<{ SubscriptionID: string; EndDate: Date; Gross: number }>(ctx,
            `SELECT st.SubscriptionID, st.EndDate, oh.TotalGross AS Gross
               FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
               JOIN ${ORDERS_SCHEMA}.OrderHeader oh ON oh.ID = ol.OrderHeaderID
              WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
          await payOrder(ctx, first.Order.ID as string, Number(term.Gross));
          const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -10));

          const due = await TxOne<{ NextDueDate: Date | null }>(ctx,
            `SELECT NextDueDate FROM ${ORDERS_SCHEMA}.vwOrderHeaders WHERE ID = '${renewalID}'`);
          Assert(due.NextDueDate != null, "the renewal carries a due date");
          const dueDay = new Date(due.NextDueDate!).toISOString().slice(0, 10);
          await OrdersSettings.Load(ctx.Provider, ctx.User);
          const cutoff = OrdersSettings.RenewalAccessCutoffDaysPastDue;
          Assert(cutoff != null && cutoff > 0, "the cutoff setting is on, with a positive number of days");
          const cutoffDay = addDays(dueDay, cutoff!);
          const lastDay = addDays(cutoffDay, 2);

          // The approval flow is the operations' job; this check is about enforcement, so the
          // approved row is written directly.
          const overrideID = randomUUID();
          await TxQuery(ctx,
            `INSERT INTO ${ORDERS_SCHEMA}.EntitlementAccessOverride
               (ID, OrderHeaderID, OverrideType, Reason, EffectiveThrough, Status, RequestedByUserID, DecidedByUserID, DecidedAt)
             VALUES ('${overrideID}', '${renewalID}', 'DeferCutoff', 'EN21', '${lastDay}', 'Approved',
                     '${ctx.User.ID}', '${ctx.User.ID}', SYSDATETIMEOFFSET())`);

          const held = await EnforcePaymentGatedAccess({ AsOfDate: cutoffDay }, ctx.Provider, ctx.User);
          Assert(held.Success, `the pass ran: ${held.Message}`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "on the cutoff day the override keeps the renewal's access",
          );

          const through = await EnforcePaymentGatedAccess({ AsOfDate: lastDay }, ctx.Provider, ctx.User);
          Assert(through.Success, `the pass ran: ${through.Message}`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "the override holds through its last day",
          );

          const after = await EnforcePaymentGatedAccess({ AsOfDate: addDays(lastDay, 1) }, ctx.Provider, ctx.User);
          Assert(after.Success, `the pass ran: ${after.Message}`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "PastDue"),
            "the day after, the payment rule decides again and the renewal is cut off",
          );
          const status = await TxOne<{ Status: string }>(ctx,
            `SELECT Status FROM ${ORDERS_SCHEMA}.EntitlementAccessOverride WHERE ID = '${overrideID}'`);
          AssertEqual(status.Status, "Expired", "and the override is marked Expired, so the pass does not pick it up again");
          Assert(after.OverridesExpired >= 1, "the pass reports the expiry");
        });
      }),
  },
  {
    Id: "entitlements.EN22",
    Name: "EN22: a renewal past its cutoff reads Suspended at CheckEntitlement before the nightly job has run (#287)",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.SubRolling, "OnFirstPayment", async () => {
          await OrdersSettings.Load(ctx.Provider, ctx.User);
          const cutoff = OrdersSettings.RenewalAccessCutoffDaysPastDue;
          Assert(cutoff != null && cutoff > 0, "the cutoff setting is on, with a positive number of days");

          // CheckEntitlement refuses a future AsOf, so the dates are placed behind today instead: the
          // first annual term ended a few days ago, so its renewal is in force now. The renewal is
          // placed in time, so confirm grants it Active (EN25 covers one confirmed past its cutoff).
          await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
          const today = BusinessTimeZoneEngine.Instance.Today();
          const firstStart = new Date(`${addDays(today, -3)}T00:00:00Z`);
          firstStart.setUTCFullYear(firstStart.getUTCFullYear() - 1);
          const first = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderDate: firstStart,
            BillToOrganizationID: f.Customers.OrganizationID,
            BillToPersonID: f.Customers.PersonID,
            Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1 }],
          });
          Assert(first.Saved, `confirm failed: ${first.Message}`);
          const term = await TxOne<{ SubscriptionID: string; EndDate: Date; Gross: number }>(ctx,
            `SELECT st.SubscriptionID, st.EndDate, oh.TotalGross AS Gross
               FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
               JOIN ${ORDERS_SCHEMA}.OrderHeader oh ON oh.ID = ol.OrderHeaderID
              WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
          await payOrder(ctx, first.Order.ID as string, Number(term.Gross));
          const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -3));

          const renewalGrants = await gatesFor(ctx, renewalID);
          Assert(renewalGrants.length > 0, "the renewal grants the next term");
          Assert(renewalGrants.every((g) => g.Status === "Active"), "placed in time, the renewal's grants start Active");

          // Time passes unpaid: the renewal's due date moves back past the cutoff. The instalment is
          // Invoiced, and an Invoiced row's due date is frozen, so it is written with that trigger off.
          const pastDue = addDays(today, -(cutoff! + 5));
          await TxQuery(ctx, `DISABLE TRIGGER ${ORDERS_SCHEMA}.trg_OrderHeaderPaymentSchedule_Immutable ON ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule`);
          try {
            await TxQuery(ctx,
              `UPDATE ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule SET DueDate = '${pastDue}' WHERE OrderHeaderID = '${renewalID}'`);
          } finally {
            await TxQuery(ctx, `ENABLE TRIGGER ${ORDERS_SCHEMA}.trg_OrderHeaderPaymentSchedule_Immutable ON ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule`);
          }
          await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderHeader SET DueDate = '${pastDue}' WHERE ID = '${renewalID}'`);

          const due = await TxOne<{ NextDueDate: Date | null }>(ctx,
            `SELECT NextDueDate FROM ${ORDERS_SCHEMA}.vwOrderHeaders WHERE ID = '${renewalID}'`);
          Assert(due.NextDueDate != null, "the renewal carries a due date");
          const cutoffDay = addDays(new Date(due.NextDueDate!).toISOString().slice(0, 10), cutoff!);
          Assert(cutoffDay < addDays(today, -1), `the renewal's cutoff (${cutoffDay}) is behind today, with a day's margin for the business zone`);
          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "the nightly job has not run, so the rows still read Active",
          );

          const checked = await readAccess<{ HasAccess: boolean; Decision: string; GrantID?: string; SuspensionReason?: string | null; AccessCutoffDate?: string }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "SUB-SEATS" });
          AssertEqual(checked.HasAccess, false, "past the cutoff, the check denies access");
          AssertEqual(checked.Decision, "Suspended", "and says it is suspended, as the row will once the job runs");
          AssertEqual(checked.SuspensionReason, "PastDue", "because the renewal is past due (#269)");
          AssertEqual(checked.AccessCutoffDate, undefined, "with no last day: access has already ended");
          Assert(
            renewalGrants.some((g) => g.ID.toLowerCase() === (checked.GrantID ?? "").toLowerCase()),
            "the answer is the renewal's grant",
          );

          const listed = await readAccess<{ Items: Array<{ Code: string; HasAccess: boolean; Decision: string; SuspensionReason?: string | null }> }>(
            ctx, "Orders.ListEntitlements", { PersonID: f.Customers.PersonID });
          const seats = listed.Items.find((i) => i.Code === "SUB-SEATS");
          Assert(seats != null && !seats.HasAccess && seats.Decision === "Suspended" && seats.SuspensionReason === "PastDue", "ListEntitlements agrees");

          Assert(
            (await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"),
            "a read writes nothing: the suspension is still the nightly job's to record",
          );

          // An approved DeferCutoff is honoured at read time, as the job honours it.
          await TxQuery(ctx,
            `INSERT INTO ${ORDERS_SCHEMA}.EntitlementAccessOverride
               (ID, OrderHeaderID, OverrideType, Reason, EffectiveThrough, Status, RequestedByUserID, DecidedByUserID, DecidedAt)
             VALUES ('${randomUUID()}', '${renewalID}', 'DeferCutoff', 'EN22', '${addDays(today, 2)}', 'Approved',
                     '${ctx.User.ID}', '${ctx.User.ID}', SYSDATETIMEOFFSET())`);
          const deferred = await readAccess<{ HasAccess: boolean; Decision: string; AccessCutoffDate?: string }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "SUB-SEATS" });
          AssertEqual(deferred.Decision, "Granted", "an approved DeferCutoff keeps access at read time");
          AssertEqual(deferred.AccessCutoffDate, addDays(today, 2), "through the deferral's last day, which the check names (#269)");
        });
      }),
  },
  {
    Id: "entitlements.EN26",
    Name: "EN26: a renewal past due but before its cutoff keeps access, and the check names its last day (#269)",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.SubRolling, "OnFirstPayment", async () => {
          await OrdersSettings.Load(ctx.Provider, ctx.User);
          const cutoff = OrdersSettings.RenewalAccessCutoffDaysPastDue;
          Assert(cutoff != null && cutoff > 2, "the cutoff setting is on, with more than two days");

          // The first annual term ended a few days ago and its renewal, placed five days before that,
          // is in force now: due, unpaid, and not yet at the cutoff.
          await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
          const today = BusinessTimeZoneEngine.Instance.Today();
          const firstStart = new Date(`${addDays(today, -3)}T00:00:00Z`);
          firstStart.setUTCFullYear(firstStart.getUTCFullYear() - 1);
          const first = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderDate: firstStart,
            BillToOrganizationID: f.Customers.OrganizationID,
            BillToPersonID: f.Customers.PersonID,
            Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1 }],
          });
          Assert(first.Saved, `confirm failed: ${first.Message}`);
          const term = await TxOne<{ SubscriptionID: string; EndDate: Date; Gross: number }>(ctx,
            `SELECT st.SubscriptionID, st.EndDate, oh.TotalGross AS Gross
               FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
               JOIN ${ORDERS_SCHEMA}.OrderHeader oh ON oh.ID = ol.OrderHeaderID
              WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
          await payOrder(ctx, first.Order.ID as string, Number(term.Gross));
          const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -5));

          const due = await TxOne<{ NextDueDate: Date | null }>(ctx,
            `SELECT NextDueDate FROM ${ORDERS_SCHEMA}.vwOrderHeaders WHERE ID = '${renewalID}'`);
          Assert(due.NextDueDate != null, "the renewal carries a due date");
          const dueDay = new Date(due.NextDueDate!).toISOString().slice(0, 10);
          const lastDay = addDays(dueDay, cutoff! - 1);
          Assert(dueDay < addDays(today, -1) && lastDay > addDays(today, 1),
            `the renewal is past due (${dueDay}) and its last day (${lastDay}) is ahead, with a day's margin each way for the business zone`);
          Assert((await gatesFor(ctx, renewalID)).every((g) => g.Status === "Active"), "before the cutoff the renewal's grants are Active");

          const checked = await readAccess<{ HasAccess: boolean; Decision: string; SuspensionReason?: string | null; AccessCutoffDate?: string }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "SUB-SEATS" });
          AssertEqual(checked.Decision, "Granted", `past due but before the cutoff, access holds (${JSON.stringify(checked)})`);
          AssertEqual(checked.AccessCutoffDate, lastDay, "and the check names the day before the cutoff");
          AssertEqual(checked.SuspensionReason, undefined, "a granted answer carries no suspension reason");

          const listed = await readAccess<{ Items: Array<{ Code: string; AccessCutoffDate?: string }> }>(
            ctx, "Orders.ListEntitlements", { PersonID: f.Customers.PersonID });
          AssertEqual(listed.Items.find((i) => i.Code === "SUB-SEATS")?.AccessCutoffDate, lastDay, "ListEntitlements names the same day");

          // Paid, the renewal is no longer past due and there is no cutoff to warn about.
          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${renewalID}'`)).TotalGross);
          await payOrder(ctx, renewalID, gross);
          const paid = await readAccess<{ Decision: string; AccessCutoffDate?: string }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "SUB-SEATS" });
          AssertEqual(paid.Decision, "Granted", "paid, access holds");
          AssertEqual(paid.AccessCutoffDate, undefined, "with no last day to name");
        });
      }),
  },
  {
    Id: "entitlements.EN23",
    Name: "EN23: a conditional entitlement is granted only for the option the buyer chose, and a renewal keeps the choice",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // Two conditional templates beside the product's unconditional seat count: the buyer
        // picks one department, and only that department is granted (#291).
        for (const dept of ["marketing", "finance"]) {
          await upsertViaEntity(ctx, PRODUCT_ENTITLEMENT_ENTITY, randomUUID(), {
            ProductID: f.Products.SubRolling,
            EntitlementType: "AccessLevel",
            Code: `IT-DEPT-${dept.toUpperCase()}`,
            Name: `Department: ${dept}`,
            ValidityMode: "SubscriptionTerm",
            IsActive: true,
            ChoiceGroupKey: "department",
            ChoiceOptionValue: dept,
          });
        }

        const first = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderDate: new Date("2026-01-01T00:00:00Z"),
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{
            ProductID: f.Products.SubRolling,
            Quantity: 1,
            Choices: [{ GroupKey: "department", GroupLabel: "Department", OptionValue: "marketing", OptionLabel: "Marketing" }],
          }],
        });
        Assert(first.Saved, `confirm failed: ${first.Message}`);
        const bought = (await grantsFor(ctx, first.Order.ID as string)).map((g) => g.Code);
        AssertEqual(
          bought.join(","),
          "IT-DEPT-MARKETING,SUB-SEATS",
          "the chosen department and the unconditional seats are granted; the department not chosen is not",
        );

        const term = await TxOne<{ SubscriptionID: string; EndDate: Date }>(ctx,
          `SELECT st.SubscriptionID, st.EndDate
             FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
             JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
            WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
        const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -10));

        const carried = await TxQuery<{ GroupKey: string; GroupLabel: string; OptionValue: string; OptionLabel: string }>(ctx,
          `SELECT c.GroupKey, c.GroupLabel, c.OptionValue, c.OptionLabel
             FROM ${ORDERS_SCHEMA}.OrderLineChoice c
             JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = c.OrderLineID
            WHERE ol.OrderHeaderID = '${renewalID}'`);
        AssertEqual(carried.length, 1, "the renewal line carries the buyer's one choice");
        AssertEqual(
          `${carried[0].GroupKey}/${carried[0].OptionValue}/${carried[0].GroupLabel}/${carried[0].OptionLabel}`,
          "department/marketing/Department/Marketing",
          "copied with its labels",
        );
        const renewed = (await grantsFor(ctx, renewalID)).map((g) => g.Code);
        AssertEqual(renewed.join(","), "IT-DEPT-MARKETING,SUB-SEATS", "so the renewal grants the same department for the next term");
      }),
  },
  {
    Id: "entitlements.EN27",
    Name: "EN27: a new purchase whose payment-hold waiver has run out reads Suspended before the nightly job has run (#404)",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.WidgetA, "OnFirstPayment", async () => {
          const order = await buyWidget(ctx, 1, { BillToPersonID: f.Customers.PersonID });
          const orderID = order.Order.ID as string;
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended" && g.SuspensionReason === "AwaitingPayment"),
            "unpaid, the new purchase is held for payment",
          );

          // The waiver's last day is two days back, a day's margin for the business zone. The pass run
          // on that day lifts the hold, as it did while the waiver was in force.
          await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
          const today = BusinessTimeZoneEngine.Instance.Today();
          const lastDay = addDays(today, -2);
          await TxQuery(ctx,
            `INSERT INTO ${ORDERS_SCHEMA}.EntitlementAccessOverride
               (ID, OrderHeaderID, OverrideType, Reason, EffectiveThrough, Status, RequestedByUserID, DecidedByUserID, DecidedAt)
             VALUES ('${randomUUID()}', '${orderID}', 'WaivePaymentHold', 'EN27', '${lastDay}', 'Approved',
                     '${ctx.User.ID}', '${ctx.User.ID}', SYSDATETIMEOFFSET())`);
          const waived = await EnforcePaymentGatedAccess({ AsOfDate: lastDay }, ctx.Provider, ctx.User);
          Assert(waived.Success, `the pass ran: ${waived.Message}`);
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Active"),
            "on the waiver's last day the grants are Active, and the nightly job has not run since",
          );

          const checked = await readAccess<{ HasAccess: boolean; Decision: string; SuspensionReason?: string | null }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "WIDGET-SUPPORT" });
          AssertEqual(checked.HasAccess, false, "the waiver has run out unpaid, so the check denies access");
          AssertEqual(checked.Decision, "Suspended", "and says it is suspended, as the row will once the job runs");
          AssertEqual(checked.SuspensionReason, "AwaitingPayment", "waiting for the first payment, not past due (#269)");

          const listed = await readAccess<{ Items: Array<{ Code: string; HasAccess: boolean; Decision: string }> }>(
            ctx, "Orders.ListEntitlements", { PersonID: f.Customers.PersonID });
          const support = listed.Items.find((i) => i.Code === "WIDGET-SUPPORT");
          Assert(support != null && !support.HasAccess && support.Decision === "Suspended", "ListEntitlements agrees");

          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Active"),
            "a read writes nothing: the suspension is still the nightly job's to record",
          );

          // Once the order is paid, the lapsed waiver no longer matters.
          const gross = Number((await TxOne<{ TotalGross: number }>(ctx,
            `SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`)).TotalGross);
          await payOrder(ctx, orderID, gross);
          const paid = await readAccess<{ HasAccess: boolean; Decision: string }>(
            ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "WIDGET-SUPPORT" });
          AssertEqual(paid.Decision, "Granted", "paid, the grant reads Granted though its waiver has run out");
        });
      }),
  },
  {
    Id: "entitlements.EN25",
    Name: "EN25: a renewal already past its cutoff when confirmed starts Suspended (PastDue) (#448)",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await withGrantTiming(ctx, f.Products.SubRolling, "OnFirstPayment", async () => {
          await OrdersSettings.Load(ctx.Provider, ctx.User);
          const cutoff = OrdersSettings.RenewalAccessCutoffDaysPastDue;
          Assert(cutoff != null && cutoff > 0, "the cutoff setting is on, with a positive number of days");

          // Confirm decides from today's payment facts, the same rule the nightly job applies: the
          // first annual term ended 90 days ago, so its renewal is placed already long past due.
          await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
          const today = BusinessTimeZoneEngine.Instance.Today();
          const firstStart = new Date(`${addDays(today, -90)}T00:00:00Z`);
          firstStart.setUTCFullYear(firstStart.getUTCFullYear() - 1);
          const first = await ConfirmOrder(ctx.User, {
            CompanyID: f.CoA.ID,
            OrderDate: firstStart,
            BillToOrganizationID: f.Customers.OrganizationID,
            Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1 }],
          });
          Assert(first.Saved, `confirm failed: ${first.Message}`);
          const term = await TxOne<{ SubscriptionID: string; EndDate: Date; Gross: number }>(ctx,
            `SELECT st.SubscriptionID, st.EndDate, oh.TotalGross AS Gross
               FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
               JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
               JOIN ${ORDERS_SCHEMA}.OrderHeader oh ON oh.ID = ol.OrderHeaderID
              WHERE ol.OrderHeaderID = '${first.Order.ID}'`);
          await payOrder(ctx, first.Order.ID as string, Number(term.Gross));
          const renewalID = await renew(ctx, term.SubscriptionID, addDays(new Date(term.EndDate).toISOString(), -10));

          const due = await TxOne<{ NextDueDate: Date | null }>(ctx,
            `SELECT NextDueDate FROM ${ORDERS_SCHEMA}.vwOrderHeaders WHERE ID = '${renewalID}'`);
          Assert(due.NextDueDate != null, "the renewal carries a due date");
          const cutoffDay = addDays(new Date(due.NextDueDate!).toISOString().slice(0, 10), cutoff!);
          Assert(cutoffDay < addDays(today, -1), `the renewal's cutoff (${cutoffDay}) is behind today, with a day's margin for the business zone`);

          const grants = await gatesFor(ctx, renewalID);
          Assert(grants.length > 0, "the renewal grants the next term");
          Assert(
            grants.every((g) => g.Status === "Suspended" && g.SuspensionReason === "PastDue" && g.SuspendedAt != null),
            "past its cutoff at confirm, the renewal's grants start Suspended for PastDue",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN28",
    Name: "EN28: an access override request assigns its approval task to the person record of the company's ApprovalCFOUserID",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const approver = await otherApprover(ctx);
        await setCompanyApprover(ctx, approver.User.ID);
        await withHeldOrder(ctx, async (orderID) => {
          const out = await requestWaiver(ctx, orderID, requester(ctx));
          Assert(out.Success, `the request was refused: ${out.Message}`);
          Assert(out.AccessOverrideID != null && out.ApprovalTaskID != null, "the request returns the override and its approval task");

          const row = await overrideRow(ctx, out.AccessOverrideID!);
          AssertEqual(row.Status, "Requested", "the override waits for its approval");
          Assert(sameID(row.ApprovalTaskID, out.ApprovalTaskID), "and points at its approval task");
          Assert(sameID(row.RequestedByUserID, ctx.User.ID), "in the requester's name");

          const assigned = await assignedPersons(ctx, out.ApprovalTaskID!);
          AssertEqual(assigned.length, 1, "the task has one assignee");
          Assert(sameID(assigned[0].PersonID, approver.PersonID), "the person record linked to the company's approver");
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended"),
            "a request changes nothing about access until it is approved",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN29",
    Name: "EN29: an access override request is refused when the order's company has no active approver",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const approver = await otherApprover(ctx);
        await withHeldOrder(ctx, async (orderID) => {
          await setCompanyApprover(ctx, null);
          const unset = await requestWaiver(ctx, orderID, requester(ctx));
          AssertEqual(unset.Success, false, "with no company approver the request is refused");
          Assert(/no active approver/.test(unset.Message ?? ""), `and says why: ${unset.Message}`);

          await setCompanyApprover(ctx, approver.User.ID);
          await TxQuery(ctx, `UPDATE __mj.[User] SET IsActive = 0 WHERE ID = '${approver.User.ID}'`);
          const inactive = await requestWaiver(ctx, orderID, requester(ctx));
          AssertEqual(inactive.Success, false, "an inactive company approver counts as none");
          Assert(/no active approver/.test(inactive.Message ?? ""), `and says why: ${inactive.Message}`);

          const rows = await TxQuery<{ ID: string }>(ctx,
            `SELECT ID FROM ${ORDERS_SCHEMA}.EntitlementAccessOverride WHERE OrderHeaderID = '${orderID}'`);
          AssertEqual(rows.length, 0, "a refused request writes no override");
        });
      }),
  },
  {
    Id: "entitlements.EN30",
    Name: "EN30: a request by the company approver is refused without a fallback role, and with one goes to its other holders",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const other = await otherApprover(ctx);
        await setCompanyApprover(ctx, ctx.User.ID);
        // The fallback role: one the other user holds (given here when they hold none), and that the
        // requester may hold too, so leaving the requester out is part of what is checked.
        let role = (await TxQuery<{ ID: string; Name: string }>(ctx,
          `SELECT TOP 1 r.ID, r.Name FROM __mj.UserRole ur JOIN __mj.Role r ON r.ID = ur.RoleID
            WHERE ur.UserID = '${other.User.ID}' ORDER BY r.Name`))[0];
        if (!role) {
          role = await TxOne<{ ID: string; Name: string }>(ctx, `SELECT TOP 1 ID, Name FROM __mj.Role ORDER BY Name`);
          await createViaEntity(ctx, "MJ: User Roles", { UserID: other.User.ID, RoleID: role.ID });
        }

        await withHeldOrder(ctx, async (orderID) => {
          OrdersSettings.SetOverride(ORDERS_SETTING.AccessOverrideFallbackApproverRole, "");
          try {
            const refused = await requestWaiver(ctx, orderID, requester(ctx));
            AssertEqual(refused.Success, false, "the company approver may not approve their own request, and no fallback is set");
            Assert(/AccessOverrideFallbackApproverRole/.test(refused.Message ?? ""), `and the refusal names the setting: ${refused.Message}`);

            OrdersSettings.SetOverride(ORDERS_SETTING.AccessOverrideFallbackApproverRole, role.Name);
            const routed = await requestWaiver(ctx, orderID, requester(ctx));
            Assert(routed.Success, `with the fallback role set, the request goes through: ${routed.Message}`);

            const expected = await TxQuery<{ PersonID: string }>(ctx,
              `SELECT p.ID AS PersonID FROM __mj.UserRole ur
                 JOIN __mj.[User] u ON u.ID = ur.UserID AND u.IsActive = 1
                 JOIN ${COMMON_SCHEMA}.Person p ON p.LinkedUserID = ur.UserID AND p.Status = 'Active'
                WHERE ur.RoleID = '${role.ID}' AND ur.UserID <> '${ctx.User.ID}'`);
            const assigned = await assignedPersons(ctx, routed.ApprovalTaskID!);
            Assert(assigned.length > 0, "the task is assigned");
            Assert(assigned.some((a) => sameID(a.PersonID, other.PersonID)), "to the fallback role's other holder");
            AssertEqual(
              assigned.map((a) => a.PersonID.toLowerCase()).sort().join(","),
              [...new Set(expected.map((e) => e.PersonID.toLowerCase()))].sort().join(","),
              "and to exactly the role's active holders other than the requester",
            );
            const mine = await TxQuery<{ ID: string }>(ctx,
              `SELECT ID FROM ${COMMON_SCHEMA}.Person WHERE LinkedUserID = '${ctx.User.ID}'`);
            Assert(!assigned.some((a) => mine.some((m) => sameID(m.ID, a.PersonID))), "never to the requester");
          } finally {
            OrdersSettings.SetOverride(ORDERS_SETTING.AccessOverrideFallbackApproverRole, undefined);
          }
        });
      }),
  },
  {
    Id: "entitlements.EN31",
    Name: "EN31: the requester's decision on an access override is refused and it stays Requested; the assignee's approval lands",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const approver = await otherApprover(ctx);
        await setCompanyApprover(ctx, approver.User.ID);
        await withHeldOrder(ctx, async (orderID) => {
          const asked = await requestWaiver(ctx, orderID, requester(ctx));
          Assert(asked.Success, `the request was refused: ${asked.Message}`);
          const id = asked.AccessOverrideID!;

          for (const outcome of ["Approved", "Rejected"]) {
            const own = await overrideOp(ctx, "Orders.RecordAccessOverrideDecision", { AccessOverrideID: id, Outcome: outcome }, requester(ctx));
            AssertEqual(own.Success, false, `the requester's ${outcome} is refused`);
            Assert(/requested an access override cannot decide it/.test(own.Message ?? ""), `and says why: ${own.Message}`);
          }
          AssertEqual((await overrideRow(ctx, id)).Status, "Requested", "the request stays open");
          const task = await TxOne<{ Status: string }>(ctx, `SELECT Status FROM __mj_BizAppsTasks.Task WHERE ID = '${asked.ApprovalTaskID}'`);
          AssertEqual(task.Status, "Open", "and its approval task was not closed by the refused decisions");

          const approved = await overrideOp(ctx, "Orders.RecordAccessOverrideDecision",
            { AccessOverrideID: id, Outcome: "Approved", Notes: "approved by the assignee" }, approver.User);
          Assert(approved.Success, `the assignee's approval failed: ${approved.Message}`);
          const row = await overrideRow(ctx, id);
          AssertEqual(row.Status, "Approved", "the override is Approved");
          Assert(sameID(row.DecidedByUserID, approver.User.ID), "in the assignee's name");
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Active"),
            "and the held grants are released at once",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN32",
    Name: "EN32: past an access override's last day its approval is refused, and its rejection is accepted",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const approver = await otherApprover(ctx);
        await setCompanyApprover(ctx, approver.User.ID);
        await withHeldOrder(ctx, async (orderID) => {
          await BusinessTimeZoneEngine.Instance.Config(false, ctx.User, ctx.Provider);
          const lastDay = BusinessTimeZoneEngine.Instance.Today();
          const asked = await requestWaiver(ctx, orderID, requester(ctx), lastDay);
          Assert(asked.Success, `the request was refused: ${asked.Message}`);
          const id = asked.AccessOverrideID!;

          // The decision is made the day after the last day; only the business clock is moved.
          await onBusinessDay(addDays(lastDay, 1), async () => {
            const late = await overrideOp(ctx, "Orders.RecordAccessOverrideDecision", { AccessOverrideID: id, Outcome: "Approved" }, approver.User);
            AssertEqual(late.Success, false, "an approval after the last day is refused");
            Assert(/has passed, so it can no longer be approved/.test(late.Message ?? ""), `and says why: ${late.Message}`);
            AssertEqual((await overrideRow(ctx, id)).Status, "Requested", "the request stays open for a rejection");

            const rejected = await overrideOp(ctx, "Orders.RecordAccessOverrideDecision",
              { AccessOverrideID: id, Outcome: "Rejected", Notes: "too late" }, approver.User);
            Assert(rejected.Success, `the rejection failed: ${rejected.Message}`);
          });
          AssertEqual((await overrideRow(ctx, id)).Status, "Rejected", "the override is Rejected");
          Assert(
            (await gatesFor(ctx, orderID)).every((g) => g.Status === "Suspended"),
            "and the grants stay held for payment",
          );
        });
      }),
  },
  {
    Id: "entitlements.EN33",
    Name: "EN33: in Chicago, a subscription grant covers its last day to midnight Central, and CheckEntitlement agrees at 23:59 and 00:01",
    RequiresMutation: true,
    Fn: async (ctx) =>
      WithBusinessZone(ctx, "America/Chicago", "Central Standard Time", async () => {
        const f = Fx();
        // Held by a person (Jordan), as a checkout sale is, so the person read path can be asked too; on a
        // term that has already ended, because the read refuses an as-of in the future.
        const order = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderDate: new Date("2025-01-15"),
          BillToPersonID: f.Customers.PersonID,
          ShipToPersonID: f.Customers.PersonID,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(order.Saved, `confirm failed: ${order.Message}`);
        const seats = byCode(await grantsFor(ctx, order.Order.ID as string)).get("SUB-SEATS");
        Assert(seats != null && seats.TermID != null, "the subscription granted its seats, on its term");
        const term = await TxOne<{ StartDate: Date; EndDate: Date }>(ctx,
          `SELECT StartDate, EndDate FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE ID='${seats!.TermID}'`);
        const lastDay = new Date(term.EndDate).toISOString().slice(0, 10);
        const end = new Date(seats!.ValidTo!);
        AssertEqual(end.toISOString(), TermDayEnd(lastDay, "America/Chicago").toISOString(), "the grant ends at 00:00 Central after the last day");
        Assert(
          end.getTime() > new Date(`${lastDay}T00:00:00Z`).getTime() + 5 * 3600 * 1000,
          `not at 00:00 UTC on the last day (6 or 7 pm Central the evening before): ${end.toISOString()}`,
        );
        AssertEqual(seats!.Person?.toLowerCase(), f.Customers.PersonID.toLowerCase(), "precondition: the grant is Jordan's");
        AssertEqual(seats!.Status, "Active", "precondition: the grant is in force, so the read answers on its dates");
        // Orders.CheckEntitlement agrees with the stored grant, a minute either side of its end.
        const check = async (asOf: Date) =>
          (await readAccess<{ HasAccess: boolean }>(ctx, "Orders.CheckEntitlement", { PersonID: f.Customers.PersonID, Code: "SUB-SEATS", AsOf: asOf.toISOString() })).HasAccess;
        Assert(await check(new Date(end.getTime() - 60_000)), "23:59 Central on the last day: access");
        Assert(!(await check(new Date(end.getTime() + 60_000))), "00:01 Central the next day: no access");
      }),
  },
];

for (const check of EntitlementsChecks) {
  IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle("entitlements", {
  Setup: async (ctx) => { await CreateOrdersFixture(ctx); },
  Teardown: TeardownOrdersFixture,
});
