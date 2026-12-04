/**
 * line-subscriber.checks.ts — the `line-subscriber` bundle (LS1–LS21).
 *
 * Subscriptions were a HEADER concern: the flow read `OrderHeader.HolderOrganizationID` and every
 * line on an order therefore had the same subscriber. An association buying ten memberships for ten
 * staff needed ten orders — and worse, under `RejectDuplicate` all ten lines collided as one
 * subscriber, so it could not be done at all.
 *
 * Two changes fix it, and this bundle is the proof:
 *   D61  ship-to moves to the LINE. For a physical product it routes delivery; for an intangible
 *        there is nothing to ship, so the same fields say WHO the line is for.
 *   D62  `BenefitModel` separates who HOLDS a subscription from who BENEFITS, and that is what
 *        decides the dedupe scope.
 *
 * WHAT IT PROVES
 *   LS1  a line's ship-to organization becomes the subscriber, overriding the order's customer
 *   LS2  a line with no ship-to still inherits the header — nothing regressed
 *   LS3  the fallback is per-SIDE: a line naming only a person keeps the header's organization
 *   LS4  ONE order, TEN seats, TEN people → ten subscriptions (the case that was impossible)
 *   LS5  an Organization-benefit type dedupes on the ORG — a second purchase extends the one membership
 *   LS6  a seat inherits its person from the ORDER's ship-to; it fails only when nobody resolves
 *   LS7  an Organization-benefit type refuses to be held by a person alone
 *   LS8  an explicit RenewsSubscriptionID targets that subscription instead of searching
 *   LS10 a person's organization is stamped from their affiliation AS OF the order date
 *   LS11 several affiliations → most recent wins; none → it stays a personal order
 *   LS12 the app setting governs it, including which relationship types qualify
 *   LS9  ACROSS orders the dedupe scope bites: a different person is new, the same person is refused
 *   LS13 an org-held subscription bought with a contact person is found again — a re-order extends it
 *   LS14 …and a RejectDuplicate Holder type bought with no contact refuses a re-order naming one
 *   LS15 a Holder type keeps the person: two people at one org are two subscriptions, and each re-order extends its own
 *   LS16 …but an org's Holder subscription bought with no contact is found when a re-order names one
 *   LS17 …only when the org is stated: an org inferred from the person's employer is not the holder
 *   LS18 a subscription sold to start in the future counts as held: the deal line's lookup and the
 *        close's unanswered-line check both find it (golive #339)
 *   LS19 a paused subscription counts as held; a canceled one does not
 *   LS20 a product that inherits its subscription type from its product type is a subscription to
 *        the close's unanswered-line check, as it is at confirm (golive #339)
 *   LS21 an org's no-contact order under a Holder type creates the org's own subscription rather
 *        than extending a named person's seat (#845)
 *
 * Deterministic. Every check runs inside a rolled-back transaction.
 */
import { randomUUID } from "node:crypto";
import {
  Assert,
  AssertEqual,
  IntegrationCheckRegistry,
  type IntegrationCheckContext,
  type NamedCheck,
} from "@memberjunction/testing-integration";
import {
  COMMON_SCHEMA,
  CreateOrdersFixture,
  Fx,
  InRolledBackTransaction,
  ORDERS_SCHEMA,
  SameID,
  TeardownOrdersFixture,
  TxOne,
  TxQuery,
} from "../fixture.js";
import { ConfirmOrder, type LineSpec } from "../order-builder.js";
import { OrdersSettings } from "@mj-biz-apps/orders-core-entities-server";
import { FindExistingHolding, FindUnansweredHeldLines, type HoldingLine } from "@mj-biz-apps/orders-entities";
import type { IRunViewProvider } from "@memberjunction/core";

/** Create a person to receive a seat, returning its ID. */
async function makePerson(ctx: IntegrationCheckContext, label: string): Promise<string> {
  // WRITTEN DIRECTLY. A Person is a row we merely REFERENCE rather than resolve THROUGH, so it sits
  // on the same side of the boundary as __mj.Company and the tax geography.
  //
  // An earlier version of this comment blamed an IS-A/enriched-view mismatch and cited field counts.
  // That reasoning was wrong and is recorded here so nobody rebuilds it: `MJ_BizApps_Common: People`
  // has ParentID NULL and ZERO virtual+updatable fields, so it is not an IS-A child at all; its 18
  // non-virtual fields match the table's 18 columns, and spCreatePerson's 16 parameters are exactly
  // those minus the two auto-managed timestamps. The proc is correct.
  //
  // The "too many arguments" failure that prompted the claim came from a probe run WITHOUT
  // @mj-biz-apps/common-entities loaded, so the ClassFactory found no registration and fell back to
  // a raw BaseEntity. That is a fault in the probe, not in Common. Whether a Person creates cleanly
  // through the object model with the package properly loaded is UNVERIFIED — worth retrying before
  // anyone treats this as a fixed boundary.
  const id = randomUUID();
  await TxQuery(
    ctx,
    `INSERT INTO ${COMMON_SCHEMA}.Person (ID, FirstName, LastName)
     VALUES ('${id}','${label}','${Fx().Run}')`,
  );
  return id;
}

/** The subscriptions produced by an order, with their resolved subscriber. */
const subscriptionsOf = (ctx: IntegrationCheckContext, orderID: string) =>
  TxQuery<{
    ID: string;
    HolderOrganizationID: string | null;
    BeneficiaryPersonID: string | null;
    SubscriptionNumber: string;
  }>(
    ctx,
    `SELECT DISTINCT s.ID, s.HolderOrganizationID, s.BeneficiaryPersonID, s.SubscriptionNumber
     FROM ${ORDERS_SCHEMA}.Subscription s
     JOIN ${ORDERS_SCHEMA}.SubscriptionTerm t ON t.SubscriptionID = s.ID
     JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = t.OrderLineID
     WHERE ol.OrderHeaderID = '${orderID}'`,
  );

export const LineSubscriberChecks: NamedCheck[] = [
  {
    Id: "line-subscriber.LS1",
    Name: "LS1: a line's ship-to organization becomes the subscriber, not the order's customer",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // The order is placed BY one org and the membership is FOR another — a parent body buying
        // for a chapter. The customer pays; the ship-to holds and benefits.
        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            {
              ProductID: f.Products.SubRolling,
              Quantity: 1,
              UnitPrice: 1200,
              ShipToOrganizationID: f.Customers.SecondOrganizationID,
            },
          ],
        });
        Assert(result.Saved, `confirm failed: ${result.Message}`);

        const [sub] = await subscriptionsOf(ctx, result.Order.ID as string);
        Assert(
          SameID(sub.HolderOrganizationID, f.Customers.SecondOrganizationID),
          "the subscription belongs to the SHIP-TO organization, not the paying customer",
        );
        Assert(
          !SameID(sub.HolderOrganizationID, f.Customers.OrganizationID),
          "and specifically not the order's customer",
        );
      }),
  },
  {
    Id: "line-subscriber.LS2",
    Name: "LS2: a line with no ship-to still inherits the order header",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // The common case, and the one that must not have regressed when ship-to was introduced.
        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(result.Saved, `confirm failed: ${result.Message}`);

        const [sub] = await subscriptionsOf(ctx, result.Order.ID as string);
        Assert(
          SameID(sub.HolderOrganizationID, f.Customers.OrganizationID),
          "with no ship-to, the header's customer is the subscriber",
        );
      }),
  },
  {
    Id: "line-subscriber.LS3",
    Name: "LS3: the fallback is per-side — a line naming only a person keeps the header's organization",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const person = await makePerson(ctx, "Perside");

        // Naming a person must not blank the organization. All-or-nothing fallback would drop the
        // paying org and turn a seat into an individual membership.
        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            {
              ProductID: f.Products.SubSeat,
              Quantity: 1,
              UnitPrice: 300,
              ShipToPersonID: person,
            },
          ],
        });
        Assert(result.Saved, `confirm failed: ${result.Message}`);

        const [sub] = await subscriptionsOf(ctx, result.Order.ID as string);
        Assert(SameID(sub.BeneficiaryPersonID, person), "the named person benefits");
        Assert(
          SameID(sub.HolderOrganizationID, f.Customers.OrganizationID),
          "and the header's organization is still the holder",
        );
      }),
  },
  {
    Id: "line-subscriber.LS4",
    Name: "LS4: one order with ten seats for ten people creates ten subscriptions",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // THE case this work exists for. Before D61/D62 every line carried the header's subscriber,
        // so ten seats were ten purchases by the same subscriber — and under RejectDuplicate the
        // second line onward was refused outright.
        const people: string[] = [];
        const lines: LineSpec[] = [];
        for (let i = 0; i < 10; i++) {
          const person = await makePerson(ctx, `Seat${i}`);
          people.push(person);
          lines.push({
            ProductID: f.Products.SubSeat,
            Quantity: 1,
            UnitPrice: 300,
            ShipToPersonID: person,
          });
        }

        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: lines,
        });
        Assert(result.Saved, `confirm failed: ${result.Message}`);

        // NOTE what this does and does not prove. All ten decisions are made before any
        // subscription is persisted, so none of them finds a pre-existing one — this shows the
        // per-line SUBSCRIBER works, not the dedupe SCOPE. LS9 covers the scope, across orders,
        // which is the only place it can actually bite.
        const subs = await subscriptionsOf(ctx, result.Order.ID as string);
        AssertEqual(subs.length, 10, "ten seats, ten subscriptions");

        // Each seat belongs to its own person, and all of them to the paying organization.
        const beneficiaries = new Set(subs.map((s) => (s.BeneficiaryPersonID ?? "").toLowerCase()));
        AssertEqual(beneficiaries.size, 10, "ten distinct beneficiaries");
        for (const person of people) {
          Assert(beneficiaries.has(person.toLowerCase()), `seat missing for person ${person}`);
        }
        Assert(
          subs.every((s) => SameID(s.HolderOrganizationID, f.Customers.OrganizationID)),
          "every seat is held by the paying organization",
        );

        // And each got its own term — ten seats billed, not one.
        const terms = await TxQuery(
          ctx,
          `SELECT t.ID FROM ${ORDERS_SCHEMA}.SubscriptionTerm t
           JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = t.OrderLineID
           WHERE ol.OrderHeaderID = '${result.Order.ID}'`,
        );
        AssertEqual(terms.length, 10, "ten terms");
      }),
  },
  {
    Id: "line-subscriber.LS5",
    Name: "LS5: an Organization-benefit type dedupes on the organization alone",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        // A trade association: the company joins and its people are members by virtue of that. Two
        // people from the same company must NOT produce two memberships — the org holds one.
        const first = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 1, UnitPrice: 1200 }],
          OrderDate: new Date("2026-07-01T00:00:00Z"),
        });
        Assert(first.Saved, `first confirm failed: ${first.Message}`);

        // Same org, but naming a person this time. BenefitModel=OrganizationMembers means the
        // person is irrelevant to identity, so this extends rather than creating a second.
        const person = await makePerson(ctx, "Employee");
        const second = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            {
              ProductID: f.Products.SubCalendar,
              Quantity: 1,
              UnitPrice: 1200,
              ShipToPersonID: person,
              SubscriptionAction: "ExtendExisting",
            },
          ],
          OrderDate: new Date("2026-08-01T00:00:00Z"),
        });
        Assert(second.Saved, `second confirm failed: ${second.Message}`);

        const [firstSub] = await subscriptionsOf(ctx, first.Order.ID as string);
        const [secondSub] = await subscriptionsOf(ctx, second.Order.ID as string);
        Assert(
          SameID(firstSub.ID, secondSub.ID),
          "the second purchase extends the ORGANISATION's single membership",
        );

        const all = await TxQuery(
          ctx,
          `SELECT ID FROM ${ORDERS_SCHEMA}.Subscription
           WHERE ProductID='${f.Products.SubCalendar}'
             AND HolderOrganizationID='${f.Customers.OrganizationID}'`,
        );
        AssertEqual(all.length, 1, "still exactly one company membership");
      }),
  },
  {
    Id: "line-subscriber.LS6",
    Name: "LS6: a seat line with no ship-to person inherits it from the order, and only fails when nobody resolves",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const person = await makePerson(ctx, "Inherited");

        // The line names NO person. It must not be refused — the order's ship-to supplies one.
        // Requiring it per line would make a bulk order for a single recipient absurd.
        const inherited = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          ShipToPersonID: person,
          Lines: [{ ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300 }],
        });
        Assert(inherited.Saved, `a seat should inherit the order's ship-to person: ${inherited.Message}`);
        const [sub] = await subscriptionsOf(ctx, inherited.Order.ID as string);
        Assert(SameID(sub.BeneficiaryPersonID, person), "the order's ship-to person benefits");

        // With no person anywhere — not on the line, the order's ship-to, or its customer — there
        // genuinely is nobody to benefit, and THAT is the failure worth reporting.
        const nobody = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, SubscriptionAction: "CreateNew" }],
        });
        Assert(!nobody.Saved, "with no person resolvable anywhere it must be refused");
        Assert(
          /no[nb]e was resolved|none was resolved|benefits a named person/i.test(nobody.Message),
          `the refusal should say the person could not be resolved, got: ${nobody.Message}`,
        );
      }),
  },
  {
    Id: "line-subscriber.LS7",
    Name: "LS7: an Organization-benefit type refuses to be held by a person alone",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const person = await makePerson(ctx, "Soloist");
        // No organization anywhere — there are no members to spread the benefit across.
        const result = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToPersonID: person,
          Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(!result.Saved, "an org-members benefit cannot be held by an individual");
        Assert(
          /organization/i.test(result.Message),
          `the refusal should name the problem, got: ${result.Message}`,
        );
      }),
  },
  {
    Id: "line-subscriber.LS8",
    Name: "LS8: an explicit RenewsSubscriptionID targets that subscription instead of searching",
    RequiresMutation: true,
    Fn: async (ctx) =>
      InRolledBackTransaction(ctx, async () => {
        const f = Fx();
        const personA = await makePerson(ctx, "SeatA");
        const personB = await makePerson(ctx, "SeatB");

        const initial = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            { ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, ShipToPersonID: personA },
            { ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, ShipToPersonID: personB },
          ],
        });
        Assert(initial.Saved, `confirm failed: ${initial.Message}`);
        const subs = await subscriptionsOf(ctx, initial.Order.ID as string);
        AssertEqual(subs.length, 2, "two seats to choose between");
        const target = subs.find((s) => SameID(s.BeneficiaryPersonID, personB))!;

        // Name B's subscription explicitly. Without the pointer the engine would resolve by
        // subscriber, and this line names NO person — so it would have found nothing and created a
        // third subscription rather than extending B's.
        const renewal = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [
            {
              ProductID: f.Products.SubSeat,
              Quantity: 1,
              UnitPrice: 300,
              RenewsSubscriptionID: target.ID,
            },
          ],
        });
        Assert(renewal.Saved, `renewal confirm failed: ${renewal.Message}`);

        const [renewed] = await subscriptionsOf(ctx, renewal.Order.ID as string);
        Assert(SameID(renewed.ID, target.ID), "the named subscription was extended");

        const terms = await TxQuery<{ TermNumber: number }>(
          ctx,
          `SELECT TermNumber FROM ${ORDERS_SCHEMA}.SubscriptionTerm
           WHERE SubscriptionID='${target.ID}' ORDER BY TermNumber`,
        );
        AssertEqual(terms.length, 2, "B's subscription now has two terms");

        const total = await TxQuery(
          ctx,
          `SELECT ID FROM ${ORDERS_SCHEMA}.Subscription
           WHERE ProductID='${f.Products.SubSeat}'
             AND HolderOrganizationID='${f.Customers.OrganizationID}'`,
        );
        AssertEqual(total.length, 2, "and no third subscription was created");
      }),
  },
];

/** Affiliate a person to an organization for a dated window. */
async function affiliate(
  ctx: IntegrationCheckContext,
  personID: string,
  organizationID: string,
  typeName: string,
  startDate: string,
): Promise<void> {
  // Resolved explicitly rather than by an inline subquery: a RelationshipType name that does not
  // match inserts a NULL FK and the check then fails somewhere far away, blaming the resolver.
  const type = await TxOne<{ ID: string }>(
    ctx,
    `SELECT ID FROM ${COMMON_SCHEMA}.RelationshipType WHERE Name='${typeName}'`,
  );
  Assert(type?.ID != null, `no RelationshipType named '${typeName}'`);
  // Same common-schema skew as makePerson above.
  await TxQuery(
    ctx,
    `INSERT INTO ${COMMON_SCHEMA}.Relationship
        (ID, RelationshipTypeID, FromPersonID, ToOrganizationID, Status, StartDate)
     VALUES ('${randomUUID()}','${type!.ID}','${personID}','${organizationID}','Active','${startDate}')`,
  );
}

/** Point the app setting at a value for the duration of a check. */
async function setSetting(ctx: IntegrationCheckContext, name: string, value: string): Promise<void> {
  OrdersSettings.SetOverride(name, value);
}

LineSubscriberChecks.push({
  Id: "line-subscriber.LS10",
  Name: "LS10: a person's organization is stamped from their affiliation as of the order date",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const person = await makePerson(ctx, "Affiliated");
      await affiliate(ctx, person, f.Customers.SecondOrganizationID, "Employee", "2020-01-01");

      // No organization anywhere on the order — only a person. The affiliation supplies it, and it
      // is STAMPED, so the order still says so after that person changes employer.
      const result = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToPersonID: person,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(result.Saved, `confirm failed: ${result.Message}`);

      const [sub] = await subscriptionsOf(ctx, result.Order.ID as string);
      Assert(
        SameID(sub.HolderOrganizationID, f.Customers.SecondOrganizationID),
        "the person's employer was stamped onto the subscription",
      );
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS11",
  Name: "LS11: with several affiliations the most recent wins; with none it stays a personal order",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();

      // A person can hold several at once — Relationship has no uniqueness constraint — so this is
      // normal rather than exceptional, and the rule must be stated rather than guessed.
      const multi = await makePerson(ctx, "Multi");
      await affiliate(ctx, multi, f.Customers.OrganizationID, "Employee", "2019-01-01");
      await affiliate(ctx, multi, f.Customers.SecondOrganizationID, "Employee", "2024-06-01");

      const chosen = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToPersonID: multi,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(chosen.Saved, `confirm failed: ${chosen.Message}`);
      const [multiSub] = await subscriptionsOf(ctx, chosen.Order.ID as string);
      Assert(
        SameID(multiSub.HolderOrganizationID, f.Customers.SecondOrganizationID),
        "the most recently started affiliation wins",
      );

      // Nobody affiliated: blank stays blank, which IS the personal order — no flag required.
      const solo = await makePerson(ctx, "Unaffiliated");
      const personal = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToPersonID: solo,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(personal.Saved, `personal order failed: ${personal.Message}`);
      const [personalSub] = await subscriptionsOf(ctx, personal.Order.ID as string);
      Assert(personalSub.HolderOrganizationID == null, "a personal order keeps a blank organization");
      Assert(SameID(personalSub.BeneficiaryPersonID, solo), "and the person is the subscriber");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS12",
  Name: "LS12: the setting governs it — off stamps nothing, and only listed relationship types qualify",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();

      try {
        // A VENDOR relationship must not make that organization the bill-to. Only the types listed in
        // the setting qualify, and the default is Employee alone.
        const vendor = await makePerson(ctx, "VendorOnly");
        await affiliate(ctx, vendor, f.Customers.SecondOrganizationID, "Vendor", "2020-01-01");
        const vendorOrder = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToPersonID: vendor,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(vendorOrder.Saved, `confirm failed: ${vendorOrder.Message}`);
        const [vendorSub] = await subscriptionsOf(ctx, vendorOrder.Order.ID as string);
        Assert(
          vendorSub.HolderOrganizationID == null,
          "a Vendor relationship must not be treated as an employer",
        );

        // Widening the setting is a DATA change — no release needed.
        await setSetting(ctx, "OrganizationAffiliationRelationshipTypes", "Employee,Vendor");
        const widened = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToPersonID: vendor,
          Lines: [{ ProductID: f.Products.SubMonthly, Quantity: 1, UnitPrice: 40 }],
        });
        Assert(widened.Saved, `confirm failed: ${widened.Message}`);
        const [widenedSub] = await subscriptionsOf(ctx, widened.Order.ID as string);
        Assert(
          SameID(widenedSub.HolderOrganizationID, f.Customers.SecondOrganizationID),
          "with Vendor listed, the affiliation now qualifies",
        );

        // And the master switch turns the whole inference off.
        await setSetting(ctx, "AutoPopulateOrganizationFromPerson", "false");
        await setSetting(ctx, "OrganizationAffiliationRelationshipTypes", "");
        const switchedOffPerson = await makePerson(ctx, "SwitchedOff");
        await affiliate(ctx, switchedOffPerson, f.Customers.OrganizationID, "Employee", "2020-01-01");
        const off = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToPersonID: switchedOffPerson,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        });
        Assert(off.Saved, `confirm failed: ${off.Message}`);
        const subs = await subscriptionsOf(ctx, off.Order.ID as string);
        const [offSub] = subs;
        Assert(
          offSub?.HolderOrganizationID == null,
          `with the setting off, only what the caller supplied is stored; subs count: ${subs.length}, offSub: ${JSON.stringify(offSub)}, setting: ${OrdersSettings.AutoPopulateOrganizationFromPerson}`,
        );
      } finally {
        const { OrdersSettings } = await import("@mj-biz-apps/orders-core-entities-server");
        OrdersSettings.ClearOverrides();
      }
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS9",
  Name: "LS9: across orders, a seat for a different person is new and a repeat for the same person is refused",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const personA = await makePerson(ctx, "AcrossA");
      const personB = await makePerson(ctx, "AcrossB");

      const first = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, ShipToPersonID: personA }],
      });
      Assert(first.Saved, `first confirm failed: ${first.Message}`);

      // A DIFFERENT person at the same organization. The seat type is RejectDuplicate, so this only
      // succeeds if the dedupe key is the (org, person) PAIR. Keyed on the org alone it would be
      // refused as a duplicate — which is exactly what blocked bulk seat purchases before D62.
      const second = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, ShipToPersonID: personB, SubscriptionAction: "CreateNew" }],
      });
      Assert(second.Saved, `a seat for a DIFFERENT person must be allowed: ${second.Message}`);

      const [subA] = await subscriptionsOf(ctx, first.Order.ID as string);
      const [subB] = await subscriptionsOf(ctx, second.Order.ID as string);
      Assert(!SameID(subA.ID, subB.ID), "two people, two subscriptions");

      // The SAME person again. RejectDuplicate must still bite — the pair matches this time.
      const repeat = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubSeat, Quantity: 1, UnitPrice: 300, ShipToPersonID: personA, SubscriptionAction: "CreateNew" }],
      });
      Assert(!repeat.Saved, "a second seat for the SAME person must be refused");
      Assert(
        /second concurrent subscription/i.test(repeat.Message),
        `the refusal should name the concurrency rule, got: ${repeat.Message}`,
      );
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS13",
  Name: "LS13: an org-held subscription bought with a contact person is found again — a re-order extends it",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // The reverse of LS5: the FIRST purchase names a contact, so the stored subscription carries
      // that person. The lookup required the stored person to be empty and missed it (#317), so the
      // re-order created a second membership for the same dates.
      const contact = await makePerson(ctx, "Contact");
      const first = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: contact,
        Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-07-01T00:00:00Z"),
      });
      Assert(first.Saved, `first confirm failed: ${first.Message}`);
      const [firstSub] = await subscriptionsOf(ctx, first.Order.ID as string);
      Assert(SameID(firstSub.BeneficiaryPersonID, contact), "the first subscription stores the contact");

      const second = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 1, UnitPrice: 1200, SubscriptionAction: "ExtendExisting" }],
        OrderDate: new Date("2026-08-01T00:00:00Z"),
      });
      Assert(second.Saved, `second confirm failed: ${second.Message}`);
      const [secondSub] = await subscriptionsOf(ctx, second.Order.ID as string);
      Assert(SameID(firstSub.ID, secondSub.ID), "the re-order extends the organization's membership");

      const all = await TxQuery(
        ctx,
        `SELECT ID FROM ${ORDERS_SCHEMA}.Subscription
         WHERE ProductID='${f.Products.SubCalendar}'
           AND HolderOrganizationID='${f.Customers.OrganizationID}'`,
      );
      AssertEqual(all.length, 1, "still exactly one company membership");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS14",
  Name: "LS14: a RejectDuplicate Holder type bought with no contact refuses a re-order naming one",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // SubFiscal is Holder + RejectDuplicate. Stored with no person, the subscription is the
      // organization's, so a re-order naming a contact matches it via OrNoPerson and must be
      // refused (#317, #845).
      const contact = await makePerson(ctx, "Contact");
      const first = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubFiscal, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-07-01T00:00:00Z"),
      });
      Assert(first.Saved, `first confirm failed: ${first.Message}`);

      const second = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: contact,
        Lines: [{ ProductID: f.Products.SubFiscal, Quantity: 1, UnitPrice: 1200, SubscriptionAction: "CreateNew" }],
        OrderDate: new Date("2026-08-01T00:00:00Z"),
      });
      Assert(!second.Saved, "the re-order must be refused by ConcurrencyMode=RejectDuplicate");
      Assert(
        /second concurrent subscription/i.test(second.Message),
        `the refusal should name the concurrency rule, got: ${second.Message}`,
      );
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS15",
  Name: "LS15: a Holder type keeps the person — a coworker at the same org gets their own subscription",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // SubRolling is Holder + ExtendExisting. The org is often inferred from the buyer's employer,
      // so an org being present does not make the org the holder. Keyed on the org alone, the
      // coworker's paid year was added to the first person's subscription and the coworker got none.
      const first = await makePerson(ctx, "HolderFirst");
      const coworker = await makePerson(ctx, "HolderCoworker");
      const buy = (person: string, day: string, action?: "ExtendExisting" | "CreateNew") =>
        ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          BillToPersonID: person,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200, SubscriptionAction: action }],
          OrderDate: new Date(`${day}T00:00:00Z`),
        });

      const a = await buy(first, "2026-07-01");
      Assert(a.Saved, `first confirm failed: ${a.Message}`);
      // The organization already holds the product through the first person: a new one is asked for.
      const b = await buy(coworker, "2026-07-15", "CreateNew");
      Assert(b.Saved, `coworker confirm failed: ${b.Message}`);
      const [subA] = await subscriptionsOf(ctx, a.Order.ID as string);
      const [subB] = await subscriptionsOf(ctx, b.Order.ID as string);
      Assert(!SameID(subA.ID, subB.ID), "two people at one org, two subscriptions");
      Assert(SameID(subB.BeneficiaryPersonID, coworker), "the coworker's subscription is the coworker's");

      // The same person again still finds their own and extends it.
      const again = await buy(first, "2026-08-01", "ExtendExisting");
      Assert(again.Saved, `re-order confirm failed: ${again.Message}`);
      const [subAgain] = await subscriptionsOf(ctx, again.Order.ID as string);
      Assert(SameID(subAgain.ID, subA.ID), "the first person's re-order extends their own subscription");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS16",
  Name: "LS16: an org's Holder subscription bought with no contact is extended by a re-order naming one",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // SubRolling is Holder + ExtendExisting. Stored with no person, the subscription is the
      // organization's, not a coworker's. Requiring the re-order's contact to match it missed it,
      // and the organization was sold a second subscription for the same dates.
      const contact = await makePerson(ctx, "LateContact");
      const first = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-01-15T00:00:00Z"),
      });
      Assert(first.Saved, `first confirm failed: ${first.Message}`);
      const [firstSub] = await subscriptionsOf(ctx, first.Order.ID as string);
      Assert(firstSub.BeneficiaryPersonID == null, "the first subscription stores no person");

      const second = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: contact,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200, SubscriptionAction: "ExtendExisting" }],
        OrderDate: new Date("2026-07-01T00:00:00Z"),
      });
      Assert(second.Saved, `second confirm failed: ${second.Message}`);
      const [secondSub] = await subscriptionsOf(ctx, second.Order.ID as string);
      Assert(SameID(firstSub.ID, secondSub.ID), "the re-order extends the organization's subscription");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS17",
  Name: "LS17: an org inferred from the person's employer does not find the org's no-contact subscription",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // The org's own subscription, bought with no contact.
      const orgOrder = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.SecondOrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-01-15T00:00:00Z"),
      });
      Assert(orgOrder.Saved, `org confirm failed: ${orgOrder.Message}`);
      const [orgSub] = await subscriptionsOf(ctx, orgOrder.Order.ID as string);

      // An employee buys for themselves, naming no organization. The employer is filled in, but
      // that does not make this the organization's purchase.
      const employee = await makePerson(ctx, "Employee");
      await affiliate(ctx, employee, f.Customers.SecondOrganizationID, "Employee", "2020-01-01");
      const own = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToPersonID: employee,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200, SubscriptionAction: "CreateNew" }],
        OrderDate: new Date("2026-07-01T00:00:00Z"),
      });
      Assert(own.Saved, `employee confirm failed: ${own.Message}`);
      const [ownSub] = await subscriptionsOf(ctx, own.Order.ID as string);
      Assert(!SameID(ownSub.ID, orgSub.ID), "the employee gets their own subscription");
      Assert(SameID(ownSub.BeneficiaryPersonID, employee), "and it is stored for them");
    }),
});

/** A new, unanswered line for `productID` with no ship-to, as a deal line or draft order holds it. */
const newLineFor = (productID: string): HoldingLine => ({
  ID: randomUUID(),
  LineNumber: 1,
  ProductID: productID,
  ShipToOrganizationID: null,
  ShipToPersonID: null,
  RenewsSubscriptionID: null,
  SubscriptionAction: null,
});

/** The first day of the month after next, so the term has not started whenever the suite runs. */
function futureStart(): string {
  const now = new Date();
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 2, 1)).toISOString().slice(0, 10);
}

LineSubscriberChecks.push({
  Id: "line-subscriber.LS18",
  Name: "LS18: a subscription sold to start in the future is found as held by the deal line and at close",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const start = futureStart();
      const sold = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200, ServicePeriodStart: start }],
      });
      Assert(sold.Saved, `confirm failed: ${sold.Message}`);
      const [sub] = await subscriptionsOf(ctx, sold.Order.ID as string);
      const facts = await TxOne<{ Status: string; StartDate: string | Date }>(
        ctx,
        `SELECT s.Status, MIN(t.StartDate) AS StartDate
         FROM ${ORDERS_SCHEMA}.Subscription s
         JOIN ${ORDERS_SCHEMA}.SubscriptionTerm t ON t.SubscriptionID = s.ID
         WHERE s.ID = '${sub.ID}'
         GROUP BY s.Status`,
      );
      Assert(new Date(facts.StartDate).getTime() > Date.now(), `the term starts in the future (${String(facts.StartDate)})`);

      const rv = ctx.Provider as unknown as IRunViewProvider;
      const subscriber = { OrganizationID: f.Customers.OrganizationID, PersonID: null };
      // The deal line editor's lookup.
      const holding = await FindExistingHolding(f.Products.SubRolling, subscriber, rv, ctx.User);
      Assert(
        SameID(holding?.SubscriptionID ?? null, sub.ID),
        `the deal line finds ${sub.SubscriptionNumber} (status ${facts.Status}) as held`,
      );

      // Close Won's check: a new line for the same product on the customer's next order is asked.
      const order = {
        ShipToOrganizationID: null,
        ShipToPersonID: null,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: null,
      };
      const unanswered = await FindUnansweredHeldLines(order, [newLineFor(f.Products.SubRolling)], rv, ctx.User);
      AssertEqual(unanswered.length, 1, "the close finds the unanswered line");
      Assert(SameID(unanswered[0].Holding.SubscriptionID, sub.ID), "and names the future-start subscription");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS19",
  Name: "LS19: a paused subscription counts as held and a canceled one does not",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const sold = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(sold.Saved, `confirm failed: ${sold.Message}`);
      const [sub] = await subscriptionsOf(ctx, sold.Order.ID as string);
      const rv = ctx.Provider as unknown as IRunViewProvider;
      const subscriber = { OrganizationID: f.Customers.OrganizationID, PersonID: null };

      await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.Subscription SET Status = 'Paused' WHERE ID = '${sub.ID}'`);
      const paused = await FindExistingHolding(f.Products.SubRolling, subscriber, rv, ctx.User);
      Assert(SameID(paused?.SubscriptionID ?? null, sub.ID), "a paused subscription is still held");

      await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.Subscription SET Status = 'Canceled' WHERE ID = '${sub.ID}'`);
      const canceled = await FindExistingHolding(f.Products.SubRolling, subscriber, rv, ctx.User);
      Assert(!canceled || !SameID(canceled.SubscriptionID, sub.ID), "a canceled subscription is not held");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS20",
  Name: "LS20: a product inheriting its subscription type is asked about at close",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const sold = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(sold.Saved, `confirm failed: ${sold.Message}`);
      const [sub] = await subscriptionsOf(ctx, sold.Order.ID as string);

      // Move the product's subscription type onto its product type, as a catalog loaded outside the
      // entity layer leaves it: the product names none and inherits the type's default.
      const product = await TxOne<{ ProductTypeID: string; SubscriptionTypeID: string }>(
        ctx,
        `SELECT ProductTypeID, SubscriptionTypeID FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${f.Products.SubRolling}'`,
      );
      await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.Product SET SubscriptionTypeID = NULL WHERE ID = '${f.Products.SubRolling}'`);
      await TxQuery(
        ctx,
        `UPDATE ${ORDERS_SCHEMA}.ProductType SET DefaultSubscriptionTypeID = '${product.SubscriptionTypeID}' WHERE ID = '${product.ProductTypeID}'`,
      );

      const rv = ctx.Provider as unknown as IRunViewProvider;
      const order = {
        ShipToOrganizationID: null,
        ShipToPersonID: null,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: null,
      };
      const unanswered = await FindUnansweredHeldLines(order, [newLineFor(f.Products.SubRolling)], rv, ctx.User);
      AssertEqual(unanswered.length, 1, "the close finds the unanswered line for an inheriting product");
      Assert(SameID(unanswered[0].Holding.SubscriptionID, sub.ID), `and names ${sub.SubscriptionNumber}`);

      // With no default on the product type either, the product is a one-time sale and is not asked.
      await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.ProductType SET DefaultSubscriptionTypeID = NULL WHERE ID = '${product.ProductTypeID}'`);
      const oneTime = await FindUnansweredHeldLines(order, [newLineFor(f.Products.SubRolling)], rv, ctx.User);
      AssertEqual(oneTime.length, 0, "a product with no subscription type anywhere is not asked");
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS21",
  Name: "LS21: confirm refuses a line for a held product until it says extend or new (golive #467)",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      const sold = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(sold.Saved, `confirm failed: ${sold.Message}`);
      const [sub] = await subscriptionsOf(ctx, sold.Order.ID as string);

      // No answer: the type's rule would move the line to the next term with nothing said.
      const unanswered = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
      });
      Assert(!unanswered.Saved, "a line for a held product with no answer must not confirm");
      Assert(unanswered.Message.includes("was not confirmed"), `the refusal says so: ${unanswered.Message}`);
      Assert(unanswered.Message.includes(sub.SubscriptionNumber), `and names ${sub.SubscriptionNumber}: ${unanswered.Message}`);

      // Each answer confirms.
      for (const action of ["ExtendExisting", "CreateNew"] as const) {
        const answered = await ConfirmOrder(ctx.User, {
          CompanyID: f.CoA.ID,
          BillToOrganizationID: f.Customers.OrganizationID,
          Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200, SubscriptionAction: action }],
        });
        Assert(answered.Saved, `a line answering ${action} confirms: ${answered.Message}`);
      }
    }),
});

LineSubscriberChecks.push({
  Id: "line-subscriber.LS22",
  Name: "LS22: an org's no-contact order under a Holder type creates the org's own subscription rather than extending a named person's seat",
  RequiresMutation: true,
  Fn: async (ctx) =>
    InRolledBackTransaction(ctx, async () => {
      const f = Fx();
      // SubRolling is Holder + ExtendExisting. When the first purchase names a person, that
      // subscription is that person's seat; a later order for the organization with no contact
      // person must create the organization's own subscription rather than extending the person's
      // seat (#845).
      const seatHolder = await makePerson(ctx, "SeatHolder");
      const first = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        BillToPersonID: seatHolder,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-01-15T00:00:00Z"),
      });
      Assert(first.Saved, `first confirm failed: ${first.Message}`);
      const [seatSub] = await subscriptionsOf(ctx, first.Order.ID as string);
      Assert(SameID(seatSub.BeneficiaryPersonID, seatHolder), "the first subscription is stored for the named person");

      const second = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
        OrderDate: new Date("2026-07-01T00:00:00Z"),
      });
      Assert(second.Saved, `second confirm failed: ${second.Message}`);
      const [orgSub] = await subscriptionsOf(ctx, second.Order.ID as string);
      Assert(!SameID(orgSub.ID, seatSub.ID), "the no-contact order creates the organization's own subscription");
      Assert(orgSub.BeneficiaryPersonID == null, "the organization's subscription stores no person");
    }),
});

for (const check of LineSubscriberChecks) {
  IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle("line-subscriber", {
  Setup: async (ctx) => {
    await CreateOrdersFixture(ctx);
  },
  Teardown: TeardownOrdersFixture,
});
