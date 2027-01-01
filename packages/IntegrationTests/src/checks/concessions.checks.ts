/**
 * concessions — value given away, however it is delivered, approved before the customer sees it.
 *
 * The guardrails valued a concession only as a percentage off price, so a term extended at no
 * charge computed to 0% and cleared every check (golive #222). These drive the real pieces:
 *
 *   CS1       a booked term's end date cannot be moved — the extension is a concession instead
 *   CS2/CS3   a Duration concession is valued at the term's own rate, and judged on value AND length
 *   CS4       only a holder of the ConcessionLimit rule's role decides a Pending one
 *   CS5       with no ConcessionLimit rule nobody could approve, so recording one is refused
 *   CS6       a typed price below the engine's holds the confirm until a concession covers it
 *   CS7       a Pending concession holds the confirm; withdrawing it releases the order
 *   CS8       a manual discount inside its percentage cap still escalates on absolute value
 *   CS9       a line priced through the API without PriceOverridden still holds the confirm
 *   CS10      removing a draft line removes its concession, even an approved one
 *   CS11      a bundle's components are priced at their allocation, which is not a concession
 *   CS12      a Duration concession at the share-of-order limit escalates; one just below it does not
 *   CS13      the same value escalates on a small order and passes on a large one (Seats)
 *   CS14      Price and Scope concessions are held to the share limit too
 *   CS15      the share counts every concession on the order, so splitting one does not get under it
 *   CS16      a draft that shrinks after an approval on authority holds the confirm until the
 *             concession is withdrawn and recorded again
 *
 * A Pending concession is routed to its approvers through the tasks app (golive #274):
 *
 *   CS17      one approval task per concession, titled with it, assigned to the role holders' person records
 *   CS18      an approval recorded on a task decides only that task's concession, as its decider
 *   CS19      a decision the concession refuses puts it back in front of its approvers on a fresh task
 *   CS20      withdrawing a concession cancels its task; deciding one on its record completes its task
 *
 * A confirmed order's payment terms change only through a Terms concession (#309):
 *
 *   CS21      a direct edit to a confirmed order's terms is refused by the entity; its due date stays correctable
 *   CS22      the database refuses the same edit made by direct SQL (51018)
 *   CS23      a Terms concession is Pending even for a holder of the approving role, who cannot decide their own
 *   CS24      approving one changes the terms and due date; the approval cannot be replayed by direct SQL
 *   CS25      Orders.AmendArrangement previews a change of terms without writing, then records it Pending
 *
 * A line's DiscountPct gives value away like a lower price, and is written by a deal, the API or an import
 * without passing the manual-discount check (golive #305):
 *
 *   CS26      a DiscountPct holds the confirm until a Price concession covers it; inside authority it is Approved
 *   CS27      with no SalesAuthority the same concession is Pending, and the confirm stays held
 *
 * A product priced per engagement always needs an approver's sign-off (golive #281):
 *
 *   CS28      a line for a product that requires sale approval holds the confirm with no engine price to compare
 *             against; its concession is Pending at no value whatever the requester's authority, the requester
 *             cannot decide it, and another holder's approval releases the order
 *
 * Accounting hears of every approved concession, not only term extensions (golive #268):
 *
 *   CS29      a Price concession approved on the requester's authority raises the acknowledgment task, assigned to
 *             the acknowledgment role's other holders; withdrawing the concession cancels it
 *
 * A concession's signed contract amendment is recorded on it once signed (golive #268):
 *
 *   CS30      an Approved concession takes a signed-amendment reference after its decision; a Pending one does not
 *
 * A referral's earned time is added to the renewed term and approved by its program (golive #268):
 *
 *   CS31      naming a referral program on a term that is not a renewal, or on a renewed term that has started, is
 *             refused; on the renewed term, time within the program's days is Approved by the program with no
 *             authority, and more than that is routed Pending
 *   CS34      Orders.AmendArrangement takes the program: its preview says whether the program approves and writes
 *             nothing; in-program days are Approved and applied in the call, more days are recorded Pending; a
 *             renewed term that has started is refused
 *
 * Several ConcessionLimit rules are approval tiers (#308):
 *
 *   CS32      below a higher tier's threshold the lower tier's role decides; at or above it only the higher tier's,
 *             and a holder of the lower tier's role cannot decide it
 *   CS33      a tier that requires sign-off holds a concession within the requester's authority Pending, for
 *             someone other than the requester
 *
 * An approved Seats concession adds its seats to the term (#686):
 *
 *   CS35      approved on a booked term, the term's seat count rises by the added seats; approved on a draft's line,
 *             confirm counts them with the seats bought
 *
 * A giveaway is the list price with a 100% discount, approved like any other concession (golive #328):
 *
 *   CS36      a manual 100% discount above the rep's authority on a deferred line is saved held, holds the confirm,
 *             is recorded as a Scope concession worth the list price, and once approved the order confirms with no
 *             journal entries at all
 *   CS37      a line kept at list price with a 100% DiscountPct is a Scope concession worth list times quantity, and
 *             confirms once it is approved
 * The order form asks what still holds confirm before the rep presses it (golive #340):
 *
 *   CS38      Orders.ConfirmReadiness lists each concession problem confirm refuses with, in its wording, writes
 *             nothing, and lists none once a concession covers the line
 *
 * A price entered today does not apply to an order dated earlier (bc-aidp-next-golive#437):
 *
 *   CS39      a typed price on an order dated before the product's only price is in force confirms, measured as
 *             a product with no price is
 *
 * A withdrawn concession stays on the order as a record (golive #403):
 *
 *   CS40      withdrawing a Pending one keeps it as Withdrawn with who and when, cancels its task, and releases the
 *             confirm; Withdrawn is final; one an approver decided on a draft can be withdrawn and keeps its
 *             decision; one applied to a booked term cannot
 *
 * A rep's share limit rises with the order's product mix (golive #281):
 *
 *   CS41      a mix tier raises the share limit on an order spanning two product types, so 8% is approved on
 *             authority; when the order comes to span one type the limit drops back, the confirm is held, and the
 *             concession recorded again is Pending
 *
 * An approved Duration concession now extends its term (golive #221, the term-extension bundle), so the
 * checks that record one first configure who acknowledges it.
 *
 * CONNECTS TO:
 *   CODE: ConcessionBehavior · ConcessionGate · OrderConcessionEntityServer · SubscriptionTermEntity
 *         · OrderEntityServer.passesConcessionGate · PromotionEngine.AuthorizeManualDiscount
 *         · ConcessionApprovalTask · ConcessionApprovalListener
 */
import {
  Assert,
  AssertEqual,
  IntegrationCheckRegistry,
  type IntegrationCheckContext,
  type NamedCheck,
} from "@memberjunction/testing-integration";
import { BaseEntity, BaseRemotableOperation, Metadata } from "@memberjunction/core";
import { MJGlobal } from "@memberjunction/global";
import { FindUnapprovedConcessions, ORDERS_SETTING, OrdersSettings } from "@mj-biz-apps/orders-core-entities-server";
import type {
  mjBizAppsOrdersOrderConcessionEntity,
  mjBizAppsOrdersOrderHeaderEntity,
  mjBizAppsOrdersOrderLineEntity,
  mjBizAppsOrdersSalesRuleEntity,
  mjBizAppsOrdersSubscriptionTermEntity,
} from "@mj-biz-apps/orders-entities";
import { AsDateValue, Today } from "@mj-biz-apps/orders-entities";
import {
  ACCT_SCHEMA,
  AcknowledgeAmendmentsWith,
  CreateBundleItem,
  CreateOrdersFixture,
  CreateProductPrice,
  createViaEntity,
  Fx,
  InRolledBackTransaction,
  ORDERS_SCHEMA,
  TeardownOrdersFixture,
  TxOne,
  TxQuery,
  upsertViaEntity,
} from "../fixture.js";
import {
  ORDER_CONCESSION_ENTITY,
  ORDER_HEADER_ENTITY,
  ORDER_LINE_ENTITY,
  SALES_AUTHORITY_ENTITY,
  SALES_AUTHORITY_MIX_TIER_ENTITY,
  SALES_RULE_ENTITY,
  PERSON_ENTITY,
  PRODUCT_PRICE_ENTITY,
  REFERRAL_PROGRAM_ENTITY,
  SUBSCRIPTION_TERM_ENTITY,
  TASK_DECISION_ENTITY,
} from "../entity-names.js";
import { BuildOrder, ConfirmOrder } from "../order-builder.js";

interface Limits {
  maxPct?: number | null;
  maxValue?: number | null;
  maxDays?: number | null;
  maxShare?: number | null;
}

/** Grant the current user a SalesAuthority with the given limits. */
async function grantAuthority(ctx: IntegrationCheckContext, limits: Limits): Promise<string> {
  return createViaEntity(ctx, SALES_AUTHORITY_ENTITY, {
    SalesRepUserID: ctx.User.ID,
    MaxDiscountPct: limits.maxPct ?? null,
    MaxConcessionValue: limits.maxValue ?? null,
    MaxTermExtensionDays: limits.maxDays ?? null,
    MaxConcessionPctOfContract: limits.maxShare ?? null,
    IsActive: 1,
  });
}

async function addRule(ctx: IntegrationCheckContext, ruleType: string, roleID: string): Promise<string> {
  return createViaEntity(ctx, SALES_RULE_ENTITY, {
    Name: `${ruleType} approval`,
    RuleType: ruleType,
    Scope: "Global",
    ApprovalRequiredRoleID: roleID,
    IsActive: 1,
  });
}

interface TierSpec {
  roleID: string;
  tier?: number | null;
  minValue?: number | null;
  requiresDecision?: boolean;
}

/** A ConcessionLimit rule as an approval tier (#308). */
async function addTier(ctx: IntegrationCheckContext, spec: TierSpec): Promise<string> {
  return createViaEntity(ctx, SALES_RULE_ENTITY, {
    Name: `ConcessionLimit tier ${spec.tier ?? 0}`,
    RuleType: "ConcessionLimit",
    Scope: "Global",
    ApprovalRequiredRoleID: spec.roleID,
    ConcessionTier: spec.tier ?? null,
    MinConcessionValue: spec.minValue ?? null,
    RequiresDecisionWithinAuthority: spec.requiresDecision ? 1 : 0,
    IsActive: 1,
  });
}

/** A saved draft of five WidgetA at 100. A Seats concession on its line is worth 100 a seat. */
async function draftOfFiveWidgets(ctx: IntegrationCheckContext): Promise<string> {
  const f = Fx();
  await CreateProductPrice(ctx, f.Products.WidgetA, 100);
  const built = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 5 }] });
  Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
  return built.Lines[0].ID;
}

/**
 * A role this user lacks and some other active user holds. A Pending concession is assigned to the person
 * records of the rule role's active holders, and one no one could be told of is refused, so the role is
 * given a holder when it has none, and that holder a person record when they have none.
 */
async function roleTheUserLacks(ctx: IntegrationCheckContext): Promise<string> {
  const held = await TxQuery<{ RoleID: string; UserID: string }>(ctx,
    `SELECT TOP 1 ur.RoleID, ur.UserID FROM __mj.UserRole ur
       JOIN __mj.[User] u ON u.ID = ur.UserID AND u.IsActive = 1
      WHERE ur.UserID <> '${ctx.User.ID}'
        AND NOT EXISTS (SELECT 1 FROM __mj.UserRole mine WHERE mine.RoleID = ur.RoleID AND mine.UserID = '${ctx.User.ID}')`);
  if (held[0]?.RoleID) {
    await personFor(ctx, held[0].UserID);
    return held[0].RoleID;
  }

  const role = await TxOne<{ ID: string }>(ctx,
    `SELECT TOP 1 r.ID FROM __mj.Role r
      WHERE NOT EXISTS (SELECT 1 FROM __mj.UserRole ur WHERE ur.RoleID = r.ID AND ur.UserID = '${ctx.User.ID}')`);
  const other = await TxOne<{ ID: string }>(ctx,
    `SELECT TOP 1 ID FROM __mj.[User] WHERE IsActive = 1 AND ID <> '${ctx.User.ID}'`);
  await createViaEntity(ctx, "MJ: User Roles", { UserID: other.ID, RoleID: role.ID });
  await personFor(ctx, other.ID);
  return role.ID;
}

/** The active person record linked to a user, created when there is none. */
async function personFor(ctx: IntegrationCheckContext, userID: string): Promise<string> {
  const existing = await TxQuery<{ ID: string }>(ctx,
    `SELECT TOP 1 ID FROM __mj_BizAppsCommon.Person WHERE LinkedUserID = '${userID}' AND Status = 'Active'`);
  if (existing[0]?.ID) return existing[0].ID;
  return createViaEntity(ctx, PERSON_ENTITY, { FirstName: "Concession", LastName: "Approver", LinkedUserID: userID, Status: "Active" });
}

async function roleTheUserHolds(ctx: IntegrationCheckContext): Promise<string> {
  const row = await TxOne<{ RoleID: string }>(ctx,
    `SELECT TOP 1 RoleID FROM __mj.UserRole WHERE UserID = '${ctx.User.ID}'`);
  Assert(row?.RoleID != null, "this user holds no roles");
  return row.RoleID;
}

/** A concession's approval tasks, newest first, with what each links and is assigned to. */
async function approvalTasksOf(ctx: IntegrationCheckContext, concessionID: string) {
  const tasks = await TxQuery<{ ID: string; Name: string; Status: string; TypeCode: string }>(ctx,
    `SELECT t.ID, t.Name, t.Status, tt.Code AS TypeCode
       FROM __mj_BizAppsTasks.Task t
       JOIN __mj_BizAppsTasks.TaskType tt ON tt.ID = t.TypeID
      WHERE t.ID IN (SELECT TaskID FROM __mj_BizAppsTasks.TaskLink WHERE RecordID = '${concessionID}')
        AND tt.Code <> 'ACTION_ITEM'
      ORDER BY t.__mj_CreatedAt DESC`);
  return Promise.all(tasks.map(async (task) => {
    const links = await TxQuery<{ RecordID: string }>(ctx,
      `SELECT RecordID FROM __mj_BizAppsTasks.TaskLink WHERE TaskID = '${task.ID}'`);
    const assignees = await TxQuery<{ AssigneeRecordID: string; AssigneeEntity: string }>(ctx,
      `SELECT ta.AssigneeRecordID, e.Name AS AssigneeEntity
         FROM __mj_BizAppsTasks.TaskAssignment ta JOIN __mj.Entity e ON e.ID = ta.AssigneeEntityID
        WHERE ta.TaskID = '${task.ID}'`);
    return { Task: task, Links: links, Assignees: assignees, IsLinked: (id: string) => links.some((l) => sameID(l.RecordID, id)) };
  }));
}

/** Accounting's acknowledgment tasks linked to a concession (golive #268), newest first. */
async function acknowledgmentTasksOf(ctx: IntegrationCheckContext, concessionID: string) {
  return TxQuery<{ ID: string; Status: string; Name: string }>(ctx,
    `SELECT t.ID, t.Status, t.Name
       FROM __mj_BizAppsTasks.Task t
       JOIN __mj_BizAppsTasks.TaskType tt ON tt.ID = t.TypeID
      WHERE tt.Code = 'ACTION_ITEM'
        AND t.ID IN (SELECT TaskID FROM __mj_BizAppsTasks.TaskLink WHERE RecordID = '${concessionID}')
      ORDER BY t.__mj_CreatedAt DESC`);
}

async function orderApprovalTaskID(ctx: IntegrationCheckContext, orderID: string): Promise<string | null> {
  const order = await TxOne<{ ApprovalTaskID: string | null }>(ctx,
    `SELECT ApprovalTaskID FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`);
  return order.ApprovalTaskID;
}

function sameID(a: string | null | undefined, b: string | null | undefined): boolean {
  return a != null && b != null && a.toLowerCase() === b.toLowerCase();
}

/** Point the rule at a role this user holds, so the user can decide what it recorded as Pending. */
async function letTheUserDecide(ctx: IntegrationCheckContext, ruleID: string): Promise<void> {
  const rule = await new Metadata().GetEntityObject<mjBizAppsOrdersSalesRuleEntity>(SALES_RULE_ENTITY, ctx.User);
  Assert(await rule.Load(ruleID), "rule did not load");
  rule.ApprovalRequiredRoleID = await roleTheUserHolds(ctx);
  Assert(await rule.Save(), "rule update failed");
}

/** Record a decision on a task the way the tasks app's approve/reject panel does: a Task Decision row. */
async function decideTask(ctx: IntegrationCheckContext, taskID: string, outcomeCode: string, notes: string): Promise<void> {
  const outcome = await TxOne<{ ID: string }>(ctx,
    `SELECT ID FROM __mj_BizAppsTasks.TaskDecisionOutcome WHERE Code = '${outcomeCode}'`);
  const decision = await new Metadata().GetEntityObject<BaseEntity>(TASK_DECISION_ENTITY, ctx.User);
  decision.NewRecord();
  // Generic by design: the check writes the row the tasks app writes, through the entity, and carries no
  // dependency on the tasks app's typed classes.
  decision.Set("TaskID", taskID);
  decision.Set("OutcomeID", outcome.ID);
  decision.Set("DecisionNotes", notes);
  Assert(await decision.Save(), `the task decision did not save: ${decision.LatestResult?.CompleteMessage}`);
}

/** The listener applies a decision after it is saved; wait for `done` to hold. */
async function waitFor(what: string, done: () => Promise<boolean>): Promise<void> {
  for (let attempt = 0; attempt < 100; attempt++) {
    if (await done()) return;
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  Assert(false, `after the task was decided, ${what} did not happen`);
}

async function concessionStatus(ctx: IntegrationCheckContext, id: string): Promise<string> {
  const row = await TxOne<{ Status: string }>(ctx, `SELECT Status FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${id}'`);
  return row.Status;
}

/** A draft order of five WidgetA at 100, over a 50 concession-value authority, with a ConcessionLimit rule. */
async function orderNeedingApproval(ctx: IntegrationCheckContext) {
  const f = Fx();
  await CreateProductPrice(ctx, f.Products.WidgetA, 100);
  await grantAuthority(ctx, { maxValue: 50 });
  const roleID = await roleTheUserLacks(ctx);
  const ruleID = await addRule(ctx, "ConcessionLimit", roleID);
  const built = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 5 }] });
  Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
  return { Built: built, RoleID: roleID, RuleID: ruleID };
}

async function pendingSeats(ctx: IntegrationCheckContext, lineID: string, seats: number) {
  const c = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: lineID, AddedQuantity: seats });
  Assert(c.Saved && c.Entity.Status === "Pending", `expected a Pending concession: ${c.Message}`);
  return c.Entity;
}

/**
 * Confirm a one-year SubRolling subscription at `price`; returns the order and its term. A repeat
 * purchase extends the subscription already held; on a first purchase the answer changes nothing.
 */
async function bookTerm(ctx: IntegrationCheckContext, price: number, action: "ExtendExisting" | "CreateNew" = "ExtendExisting") {
  const f = Fx();
  const result = await ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: price, SubscriptionAction: action }],
  });
  Assert(result.Saved, `the subscription order did not confirm: ${result.Message}`);
  const term = await TxOne<{ ID: string; StartDate: Date; EndDate: Date; Amount: number }>(ctx,
    `SELECT st.ID, st.StartDate, st.EndDate, st.Amount
       FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
       JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
      WHERE ol.OrderHeaderID = '${result.Order.ID}'`);
  Assert(term?.ID != null, "confirm wrote no term");
  return { OrderID: result.Order.ID, Term: term };
}

/** A term's length in days, both ends counted. The date cells arrive as `Date` or ISO string. */
const termDays = (t: { StartDate: string | Date; EndDate: string | Date }) =>
  Math.round((new Date(t.EndDate).getTime() - new Date(t.StartDate).getTime()) / 86_400_000) + 1;

type ConcessionInput = Partial<
  Pick<
    mjBizAppsOrdersOrderConcessionEntity,
    "DeliveryForm" | "ReasonCategory" | "Reason" | "OrderLineID" | "SubscriptionTermID" | "AddedDays" | "AddedQuantity"
    | "ReferralProgramID"
  >
>;

/** Record a concession through the entity, returning the saved object or the refusal. */
async function recordConcession(
  ctx: IntegrationCheckContext,
  input: ConcessionInput,
): Promise<{ Saved: boolean; Message: string; Entity: mjBizAppsOrdersOrderConcessionEntity }> {
  const entity = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY, ctx.User);
  entity.NewRecord();
  entity.ReasonCategory = input.ReasonCategory ?? "Retention";
  entity.Reason = input.Reason ?? "keep the account";
  if (input.DeliveryForm) entity.DeliveryForm = input.DeliveryForm;
  if (input.OrderLineID) entity.OrderLineID = input.OrderLineID;
  if (input.SubscriptionTermID) entity.SubscriptionTermID = input.SubscriptionTermID;
  if (input.AddedDays != null) entity.AddedDays = input.AddedDays;
  if (input.AddedQuantity != null) entity.AddedQuantity = input.AddedQuantity;
  if (input.ReferralProgramID) entity.ReferralProgramID = input.ReferralProgramID;
  const saved = await entity.Save();
  return { Saved: saved, Message: entity.LatestResult?.CompleteMessage ?? "", Entity: entity };
}

/** A seeded terms row by code. */
async function termsOf(ctx: IntegrationCheckContext, code: string): Promise<{ ID: string; NetDays: number }> {
  return TxOne<{ ID: string; NetDays: number }>(ctx,
    `SELECT ID, NetDays FROM ${ORDERS_SCHEMA}.PaymentTermsType WHERE Code = '${code}'`);
}

/** Confirm a one-line order on Net30, dated 2026-07-01; returns its ID. */
async function bookOnNet30(ctx: IntegrationCheckContext): Promise<string> {
  const f = Fx();
  const result = await ConfirmOrder(ctx.User, {
    CompanyID: f.CoA.ID,
    BillToOrganizationID: f.Customers.OrganizationID,
    OrderDate: new Date("2026-07-01T00:00:00Z"),
    PaymentTermsTypeID: (await termsOf(ctx, "Net30")).ID,
    Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 300 }],
  });
  Assert(result.Saved, `the order did not confirm: ${result.Message}`);
  return result.Order.ID as string;
}

const storedTerms = (ctx: IntegrationCheckContext, orderID: string) =>
  TxOne<{ PaymentTermsTypeID: string | null; DueDate: string | null }>(ctx,
    `SELECT PaymentTermsTypeID, CONVERT(varchar(10), DueDate, 23) AS DueDate
       FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}'`);

/** A role this user holds that some other active user holds too, so someone else can decide what this user asks for. */
async function roleSharedWithAnother(ctx: IntegrationCheckContext): Promise<string> {
  const roleID = await roleTheUserHolds(ctx);
  const others = await TxQuery<{ UserID: string }>(ctx,
    `SELECT TOP 1 ur.UserID FROM __mj.UserRole ur JOIN __mj.[User] u ON u.ID = ur.UserID AND u.IsActive = 1
      WHERE ur.RoleID = '${roleID}' AND ur.UserID <> '${ctx.User.ID}'`);
  let otherID = others[0]?.UserID;
  if (!otherID) {
    otherID = (await TxOne<{ ID: string }>(ctx,
      `SELECT TOP 1 ID FROM __mj.[User] WHERE IsActive = 1 AND ID <> '${ctx.User.ID}'`)).ID;
    await createViaEntity(ctx, "MJ: User Roles", { UserID: otherID, RoleID: roleID });
  }
  // The concession's approval task is assigned to its approvers' person records.
  await personFor(ctx, otherID);
  return roleID;
}

/** Another active user, to stand as the requester of a concession this user decides. */
async function anotherUser(ctx: IntegrationCheckContext): Promise<string> {
  return (await TxOne<{ ID: string }>(ctx,
    `SELECT TOP 1 ID FROM __mj.[User] WHERE IsActive = 1 AND ID <> '${ctx.User.ID}'`)).ID;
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

interface AmendTermsOutput {
  Success: boolean;
  Message?: string;
  DaysChange?: number;
  NewDueDate?: string | null;
  CurrentDueDate?: string | null;
  OrderConcessionID?: string;
  Status?: string;
}

async function amendTerms(ctx: IntegrationCheckContext, input: Record<string, unknown>): Promise<AmendTermsOutput> {
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<Record<string, unknown>, AmendTermsOutput>>(
    BaseRemotableOperation, "Orders.AmendArrangement");
  Assert(op != null, "'Orders.AmendArrangement' is not registered");
  const result = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
  Assert(result.Success, `Orders.AmendArrangement did not execute: ${result.ErrorMessage ?? result.ResultCode ?? "unknown"}`);
  return result.Output as AmendTermsOutput;
}

/** `Orders.ConfirmReadiness` through the class factory, as the form calls it. */
async function confirmReadiness(ctx: IntegrationCheckContext, orderID: string): Promise<string[]> {
  const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<{ OrderHeaderID: string }, { ConcessionProblems: string[] }>>(
    BaseRemotableOperation, "Orders.ConfirmReadiness");
  Assert(op != null, "'Orders.ConfirmReadiness' is not registered");
  const result = await op!.Execute({ OrderHeaderID: orderID }, { provider: ctx.Provider, user: ctx.User });
  Assert(result.Success, `Orders.ConfirmReadiness did not execute: ${result.ErrorMessage ?? result.ResultCode ?? "unknown"}`);
  return result.Output?.ConcessionProblems ?? [];
}

interface AmendTermOutput {
  Success: boolean;
  Message?: string;
  NewEndDate?: string;
  ReferralProgram?: string;
  ApprovedByReferralProgram?: boolean;
  OrderConcessionID?: string;
  Status?: string;
}

/** A referral program of the fixture's company. */
async function referralProgram(ctx: IntegrationCheckContext, daysPerReferral: number): Promise<string> {
  return createViaEntity(ctx, REFERRAL_PROGRAM_ENTITY, {
    CompanyID: Fx().CoA.ID,
    Name: "Refer a peer",
    DaysPerReferral: daysPerReferral,
    IsActive: 1,
  });
}

/** Confirm the renewal of the subscription a term belongs to, starting the day after it ends; returns the renewed term. */
async function renewTerm(ctx: IntegrationCheckContext, termID: string): Promise<{ ID: string; EndDate: Date | string }> {
  const sub = await TxOne<{ SubscriptionID: string; EndDate: Date | string }>(ctx,
    `SELECT SubscriptionID, EndDate FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE ID = '${termID}'`);
  const renewalStart = new Date(sub.EndDate);
  renewalStart.setUTCDate(renewalStart.getUTCDate() + 1);
  const renewal = await ConfirmOrder(ctx.User, {
    CompanyID: Fx().CoA.ID,
    OrderDate: renewalStart,
    Lines: [{ ProductID: Fx().Products.SubRolling, Quantity: 1, UnitPrice: 1200, RenewsSubscriptionID: sub.SubscriptionID }],
  });
  Assert(renewal.Saved, `the renewal did not confirm: ${renewal.Message}`);
  const renewed = await TxOne<{ ID: string; EndDate: Date | string }>(ctx,
    `SELECT st.ID, st.EndDate FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
       JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
      WHERE ol.OrderHeaderID = '${renewal.Order.ID}'`);
  Assert(renewed?.ID != null, "the renewal wrote no term");
  return renewed;
}

/**
 * Move a renewed term's start to today, as a renewal-bought term is once its year begins. Written directly: a
 * saved term's dates cannot be changed through the entity, and the check rolls back.
 */
async function startTermToday(ctx: IntegrationCheckContext, termID: string, today: Date | string): Promise<void> {
  await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.SubscriptionTerm SET StartDate = '${daysAfter(today, 0)}' WHERE ID = '${termID}'`);
}

/** A term's end date moved by some days, as the YYYY-MM-DD the operation takes. */
function daysAfter(end: Date | string, days: number): string {
  const d = new Date(end);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export const ConcessionChecks: NamedCheck[] = [
  {
    Id: "concessions.CS1",
    Name: "CS1: a booked term's end date cannot be moved — extending it is a concession",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Term } = await bookTerm(ctx, 1200);
        const term = await new Metadata().GetEntityObject<mjBizAppsOrdersSubscriptionTermEntity>(SUBSCRIPTION_TERM_ENTITY, ctx.User);
        Assert(await term.Load(Term.ID), "term did not load");
        const end = new Date(term.EndDate);
        end.setUTCDate(end.getUTCDate() + 90);
        term.EndDate = end;
        const saved = await term.Save();
        Assert(!saved, "moving a booked term's end date must be refused");
        Assert(/Duration concession/.test(term.LatestResult?.CompleteMessage ?? ""),
          `the refusal should say how to extend a term, got: ${term.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS2",
    Name: "CS2: a no-charge extension is valued at the term's own rate and escalates at the day limit",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        const { OrderID, Term } = await bookTerm(ctx, 1200);
        await grantAuthority(ctx, { maxPct: 0.1, maxValue: 100, maxDays: 30 });
        const ruleID = await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        // 30 days against a 30-day limit: at the limit is outside it. The value stays under the value
        // limit, so the day limit alone decides it.
        const c = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: Term.ID, AddedDays: 30 });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Pending", "an extension at the day limit waits for approval");
        const expected = Math.round((Number(Term.Amount) * 30 / termDays(Term)) * 100) / 100;
        AssertEqual(Number(c.Entity.ComputedValue), expected, "valued at the term's amount over its length");
        Assert(Number(c.Entity.ComputedValue) > 0, "a free extension is not worth zero");
        AssertEqual(String(c.Entity.OrderHeaderID).toLowerCase(), OrderID.toLowerCase(), "stamped to the order that bought the term");
        AssertEqual(String(c.Entity.SalesRuleID).toLowerCase(), ruleID.toLowerCase(), "stamped with the rule that decides it");

        const held = await FindUnapprovedConcessions(OrderID, [], false, ctx.Provider, ctx.User);
        AssertEqual(held.length, 1, "the order's documents are held while it is Pending");
      }),
  },
  {
    Id: "concessions.CS3",
    Name: "CS3: an extension inside both limits is approved on save and records the authority",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        const { Term } = await bookTerm(ctx, 1200);
        const authorityID = await grantAuthority(ctx, { maxValue: 1000, maxDays: 30 });

        const c = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: Term.ID, AddedDays: 14, ReasonCategory: "Referral" });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Approved", "inside authority, no approval is needed");
        AssertEqual(String(c.Entity.AuthorizedBySalesAuthorityID).toLowerCase(), authorityID.toLowerCase(), "the covering authority is stamped");
        AssertEqual(String(c.Entity.DecidedByUserID).toLowerCase(), String(ctx.User.ID).toLowerCase(), "the requester decided it");
      }),
  },
  {
    Id: "concessions.CS4",
    Name: "CS4: only a holder of the rule's role can decide a Pending concession",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        const { Term } = await bookTerm(ctx, 1200);
        await grantAuthority(ctx, { maxValue: 10, maxDays: 1 });
        const ruleID = await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const c = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: Term.ID, AddedDays: 60 });
        Assert(c.Saved && c.Entity.Status === "Pending", `expected a Pending concession: ${c.Message}`);

        c.Entity.Status = "Approved";
        Assert(!(await c.Entity.Save()), "a user without the rule's role must not approve");

        // Give the rule a role this user holds; now the same user may decide it.
        const rule = await new Metadata().GetEntityObject<mjBizAppsOrdersSalesRuleEntity>(SALES_RULE_ENTITY, ctx.User);
        Assert(await rule.Load(ruleID), "rule did not load");
        rule.ApprovalRequiredRoleID = await roleTheUserHolds(ctx);
        Assert(await rule.Save(), "rule update failed");

        c.Entity.Status = "Approved";
        c.Entity.DecisionNotes = "retention approved";
        Assert(await c.Entity.Save(), `a role holder's approval failed: ${c.Entity.LatestResult?.CompleteMessage}`);
        const row = await TxOne<{ Status: string; DecidedByUserID: string; DecidedAt: string | null }>(ctx,
          `SELECT Status, DecidedByUserID, DecidedAt FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID='${c.Entity.ID}'`);
        AssertEqual(row.Status, "Approved", "the decision is recorded");
        Assert(row.DecidedAt != null, "with when it was decided");

        c.Entity.Status = "Rejected";
        Assert(!(await c.Entity.Save()), "a decision is not reopened");
      }),
  },
  {
    Id: "concessions.CS5",
    Name: "CS5: with no ConcessionLimit rule nobody could approve, so recording is refused",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        const { Term } = await bookTerm(ctx, 1200);
        await grantAuthority(ctx, { maxValue: 10, maxDays: 1 });

        const c = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: Term.ID, AddedDays: 60 });
        Assert(!c.Saved, "a concession no one could approve must not be recorded as waiting");
        Assert(/ConcessionLimit/.test(c.Message), `the refusal should name the missing rule, got: ${c.Message}`);
      }),
  },
  {
    Id: "concessions.CS6",
    Name: "CS6: a typed price below the engine's holds the confirm until a concession covers it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.5, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 60 }],
        });
        built.Lines[0].PriceOverridden = true;
        built.Lines[0].PriceOverrideReason = "match a competitor";
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "an uncovered price concession must hold the confirm");
        Assert(/cannot be confirmed yet/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should explain the hold, got: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(Number(c.Entity.ComputedValue), 80, "(100 − 60) × 2");
        AssertEqual(c.Entity.Status, "Approved", "40% off is inside a 50% cap and a 1000 limit");

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the concession approved, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS7",
    Name: "CS7: a Pending concession holds the confirm; withdrawing it releases the order",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxValue: 50 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 5 }] });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: built.Lines[0].ID, AddedQuantity: 3 });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Pending", "three free seats at 100 exceed a 50 limit");

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a Pending concession must hold the confirm");

        Assert(await c.Entity.Delete(), `withdrawing a Pending concession failed: ${c.Entity.LatestResult?.CompleteMessage}`);
        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with nothing pending, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS8",
    Name: "CS8: a manual discount inside its percentage cap still escalates on absolute value",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 50 });

        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 10 }],
          ManualDiscounts: [{ Amount: 100, Reason: "goodwill" }],
        });
        Assert(!result.Saved, "10% is inside the cap, but 100 is over the 50 limit — it must escalate");
        Assert(/concession limit/.test(result.Message), `the refusal should name the value limit, got: ${result.Message}`);
      }),
  },
  {
    Id: "concessions.CS9",
    Name: "CS9: a line priced through the API without PriceOverridden still holds the confirm",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // The order-lines editor sets PriceOverridden when a rep types a price; an API caller, an import
        // or an integration need not. The gate re-prices every line with a stated price, so the flag is
        // not what decides it.
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.5, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 60 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
        Assert(built.Lines[0].PriceOverridden !== true, "the line must reach the gate unflagged");

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "an unflagged price below the engine's must hold the confirm");
        Assert(/line 1 is priced at 60\.00/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should name the line, got: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS10",
    Name: "CS10: removing a draft line removes its concession, even an approved one",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.5, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 60 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved && c.Entity.Status === "Approved", `expected an Approved concession: ${c.Message}`);

        built.Order.Lines.Remove(built.Order.Lines.Items[0]);
        Assert(await built.Order.Save(), `removing the line must save: ${built.Order.LatestResult?.CompleteMessage}`);

        const left = await TxOne<{ N: number }>(
          ctx,
          `SELECT COUNT(*) AS N FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${c.Entity.ID}'`,
        );
        AssertEqual(Number(left.N), 0, "the concession went with its line");
      }),
  },
  {
    Id: "concessions.CS11",
    Name: "CS11: a bundle saved as a draft confirms — its components are priced at their allocation",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // A draft save expands the bundle and writes each component at its share of the bundle price,
        // below the component's own price whenever the bundle sells for less than its parts. A one-shot
        // confirm never showed it, because the gate runs before expansion.
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.BundleA, 80);
        await CreateProductPrice(ctx, f.Products.BundlePartX, 75);
        await CreateProductPrice(ctx, f.Products.BundlePartY, 25);
        await CreateBundleItem(ctx, f.Products.BundleA, f.Products.BundlePartX, { SortOrder: 10 });
        await CreateBundleItem(ctx, f.Products.BundleA, f.Products.BundlePartY, { SortOrder: 20 });

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 80 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const components = await TxQuery<{ UnitPrice: number }>(
          ctx,
          `SELECT UnitPrice FROM ${ORDERS_SCHEMA}.OrderLine
            WHERE OrderHeaderID = '${built.Order.ID}' AND ParentOrderLineID IS NOT NULL ORDER BY LineNumber`,
        );
        AssertEqual(components.map((c) => Number(c.UnitPrice)).join(","), "60,20",
          "80 across parts of 75 and 25 puts each component below its own price");

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(),
          `a component's allocation must not hold the confirm: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS12",
    Name: "CS12: a Duration concession at the share-of-order limit escalates; one a day short does not",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Two 1200 annual orders, so neither concession counts toward the other. 5% of 1200 is 60,
        // which a 365-day term reaches at 19 days (62.47) and not at 18 (59.18).
        //
        // Both orders sell the same subscription to the same customer, so the second books the
        // first's NEXT term, and a term with a later one cannot be extended. So the first term's
        // concession is recorded before the second order is booked.
        await grantAuthority(ctx, { maxValue: 100000, maxDays: 366, maxShare: 0.05 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));
        const at = await bookTerm(ctx, 1200);
        const dAt = Math.ceil(0.05 * termDays(at.Term));

        const a = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: at.Term.ID, AddedDays: dAt });
        Assert(a.Saved, `recording failed: ${a.Message}`);
        AssertEqual(a.Entity.Status, "Pending", `${dAt} days reaches 5% of the order`);
        const share = Math.round((Number(a.Entity.ComputedValue) / 1200) * 1e4) / 1e4;
        AssertEqual(Number(a.Entity.CumulativeShare), share, "the share it was judged on is recorded");

        const under = await bookTerm(ctx, 1200);
        const u = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: under.Term.ID, AddedDays: dAt - 1 });
        Assert(u.Saved, `recording failed: ${u.Message}`);
        AssertEqual(u.Entity.Status, "Approved", `${dAt - 1} days is under 5% of the order`);
        AssertEqual(Number(u.Entity.OrderNetTotal), 1200, "measured against the order's net total");
      }),
  },
  {
    Id: "concessions.CS13",
    Name: "CS13: the same concession value escalates on a small order and passes on a large one",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxValue: 1000, maxShare: 0.05 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const small = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 5 }] });
        Assert(await small.Order.Save(), `the small draft did not save: ${small.Order.LatestResult?.CompleteMessage}`);
        const large = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 100 }] });
        Assert(await large.Order.Save(), `the large draft did not save: ${large.Order.LatestResult?.CompleteMessage}`);

        // Three free seats at 100: 300, inside the 1000 value limit either way.
        const s = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: small.Lines[0].ID, AddedQuantity: 3 });
        Assert(s.Saved, `recording failed: ${s.Message}`);
        AssertEqual(s.Entity.Status, "Pending", "300 is 60% of a 500 order");
        AssertEqual(Number(s.Entity.CumulativeShare), 0.6, "300 of 500");

        const l = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: large.Lines[0].ID, AddedQuantity: 3 });
        Assert(l.Saved, `recording failed: ${l.Message}`);
        AssertEqual(l.Entity.Status, "Approved", "300 is 3% of a 10000 order");
        AssertEqual(Number(l.Entity.CumulativeShare), 0.03, "300 of 10000");
      }),
  },
  {
    Id: "concessions.CS14",
    Name: "CS14: Price and Scope concessions are held to the share-of-order limit",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await CreateProductPrice(ctx, f.Products.WidgetB, 100);
        await grantAuthority(ctx, { maxPct: 1, maxValue: 1000, maxShare: 0.05 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        // Price: 95 against 100 on two units is 10, which is 5% of the order at its catalog price of 200
        // (golive #494: measured against 190, after the discount, it read as 5.3%). At the 5% limit.
        const priced = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 95 }],
        });
        Assert(await priced.Order.Save(), `the draft did not save: ${priced.Order.LatestResult?.CompleteMessage}`);
        const p = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: priced.Lines[0].ID });
        Assert(p.Saved, `recording failed: ${p.Message}`);
        AssertEqual(p.Entity.Status, "Pending", "5% off is 5% of the order at its catalog prices, at the limit");
        AssertEqual(Number(p.Entity.CumulativeShare), 0.05, "10 of the order's 200 at catalog prices");

        // Scope: one free unit worth 100 beside 100 paid units is 1% of a 10000 order.
        const scoped = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 100 },
            { ProductID: f.Products.WidgetB, Quantity: 1 },
          ],
        });
        Assert(await scoped.Order.Save(), `the draft did not save: ${scoped.Order.LatestResult?.CompleteMessage}`);
        // A new line's price of 0 reads as blank and takes the engine price, so it is typed afterwards on
        // the saved line, the way a rep takes the charge off a line already on the order.
        const saved = scoped.Lines.find((l) => l.ProductID === f.Products.WidgetB);
        Assert(saved?.ID != null, "the free line was not saved");
        const free = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, ctx.User);
        Assert(await free.Load(saved.ID), "the free line did not load");
        free.UnitPrice = 0;
        free.PriceOverridden = true;
        free.PriceOverrideReason = "added at no charge";
        Assert(await free.Save(), `pricing the line at 0 did not save: ${free.LatestResult?.CompleteMessage}`);
        const sc = await recordConcession(ctx, { DeliveryForm: "Scope", OrderLineID: free.ID });
        Assert(sc.Saved, `recording failed: ${sc.Message}`);
        AssertEqual(sc.Entity.Status, "Approved", "a free product worth 1% of the order is within authority");
        AssertEqual(Number(sc.Entity.OrderNetTotal), 10000, "the free line adds nothing to the net total");
      }),
  },
  {
    Id: "concessions.CS15",
    Name: "CS15: the share counts every concession on the order, so splitting one does not get under it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxValue: 1000, maxShare: 0.05 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, { CompanyID: f.CoA.ID, Lines: [{ ProductID: f.Products.WidgetA, Quantity: 100 }] });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const first = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: built.Lines[0].ID, AddedQuantity: 3 });
        AssertEqual(first.Entity.Status, "Approved", `3% of the order is within authority: ${first.Message}`);
        const second = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: built.Lines[0].ID, AddedQuantity: 3 });
        Assert(second.Saved, `recording failed: ${second.Message}`);
        AssertEqual(second.Entity.Status, "Pending", "another 3% brings the order to 6%");
        AssertEqual(Number(second.Entity.CumulativeShare), 0.06, "both concessions are counted");
      }),
  },
  {
    Id: "concessions.CS16",
    Name: "CS16: a draft that shrinks after an approval on authority holds the confirm until it is recorded again",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await CreateProductPrice(ctx, f.Products.WidgetB, 100);
        await grantAuthority(ctx, { maxValue: 1000, maxShare: 0.05 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 5 },
            { ProductID: f.Products.WidgetB, Quantity: 95 },
          ],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
        const seatsLine = built.Lines.find((l) => l.ProductID === f.Products.WidgetA);
        Assert(seatsLine?.ID != null, "the seats line was not saved");

        const c = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: seatsLine.ID, AddedQuantity: 3 });
        AssertEqual(c.Entity.Status, "Approved", `300 is 3% of a 10000 order: ${c.Message}`);

        // The large line goes; the same 300 is now 60% of a 500 order.
        const big = built.Order.Lines.Items.find((l) => l.ProductID === f.Products.WidgetB);
        Assert(big != null, "the large line is not on the order");
        built.Order.Lines.Remove(big);
        Assert(await built.Order.Save(), `removing the line must save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "the approval on authority no longer covers the order");
        Assert(/60\.0% of its catalog total.*Withdraw them and record them again/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should explain the share, got: ${built.Order.LatestResult?.CompleteMessage}`);

        Assert(await c.Entity.Delete(), `withdrawing an approval on authority from a draft failed: ${c.Entity.LatestResult?.CompleteMessage}`);
        const again = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: seatsLine.ID, AddedQuantity: 3 });
        Assert(again.Saved, `recording again failed: ${again.Message}`);
        AssertEqual(again.Entity.Status, "Pending", "measured against the order as it is now, it needs approval");
      }),
  },
  {
    Id: "concessions.CS17",
    Name: "CS17: each Pending concession raises its own approval task, assigned to the role holders' person records",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Built, RoleID } = await orderNeedingApproval(ctx);
        const first = await pendingSeats(ctx, Built.Lines[0].ID, 3);
        const second = await pendingSeats(ctx, Built.Lines[0].ID, 2);

        const [firstTasks, secondTasks] = [await approvalTasksOf(ctx, first.ID), await approvalTasksOf(ctx, second.ID)];
        AssertEqual(firstTasks.length, 1, "the first concession has one task");
        AssertEqual(secondTasks.length, 1, "the second concession has its own task");
        const [one, two] = [firstTasks[0], secondTasks[0]];
        Assert(!sameID(one.Task.ID, two.Task.ID), "the two concessions do not share a task");
        for (const t of [one, two]) {
          AssertEqual(t.Task.TypeCode, "ORDERS_CONCESSION_APPROVAL", "the task is the concession approval type");
          AssertEqual(t.Task.Status, "Open", "the task is waiting on a decision");
          AssertEqual(t.Links.length, 2, "a task links the order and its one concession");
          Assert(t.IsLinked(Built.Order.ID), "the task links the order");
        }
        AssertEqual(one.Task.Name, `${Built.Order.OrderNumber}: 3 added seats, 300.00`, "the title names the order, the concession and its amount");
        AssertEqual(two.Task.Name, `${Built.Order.OrderNumber}: 2 added seats, 200.00`, "each title names its own concession");
        Assert(!one.IsLinked(second.ID) && !two.IsLinked(first.ID), "neither task links the other's concession");
        Assert(sameID(await orderApprovalTaskID(ctx, Built.Order.ID), two.Task.ID), "the order points at its most recent task");

        const people = await TxQuery<{ ID: string }>(ctx,
          `SELECT p.ID FROM __mj.UserRole ur
             JOIN __mj.[User] u ON u.ID = ur.UserID AND u.IsActive = 1
             JOIN __mj_BizAppsCommon.Person p ON p.LinkedUserID = ur.UserID AND p.Status = 'Active'
            WHERE ur.RoleID = '${RoleID}' AND ur.UserID <> '${ctx.User.ID}'`);
        Assert(one.Assignees.length > 0, "the task is assigned");
        Assert(one.Assignees.every((a) => a.AssigneeEntity === PERSON_ENTITY), "each assignee is a person record");
        Assert(one.Assignees.every((a) => people.some((p) => sameID(p.ID, a.AssigneeRecordID))),
          "each assignee is the person record of a holder of the rule's role");
      }),
  },
  {
    Id: "concessions.CS18",
    Name: "CS18: an approval recorded on a task decides only that task's concession, as its decider",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Built, RuleID } = await orderNeedingApproval(ctx);
        const first = await pendingSeats(ctx, Built.Lines[0].ID, 3);
        const second = await pendingSeats(ctx, Built.Lines[0].ID, 2);

        await letTheUserDecide(ctx, RuleID);
        const [firstTask] = await approvalTasksOf(ctx, first.ID);
        await decideTask(ctx, firstTask.Task.ID, "Approved", "approved on the task");
        await waitFor("the first concession's approval", async () => (await concessionStatus(ctx, first.ID)) === "Approved");

        const row = await TxOne<{ DecidedByUserID: string; DecisionNotes: string | null }>(ctx,
          `SELECT DecidedByUserID, DecisionNotes FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${first.ID}'`);
        Assert(sameID(row.DecidedByUserID, String(ctx.User.ID)), "the user who decided the task decided the concession");
        AssertEqual(row.DecisionNotes, "approved on the task", "with the task decision's note");
        AssertEqual(await concessionStatus(ctx, second.ID), "Pending", "the other concession is not decided by that task");

        const [secondTask] = await approvalTasksOf(ctx, second.ID);
        Assert(sameID(await orderApprovalTaskID(ctx, Built.Order.ID), secondTask.Task.ID), "the order points at its open task");
        Built.Order.Status = "Confirmed";
        Assert(!(await Built.Order.Save()), "with a concession still Pending, the order must not confirm");
      }),
  },
  {
    Id: "concessions.CS19",
    Name: "CS19: a decision the concession refuses puts it back in front of its approvers on a fresh task",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Built } = await orderNeedingApproval(ctx);
        const c = await pendingSeats(ctx, Built.Lines[0].ID, 3);
        const [refused] = await approvalTasksOf(ctx, c.ID);

        // This user does not hold the rule's role, so the concession refuses the approval.
        await decideTask(ctx, refused.Task.ID, "Approved", "approved without the role");
        await waitFor("a fresh task for the concession", async () => (await approvalTasksOf(ctx, c.ID)).length === 2);

        AssertEqual(await concessionStatus(ctx, c.ID), "Pending", "the concession is still waiting");
        const [fresh] = await approvalTasksOf(ctx, c.ID);
        Assert(!sameID(fresh.Task.ID, refused.Task.ID), "the fresh task is a new task");
        AssertEqual(fresh.Task.Status, "Open", "the fresh task is waiting on a decision");
        AssertEqual(fresh.Task.Name, refused.Task.Name, "under the same title");
        Assert(fresh.Assignees.length > 0, "assigned to the role's holders");
        Assert(sameID(await orderApprovalTaskID(ctx, Built.Order.ID), fresh.Task.ID), "the order points at the fresh task");

        const notes = await TxQuery<{ Description: string }>(ctx,
          `SELECT Description FROM __mj_BizAppsTasks.TaskActivity WHERE TaskID = '${refused.Task.ID}'`);
        Assert(notes.some((n) => n.Description.includes("Only its assigned approvers can")),
          "the refused task records why the decision was not applied");
      }),
  },
  {
    Id: "concessions.CS20",
    Name: "CS20: withdrawing a concession cancels its task; deciding one on its record completes its task",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Built, RuleID } = await orderNeedingApproval(ctx);
        const withdrawn = await pendingSeats(ctx, Built.Lines[0].ID, 3);
        const [withdrawnTask] = await approvalTasksOf(ctx, withdrawn.ID);
        const decided = await pendingSeats(ctx, Built.Lines[0].ID, 2);
        const [decidedTask] = await approvalTasksOf(ctx, decided.ID);

        Assert(await withdrawn.Delete(), `withdrawing failed: ${withdrawn.LatestResult?.CompleteMessage}`);
        const cancelled = await TxOne<{ Status: string }>(ctx,
          `SELECT Status FROM __mj_BizAppsTasks.Task WHERE ID = '${withdrawnTask.Task.ID}'`);
        AssertEqual(cancelled.Status, "Cancelled", "the withdrawn concession's task is cancelled");
        AssertEqual((await approvalTasksOf(ctx, withdrawn.ID)).length, 0, "and no longer links the withdrawn concession");
        AssertEqual((await approvalTasksOf(ctx, decided.ID))[0].Task.Status, "Open", "the other concession's task stays open");

        await letTheUserDecide(ctx, RuleID);
        decided.Status = "Approved";
        Assert(await decided.Save(), `a role holder's approval failed: ${decided.LatestResult?.CompleteMessage}`);
        const completed = await TxOne<{ Status: string }>(ctx,
          `SELECT Status FROM __mj_BizAppsTasks.Task WHERE ID = '${decidedTask.Task.ID}'`);
        AssertEqual(completed.Status, "Completed", "approved on its record, so its task is complete");
      }),
  },
  {
    Id: "concessions.CS21",
    Name: "CS21: a confirmed order's payment terms are not edited directly; its due date is",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const orderID = await bookOnNet30(ctx);
        const order = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
        Assert(await order.Load(orderID), "the order did not load");
        order.PaymentTermsTypeID = (await termsOf(ctx, "Net60")).ID;
        Assert(!(await order.Save()), "a direct change to a confirmed order's terms must be refused");
        Assert(/Orders\.AmendArrangement/.test(order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should point at the amendment, got: ${order.LatestResult?.CompleteMessage}`);

        const fresh = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
        Assert(await fresh.Load(orderID), "the order did not reload");
        fresh.DueDate = new Date("2026-08-14T00:00:00Z");
        Assert(await fresh.Save(), `a due-date correction needs no approval: ${fresh.LatestResult?.CompleteMessage}`);
        AssertEqual((await storedTerms(ctx, orderID)).DueDate, "2026-08-14", "the corrected date is stored");
      }),
  },
  {
    Id: "concessions.CS22",
    Name: "CS22: the database refuses a direct change to a confirmed order's payment terms (51018)",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // One guard per check: the trigger's refusal dooms the enclosing transaction.
        const orderID = await bookOnNet30(ctx);
        const net60 = await termsOf(ctx, "Net60");
        const refusal = await refusedBy(ctx,
          `UPDATE ${ORDERS_SCHEMA}.OrderHeader SET PaymentTermsTypeID = '${net60.ID}' WHERE ID = '${orderID}'`);
        Assert(/approved Terms concession/.test(refusal), `refused by 51018: ${refusal}`);
      }),
  },
  {
    Id: "concessions.CS23",
    Name: "CS23: a Terms concession waits for someone other than the requester",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const orderID = await bookOnNet30(ctx);
        await grantAuthority(ctx, { maxPct: 1, maxValue: 1_000_000, maxDays: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleSharedWithAnother(ctx));

        const entity = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY, ctx.User);
        entity.NewRecord();
        entity.DeliveryForm = "Terms";
        entity.OrderHeaderID = orderID;
        entity.NewPaymentTermsTypeID = (await termsOf(ctx, "Net60")).ID;
        entity.ReasonCategory = "Retention";
        entity.Reason = "keep the account";
        Assert(await entity.Save(), `recording failed: ${entity.LatestResult?.CompleteMessage}`);
        AssertEqual(entity.Status, "Pending", "within every limit, and holding the role, the requester still waits");
        AssertEqual(Number(entity.AddedDays), 30, "its value is the change in days to payment");
        AssertEqual(Number(entity.ComputedValue), 0, "with no currency value");

        const [task] = await approvalTasksOf(ctx, entity.ID);
        Assert(task != null, "the concession raised its approval task");
        Assert(task.Assignees.length > 0, "the task is assigned to someone");
        const requesterPersons = await TxQuery<{ ID: string }>(ctx,
          `SELECT ID FROM __mj_BizAppsCommon.Person WHERE LinkedUserID = '${ctx.User.ID}'`);
        Assert(!task.Assignees.some((a) => requesterPersons.some((p) => sameID(p.ID, a.AssigneeRecordID))),
          "but not to the requester");

        entity.Status = "Approved";
        Assert(!(await entity.Save()), "the requester must not approve their own change of terms");
        Assert(/person who asked for it/.test(entity.LatestResult?.CompleteMessage ?? ""),
          `the refusal should say why, got: ${entity.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS24",
    Name: "CS24: approving a Terms concession changes the terms and due date, once",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Not about accounting's acknowledgment: an earlier check's role would make its approval raise one, and the stand-in requester may be that role's only holder.
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        const orderID = await bookOnNet30(ctx);
        const net30 = await termsOf(ctx, "Net30");
        const net60 = await termsOf(ctx, "Net60");
        const ruleID = await addRule(ctx, "ConcessionLimit", await roleTheUserHolds(ctx));

        // Recorded by someone else, as the harness runs as one user: this user is the approver.
        const requester = await anotherUser(ctx);
        const row = await TxOne<{ ID: string }>(ctx,
          `DECLARE @id TABLE (ID UNIQUEIDENTIFIER);
           INSERT INTO ${ORDERS_SCHEMA}.OrderConcession
             (OrderHeaderID, DeliveryForm, ReasonCategory, Reason, AddedDays, ComputedValue, Status,
              RequestedByUserID, SalesRuleID, PriorPaymentTermsTypeID, NewPaymentTermsTypeID)
           OUTPUT inserted.ID INTO @id
           VALUES ('${orderID}', 'Terms', 'Retention', 'keep the account', ${net60.NetDays - net30.NetDays}, 0, 'Pending',
                   '${requester}', '${ruleID}', '${net30.ID}', '${net60.ID}');
           SELECT ID FROM @id;`);

        const entity = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY, ctx.User);
        Assert(await entity.Load(row.ID), "the concession did not load");
        entity.Status = "Approved";
        entity.DecisionNotes = "cash-flow relief approved";
        Assert(await entity.Save(), `the approval failed: ${entity.LatestResult?.CompleteMessage}`);

        const stored = await storedTerms(ctx, orderID);
        AssertEqual(String(stored.PaymentTermsTypeID).toLowerCase(), net60.ID.toLowerCase(), "the order is on the new terms");
        AssertEqual(stored.DueDate, "2026-08-30", "due on the order date plus the new terms' days");

        const refusal = await refusedBy(ctx,
          `UPDATE ${ORDERS_SCHEMA}.OrderHeader SET PaymentTermsTypeID = '${net30.ID}' WHERE ID = '${orderID}'`);
        Assert(/approved Terms concession/.test(refusal), `an applied approval does not admit another change: ${refusal}`);
      }),
  },
  {
    Id: "concessions.CS25",
    Name: "CS25: Orders.AmendArrangement previews a change of terms, then records it Pending",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const orderID = await bookOnNet30(ctx);
        const net60 = await termsOf(ctx, "Net60");
        await addRule(ctx, "ConcessionLimit", await roleSharedWithAnother(ctx));
        const input = { OrderHeaderID: orderID, NewPaymentTermsTypeID: net60.ID, ReasonCategory: "Other", Reason: "customer request" };

        const preview = await amendTerms(ctx, { ...input, Preview: true });
        Assert(preview.Success, `the preview failed: ${preview.Message}`);
        AssertEqual(preview.DaysChange, 30, "thirty days later");
        AssertEqual(preview.NewDueDate, "2026-08-30", "and the due date it would move to");
        const none = await TxQuery<{ ID: string }>(ctx,
          `SELECT ID FROM ${ORDERS_SCHEMA}.OrderConcession WHERE OrderHeaderID = '${orderID}'`);
        AssertEqual(none.length, 0, "a preview writes nothing");

        const recorded = await amendTerms(ctx, input);
        Assert(recorded.Success, `recording failed: ${recorded.Message}`);
        AssertEqual(recorded.Status, "Pending", "it waits for approval");
        const stored = await storedTerms(ctx, orderID);
        AssertEqual(String(stored.PaymentTermsTypeID).toLowerCase(), (await termsOf(ctx, "Net30")).ID.toLowerCase(),
          "and the order keeps its terms until then");

        const second = await amendTerms(ctx, input);
        Assert(!second.Success && /awaiting approval/.test(second.Message ?? ""), `a second change must wait: ${second.Message}`);
      }),
  },
  {
    Id: "concessions.CS26",
    Name: "CS26: a DiscountPct holds the confirm until a Price concession covers it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, DiscountPct: 0.1 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a line discounted with no concession must hold the confirm");
        Assert(/line 1 is discounted 10%, a concession worth 20\.00/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should name the discount, got: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(Number(c.Entity.ComputedValue), 20, "100 × 2 × 10%");
        AssertEqual(c.Entity.Status, "Approved", "10% is inside a 25% cap and a 1000 limit");

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the concession approved, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS27",
    Name: "CS27: with no SalesAuthority a discount's concession is Pending and the confirm stays held",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, DiscountPct: 0.1 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Pending", "no authority covers any discount");

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a Pending concession must hold the confirm");
      }),
  },
  {
    Id: "concessions.CS28",
    Name: "CS28: a product that requires sale approval holds the confirm until another approver decides it",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Not about accounting's acknowledgment: an earlier check's role would make the approval raise one, and the stand-in requester may be that role's only holder.
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        const f = Fx();
        // Wide authority: within it, any other concession on this order would be Approved on save.
        await grantAuthority(ctx, { maxPct: 1, maxValue: 1_000_000, maxShare: 1 });
        await addRule(ctx, "ConcessionLimit", await roleSharedWithAnother(ctx));
        await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.Product SET RequiresSaleApproval = 1 WHERE ID = '${f.Products.WidgetA}'`);

        // No ProductPrice: nothing resolves an engine price, so no price concession exists to hold the line.
        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 500 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a line whose product requires sale approval must hold the confirm");
        Assert(/line 1 is for a product that always needs approval/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should name the line, got: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID, Reason: "custom scope" });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Pending", "the requester's authority never approves it");
        AssertEqual(Number(c.Entity.ComputedValue), 500, "valued at the line's net amount when nothing is given away against an engine price");

        const own = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY, ctx.User);
        Assert(await own.Load(c.Entity.ID), "the concession did not load");
        own.Status = "Approved";
        Assert(!(await own.Save()), "the requester must not decide their own");
        Assert(/cannot be decided by the person who asked for it/.test(own.LatestResult?.CompleteMessage ?? ""),
          `expected the self-decision refusal, got: ${own.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a Pending concession must hold the confirm");

        // Stand another user in as the requester, as the harness runs as one user: this user is the approver.
        await TxQuery(ctx,
          `UPDATE ${ORDERS_SCHEMA}.OrderConcession SET RequestedByUserID = '${await anotherUser(ctx)}' WHERE ID = '${c.Entity.ID}'`);
        const decided = await new Metadata().GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY, ctx.User);
        Assert(await decided.Load(c.Entity.ID), "the concession did not reload");
        decided.Status = "Approved";
        Assert(await decided.Save(), `another holder's approval failed: ${decided.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the sale approved, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS29",
    Name: "CS29: an approved Price concession raises accounting's acknowledgment task; withdrawing it cancels the task",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const acknowledger = await AcknowledgeAmendmentsWith(ctx);
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, DiscountPct: 0.1 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Approved", "inside the requester's authority");

        const tasks = await acknowledgmentTasksOf(ctx, c.Entity.ID);
        AssertEqual(tasks.length, 1, "one acknowledgment task for the approval");
        AssertEqual(tasks[0].Status, "Open", "open until accounting confirms it");
        const assignees = await TxQuery<{ AssigneeRecordID: string }>(ctx,
          `SELECT AssigneeRecordID FROM __mj_BizAppsTasks.TaskAssignment WHERE TaskID = '${tasks[0].ID}'`);
        Assert(assignees.some((a) => sameID(a.AssigneeRecordID, acknowledger.HolderID)), "assigned to the role's other holder");
        Assert(!assignees.some((a) => sameID(a.AssigneeRecordID, ctx.User.ID)), "never to the requester");
        const orderLink = await TxQuery<{ RecordID: string }>(ctx,
          `SELECT RecordID FROM __mj_BizAppsTasks.TaskLink WHERE TaskID = '${tasks[0].ID}' AND RecordID = '${built.Order.ID}'`);
        AssertEqual(orderLink.length, 1, "linked to the order as well as the concession");

        Assert(await c.Entity.Delete(), `withdrawing failed: ${c.Entity.LatestResult?.CompleteMessage}`);
        const after = await TxOne<{ Status: string }>(ctx,
          `SELECT Status FROM __mj_BizAppsTasks.Task WHERE ID = '${tasks[0].ID}'`);
        AssertEqual(after.Status, "Cancelled", "withdrawing the concession cancels its acknowledgment");
      }),
  },
  {
    Id: "concessions.CS30",
    Name: "CS30: an Approved concession takes a signed-amendment reference after its decision; a Pending one does not",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));
        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 2, DiscountPct: 0.1 },
            { ProductID: f.Products.WidgetA, Quantity: 1, DiscountPct: 0.5 },
          ],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const approved = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        AssertEqual(approved.Entity.Status, "Approved", `inside authority: ${approved.Message}`);
        approved.Entity.SignedAmendmentReference = "AMD-0001";
        Assert(await approved.Entity.Save(), `the reference should save: ${approved.Entity.LatestResult?.CompleteMessage}`);
        const stored = await TxOne<{ SignedAmendmentReference: string | null }>(ctx,
          `SELECT SignedAmendmentReference FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${approved.Entity.ID}'`);
        AssertEqual(stored.SignedAmendmentReference, "AMD-0001", "stored on the concession");

        const pending = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[1].ID });
        AssertEqual(pending.Entity.Status, "Pending", `50% is outside a 25% cap: ${pending.Message}`);
        pending.Entity.SignedAmendmentReference = "AMD-0002";
        Assert(!(await pending.Entity.Save()), "a Pending concession must refuse a signed-amendment reference");
        Assert(/only against an Approved concession/.test(pending.Entity.LatestResult?.CompleteMessage ?? ""),
          `expected the Approved-only refusal, got: ${pending.Entity.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS31",
    Name: "CS31: a referral program approves in-program time on the renewed term, and refuses the current term",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));
        const programID = await referralProgram(ctx, 30);

        const first = await bookTerm(ctx, 1200);
        const onCurrent = await recordConcession(ctx, {
          DeliveryForm: "Duration", SubscriptionTermID: first.Term.ID, AddedDays: 30,
          ReasonCategory: "Referral", Reason: "referred a peer", ReferralProgramID: programID,
        });
        Assert(!onCurrent.Saved, "a referral's time must not extend the current term");
        Assert(/adds its time to the next term, on the renewal order/.test(onCurrent.Message),
          `expected the renewal-only refusal, got: ${onCurrent.Message}`);

        const renewed = await renewTerm(ctx, first.Term.ID);

        const inProgram = await recordConcession(ctx, {
          DeliveryForm: "Duration", SubscriptionTermID: renewed.ID, AddedDays: 30,
          ReasonCategory: "Referral", Reason: "referred a peer", ReferralProgramID: programID,
        });
        Assert(inProgram.Saved, `recording failed: ${inProgram.Message}`);
        AssertEqual(inProgram.Entity.Status, "Approved", "within the program's days, the program approves it");
        Assert(inProgram.Entity.AuthorizedBySalesAuthorityID == null && inProgram.Entity.SalesRuleID == null,
          "approved by the program, not by an authority or a rule");

        const over = await recordConcession(ctx, {
          DeliveryForm: "Duration", SubscriptionTermID: renewed.ID, AddedDays: 45,
          ReasonCategory: "Referral", Reason: "referred two peers", ReferralProgramID: programID,
        });
        Assert(over.Saved, `recording failed: ${over.Message}`);
        AssertEqual(over.Entity.Status, "Pending", "more than the program grants is routed for approval");

        // From the second year on, the term a customer is in was bought by last year's renewal.
        await startTermToday(ctx, renewed.ID, first.Term.StartDate);
        const started = await recordConcession(ctx, {
          DeliveryForm: "Duration", SubscriptionTermID: renewed.ID, AddedDays: 30,
          ReasonCategory: "Referral", Reason: "referred a peer", ReferralProgramID: programID,
        });
        Assert(!started.Saved, "a referral's time must not extend a renewed term the customer is already in");
        Assert(/a renewed term that has not started/.test(started.Message),
          `expected the started-term refusal, got: ${started.Message}`);
      }),
  },
  {
    Id: "concessions.CS32",
    Name: "CS32: below a higher tier's threshold the lower tier decides; at or above it only the higher tier's role can",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Not about accounting's acknowledgment: an earlier check's role would make its approval raise one, and the stand-in requester may be that role's only holder.
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        await grantAuthority(ctx, { maxValue: 50 });
        // This user holds the lower tier's role, not the higher tier's.
        const lowerID = await addTier(ctx, { roleID: await roleTheUserHolds(ctx), tier: 0 });
        const higherID = await addTier(ctx, { roleID: await roleTheUserLacks(ctx), tier: 1, minValue: 150 });
        const lineID = await draftOfFiveWidgets(ctx);

        const below = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: lineID, AddedQuantity: 1 });
        Assert(below.Saved, `the concession below the threshold did not save: ${below.Message}`);
        Assert(sameID(below.Entity.SalesRuleID, lowerID), "a 100 concession goes to the lower tier");
        AssertEqual(below.Entity.Status, "Approved", "which this user, holding its role, decides");

        const above = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: lineID, AddedQuantity: 2 });
        Assert(above.Saved, `the concession above the threshold did not save: ${above.Message}`);
        Assert(sameID(above.Entity.SalesRuleID, higherID), "a 200 concession goes to the higher tier");
        AssertEqual(above.Entity.Status, "Pending", "and waits for its role");

        above.Entity.Status = "Approved";
        Assert(!(await above.Entity.Save()), "a holder of the lower tier's role must not decide a higher tier's concession");
        Assert(/Only its assigned approvers can/.test(above.Entity.LatestResult?.CompleteMessage ?? ""),
          `the refusal should say why, got: ${above.Entity.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS33",
    Name: "CS33: a tier that requires sign-off holds a concession within authority Pending, for someone other than the requester",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Not about accounting's acknowledgment: an earlier check's role would make its approval raise one, and the stand-in requester may be that role's only holder.
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        const authorityID = await grantAuthority(ctx, { maxValue: 5000 });
        // This user holds the role, and so does someone else.
        const ruleID = await addTier(ctx, { roleID: await roleSharedWithAnother(ctx), requiresDecision: true });
        const lineID = await draftOfFiveWidgets(ctx);

        const c = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: lineID, AddedQuantity: 1 });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.Status, "Pending", "within authority, the sign-off tier still decides it");
        Assert(sameID(c.Entity.SalesRuleID, ruleID), "stamped with the tier that decides it");
        Assert(sameID(c.Entity.AuthorizedBySalesAuthorityID, authorityID), "and with the authority that covered it");
        Assert((await approvalTasksOf(ctx, c.Entity.ID)).length === 1, "it raised its approval task");

        c.Entity.Status = "Approved";
        Assert(!(await c.Entity.Save()), "the requester must not sign off their own concession, even holding the role");
        Assert(/someone other than the person who asked for it|approve or decline a concession you requested/i.test(c.Entity.LatestResult?.CompleteMessage ?? ""),
          `the refusal should say why, got: ${c.Entity.LatestResult?.CompleteMessage}`);

        // With the option off, the same rule leaves a concession within authority to the requester's authority.
        const rule = await new Metadata().GetEntityObject<mjBizAppsOrdersSalesRuleEntity>(SALES_RULE_ENTITY, ctx.User);
        Assert(await rule.Load(ruleID), "rule did not load");
        rule.RequiresDecisionWithinAuthority = false;
        Assert(await rule.Save(), `rule update failed: ${rule.LatestResult?.CompleteMessage}`);
        const onAuthority = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: lineID, AddedQuantity: 1 });
        Assert(onAuthority.Saved, `recording failed: ${onAuthority.Message}`);
        AssertEqual(onAuthority.Entity.Status, "Approved", "without sign-off it is Approved on the requester's authority");
        AssertEqual(onAuthority.Entity.SalesRuleID ?? null, null, "and no tier decided it");
      }),
  },
  {
    Id: "concessions.CS34",
    Name: "CS34: Orders.AmendArrangement takes a referral program: preview, in-program applied, more days Pending",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));
        const programID = await referralProgram(ctx, 30);
        const first = await bookTerm(ctx, 1200);
        const amend = (input: Record<string, unknown>) => amendTerms(ctx, input) as Promise<AmendTermOutput>;
        const referral = { ReasonCategory: "Referral", Reason: "referred a peer", ReferralProgramID: programID };

        const onCurrent = await amend({ ...referral, SubscriptionTermID: first.Term.ID, NewEndDate: daysAfter(first.Term.EndDate, 30) });
        Assert(!onCurrent.Success && /adds its time to the next term, on the renewal order/.test(onCurrent.Message ?? ""),
          `a referral's time must not extend the current term: ${onCurrent.Message}`);

        const renewed = await renewTerm(ctx, first.Term.ID);
        const wrongReason = await amend({
          ...referral, ReasonCategory: "Retention", SubscriptionTermID: renewed.ID, NewEndDate: daysAfter(renewed.EndDate, 30),
        });
        Assert(!wrongReason.Success && /reason category 'Referral'/.test(wrongReason.Message ?? ""),
          `a program needs the Referral reason category: ${wrongReason.Message}`);

        const inProgramEnd = daysAfter(renewed.EndDate, 30);
        const preview = await amend({ ...referral, SubscriptionTermID: renewed.ID, NewEndDate: inProgramEnd, Preview: true });
        Assert(preview.Success, `the preview failed: ${preview.Message}`);
        AssertEqual(preview.ApprovedByReferralProgram, true, "the preview says the program approves 30 days");
        AssertEqual(preview.ReferralProgram, "Refer a peer", "and names the program");
        const none = await TxQuery<{ ID: string }>(ctx,
          `SELECT ID FROM ${ORDERS_SCHEMA}.OrderConcession WHERE SubscriptionTermID = '${renewed.ID}'`);
        AssertEqual(none.length, 0, "a preview writes nothing");

        const applied = await amend({ ...referral, SubscriptionTermID: renewed.ID, NewEndDate: inProgramEnd });
        Assert(applied.Success, `recording failed: ${applied.Message}`);
        AssertEqual(applied.Status, "Approved", "within the program's days, the program approves it");
        const stored = await TxOne<{ ReferralProgramID: string | null; AuthorizedBySalesAuthorityID: string | null; SalesRuleID: string | null }>(ctx,
          `SELECT ReferralProgramID, AuthorizedBySalesAuthorityID, SalesRuleID FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${applied.OrderConcessionID}'`);
        Assert(sameID(stored.ReferralProgramID, programID), "the concession names the program");
        Assert(stored.AuthorizedBySalesAuthorityID == null && stored.SalesRuleID == null, "approved by the program, not by an authority or a rule");
        const extended = await TxOne<{ EndDate: Date | string }>(ctx,
          `SELECT EndDate FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE ID = '${renewed.ID}'`);
        AssertEqual(daysAfter(extended.EndDate, 0), inProgramEnd, "the extension applies in the call");

        const overEnd = daysAfter(extended.EndDate, 45);
        const overPreview = await amend({ ...referral, SubscriptionTermID: renewed.ID, NewEndDate: overEnd, Preview: true });
        Assert(overPreview.Success, `the preview failed: ${overPreview.Message}`);
        AssertEqual(overPreview.ApprovedByReferralProgram, false, "the preview says 45 days is more than the program grants");
        const over = await amend({ ...referral, SubscriptionTermID: renewed.ID, NewEndDate: overEnd });
        Assert(over.Success, `recording failed: ${over.Message}`);
        AssertEqual(over.Status, "Pending", "more than the program grants is routed for approval");

        // From the second year on, the term a customer is in was bought by last year's renewal.
        await startTermToday(ctx, renewed.ID, first.Term.StartDate);
        const started = await amend({ ...referral, SubscriptionTermID: renewed.ID, NewEndDate: daysAfter(overEnd, 30), Preview: true });
        Assert(!started.Success && /a renewed term that has not started/.test(started.Message ?? ""),
          `a referral's time must not extend a renewed term the customer is already in: ${started.Message}`);
      }),
  },
  {
    Id: "concessions.CS35",
    Name: "CS35: an approved Seats concession adds its seats to the term, booked or not yet booked",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        await AcknowledgeAmendmentsWith(ctx);
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));
        await grantAuthority(ctx, { maxValue: 100000 });
        const seatsOf = async (lineID: string) =>
          Number((await TxOne<{ Quantity: number }>(ctx,
            `SELECT Quantity FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE OrderLineID = '${lineID}'`)).Quantity);

        // Booked: the term already exists, and the approval raises it.
        const booked = await bookTerm(ctx, 1200);
        const bookedLine = await TxOne<{ OrderLineID: string }>(ctx,
          `SELECT OrderLineID FROM ${ORDERS_SCHEMA}.SubscriptionTerm WHERE ID = '${booked.Term.ID}'`);
        AssertEqual(await seatsOf(bookedLine.OrderLineID), 1, "the term starts with the seat bought");
        const onBooked = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: bookedLine.OrderLineID, AddedQuantity: 2 });
        Assert(onBooked.Saved, `recording failed: ${onBooked.Message}`);
        AssertEqual(onBooked.Entity.Status, "Approved", "within authority it is Approved on save");
        AssertEqual(await seatsOf(bookedLine.OrderLineID), 3, "the term counts the added seats");

        // Draft: no term yet; confirm counts the approved seats with the ones bought.
        const f = Fx();
        const draft = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 2, UnitPrice: 1200, SubscriptionAction: "ExtendExisting" }],
        });
        Assert(await draft.Order.Save(), `the draft did not save: ${draft.Order.LatestResult?.CompleteMessage}`);
        const onDraft = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: draft.Lines[0].ID, AddedQuantity: 1 });
        Assert(onDraft.Saved && onDraft.Entity.Status === "Approved", `recording failed: ${onDraft.Message}`);
        draft.Order.Status = "Confirmed";
        Assert(await draft.Order.Save(), `the confirm failed: ${draft.Order.LatestResult?.CompleteMessage}`);
        AssertEqual(await seatsOf(draft.Lines[0].ID), 3, "two bought and one conceded");
      }),
  },
  {
    Id: "concessions.CS36",
    Name: "CS36: a held 100% manual discount on a deferred line confirms once its Scope concession is approved, booking nothing",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        // Not about accounting's acknowledgment; see CS28.
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.DeferredA, 1200);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1_000_000, maxShare: 1 });
        const ruleID = await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderDate: new Date("2026-07-01T00:00:00Z"),
          Lines: [
            {
              ProductID: f.Products.DeferredA,
              Quantity: 1,
              UnitPrice: 1200,
              ServicePeriodStart: "2026-07-01",
              ServicePeriodEnd: "2027-06-30",
            },
          ],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        // Staged the way the order-lines editor stages it. 100% is above the 25% cap: it used to be
        // refused ("have an approver apply it"); now it saves held.
        const staged = await built.Order.Adjustments.Create();
        staged.OrderLineID = built.Lines[0].ID;
        staged.Amount = 1200;
        staged.Reason = "conference giveaway";
        Assert(await built.Order.Save(), `an over-cap discount must save held: ${built.Order.LatestResult?.CompleteMessage}`);

        const adj = await TxOne<{ Amount: number; AuthorizedBySalesAuthorityID: string | null; ApprovedByUserID: string | null }>(ctx,
          `SELECT TOP 1 Amount, AuthorizedBySalesAuthorityID, ApprovedByUserID
             FROM ${ORDERS_SCHEMA}.OrderAdjustment WHERE OrderHeaderID = '${built.Order.ID}'`);
        AssertEqual(Number(adj.Amount), 1200, "the discount is on the order");
        Assert(adj.AuthorizedBySalesAuthorityID == null && adj.ApprovedByUserID == null,
          "held: no authority covered it and no one has approved it");
        const net = await TxOne<{ LineTotalNet: number }>(ctx,
          `SELECT LineTotalNet FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${built.Lines[0].ID}'`);
        AssertEqual(Number(net.LineTotalNet), 0, "the line nets to zero");

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a held discount must hold the confirm");
        Assert(/manual discount of 1200\.00 that needs approval, a concession worth 1200\.00 with no approved Scope/
          .test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should name the held discount, got: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID, Reason: "conference giveaway" });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.DeliveryForm, "Scope", "a line charged nothing is given away: Scope");
        AssertEqual(Number(c.Entity.ComputedValue), 1200, "worth the list price times the quantity");
        AssertEqual(c.Entity.Status, "Pending", "100% is above the 25% cap");

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a Pending concession still holds the confirm");

        await letTheUserDecide(ctx, ruleID);
        c.Entity.Status = "Approved";
        Assert(await c.Entity.Save(), `the approval failed: ${c.Entity.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the concession approved, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);

        // A comped deferred line has no ledger impact: no booking, no zero-amount releases, and
        // nothing parked in Deferred Revenue.
        const entries = await TxQuery<{ ID: string }>(ctx,
          `SELECT je.ID FROM ${ACCT_SCHEMA}.vwJournalEntries je
            WHERE je.LinkedRecordID IN (SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${built.Order.ID}')
               OR je.LinkedRecordID IN (
                    SELECT st.ID FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
                    JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
                   WHERE ol.OrderHeaderID = '${built.Order.ID}')`);
        AssertEqual(entries.length, 0, "no journal entries for a line given away");
      }),
  },
  {
    Id: "concessions.CS37",
    Name: "CS37: a line kept at list price with a 100% discount is a Scope concession worth list times quantity",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1_000_000, maxShare: 1 });
        const ruleID = await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, UnitPrice: 100, DiscountPct: 1 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "a giveaway with no approved concession must hold the confirm");
        Assert(/line 1 is discounted 100%, a concession worth 200\.00 with no approved Scope concession/
          .test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should class the giveaway as Scope, got: ${built.Order.LatestResult?.CompleteMessage}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID, Reason: "sample units" });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        AssertEqual(c.Entity.DeliveryForm, "Scope", "nothing is charged, so the line is given away");
        AssertEqual(Number(c.Entity.ComputedValue), 200, "100 × 2");
        AssertEqual(c.Entity.Status, "Pending", "100% is above the 25% cap");

        await letTheUserDecide(ctx, ruleID);
        c.Entity.Status = "Approved";
        Assert(await c.Entity.Save(), `the approval failed: ${c.Entity.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the Scope concession approved, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
        const line = await TxOne<{ LineTotalNet: number }>(ctx,
          `SELECT LineTotalNet FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${built.Lines[0].ID}'`);
        AssertEqual(Number(line.LineTotalNet), 0, "the line is given away");
      }),
  },
  {
    Id: "concessions.CS38",
    Name: "CS38: Orders.ConfirmReadiness lists what confirm refuses on, writes nothing, and clears once covered",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await grantAuthority(ctx, { maxPct: 0.25, maxValue: 1000 });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 2, DiscountPct: 0.1 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        const before = await confirmReadiness(ctx, built.Order.ID);
        AssertEqual(before.length, 1, `one problem expected, got: ${JSON.stringify(before)}`);
        Assert(/^Line 1 is discounted 10%, a concession worth 20\.00 .*no approved Price concession recorded for it\.$/.test(before[0]),
          `the problem should be the gate's sentence, got: ${before[0]}`);
        AssertEqual((await TxOne<{ Status: string }>(ctx,
          `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${built.Order.ID}'`)).Status, "Draft",
          "asking did not confirm the order");

        // The refusal confirm gives carries the same clause.
        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "the discounted line must still hold the confirm");
        const refusal = built.Order.LatestResult?.CompleteMessage ?? "";
        const clause = before[0].charAt(0).toLowerCase() + before[0].slice(1, -1);
        Assert(refusal.includes(clause), `the refusal should carry "${clause}", got: ${refusal}`);

        const c = await recordConcession(ctx, { DeliveryForm: "Price", OrderLineID: built.Lines[0].ID });
        Assert(c.Saved && c.Entity.Status === "Approved", `recording failed: ${c.Message}`);
        AssertEqual((await confirmReadiness(ctx, built.Order.ID)).length, 0, "an approved concession clears the list");

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(), `with the list empty, confirm should pass: ${built.Order.LatestResult?.CompleteMessage}`);
        AssertEqual((await confirmReadiness(ctx, built.Order.ID)).length, 0, "a booked order lists nothing");
      }),
  },
  {
    Id: "concessions.CS39",
    Name: "CS39: a typed price on an order dated before the product's only price is in force confirms",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const today = Today();
        // Every price the product could resolve starts today, as one entered in the app does.
        const prices = await TxQuery<{ ID: string }>(ctx,
          `SELECT pp.ID FROM ${ORDERS_SCHEMA}.ProductPrice pp
            WHERE pp.Status = 'Active'
              AND (pp.ProductID = '${f.Products.WidgetA}'
                   OR pp.ProductCategoryID = (SELECT ProductCategoryID FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${f.Products.WidgetA}'))`);
        Assert(prices.length > 0, "WidgetA has no price to move");
        for (const p of prices) {
          await upsertViaEntity(ctx, PRODUCT_PRICE_ENTITY, p.ID, { EffectiveFrom: today, EffectiveTo: null });
        }

        const dayBefore = new Date(`${today}T00:00:00Z`);
        dayBefore.setUTCDate(dayBefore.getUTCDate() - 1);
        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          OrderDate: AsDateValue(dayBefore.toISOString().slice(0, 10)) ?? undefined,
          Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: 6000 }],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(await built.Order.Save(),
          `a typed price with no price in force on the order date should confirm: ${built.Order.LatestResult?.CompleteMessage}`);
      }),
  },
  {
    Id: "concessions.CS40",
    Name: "CS40: a withdrawn concession stays as Withdrawn, counts toward nothing, and is final",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { Built, RuleID } = await orderNeedingApproval(ctx);
        const withdrawn = await pendingSeats(ctx, Built.Lines[0].ID, 3);
        const [task] = await approvalTasksOf(ctx, withdrawn.ID);
        Built.Order.Status = "Confirmed";
        Assert(!(await Built.Order.Save()), "a Pending concession must hold the confirm");
        Built.Order.Status = "Draft";

        withdrawn.Status = "Withdrawn";
        Assert(await withdrawn.Save(), `withdrawing a Pending concession failed: ${withdrawn.LatestResult?.CompleteMessage}`);
        const kept = await TxOne<{ Status: string; WithdrawnByUserID: string | null; WithdrawnAt: Date | null; DecidedByUserID: string | null }>(ctx,
          `SELECT Status, WithdrawnByUserID, WithdrawnAt, DecidedByUserID FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${withdrawn.ID}'`);
        AssertEqual(kept?.Status, "Withdrawn", "the concession stays on the order, Withdrawn");
        Assert(sameID(String(kept.WithdrawnByUserID), ctx.User.ID) && kept.WithdrawnAt != null, "who withdrew it and when are stamped");
        AssertEqual(kept.DecidedByUserID, null, "a concession withdrawn while Pending was never decided");
        const [after] = await approvalTasksOf(ctx, withdrawn.ID);
        AssertEqual(after?.Task.ID, task.Task.ID, "its approval task still links it");
        AssertEqual(after?.Task.Status, "Cancelled", "and is cancelled");

        withdrawn.Status = "Approved";
        Assert(!(await withdrawn.Save()), "a Withdrawn concession is not decided afterwards");

        // An approver's decision on a draft can still be withdrawn, and the record keeps who approved it.
        const decided = await pendingSeats(ctx, Built.Lines[0].ID, 2);
        await letTheUserDecide(ctx, RuleID);
        decided.Status = "Approved";
        Assert(await decided.Save(), `a role holder's approval failed: ${decided.LatestResult?.CompleteMessage}`);
        decided.Status = "Withdrawn";
        Assert(await decided.Save(), `withdrawing an approved concession on a draft failed: ${decided.LatestResult?.CompleteMessage}`);
        const decision = await TxOne<{ DecidedByUserID: string | null }>(ctx,
          `SELECT DecidedByUserID FROM ${ORDERS_SCHEMA}.OrderConcession WHERE ID = '${decided.ID}'`);
        Assert(sameID(String(decision.DecidedByUserID), ctx.User.ID), "the withdrawn concession keeps its approver");

        Built.Order.Status = "Confirmed";
        Assert(await Built.Order.Save(), `with every concession withdrawn, confirm should pass: ${Built.Order.LatestResult?.CompleteMessage}`);

        // An extension applied to a booked term when it was approved stays.
        await AcknowledgeAmendmentsWith(ctx);
        const { Term } = await bookTerm(ctx, 1200);
        await grantAuthority(ctx, { maxValue: 1000, maxDays: 30 });
        const applied = await recordConcession(ctx, { DeliveryForm: "Duration", SubscriptionTermID: Term.ID, AddedDays: 14 });
        Assert(applied.Saved && applied.Entity.Status === "Approved", `expected an approved extension: ${applied.Message}`);
        applied.Entity.Status = "Withdrawn";
        Assert(!(await applied.Entity.Save()), "an extension applied to a booked term cannot be withdrawn");
      }),
  },
  {
    Id: "concessions.CS41",
    Name: "CS41: a mix tier raises the share limit by the order's product types, and loses it when a type is removed",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // WidgetA is a physical good and DiscountedA a service: two product types.
        await CreateProductPrice(ctx, f.Products.WidgetA, 100);
        await CreateProductPrice(ctx, f.Products.DiscountedA, 100);
        const authorityID = await grantAuthority(ctx, { maxValue: 5000, maxShare: 0.05 });
        await createViaEntity(ctx, SALES_AUTHORITY_MIX_TIER_ENTITY, {
          SalesAuthorityID: authorityID,
          MinProductTypes: 2,
          MaxConcessionPctOfContract: 0.1,
        });
        await addRule(ctx, "ConcessionLimit", await roleTheUserLacks(ctx));

        const built = await BuildOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          Lines: [
            { ProductID: f.Products.WidgetA, Quantity: 90 },
            { ProductID: f.Products.DiscountedA, Quantity: 10 },
          ],
        });
        Assert(await built.Order.Save(), `the draft did not save: ${built.Order.LatestResult?.CompleteMessage}`);
        const seatsLine = built.Lines.find((l) => l.ProductID === f.Products.WidgetA);
        Assert(seatsLine?.ID != null, "the seats line was not saved");

        const c = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: seatsLine.ID, AddedQuantity: 8 });
        Assert(c.Saved, `recording failed: ${c.Message}`);
        const share = Number(c.Entity.CumulativeShare);
        Assert(share >= 0.05 && share < 0.1, `the check needs a share between the 5% base and the 10% tier, got ${share}`);
        AssertEqual(c.Entity.Status, "Approved", `over the 5% base limit, under the 10% two-type tier: ${c.Message}`);

        // The service line becomes a second physical good: the order now spans one product type, so the
        // share is over the 5% the authority holds alone.
        const service = built.Order.Lines.Items.find((l) => l.ProductID === f.Products.DiscountedA);
        Assert(service != null, "the service line is not on the order");
        service.ProductID = f.Products.WidgetB;
        Assert(await built.Order.Save(), `changing the line's product must save: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Confirmed";
        Assert(!(await built.Order.Save()), "with one product type the approval on authority no longer covers the order");
        Assert(/of its catalog total, at or above the 5\.0% limit.*Withdraw them and record them again/.test(built.Order.LatestResult?.CompleteMessage ?? ""),
          `the refusal should give the base limit, got: ${built.Order.LatestResult?.CompleteMessage}`);

        built.Order.Status = "Draft";
        Assert(await c.Entity.Delete(), `withdrawing an approval on authority from a draft failed: ${c.Entity.LatestResult?.CompleteMessage}`);
        const again = await recordConcession(ctx, { DeliveryForm: "Seats", OrderLineID: seatsLine.ID, AddedQuantity: 8 });
        Assert(again.Saved, `recording again failed: ${again.Message}`);
        AssertEqual(again.Entity.Status, "Pending", "measured against one product type, it needs approval");
      }),
  },
];

for (const check of ConcessionChecks) {
  IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle("concessions", {
  Setup: async (ctx) => {
    await CreateOrdersFixture(ctx);
  },
  Teardown: async (ctx) => {
    OrdersSettings.SetOverride(ORDERS_SETTING.AmendmentAcknowledgmentRole, undefined);
    await TeardownOrdersFixture(ctx);
  },
});
