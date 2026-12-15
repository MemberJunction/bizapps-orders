/**
 * service-period-lock — a service period may be set on the order of a CLOSED deal (golive#322).
 *
 * The deal lock refuses order-line edits while the deal is closed, and its refusal names what it is
 * protecting: "what was sold". Service dates are the coverage WINDOW, not the thing — and because
 * `ConfirmEligibility` will not confirm a line whose product requires a service period until it has
 * BOTH a start and an end, while Sales can state only a term START on a deal line, the end could only
 * be set on the order. With the lock covering every field, an ordinary Won deal could not have its
 * order confirmed without reopening the deal.
 *
 * The exemption is FILLING a blank date, not changing one. A date that was never set has nowhere else
 * it could have come from; a date that is already there had a source, and moving it changes the window
 * that was agreed at the close. So SP1 fills and lands, SP4 moves and is refused.
 *
 * The unit suite pins the DECISION — which saves consult the veto and which skip it. What only a live
 * database can show is that the exempt save actually lands: that `ValidateAsync` lets it through, the
 * row changes, and nothing downstream rolls it back. That is the half a stubbed save cannot prove.
 *
 *   SP1   a dates-only edit on an unbooked order goes through with a REFUSING veto registered,
 *         and the stored row really changed
 *   SP2   the same edit carrying a quantity change is refused — that IS changing what was sold
 *   SP3   a dates-only edit is refused once the order is booked, where the period is the settled term
 *   SP4   a dates-only edit that MOVES dates the line already carried is refused, and the row holds
 *   SP5   the reported shape: the START is already set, only the END is filled, and that goes through
 *   SP6   the reported OUTCOME end to end: a confirm refused for want of a period, the period filled
 *         on the closed deal's order, and the confirm then going through
 *
 * A LINE'S WORDING (bc-aidp-next-golive#526) is the second thing the lock has no claim on: the
 * internal note and the invoice text. Unlike the period they stay open after the order books, since
 * nothing booked is derived from them. Orders' own limit is the invoice: on an order billed in one
 * installment the line's invoice text is what that invoice prints, so it holds once it is issued.
 *
 *   SP7   on a BOOKED order under a closed deal, the internal note and invoice text are changed on
 *         a freshly loaded line, and the stored row carries them
 *   SP8   the same save carrying another column is refused by the lock, and nothing moves
 *   SP9   the order form's path: the order is reloaded with its lines, one line is reworded and the
 *         ORDER is saved
 *   SP10  once the order's one installment is issued, the invoice text is refused and names the
 *         invoice, while the internal note still changes
 *
 * CONNECTS TO:
 *   CODE: OrderLineEntityServer.refuseVetoedEdit / changesOnlyTheServicePeriod / changesOnlyTheLineText /
 *         refuseInvoiceTextOfIssuedInvoice
 */
import {
  Assert,
  AssertEqual,
  IntegrationCheckRegistry,
  type IntegrationCheckContext,
  type NamedCheck,
} from "@memberjunction/testing-integration";
import { RegisterOrderLineEditVeto, type mjBizAppsOrdersOrderLineEntity } from "@mj-biz-apps/orders-entities";
import {
  CreateOrdersFixture,
  CreateProductPrice,
  Fx,
  InRolledBackTransaction,
  ORDERS_SCHEMA,
  TeardownOrdersFixture,
  TxQuery,
} from "../fixture.js";
import { BuildOrder, ConfirmOrder, type OrderSpec } from "../order-builder.js";
import { ORDER_HEADER_ENTITY, ORDER_LINE_ENTITY } from "../entity-names.js";
import type { OrderEntityServer } from "@mj-biz-apps/orders-core-entities-server";
import { issue, scheduledOrder } from "./payment-schedule.checks.js";

/** What a closed deal's veto says. The words are Sales'; only the refusal matters here. */
const FROZEN = "This deal is closed. Set the status back to Open before changing what was sold.";

const START = "2026-10-01";
const END = "2027-09-30";

function spec(): OrderSpec {
  const f = Fx();
  return {
    CompanyID: f.CoA.ID,
    BillToOrganizationID: f.Customers.OrganizationID,
    Lines: [{ ProductID: f.Products["WidgetA"], Quantity: 1 }],
  };
}

/**
 * An order whose line NEEDS a service period and has nowhere else to get one.
 *
 * `DeferredA` is the straight-line editorial course: its recognition type requires a window, it
 * carries no subscription type and is not an event product, so `ServicePeriodSource` answers `Line`
 * — "nothing supplies it: the person entering the order has to". That is the shape golive#322 is
 * about, and `spec()` above cannot reach it because WidgetA recognises Up Front.
 */
function needsPeriodSpec(): OrderSpec {
    const f = Fx();
    return {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products['DeferredA'], Quantity: 1 }],
    };
}

/** Runs `body` with a veto that refuses EVERYTHING, then takes it back off. */
async function underAClosedDeal<T>(body: () => Promise<T>): Promise<T> {
  RegisterOrderLineEditVeto({ MayEdit: async () => FROZEN });
  try {
    return await body();
  } finally {
    RegisterOrderLineEditVeto(null);
  }
}

async function storedPeriod(ctx: IntegrationCheckContext, id: string): Promise<{ s: string | null; e: string | null }> {
  const rows = await TxQuery<{ s: string | null; e: string | null }>(
    ctx,
    `SELECT CONVERT(VARCHAR(10), ServicePeriodStart, 23) AS s, CONVERT(VARCHAR(10), ServicePeriodEnd, 23) AS e
       FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${id}'`,
  );
  return { s: rows[0]?.s ?? null, e: rows[0]?.e ?? null };
}

async function storedText(ctx: IntegrationCheckContext, id: string): Promise<{ note: string | null; text: string | null }> {
  const rows = await TxQuery<{ note: string | null; text: string | null }>(
    ctx,
    `SELECT Description AS note, InvoiceText AS text FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${id}'`,
  );
  return { note: rows[0]?.note ?? null, text: rows[0]?.text ?? null };
}

/**
 * A confirmed $300 order billed in one installment, and its line loaded FRESH.
 *
 * Fresh for SP3's reason: the confirm marks the lines it touched as Orders' own writes, and reusing
 * one of those objects would test that bypass instead of the lock.
 */
async function bookedOrderWithOneInstalment(ctx: IntegrationCheckContext) {
  const booked = await scheduledOrder(ctx, [{ InstallmentNumber: 1, DueDate: "2026-08-01", Amount: 300 }]);
  Assert(booked.saved, `setup: the order must book — ${booked.message}`);
  const found = await TxQuery<{ ID: string }>(
    ctx,
    `SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${booked.orderID}'`,
  );
  AssertEqual(found.length, 1, "setup: the order has one line");
  const line = await ctx.Provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, ctx.User);
  Assert(await line.Load(found[0].ID), "setup: the booked line must load fresh");
  return { orderID: booked.orderID, scheduleID: booked.ids[0], line, lineID: found[0].ID };
}

export const ServicePeriodLockChecks: NamedCheck[] = [
  {
    Id: "service-period-lock.SP1",
    Name: "SP1: a service period is set on a closed deal's order, and the row really changes",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const built = await BuildOrder(ctx.User, spec());
        Assert(
          await built.Order.Save(),
          `setup: the draft must save — ${built.Order.LatestResult?.CompleteMessage ?? "no reason given"}`,
        );
        const line = built.Lines[0];
        const lineID = line.Get("ID") as string;

        await underAClosedDeal(async () => {
          line.Set("ServicePeriodStart", START);
          line.Set("ServicePeriodEnd", END);
          Assert(
            await line.Save(),
            `the dates-only save must go through — ${line.LatestResult?.CompleteMessage ?? "no reason given"}`,
          );
        });

        // The verdict is not the proof. The ROW is.
        const after = await storedPeriod(ctx, lineID);
        AssertEqual(after.s, START, "the stored start moved");
        AssertEqual(after.e, END, "and the stored end with it");
      }),
  },
  {
    Id: "service-period-lock.SP2",
    Name: "SP2: the same save carrying a quantity change is refused, and nothing moves",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const built = await BuildOrder(ctx.User, spec());
        Assert(await built.Order.Save(), "setup: the draft must save");
        const line = built.Lines[0];
        const lineID = line.Get("ID") as string;

        await underAClosedDeal(async () => {
          line.Set("ServicePeriodStart", START);
          line.Set("ServicePeriodEnd", END);
          line.Set("Quantity", 2);
          const saved = await line.Save();
          AssertEqual(saved, false, "changing what was sold still meets the lock");
          Assert(
            (line.LatestResult?.CompleteMessage ?? "").includes("closed"),
            `and says so: ${line.LatestResult?.CompleteMessage ?? "(no message)"}`,
          );
        });

        const after = await storedPeriod(ctx, lineID);
        AssertEqual(after.s, null, "no part of a refused save may land");
        AssertEqual(after.e, null, "including the dates it carried");
      }),
  },
  {
    Id: "service-period-lock.SP3",
    Name: "SP3: once the order is booked the period is the settled term, and the lock applies again",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const booked = await ConfirmOrder(ctx.User, spec());
        Assert(booked.Saved, `setup: the order must book — ${booked.Message}`);

        /**
         * RELOADED, NOT REUSED, AND THAT IS THE CHECK.
         *
         * The confirm runs through Orders' own write paths, which call `MarkAsOrdersOwnWrite` and set
         * `BypassExternalEditVeto` on the line they touch. Reusing that object tests the bypass, not
         * the lock: the first version of this check passed a save that should have been refused. A
         * person editing the order gets a fresh entity, so this does too.
         */
        const lineID = booked.Lines[0].Get("ID") as string;
        const line = await ctx.Provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, ctx.User);
        Assert(await line.Load(lineID), "setup: the booked line must load fresh");

        await underAClosedDeal(async () => {
          line.Set("ServicePeriodStart", START);
          line.Set("ServicePeriodEnd", END);
          const saved = await line.Save();
          AssertEqual(saved, false, "a booked line is not exempt — recognition is derived from this period");
        });
      }),
  },
  {
    Id: "service-period-lock.SP4",
    Name: "SP4: moving dates the line already carried is refused, and the stored period holds",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const built = await BuildOrder(ctx.User, spec());
        Assert(await built.Order.Save(), "setup: the draft must save");
        const line = built.Lines[0];
        const lineID = line.Get("ID") as string;

        // Setup, with no veto registered: the line ends up genuinely CARRYING a period, which is the
        // state SP1 cannot reach — there the columns were blank and stayed the thing being filled.
        line.Set("ServicePeriodStart", START);
        line.Set("ServicePeriodEnd", END);
        Assert(await line.Save(), `setup: the first period must land — ${line.LatestResult?.CompleteMessage ?? ""}`);

        await underAClosedDeal(async () => {
          line.Set("ServicePeriodEnd", "2028-09-30");
          const saved = await line.Save();
          AssertEqual(saved, false, "a date that is already set is a change, not a fill");
          Assert(
            (line.LatestResult?.CompleteMessage ?? "").includes("closed"),
            `and the lock is what says no: ${line.LatestResult?.CompleteMessage ?? "(no message)"}`,
          );
        });

        const after = await storedPeriod(ctx, lineID);
        AssertEqual(after.s, START, "the agreed start is untouched");
        AssertEqual(after.e, END, "and the agreed end did not move");
      }),
  },
  {
    Id: "service-period-lock.SP5",
    Name: "SP5: a line already carrying the start has only its end filled, and that lands",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const built = await BuildOrder(ctx.User, spec());
        Assert(await built.Order.Save(), "setup: the draft must save");
        const line = built.Lines[0];
        const lineID = line.Get("ID") as string;

        /**
         * THE SHAPE THE REPORT DESCRIBES, which SP1 does not reach.
         *
         * Sales states a term START on a deal line and nothing more, so the line arrives at the order
         * with a start and a blank end. SP1 fills BOTH from blank; here one column already carries a
         * date. The rule has to read only the columns the save is CHANGING — a start sitting there
         * untouched must not disqualify the fill, or the exemption misses the case it was built for.
         */
        line.Set("ServicePeriodStart", START);
        Assert(await line.Save(), `setup: the start must land — ${line.LatestResult?.CompleteMessage ?? ""}`);

        await underAClosedDeal(async () => {
          line.Set("ServicePeriodEnd", END);
          Assert(
            await line.Save(),
            `filling the end alone must go through — ${line.LatestResult?.CompleteMessage ?? "no reason given"}`,
          );
        });

        const after = await storedPeriod(ctx, lineID);
        AssertEqual(after.e, END, "the end the rep filled is stored");
        AssertEqual(after.s, START, "and the start it already carried is untouched");
      }),
  },
  {
    Id: "service-period-lock.SP6",
    Name: "SP6: a confirm blocked for want of a period, the period filled, and the confirm going through",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        /**
         * THE WHOLE REPORT, IN ORDER. SP1 proves the exempt save lands; this proves the save was
         * worth making. Closing a deal Won leaves an order that cannot be confirmed — "Line 1 needs
         * a service period" — and before this change the only way to supply one was to reopen the
         * deal. Here the deal stays closed throughout.
         */
        const built = await BuildOrder(ctx.User, needsPeriodSpec());
        Assert(
          await built.Order.Save(),
          `setup: the draft must save — ${built.Order.LatestResult?.CompleteMessage ?? "no reason given"}`,
        );
        const line = built.Lines[0];
        const lineID = line.Get("ID") as string;

        await underAClosedDeal(async () => {
          // 1. The reported symptom: the order will not confirm, and it says why.
          const verdict = built.Order.ConfirmEligibility();
          AssertEqual(verdict.Allowed, false, "a line that needs a period must not be confirmable without one");
          Assert(
            (verdict.Reason ?? "").toLowerCase().includes("service period"),
            `and the reason must name the period: ${verdict.Reason ?? "(none)"}`,
          );

          // 2. The fix: the period can be filled in WITHOUT reopening the deal.
          line.Set("ServicePeriodStart", START);
          line.Set("ServicePeriodEnd", END);
          Assert(
            await line.Save(),
            `filling the period on a closed deal's order must go through — ${line.LatestResult?.CompleteMessage ?? ""}`,
          );

          // 3. The outcome: with the period stored, the confirm is now offered AND lands.
          Assert(built.Order.ConfirmEligibility().Allowed, "the period is set, so the confirm must be offered");
          built.Order.Status = "Confirmed";
          Assert(
            await built.Order.Save(),
            `the confirm must go through — ${built.Order.LatestResult?.CompleteMessage ?? "no reason given"}`,
          );
        });

        const after = await storedPeriod(ctx, lineID);
        AssertEqual(after.s, START, "the stored start is the one that was filled in");
        AssertEqual(after.e, END, "and the stored end with it");
        const status = await TxQuery<{ Status: string }>(
          ctx,
          `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${built.Order.ID}'`,
        );
        AssertEqual(status[0]?.Status, "Confirmed", "and the order really booked, with the deal still closed");
      }),
  },
  {
    Id: "service-period-lock.SP7",
    Name: "SP7: a booked line's internal note and invoice text change on a closed deal's order",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { line, lineID } = await bookedOrderWithOneInstalment(ctx);

        await underAClosedDeal(async () => {
          line.Set("Description", "Renewal agreed by phone");
          line.Set("InvoiceText", "Annual support, year two");
          Assert(
            await line.Save(),
            `the wording-only save must go through — ${line.LatestResult?.CompleteMessage ?? "no reason given"}`,
          );
        });

        const after = await storedText(ctx, lineID);
        AssertEqual(after.note, "Renewal agreed by phone", "the stored internal note changed");
        AssertEqual(after.text, "Annual support, year two", "and the stored invoice text with it");
      }),
  },
  {
    Id: "service-period-lock.SP8",
    Name: "SP8: the same save carrying another column is refused by the lock, and nothing moves",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { line, lineID } = await bookedOrderWithOneInstalment(ctx);

        await underAClosedDeal(async () => {
          line.Set("InvoiceText", "Annual support, year two");
          line.Set("CoverageOverlapReason", "Not wording");
          const saved = await line.Save();
          AssertEqual(saved, false, "a save that is not only wording still meets the lock");
          Assert(
            (line.LatestResult?.CompleteMessage ?? "").includes("closed"),
            `and the lock is what says no: ${line.LatestResult?.CompleteMessage ?? "(no message)"}`,
          );
        });

        const after = await storedText(ctx, lineID);
        AssertEqual(after.text, null, "no part of a refused save may land");
      }),
  },
  {
    Id: "service-period-lock.SP9",
    Name: "SP9: the order form's path: a reloaded order is saved with one line reworded",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { orderID, lineID } = await bookedOrderWithOneInstalment(ctx);

        const order = await ctx.Provider.GetEntityObject<OrderEntityServer>(ORDER_HEADER_ENTITY, ctx.User);
        Assert(await order.LoadWithLines(orderID), "setup: the booked order must reload with its lines");
        const before = await TxQuery<{ n: number; total: number }>(
          ctx,
          `SELECT LineTotalNet AS n, (SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}') AS total
             FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`,
        );

        await underAClosedDeal(async () => {
          order.Lines.Items[0].Set("Description", "Renewal agreed by phone");
          order.Lines.Items[0].Set("InvoiceText", "Annual support, year two");
          Assert(
            await order.Save(),
            `the order must save with only a line's wording changed — ${order.LatestResult?.CompleteMessage ?? "no reason given"}`,
          );
        });

        const after = await storedText(ctx, lineID);
        AssertEqual(after.note, "Renewal agreed by phone", "the stored internal note changed");
        AssertEqual(after.text, "Annual support, year two", "and the stored invoice text with it");
        const money = await TxQuery<{ n: number; total: number }>(
          ctx,
          `SELECT LineTotalNet AS n, (SELECT TotalGross FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${orderID}') AS total
             FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`,
        );
        AssertEqual(Number(money[0]?.n), Number(before[0]?.n), "the booked line total is untouched");
        AssertEqual(Number(money[0]?.total), Number(before[0]?.total), "and the order total with it");
      }),
  },
  {
    Id: "service-period-lock.SP10",
    Name: "SP10: once the one installment is issued the invoice text holds, and the internal note still changes",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const { scheduleID, line, lineID } = await bookedOrderWithOneInstalment(ctx);
        line.Set("InvoiceText", "Annual support");
        Assert(await line.Save(), `setup: invoice text before issue must land — ${line.LatestResult?.CompleteMessage ?? ""}`);

        const issued = await issue(ctx, scheduleID);
        Assert(issued.Success, `setup: the installment must issue — ${issued.Message ?? ""}`);

        line.Set("InvoiceText", "Annual support, reworded");
        AssertEqual(await line.Save(), false, "the invoice was printed from this text, so it cannot change");
        const message = line.LatestResult?.CompleteMessage ?? "";
        Assert(message.includes("has been invoiced"), `and the refusal says why: ${message || "(no message)"}`);
        Assert(
          !!issued.DocumentNumber && message.includes(issued.DocumentNumber),
          `naming the invoice ${issued.DocumentNumber ?? "(none)"}: ${message}`,
        );
        AssertEqual((await storedText(ctx, lineID)).text, "Annual support", "the stored invoice text holds");

        const fresh = await ctx.Provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, ctx.User);
        Assert(await fresh.Load(lineID), "the line must reload");
        fresh.Set("Description", "Customer asked for a copy");
        Assert(
          await fresh.Save(),
          `the internal note is printed nowhere and still changes — ${fresh.LatestResult?.CompleteMessage ?? ""}`,
        );
        AssertEqual((await storedText(ctx, lineID)).note, "Customer asked for a copy", "the stored internal note changed");
      }),
  },
];

IntegrationCheckRegistry.Instance.RegisterLifecycle("service-period-lock", {
  Setup: async (ctx) => {
    await CreateOrdersFixture(ctx);
    await CreateProductPrice(ctx, Fx().Products.WidgetA, 200);
    // SP6's line: a product whose recognition type demands a window the LINE has to supply.
    await CreateProductPrice(ctx, Fx().Products.DeferredA, 500);
  },
  Teardown: TeardownOrdersFixture,
});

for (const check of ServicePeriodLockChecks) {
  IntegrationCheckRegistry.Instance.Register(check);
}
