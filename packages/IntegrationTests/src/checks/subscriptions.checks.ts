/**
 * subscriptions.checks.ts — the `subscriptions` bundle (SB1–SB40).
 *
 * D45/D46: subscription rules are DATA. `SubscriptionType`'s columns decide when a term starts, how
 * long it runs, whether a partial period is prorated, what a repeat purchase does, and how the
 * revenue is sliced — and `SubscriptionBehavior` reads them. These checks drive the four seeded
 * types through a real confirm and assert the resulting `Subscription` / `SubscriptionTerm` rows and
 * ledger, because a rules engine that is only unit-tested proves the arithmetic and not the wiring.
 *
 * WHAT IT PROVES
 *   SB1   buying a subscription product materializes a Subscription + a term-1 SubscriptionTerm
 *   SB2   the term freezes the recognition type at purchase (later rule edits can't restate it)
 *   SB3   an immediate annual term runs purchase → purchase + 12 months − 1 day
 *   SB4   a Jan-1-anchored purchase produces a PARTIAL first term ending Dec 31
 *   SB5   …prorated: the term amount is reduced by the fraction of the year actually covered
 *   SB6   a ChargeFull anchored type takes the whole price for the partial window
 *   SB7   ConcurrencyMode=ExtendExisting appends term 2 starting the day the old one ends
 *   SB8   ConcurrencyMode=RejectDuplicate rejects the whole confirm on a second purchase
 *   SB9   SubscriberScope=Organization rejects an order that has no customer organization
 *   SB10  recognition entries anchor to the SUBSCRIPTION TERM, not the order line (D46)
 *   SB11  RecognitionCadence=Quarterly yields 4 slices a year, not 12
 *   SB12  a term start STATED on the line is honored, and the type computes the end from it
 *   SB13  a stated start in the future defers the term and every recognition entry with it
 *   SB14  each subscription line on one order carries its own term start
 *   SB15  a renewal ignores a stated start and continues where existing coverage ends
 *   SB16  a different band of the same family is refused while the holder has coverage (golive #276)
 *   SB17  …unless the line acknowledges it, which books a second subscription alongside
 *   SB18  a cancelled band still blocks until its coverage ends; a start after that confirms
 *   SB19  two bands on ONE order are checked against each other
 *   SB20  Orders.CheckCoverageOverlap reports what confirm will do, and writes nothing
 *   SB21  a product cannot join a subscription family of another company
 *   SB22  a band bought with no contact still blocks another band ordered naming one
 *   SB23  a product created on the server takes its product type's defaults (golive #277)
 *   SB24  a band inside a bundle is previewed on its own line; acknowledging it there confirms
 *   SB25  acknowledging the bundle line covers the band inside it, in a one-step confirm
 *   SB26  cancelling a held Immediate band first is offered, and a start after its access ends confirms (#470)
 *   SB27  two lines of one ExtendExisting product on ONE order make one subscription with contiguous terms
 *   SB28  two lines of one RejectDuplicate product on ONE order refuse the whole confirm
 *   SB29  two such lines on an order after two earlier extensions take the next two term numbers, in sequence
 *   SB30  running a band alongside needs a reason; the reason reaches a band inside a bundle (#511)
 *   SB31  a subscription bought at quantity 10 records 10 seats on its term, prorated or not (#589)
 *   SB32  a fractional quantity is refused; a one-person type records more than one seat on its term
 *   SB33  a confirmed subscription line keeps its subscription link and its term's service period
 *   SB34  a stated 6-month period is one 6-month term at the line price, recognized over 6 months (golive #338)
 *   SB35  a stated 13-month period is a 12-month and a 1-month term, recognized evenly over 13 months
 *   SB36  a stated 18-month period is a 12-month and a 6-month term
 *   SB37  a stated 24-month period is two 12-month terms, and the line keeps the stated end
 *   SB38  a stated 6-month line for a held product extends it by 6 months from the continuation date
 *   SB39  a length other than the type's term is raised for finance review; the type's own length is not
 *   SB40  the Overlapping Subscriptions query pairs SameProduct, SameFamily and SameCategory, flags
 *         LaterOverlapAcknowledged, and never pairs two different subscription families (#868)
 *
 * Deterministic. Every check runs inside a rolled-back transaction.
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
    COMMON_SCHEMA,
    CreateBundleItem,
    CreateOrdersFixture,
    CreateProductPrice,
    createViaEntity,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    SameID,
    TeardownOrdersFixture,
    TxMaybeOne,
    TxOne,
    TxQuery,
} from '../fixture.js';
import { randomUUID } from 'node:crypto';
import { BaseRemotableOperation, Metadata, RunQuery, type IRunQueryProvider } from '@memberjunction/core';
import { OrdersEngine, type mjBizAppsOrdersProductEntity } from '@mj-biz-apps/orders-entities';
import { MJGlobal } from '@memberjunction/global';
import { BuildOrder, ConfirmOrder, type OrderSpec } from '../order-builder.js';

/** Mid-year on purpose: every anchored type must then produce a PARTIAL first term. */
const JULY_1 = new Date('2026-07-01T00:00:00');

/**
 * The booking date the term-start checks turn on (D-TERMSTART): late in the month, so a term
 * derived from it is visibly wrong whenever the agreement says coverage starts on the 1st.
 */
const BOOKED_AUG_27 = new Date('2026-08-27T00:00:00');

interface TermRow {
    ID: string;
    SubscriptionID: string;
    TermNumber: number;
    StartDate: string;
    EndDate: string;
    Amount: number;
    IsProrated: boolean;
    ProrationFactor: number | null;
    Quantity: number;
    RevenueRecognitionTypeID: string;
    Status: string;
}

/** Confirm a one-line subscription order for the organization customer. */
async function buySubscription(
    ctx: IntegrationCheckContext,
    productKey: string,
    price: number,
    overrides: Partial<OrderSpec> = {},
    action?: 'ExtendExisting' | 'CreateNew',
) {
    const f = Fx();
    const result = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        OrderDate: JULY_1,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [{ ProductID: f.Products[productKey], Quantity: 1, UnitPrice: price, SubscriptionAction: action }],
        ...overrides,
    });
    return result;
}

/** A person to name as the order's contact. Written directly, as a referenced row. */
async function makeContact(ctx: IntegrationCheckContext, label: string): Promise<string> {
    const id = randomUUID();
    await TxQuery(ctx, `INSERT INTO ${COMMON_SCHEMA}.Person (ID, FirstName, LastName) VALUES ('${id}','${label}','${Fx().Run}')`);
    return id;
}

/** The terms bought by a given order, newest term last. */
async function termsForOrder(ctx: IntegrationCheckContext, orderID: string): Promise<TermRow[]> {
    return TxQuery<TermRow>(
        ctx,
        `SELECT st.* FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
         JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
         WHERE ol.OrderHeaderID = '${orderID}'
         ORDER BY st.TermNumber`,
    );
}

const isoDate = (v: string | Date) => new Date(v).toISOString().slice(0, 10);
/** Confirm refuses a line marked to run alongside without a reason (bizapps-orders#511). */
const RUN_ALONGSIDE_REASON = 'Both bands run until the renewal date';

interface EntryRow {
    EntryType: string;
    EffectiveDate: string;
}

/**
 * Every journal entry this order produced — the booking entry, whose origin is the line, and the
 * recognition entries, whose origin is the term (D46). Both are needed together here: the point
 * of a stated term start is that these two sets carry DIFFERENT dates.
 */
async function entriesForOrder(ctx: IntegrationCheckContext, orderID: string): Promise<EntryRow[]> {
    return TxQuery<EntryRow>(
        ctx,
        `SELECT (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) AS EntryType,
                je.EffectiveDate
         FROM ${ACCT_SCHEMA}.vwJournalEntries je
         WHERE je.LinkedRecordID IN (SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}')
            OR je.LinkedRecordID IN (
                 SELECT st.ID FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
                 JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
                 WHERE ol.OrderHeaderID = '${orderID}')
         ORDER BY je.EffectiveDate`,
    );
}

/** Subscriptions this organization holds to a product, live or not. */
async function subscriptionsFor(ctx: IntegrationCheckContext, productKey: string) {
    const f = Fx();
    return TxQuery<{ ID: string; Status: string }>(
        ctx,
        `SELECT ID, Status FROM ${ORDERS_SCHEMA}.Subscription
         WHERE ProductID = '${f.Products[productKey]}'
           AND HolderOrganizationID = '${f.Customers.OrganizationID}'`,
    );
}

/** The subscriptions an order's lines point at, distinct. */
async function subscriptionIDsForOrder(ctx: IntegrationCheckContext, orderID: string): Promise<string[]> {
    const rows = await TxQuery<{ SubscriptionID: string }>(
        ctx,
        `SELECT DISTINCT SubscriptionID FROM ${ORDERS_SCHEMA}.OrderLine
         WHERE OrderHeaderID = '${orderID}' AND SubscriptionID IS NOT NULL`,
    );
    return rows.map((r) => r.SubscriptionID);
}

/** The day after a term ends: where the next contiguous term must start. */
function dayAfter(end: string | Date): string {
    const d = new Date(end);
    d.setDate(d.getDate() + 1);
    return isoDate(d);
}

/** Run a remote operation the way the client does, returning its payload. */
async function runOperation<TOut>(ctx: IntegrationCheckContext, key: string, input: Record<string, unknown>): Promise<TOut> {
    const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<Record<string, unknown>, TOut>>(
        BaseRemotableOperation,
        key,
    );
    Assert(op != null, `'${key}' is not registered`);
    const result = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
    Assert(result.Success, `${key} did not execute: ${result.ErrorMessage ?? result.ResultCode ?? 'unknown'}`);
    Assert(result.Output != null, `${key} returned no payload`);
    return result.Output as TOut;
}

/** Put the premium band into the world's bundle, priced so selling the bundle at 500 needs no concession. */
async function bundleWithBand(ctx: IntegrationCheckContext): Promise<void> {
    const f = Fx();
    await CreateProductPrice(ctx, f.Products.BundleA, 500);
    await CreateBundleItem(ctx, f.Products.BundleA, f.Products.SubTierPremium, { SortOrder: 30 });
}

interface OverlapPreview {
    Lines: {
        OrderLineID: string;
        Outcome: string;
        Message: string;
        Overlaps: { SubscriptionID: string | null; CoverageStart: string; CoverageEnd: string }[];
    }[];
}

/**
 * Confirm one SubRolling line (annual, 12-month terms, monthly recognition) at its engine price of
 * 1,200 with a stated service period, and read back what the confirm made of it (golive #338).
 */
async function buyStatedPeriod(
    ctx: IntegrationCheckContext,
    start: string,
    end: string,
    action?: 'ExtendExisting' | 'CreateNew',
) {
    const f = Fx();
    const result = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        OrderDate: JULY_1,
        BillToOrganizationID: f.Customers.OrganizationID,
        Lines: [
            {
                ProductID: f.Products.SubRolling,
                Quantity: 1,
                UnitPrice: 1200,
                ServicePeriodStart: start,
                ServicePeriodEnd: end,
                SubscriptionAction: action,
            },
        ],
    });
    Assert(result.Saved, `confirm failed: ${result.Message}`);
    const orderID = result.Order.ID as string;
    const terms = await termsForOrder(ctx, orderID);
    const line = await TxOne<{ ServicePeriodStart: string; ServicePeriodEnd: string; LineTotalNet: number }>(
        ctx,
        `SELECT ServicePeriodStart, ServicePeriodEnd, LineTotalNet FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`,
    );
    const releases = await TxQuery<{ EffectiveDate: string; TermID: string; D: number }>(
        ctx,
        `SELECT je.EffectiveDate, je.LinkedRecordID AS TermID,
                (SELECT SUM(DebitAmount) FROM ${ACCT_SCHEMA}.JournalEntryLine WHERE JournalEntryID = je.ID) AS D
         FROM ${ACCT_SCHEMA}.vwJournalEntries je
         WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition'
           AND je.LinkedRecordID IN (${terms.map((t) => `'${t.ID}'`).join(',') || "''"})
         ORDER BY je.EffectiveDate`,
    );
    return { result, terms, line, releases };
}

/** The stated period's terms, recognition and line, checked against what was asked for. */
function assertStatedPeriod(
    got: Awaited<ReturnType<typeof buyStatedPeriod>>,
    expectedTerms: string[],
    months: number,
): void {
    AssertEqual(
        JSON.stringify(got.terms.map((t) => `${isoDate(t.StartDate)}..${isoDate(t.EndDate)}`)),
        JSON.stringify(expectedTerms),
        'one term per year of the stated period, the last one partial',
    );
    AssertEqual(
        JSON.stringify(got.terms.map((t) => Number(t.TermNumber))),
        JSON.stringify(expectedTerms.map((_, i) => i + 1)),
        'term numbers in sequence',
    );
    Assert(got.terms.every((t) => !t.IsProrated), 'a stated period is not prorated');
    AssertEqual(Number(got.line.LineTotalNet), 1200, 'the line keeps its price');
    AssertEqual(
        Math.round(got.terms.reduce((a, t) => a + Number(t.Amount), 0) * 100) / 100,
        1200,
        "the terms' amounts add up to the line",
    );
    AssertEqual(isoDate(got.line.ServicePeriodStart), isoDate(got.terms[0].StartDate), 'the line starts with its first term');
    AssertEqual(
        isoDate(got.line.ServicePeriodEnd),
        isoDate(got.terms[got.terms.length - 1].EndDate),
        'the line ends with its last term, on the stated end',
    );
    AssertEqual(got.releases.length, months, 'one recognition entry for each stated month');
    AssertEqual(new Set(got.releases.map((r) => isoDate(r.EffectiveDate).slice(0, 7))).size, months, 'in distinct months');
    AssertEqual(
        Math.round(got.releases.reduce((a, r) => a + Number(r.D), 0) * 100) / 100,
        1200,
        'recognition adds up to the line',
    );
    const monthly = 1200 / months;
    Assert(
        got.releases.every((r) => Math.abs(Number(r.D) - monthly) <= 0.1),
        `every month recognizes about ${monthly.toFixed(2)}: ${JSON.stringify(got.releases.map((r) => Number(r.D)))}`,
    );
}

export const SubscriptionChecks: NamedCheck[] = [
    {
        Id: 'subscriptions.SB1',
        Name: 'SB1: buying a subscription product materializes a Subscription and its first term',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const result = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const terms = await termsForOrder(ctx, result.Order.ID as string);
                AssertEqual(terms.length, 1, 'terms created');
                AssertEqual(Number(terms[0].TermNumber), 1, 'term number');
                AssertEqual(terms[0].Status, 'Active', 'term status');

                const sub = await TxOne<{
                    SubscriptionNumber: string;
                    Status: string;
                    CompanyID: string;
                    HolderOrganizationID: string;
                    SubscriptionTypeID: string;
                }>(
                    ctx,
                    `SELECT SubscriptionNumber, Status, CompanyID, HolderOrganizationID, SubscriptionTypeID
                     FROM ${ORDERS_SCHEMA}.Subscription WHERE ID = '${terms[0].SubscriptionID}'`,
                );
                Assert(
                    /^SUB-\d{6}$/.test(sub.SubscriptionNumber),
                    `SubscriptionNumber must be SUB-{6 digits}, got '${sub.SubscriptionNumber}'`,
                );
                AssertEqual(sub.Status, 'Active', 'subscription status');
                Assert(
                    SameID(sub.CompanyID, f.CoA.ID),
                    "the subscription must belong to the PRODUCT's company (D6)",
                );
                Assert(SameID(sub.HolderOrganizationID, f.Customers.OrganizationID), 'subscriber');
            }),
    },
    {
        Id: 'subscriptions.SB2',
        Name: 'SB2: the term freezes the recognition type at purchase',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const result = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const terms = await termsForOrder(ctx, result.Order.ID as string);

                // The FROZEN copy must equal what the product said AT PURCHASE — this is what makes
                // a later product edit unable to retroactively restate booked revenue (D45).
                const product = await TxOne<{ RevenueRecognitionTypeID: string }>(
                    ctx,
                    `SELECT RevenueRecognitionTypeID FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${f.Products.SubRolling}'`,
                );
                Assert(
                    SameID(terms[0].RevenueRecognitionTypeID, product.RevenueRecognitionTypeID),
                    'the term must freeze the product\'s recognition type as it was at purchase',
                );
                Assert(
                    SameID(terms[0].RevenueRecognitionTypeID, f.RevRecTypeIDs.get('EvenOverTime')),
                    'the rolling subscription must be straight-line',
                );
            }),
    },
    {
        Id: 'subscriptions.SB3',
        Name: 'SB3: an immediate annual term runs from the purchase date for twelve months',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const result = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                AssertEqual(isoDate(term.StartDate), '2026-07-01', 'term start (StartMode=Immediate)');
                AssertEqual(isoDate(term.EndDate), '2027-06-30', 'term end (12 months, inclusive)');
                AssertEqual(Number(term.Amount), 1200, 'nothing is prorated for a rolling type');
                Assert(!term.IsProrated, 'a rolling term is never prorated');
            }),
    },
    {
        Id: 'subscriptions.SB4',
        Name: 'SB4: a calendar-anchored purchase produces a partial first term ending at the anchor',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const result = await buySubscription(ctx, 'SubCalendar', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                // Anchor is Jan 1. Bought Jul 1 → the stub term runs to Dec 31, and the NEXT term
                // will start on the anchor. That is the whole point of an anchored type.
                AssertEqual(isoDate(term.StartDate), '2026-07-01', 'partial term start');
                AssertEqual(isoDate(term.EndDate), '2026-12-31', 'partial term ends the day before the anchor');
            }),
    },
    {
        Id: 'subscriptions.SB5',
        Name: 'SB5: a prorated partial term bills the fraction, on the line as well as the term',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const result = await buySubscription(ctx, 'SubCalendar', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                Assert(term.IsProrated, 'PartialPeriodMode=Prorate must mark the term prorated');
                // Jul 1 → Dec 31 inclusive is 184 days of a 365-day year.
                const expectedFactor = 184 / 365;
                const factor = Number(term.ProrationFactor);
                Assert(
                    Math.abs(factor - expectedFactor) < 1e-5,
                    `proration factor ${factor} should be ~${expectedFactor.toFixed(6)} (184/365 days)`,
                );

                // PRORATION MUST REACH THE ORDER LINE. If only the term recorded the reduction, the
                // customer would be invoiced the full 1200 for six months of coverage and the
                // booking entry would never reconcile with what the schedule recognizes.
                const line = await TxOne<{ Quantity: number; LineTotalNet: number }>(
                    ctx,
                    `SELECT Quantity, LineTotalNet FROM ${ORDERS_SCHEMA}.OrderLine
                     WHERE OrderHeaderID = '${result.Order.ID}'`,
                );
                Assert(
                    Math.abs(Number(line.Quantity) - factor) < 1e-3,
                    `the line quantity ${line.Quantity} must carry the proration (~${factor.toFixed(4)}), not stay at 1`,
                );

                // The three numbers that must agree or deferred revenue never clears to zero:
                // what was billed (line net), what the term says, and what the schedule recognizes.
                AssertEqual(Number(term.Amount), Number(line.LineTotalNet), 'term amount equals the line net');
                Assert(Number(term.Amount) < 1200, 'a prorated term must cost less than a full one');

                const released = await TxOne<{ Total: number }>(
                    ctx,
                    `SELECT SUM(jel.DebitAmount) AS Total
                     FROM ${ACCT_SCHEMA}.vwJournalEntries je
                     JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
                     WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition' AND je.LinkedRecordID = '${term.ID}'
                       AND jel.DebitAmount > 0`,
                );
                AssertEqual(
                    Math.round(Number(released.Total) * 100) / 100,
                    Number(term.Amount),
                    'the recognition schedule releases exactly the prorated amount',
                );
            }),
    },
    {
        Id: 'subscriptions.SB6',
        Name: 'SB6: a ChargeFull anchored type charges the whole price for the partial window',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Fiscal-year type: Jul 1 anchor, ChargeFull, organization-only.
                // Bought ON the anchor date, so the next anchor is a year out and the term is full.
                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, Fx().Products.SubFiscal, 900);
                const result = await buySubscription(ctx, 'SubFiscal', 900);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                Assert(!term.IsProrated, 'ChargeFull must never prorate');
                AssertEqual(Number(term.Amount), 900, 'the customer pays full freight');
                AssertEqual(isoDate(term.StartDate), '2026-07-01', 'term start');
                AssertEqual(isoDate(term.EndDate), '2027-06-30', 'a full fiscal year');
            }),
    },
    {
        Id: 'subscriptions.SB7',
        Name: 'SB7: a repeat purchase on an ExtendExisting type appends a contiguous second term',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const first = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [term1] = await termsForOrder(ctx, first.Order.ID as string);

                const second = await buySubscription(ctx, 'SubRolling', 1200, {}, 'ExtendExisting');
                Assert(second.Saved, `second confirm failed: ${second.Message}`);
                const [term2] = await termsForOrder(ctx, second.Order.ID as string);

                Assert(
                    SameID(term2.SubscriptionID, term1.SubscriptionID),
                    'the second purchase must EXTEND the same subscription, not create another',
                );
                AssertEqual(Number(term2.TermNumber), 2, 'the new term number');

                // Contiguous, non-overlapping: term 2 starts the day after term 1 ends.
                const dayAfter = new Date(term1.EndDate);
                dayAfter.setDate(dayAfter.getDate() + 1);
                AssertEqual(
                    isoDate(term2.StartDate),
                    isoDate(dayAfter),
                    'term 2 starts the day after term 1 ends — no gap, no overlap',
                );
                AssertEqual(Number(term2.Amount), 1200, 'an extension is never prorated');
            }),
    },
    {
        Id: 'subscriptions.SB8',
        Name: 'SB8: a RejectDuplicate type refuses a second concurrent purchase',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, Fx().Products.SubFiscal, 900);
                const first = await buySubscription(ctx, 'SubFiscal', 900);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);

                // Asked for a new one, the type's rule still refuses a second concurrent subscription.
                const second = await buySubscription(ctx, 'SubFiscal', 900, {}, 'CreateNew');
                Assert(!second.Saved, 'the second purchase must be REJECTED by ConcurrencyMode=RejectDuplicate');
                Assert(
                    /second concurrent subscription/i.test(second.Message),
                    `the rejection should name the concurrency rule, got: ${second.Message}`,
                );

                // A rules rejection fails the WHOLE confirm — no order, no orphan term.
                const orphans = await TxQuery(
                    ctx,
                    `SELECT st.ID FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
                     JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
                     WHERE ol.OrderHeaderID = '${second.Order.ID}'`,
                );
                AssertEqual(orphans.length, 0, 'terms left behind by the rejected confirm');

                const subs = await TxQuery(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.Subscription
                     WHERE ProductID = '${f.Products.SubFiscal}'
                       AND HolderOrganizationID = '${f.Customers.OrganizationID}'`,
                );
                AssertEqual(subs.length, 1, 'still exactly one subscription for this (customer, product)');
            }),
    },
    {
        Id: 'subscriptions.SB9',
        Name: 'SB9: an organization-only type rejects an order with no customer organization',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // SubFiscal is SubscriberScope=Organization; buy it for a PERSON instead.
                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, Fx().Products.SubFiscal, 900);
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: f.Customers.PersonID,
                    Lines: [{ ProductID: f.Products.SubFiscal, Quantity: 1, UnitPrice: 900 }],
                });
                Assert(!result.Saved, 'an organization-only subscription must reject an individual buyer');
                Assert(
                    /organization-only/i.test(result.Message),
                    `the rejection should name the scope rule, got: ${result.Message}`,
                );
            }),
    },
    {
        Id: 'subscriptions.SB10',
        Name: 'SB10: recognition entries anchor to the subscription term, not the order line',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const result = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                const releases = await TxQuery<{ LinkedRecordID: string; LinkedEntity: string }>(
                    ctx,
                    `SELECT je.LinkedRecordID, e.Name AS LinkedEntity
                     FROM ${ACCT_SCHEMA}.vwJournalEntries je
                     JOIN __mj.Entity e ON e.ID = je.LinkedEntityID
                     WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition' AND je.LinkedRecordID = '${term.ID}'`,
                );
                AssertEqual(releases.length, 12, 'monthly releases anchored to the term');
                Assert(
                    releases.every((r) => r.LinkedEntity === SUBSCRIPTION_TERM_ENTITY),
                    `release origin entity: ${JSON.stringify([...new Set(releases.map((r) => r.LinkedEntity))])}`,
                );

                // The BOOKING entry still points at the order line — the sale is what an auditor
                // drills into; only the recognition follows the term (D46).
                const booking = await TxOne<{ LinkedEntity: string }>(
                    ctx,
                    `SELECT e.Name AS LinkedEntity
                     FROM ${ACCT_SCHEMA}.vwJournalEntries je
                     JOIN __mj.Entity e ON e.ID = je.LinkedEntityID
                     WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'OrderBooking'
                       AND je.LinkedRecordID IN (
                           SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${result.Order.ID}')`,
                );
                AssertEqual(booking.LinkedEntity, ORDER_LINE_ENTITY, 'booking entry origin');
            }),
    },
    {
        Id: 'subscriptions.SB11',
        Name: 'SB11: a quarterly recognition cadence yields four slices a year, not twelve',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // SubFiscal recognizes Quarterly over a 12-month term.
                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, Fx().Products.SubFiscal, 900);
                const result = await buySubscription(ctx, 'SubFiscal', 900);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const [term] = await termsForOrder(ctx, result.Order.ID as string);

                const releases = await TxQuery<{ D: number }>(
                    ctx,
                    `SELECT (SELECT SUM(DebitAmount) FROM ${ACCT_SCHEMA}.JournalEntryLine
                             WHERE JournalEntryID = je.ID) AS D
                     FROM ${ACCT_SCHEMA}.vwJournalEntries je
                     WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition' AND je.LinkedRecordID = '${term.ID}'`,
                );
                AssertEqual(releases.length, 4, 'quarterly slices over a 12-month term');
                AssertEqual(
                    Math.round(releases.reduce((t, r) => t + Number(r.D), 0) * 100) / 100,
                    900,
                    'quarterly slices still sum to the term amount',
                );

                // And the monthly type over the same span gives 12 — proving the count follows the
                // CADENCE COLUMN and is not a coincidence of the term length.
                const monthly = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(monthly.Saved, `monthly confirm failed: ${monthly.Message}`);
                const [monthlyTerm] = await termsForOrder(ctx, monthly.Order.ID as string);
                const monthlyReleases = await TxQuery(
                    ctx,
                    `SELECT ID FROM ${ACCT_SCHEMA}.vwJournalEntries
                     WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = EntryTypeID) = 'RevenueRecognition' AND LinkedRecordID = '${monthlyTerm.ID}'`,
                );
                AssertEqual(monthlyReleases.length, 12, 'monthly slices over the same 12-month span');
            }),
    },
    {
        Id: 'subscriptions.SB12',
        Name: 'SB12: a term start stated on the line is honored, and the type computes the end from it',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // THE CASE THIS BUNDLE EXISTS FOR (D-TERMSTART). An order booked 8/27 selling a
                // membership the agreement says runs 8/1-7/31. Before this rule the term was forced
                // onto the order date and recognition began in the wrong month; the stated dates
                // were read by nobody and overwritten twice.
                //
                // The stated end is the type's own twelve months; a different stated end is honored
                // too (SB34-SB38, golive #338).
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: BOOKED_AUG_27,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [
                        {
                            ProductID: f.Products.SubRolling,
                            Quantity: 1,
                            UnitPrice: 1200,
                            ServicePeriodStart: '2026-08-01',
                            ServicePeriodEnd: '2027-07-31',
                        },
                    ],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const [term] = await termsForOrder(ctx, result.Order.ID as string);
                AssertEqual(isoDate(term.StartDate), '2026-08-01', 'the term starts on the stated date');
                AssertEqual(isoDate(term.EndDate), '2027-07-31', 'twelve months measured from the stated start');

                // The line ends up holding the SETTLED term, which here begins on the very date
                // that was typed.
                const line = await TxOne<{ ServicePeriodStart: string; ServicePeriodEnd: string }>(
                    ctx,
                    `SELECT ServicePeriodStart, ServicePeriodEnd FROM ${ORDERS_SCHEMA}.OrderLine
                     WHERE OrderHeaderID = '${result.Order.ID}'`,
                );
                AssertEqual(isoDate(line.ServicePeriodStart), isoDate(term.StartDate), 'line start equals the term');
                AssertEqual(isoDate(line.ServicePeriodEnd), isoDate(term.EndDate), 'line end equals the term');

                // THE BOOKING DATE IS UNTOUCHED. This is the whole point of separating the two
                // facts: the sale was booked 8/27 and the ledger must still say so, while the
                // revenue is earned across the term that starts 8/1.
                const entries = await entriesForOrder(ctx, result.Order.ID as string);
                const booking = entries.find((e) => e.EntryType === 'OrderBooking');
                Assert(!!booking, 'the order booked a journal entry');
                AssertEqual(isoDate(booking!.EffectiveDate), '2026-08-27', 'booking entry keeps the ORDER date');

                const releases = entries.filter((e) => e.EntryType === 'RevenueRecognition');
                AssertEqual(releases.length, 12, 'monthly recognition across the term');
                AssertEqual(
                    isoDate(releases[0].EffectiveDate),
                    '2026-08-01',
                    'recognition starts in the month the TERM starts',
                );
            }),
    },
    {
        Id: 'subscriptions.SB13',
        Name: 'SB13: a stated term start in the future defers the term and every recognition entry',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // The other direction, and the one with a real accounting consequence: nothing may
                // be recognized before coverage begins. A term forced onto the 8/27 order date
                // would have earned August revenue for a membership that starts in September.
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: BOOKED_AUG_27,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [
                        {
                            ProductID: f.Products.SubRolling,
                            Quantity: 1,
                            UnitPrice: 1200,
                            ServicePeriodStart: '2026-09-01',
                        },
                    ],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const [term] = await termsForOrder(ctx, result.Order.ID as string);
                AssertEqual(isoDate(term.StartDate), '2026-09-01', 'term start');
                AssertEqual(isoDate(term.EndDate), '2027-08-31', 'term end');

                const entries = await entriesForOrder(ctx, result.Order.ID as string);
                const booking = entries.find((e) => e.EntryType === 'OrderBooking');
                AssertEqual(isoDate(booking!.EffectiveDate), '2026-08-27', 'booking entry keeps the ORDER date');

                const early = entries
                    .filter((e) => e.EntryType === 'RevenueRecognition')
                    .filter((e) => isoDate(e.EffectiveDate) < '2026-09-01');
                AssertEqual(early.length, 0, 'no revenue is recognized before coverage begins');
            }),
    },
    {
        Id: 'subscriptions.SB14',
        Name: 'SB14: each subscription line on one order carries its own term start',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Per-LINE, not per-order. One order can sell two memberships that begin on
                // different dates, and a rule keyed to the order date cannot express that at all.
                // The third line states nothing and must still derive from the order date, so this
                // also proves the default and an override coexist on one confirm.
                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, Fx().Products.SubFiscal, 900);
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: BOOKED_AUG_27,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [
                        {
                            ProductID: f.Products.SubRolling,
                            Quantity: 1,
                            UnitPrice: 1200,
                            ServicePeriodStart: '2026-08-01',
                        },
                        {
                            ProductID: f.Products.SubMonthly,
                            Quantity: 1,
                            UnitPrice: 100,
                            ServicePeriodStart: '2027-01-01',
                        },
                        { ProductID: f.Products.SubFiscal, Quantity: 1, UnitPrice: 900 },
                    ],
                });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const rows = await TxQuery<{ ProductID: string; StartDate: string }>(
                    ctx,
                    `SELECT ol.ProductID, st.StartDate
                     FROM ${ORDERS_SCHEMA}.SubscriptionTerm st
                     JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.ID = st.OrderLineID
                     WHERE ol.OrderHeaderID = '${result.Order.ID}'`,
                );
                AssertEqual(rows.length, 3, 'one term per subscription line');

                const startFor = (productID: string) =>
                    isoDate(rows.find((r) => SameID(r.ProductID, productID))!.StartDate);
                AssertEqual(startFor(f.Products.SubRolling), '2026-08-01', 'line 1 honors its own start');
                AssertEqual(startFor(f.Products.SubMonthly), '2027-01-01', 'line 2 honors a different start');
                AssertEqual(
                    startFor(f.Products.SubFiscal),
                    '2026-08-27',
                    'line 3 states none and still derives from the order date',
                );
            }),
    },
    {
        Id: 'subscriptions.SB15',
        Name: 'SB15: a renewal still begins the day after existing coverage, whatever start it states',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [term1] = await termsForOrder(ctx, first.Order.ID as string);
                AssertEqual(isoDate(term1.EndDate), '2027-06-30', 'the term being renewed');

                // Coverage may neither overlap nor gap, so the extension has to start where the
                // existing term ends — a stated start cannot move it, and the confirm must NOT be
                // refused over a field the customer never sees.
                const renewal = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: BOOKED_AUG_27,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [
                        {
                            ProductID: f.Products.SubRolling,
                            Quantity: 1,
                            UnitPrice: 1200,
                            RenewsSubscriptionID: term1.SubscriptionID,
                            ServicePeriodStart: '2026-08-01',
                        },
                    ],
                });
                Assert(renewal.Saved, `renewal confirm failed: ${renewal.Message}`);

                const [term2] = await termsForOrder(ctx, renewal.Order.ID as string);
                AssertEqual(Number(term2.TermNumber), 2, 'the renewal is term 2 of the same subscription');
                Assert(SameID(term2.SubscriptionID, term1.SubscriptionID), 'same subscription');
                AssertEqual(isoDate(term2.StartDate), '2027-07-01', 'the day after existing coverage ends');
                AssertEqual(isoDate(term2.EndDate), '2028-06-30', 'a full term from there');
            }),
    },
    {
        Id: 'subscriptions.SB16',
        Name: 'SB16: a different band of the same family is refused while the holder has coverage',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);

                // The bands are different products, so the product-keyed lookup finds nothing and
                // ExtendExisting never engages. The family is what connects them.
                const second = await buySubscription(ctx, 'SubTierPremium', 500);
                Assert(!second.Saved, 'a second band overlapping live coverage must be REFUSED under ExtendExisting');
                Assert(/family Tiered Membership \(MEM-TIER\)/.test(second.Message), `the refusal should name the family, got: ${second.Message}`);
                Assert(
                    /2026-07-01 to 2027-06-30/.test(second.Message),
                    `the refusal should name the overlapping coverage, got: ${second.Message}`,
                );
                Assert(
                    /Start this band after 2027-06-30, or mark the line to run alongside it\./.test(second.Message),
                    `the refusal should say how to proceed, got: ${second.Message}`,
                );
                // AnnualRolling cancels at the end of the term, so cancelling first would not clear it.
                Assert(!/cancel/.test(second.Message), `an EndOfTerm band must not be offered cancel-first, got: ${second.Message}`);

                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 0, 'no second subscription left behind');
                AssertEqual((await subscriptionsFor(ctx, 'SubTierStandard')).length, 1, 'the existing band is untouched');
            }),
    },
    {
        Id: 'subscriptions.SB17',
        Name: 'SB17: an acknowledged overlap books a second subscription alongside the first',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);

                const second = await buySubscription(ctx, 'SubTierPremium', 500, {
                    Lines: [{ ProductID: f.Products.SubTierPremium, Quantity: 1, UnitPrice: 500, AcknowledgesCoverageOverlap: true, CoverageOverlapReason: RUN_ALONGSIDE_REASON }],
                });
                Assert(second.Saved, `an acknowledged overlap must confirm: ${second.Message}`);

                const [term] = await termsForOrder(ctx, second.Order.ID as string);
                AssertEqual(Number(term.TermNumber), 1, 'a different band starts its own subscription');
                AssertEqual(isoDate(term.StartDate), '2026-07-01', 'the new band covers the same dates');
                AssertEqual((await subscriptionsFor(ctx, 'SubTierStandard')).length, 1, 'the first band stays live');
            }),
    },
    {
        Id: 'subscriptions.SB18',
        Name: 'SB18: a cancelled band still blocks until its coverage ends; a start after that confirms',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [term1] = await termsForOrder(ctx, first.Order.ID as string);

                // Cancelling marks the subscription Canceled at once, but the term still runs to its
                // end, so the holder is still covered and a second band would still bill twice.
                const cancelled = await runOperation<{ Success: boolean; Message?: string }>(ctx, 'Orders.CancelSubscription', {
                    SubscriptionID: term1.SubscriptionID,
                    RequestDate: '2026-07-01',
                });
                Assert(cancelled.Success, `cancel failed: ${cancelled.Message}`);

                const refused = await buySubscription(ctx, 'SubTierPremium', 500);
                Assert(!refused.Saved, 'a band overlapping a cancelled band that is still running must be refused');
                const coveredThrough = /Start this band after (\d{4}-\d{2}-\d{2})/.exec(refused.Message)?.[1];
                AssertEqual(coveredThrough, isoDate(term1.EndDate), 'the refusal names the day the cancelled coverage ends');

                const nextDay = new Date(`${coveredThrough}T00:00:00Z`);
                nextDay.setUTCDate(nextDay.getUTCDate() + 1);
                const after = await buySubscription(ctx, 'SubTierPremium', 500, {
                    Lines: [
                        {
                            ProductID: f.Products.SubTierPremium,
                            Quantity: 1,
                            UnitPrice: 500,
                            ServicePeriodStart: isoDate(nextDay),
                        },
                    ],
                });
                Assert(after.Saved, `a band starting after the cancelled coverage must confirm: ${after.Message}`);
                const [term2] = await termsForOrder(ctx, after.Order.ID as string);
                AssertEqual(isoDate(term2.StartDate), isoDate(nextDay), 'the new band starts where the old coverage ended');
            }),
    },
    {
        Id: 'subscriptions.SB19',
        Name: 'SB19: two bands of one family on the same order are checked against each other',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const both = await buySubscription(ctx, 'SubTierStandard', 300, {
                    Lines: [
                        { ProductID: f.Products.SubTierStandard, Quantity: 1, UnitPrice: 300 },
                        { ProductID: f.Products.SubTierPremium, Quantity: 1, UnitPrice: 500 },
                    ],
                });
                Assert(!both.Saved, 'two overlapping bands on one order must be refused');
                Assert(
                    /another line of this order/.test(both.Message),
                    `the refusal should name the sibling line, got: ${both.Message}`,
                );
                AssertEqual((await subscriptionsFor(ctx, 'SubTierStandard')).length, 0, 'the refused confirm leaves no subscription');
            }),
    },
    {
        Id: 'subscriptions.SB20',
        Name: 'SB20: Orders.CheckCoverageOverlap reports what confirm will do, and writes nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [term1] = await termsForOrder(ctx, first.Order.ID as string);

                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.SubTierPremium, Quantity: 1, UnitPrice: 500 }],
                });
                Assert(await draft.Order.Save(), `draft save failed: ${draft.Order.LatestResult?.CompleteMessage}`);

                const preview = await runOperation<OverlapPreview>(ctx, 'Orders.CheckCoverageOverlap', {
                    OrderHeaderID: draft.Order.ID,
                });
                AssertEqual(preview.Lines.length, 1, 'one overlapping line');
                const [row] = preview.Lines;
                Assert(SameID(row.OrderLineID, draft.Lines[0].ID), 'the row names the line');
                AssertEqual(row.Outcome, 'NeedsAck', 'ExtendExisting refuses unless acknowledged');
                Assert(SameID(row.Overlaps[0].SubscriptionID ?? '', term1.SubscriptionID), 'the overlap names the existing subscription');
                AssertEqual(row.Overlaps[0].CoverageStart, '2026-07-01', 'overlap start');
                AssertEqual(row.Overlaps[0].CoverageEnd, '2027-06-30', 'overlap end');

                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 0, 'the preview created nothing');
                const status = await TxOne<{ Status: string }>(
                    ctx,
                    `SELECT Status FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID = '${draft.Order.ID}'`,
                );
                AssertEqual(status?.Status, 'Draft', 'the preview did not confirm the order');
            }),
    },
    {
        Id: 'subscriptions.SB21',
        Name: "SB21: a product cannot join a subscription family of another company",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // The world's family belongs to the first company; the other company's product
                // must not be able to join it, or the overlap check would never see it.
                const family = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.SubscriptionFamily WHERE Code = 'MEM-TIER' AND CompanyID = '${f.CoA.ID}'`,
                );
                Assert(!!family, 'the MEM-TIER family is in the world');
                const other = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT TOP 1 ID FROM ${ORDERS_SCHEMA}.Product WHERE CompanyID = '${f.CoB.ID}' ORDER BY SKU`,
                );
                Assert(!!other, 'the second company has a product');

                const product = await new Metadata().GetEntityObject<mjBizAppsOrdersProductEntity>(PRODUCT_ENTITY, ctx.User);
                Assert(await product.Load(other!.ID), 'load the other company\'s product');
                product.SubscriptionFamilyID = family!.ID;
                Assert(!(await product.Save()), 'a product in another company must not join the family');
                Assert(
                    /belongs to another company/.test(product.LatestResult?.CompleteMessage ?? ''),
                    `the refusal should say why, got: ${product.LatestResult?.CompleteMessage}`,
                );
            }),
    },
    {
        Id: 'subscriptions.SB22',
        Name: 'SB22: a band bought with no contact still blocks another band ordered naming one',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The organization is stated on both orders, so the first band, stored with no
                // person, is the organization's and cannot be a coworker's personal subscription.
                const contact = await makeContact(ctx, 'BandContact');
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);

                const second = await buySubscription(ctx, 'SubTierPremium', 500, { BillToPersonID: contact });
                Assert(!second.Saved, 'a second band overlapping the organization\'s coverage must be refused');
                Assert(/family Tiered Membership \(MEM-TIER\)/.test(second.Message), `the refusal should name the family, got: ${second.Message}`);
                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 0, 'no second subscription left behind');
            }),
    },
    {
        Id: 'subscriptions.SB23',
        Name: "SB23: a product created on the server takes its product type's defaults",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // A loader states only the type. The server's product class must still fill the
                // revenue recognition type (NOT NULL), the subscription type and taxability.
                const type = await TxOne<{ ID: string }>(ctx, `SELECT ID FROM ${ORDERS_SCHEMA}.ProductType WHERE Code = 'Membership'`);
                const evenOverTime = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.RevenueRecognitionType WHERE Code = 'EvenOverTime'`,
                );
                const annualRolling = await TxOne<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ORDERS_SCHEMA}.SubscriptionType WHERE Code = 'AnnualRolling'`,
                );
                const category = await TxOne<{ ProductCategoryID: string }>(
                    ctx,
                    `SELECT ProductCategoryID FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${f.Products.SubTierStandard}'`,
                );
                Assert(!!type && !!evenOverTime && !!annualRolling && !!category, 'the Membership type, its defaults and a category exist');

                const product = await new Metadata().GetEntityObject<mjBizAppsOrdersProductEntity>(PRODUCT_ENTITY, ctx.User);
                product.NewRecord();
                product.CompanyID = f.CoA.ID;
                product.ProductCategoryID = category!.ProductCategoryID;
                product.Name = `Server-created membership ${f.Run}`;
                product.SKU = `SB23-${f.Run}`;
                product.ProductTypeID = type!.ID;
                Assert(await product.Save(), `a product stating only its type must save: ${product.LatestResult?.CompleteMessage}`);
                Assert(SameID(product.RevenueRecognitionTypeID, evenOverTime!.ID), 'the type\'s revenue recognition type was filled in');
                Assert(SameID(product.SubscriptionTypeID, annualRolling!.ID), 'the type\'s subscription type was filled in');
                AssertEqual(product.IsTaxable, true, 'the type\'s taxability was filled in');
            }),
    },
    {
        Id: 'subscriptions.SB24',
        Name: 'SB24: a band sold inside a bundle is previewed on its own line, and acknowledging it there confirms',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                await bundleWithBand(ctx);

                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 500 }],
                });
                Assert(await draft.Order.Save(), `draft save failed: ${draft.Order.LatestResult?.CompleteMessage}`);

                const band = draft.Order.Lines.Items.find((l) => SameID(l.ProductID, f.Products.SubTierPremium));
                Assert(!!band && !!band.ParentOrderLineID, 'the draft save expanded the bundle, band included');

                const preview = await runOperation<OverlapPreview>(ctx, 'Orders.CheckCoverageOverlap', {
                    OrderHeaderID: draft.Order.ID,
                });
                AssertEqual(preview.Lines.length, 1, 'one overlapping line');
                Assert(SameID(preview.Lines[0].OrderLineID, band!.ID), 'the overlap is reported on the band\'s own line');
                AssertEqual(preview.Lines[0].Outcome, 'NeedsAck', 'ExtendExisting refuses unless acknowledged');

                // What the editor does when the box is ticked: set the flag on that line and save.
                band!.AcknowledgesCoverageOverlap = true;
                band!.CoverageOverlapReason = RUN_ALONGSIDE_REASON;
                Assert(await draft.Order.Save(), `re-save failed: ${draft.Order.LatestResult?.CompleteMessage}`);
                const bands = await TxQuery<{ AcknowledgesCoverageOverlap: boolean }>(
                    ctx,
                    `SELECT AcknowledgesCoverageOverlap FROM ${ORDERS_SCHEMA}.OrderLine
                     WHERE OrderHeaderID = '${draft.Order.ID}' AND ProductID = '${f.Products.SubTierPremium}'`,
                );
                AssertEqual(bands.length, 1, 'the re-save did not expand the bundle a second time');
                AssertEqual(bands[0].AcknowledgesCoverageOverlap, true, 'the acknowledgment survived the re-save');

                draft.Order.Status = 'Confirmed';
                Assert(await draft.Order.Save(), `an acknowledged band inside a bundle must confirm: ${draft.Order.LatestResult?.CompleteMessage}`);
                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 1, 'the band booked its own subscription');
                AssertEqual((await subscriptionsFor(ctx, 'SubTierStandard')).length, 1, 'the first band stays live');
            }),
    },
    {
        Id: 'subscriptions.SB25',
        Name: 'SB25: acknowledging the bundle line covers the band inside it, confirmed in one step',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                await bundleWithBand(ctx);

                const refused = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 500 }],
                });
                Assert(!refused.Saved, 'an unacknowledged band inside a bundle is refused');
                Assert(/Tiered Membership — Premium overlaps coverage/.test(refused.Message), `the refusal names the band, got: ${refused.Message}`);

                const booked = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 500, AcknowledgesCoverageOverlap: true, CoverageOverlapReason: RUN_ALONGSIDE_REASON }],
                });
                Assert(booked.Saved, `the bundle line's acknowledgment must reach the band: ${booked.Message}`);
                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 1, 'the band booked its own subscription');
            }),
    },
    {
        Id: 'subscriptions.SB26',
        Name: 'SB26: cancelling a held Immediate band first is offered, and a start after its access ends confirms',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // CalendarYear cancels Immediate with a 30-day grace period: cancelling ends coverage
                // on the cancellation date, and access (which the overlap check reads) 30 days later.
                const first = await buySubscription(ctx, 'SubTierBasic', 200);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [term1] = await termsForOrder(ctx, first.Order.ID as string);
                const sub = await TxOne<{ SubscriptionNumber: string }>(
                    ctx,
                    `SELECT SubscriptionNumber FROM ${ORDERS_SCHEMA}.Subscription WHERE ID = '${term1.SubscriptionID}'`,
                );
                Assert(!!sub?.SubscriptionNumber, 'the held band has a subscription number');

                const refused = await buySubscription(ctx, 'SubTierPremium', 500);
                Assert(!refused.Saved, 'a second band overlapping live coverage must be refused');
                Assert(
                    refused.Message.includes(
                        `cancel ${sub!.SubscriptionNumber} first and start it 31 days after the cancellation date, ` +
                            'once its 30-day grace period ends',
                    ),
                    `the refusal should offer cancelling the Immediate band first, got: ${refused.Message}`,
                );

                const cancelled = await runOperation<{ Success: boolean; Message?: string }>(ctx, 'Orders.CancelSubscription', {
                    SubscriptionID: term1.SubscriptionID,
                    RequestDate: '2026-07-01',
                });
                Assert(cancelled.Success, `cancel failed: ${cancelled.Message}`);

                const after = await buySubscription(ctx, 'SubTierPremium', 500, {
                    Lines: [{ ProductID: f.Products.SubTierPremium, Quantity: 1, UnitPrice: 500, ServicePeriodStart: '2026-08-01' }],
                });
                Assert(after.Saved, `a band starting 31 days after an Immediate cancellation must confirm: ${after.Message}`);
                const [term2] = await termsForOrder(ctx, after.Order.ID as string);
                AssertEqual(isoDate(term2.StartDate), '2026-08-01', 'the new band starts the day after access ends');
            }),
    },
    {
        // Adversarial case C15 (docs/adversarial-order-cases.md): the extend-or-create decision is
        // made for every line before any subscription is written, so the second line used to see
        // nothing in the database and create a duplicate with the same term.
        Id: 'subscriptions.SB27',
        Name: 'SB27: two lines of one ExtendExisting product on ONE order make one subscription with contiguous terms',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const line = { ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 };
                const result = await buySubscription(ctx, 'SubRolling', 1200, { Lines: [line, { ...line }] });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const subs = await subscriptionIDsForOrder(ctx, result.Order.ID as string);
                AssertEqual(subs.length, 1, 'both lines point at ONE subscription, not two');

                const terms = await termsForOrder(ctx, result.Order.ID as string);
                AssertEqual(terms.length, 2, 'one term per line');
                const [first, second] = terms;
                Assert(SameID(first.SubscriptionID, second.SubscriptionID), 'both terms belong to the same subscription');
                AssertEqual(Number(second.TermNumber), Number(first.TermNumber) + 1, 'the second line takes the next term number');
                AssertEqual(isoDate(second.StartDate), dayAfter(first.EndDate), 'the second term starts the day after the first ends');
            }),
    },
    {
        // Adversarial case C16, within one order: RejectDuplicate must see the sibling line, not
        // only subscriptions already in the database.
        Id: 'subscriptions.SB28',
        Name: 'SB28: two lines of one RejectDuplicate product on ONE order refuse the whole confirm',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Without this the refusal could come from a subscription already in the database,
                // which SB8 covers, and this check would pass without proving the within-order case.
                const held = (await subscriptionsFor(ctx, 'SubFiscal')).filter((s) => s.Status === 'Active');
                AssertEqual(held.length, 0, 'precondition: the customer holds no active SubFiscal subscription');

                // SubFiscal's engine price, so the stated 900 is not a concession the confirm gate holds.
                await CreateProductPrice(ctx, f.Products.SubFiscal, 900);
                const line = { ProductID: f.Products.SubFiscal, Quantity: 1, UnitPrice: 900 };
                const result = await buySubscription(ctx, 'SubFiscal', 900, { Lines: [line, { ...line }] });
                Assert(!result.Saved, 'a second line of a RejectDuplicate product on the same order must be refused');
                Assert(
                    /second concurrent subscription/i.test(result.Message),
                    `the refusal should name the concurrency rule, got: ${result.Message}`,
                );

                // The refusal fails the WHOLE confirm: neither line leaves a subscription or a term.
                AssertEqual((await subscriptionsFor(ctx, 'SubFiscal')).length, 0, 'no subscription written');
                if (result.Order.ID) {
                    AssertEqual((await termsForOrder(ctx, result.Order.ID as string)).length, 0, 'no term written');
                }
            }),
    },
    {
        // Adversarial case C17, order C: after orders A and B, one order with two lines. Both lines
        // used to read the same latest term end and number, giving two terms with one number and
        // one start.
        Id: 'subscriptions.SB29',
        Name: 'SB29: two lines after two earlier extensions take the next two term numbers, in sequence',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const orderA = await buySubscription(ctx, 'SubMonthly', 24);
                Assert(orderA.Saved, `order A failed: ${orderA.Message}`);
                const orderB = await buySubscription(ctx, 'SubMonthly', 24, {}, 'ExtendExisting');
                Assert(orderB.Saved, `order B failed: ${orderB.Message}`);
                const [termB] = await termsForOrder(ctx, orderB.Order.ID as string);

                const line = { ProductID: f.Products.SubMonthly, Quantity: 1, UnitPrice: 24, SubscriptionAction: 'ExtendExisting' as const };
                const orderC = await buySubscription(ctx, 'SubMonthly', 24, { Lines: [line, { ...line }] });
                Assert(orderC.Saved, `order C failed: ${orderC.Message}`);
                const termsC = await termsForOrder(ctx, orderC.Order.ID as string);
                AssertEqual(termsC.length, 2, 'one term per line of order C');
                const [c1, c2] = termsC;

                for (const t of termsC) {
                    Assert(SameID(t.SubscriptionID, termB.SubscriptionID), 'order C extends the subscription A and B built');
                }
                AssertEqual(Number(c1.TermNumber), Number(termB.TermNumber) + 1, 'order C\'s first term follows B\'s');
                AssertEqual(Number(c2.TermNumber), Number(termB.TermNumber) + 2, 'order C\'s second term follows its first');
                AssertEqual(isoDate(c1.StartDate), dayAfter(termB.EndDate), 'C\'s first term starts the day after B\'s ends');
                AssertEqual(isoDate(c2.StartDate), dayAfter(c1.EndDate), 'C\'s second term starts the day after its first ends');

                const dupes = await TxQuery<{ TermNumber: number }>(
                    ctx,
                    `SELECT TermNumber FROM ${ORDERS_SCHEMA}.SubscriptionTerm
                     WHERE SubscriptionID = '${termB.SubscriptionID}'
                     GROUP BY TermNumber HAVING COUNT(*) > 1`,
                );
                AssertEqual(dupes.length, 0, 'no term number appears twice on the subscription');
            }),
    },
    {
        Id: 'subscriptions.SB30',
        Name: 'SB30: running a band alongside needs a reason; the reason reaches a band inside a bundle',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const first = await buySubscription(ctx, 'SubTierStandard', 300);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);

                const blank = await buySubscription(ctx, 'SubTierPremium', 500, {
                    Lines: [{ ProductID: f.Products.SubTierPremium, Quantity: 1, UnitPrice: 500, AcknowledgesCoverageOverlap: true, CoverageOverlapReason: '   ' }],
                });
                Assert(!blank.Saved, 'an acknowledged overlap with a blank reason must be refused');
                Assert(/gives no reason/.test(blank.Message), `the refusal asks for a reason, got: ${blank.Message}`);
                AssertEqual((await subscriptionsFor(ctx, 'SubTierPremium')).length, 0, 'no second subscription left behind');

                await bundleWithBand(ctx);
                const booked = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    Lines: [{ ProductID: f.Products.BundleA, Quantity: 1, UnitPrice: 500, AcknowledgesCoverageOverlap: true, CoverageOverlapReason: RUN_ALONGSIDE_REASON }],
                });
                Assert(booked.Saved, `a bundle line with a reason must confirm: ${booked.Message}`);
                const bands = await TxQuery<{ CoverageOverlapReason: string | null }>(
                    ctx,
                    `SELECT CoverageOverlapReason FROM ${ORDERS_SCHEMA}.OrderLine
                     WHERE OrderHeaderID = '${booked.Order.ID}' AND ProductID = '${f.Products.SubTierPremium}'`,
                );
                AssertEqual(bands.length, 1, 'the bundle expanded its band');
                AssertEqual(bands[0].CoverageOverlapReason, RUN_ALONGSIDE_REASON, 'the band carries the bundle line\'s reason');
            }),
    },
    {
        Id: 'subscriptions.SB31',
        Name: 'SB31: a subscription bought at quantity 10 records 10 seats on its term, prorated or not',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // A rolling type: no proration, so line and term both say 10.
                const rolling = await buySubscription(ctx, 'SubRolling', 1200, {
                    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 10, UnitPrice: 1200 }],
                });
                Assert(rolling.Saved, `rolling confirm failed: ${rolling.Message}`);
                const [rollingTerm] = await termsForOrder(ctx, rolling.Order.ID as string);
                AssertEqual(Number(rollingTerm.Quantity), 10, 'an unprorated term records the 10 seats');

                // An anchored type bought mid-year: the line's quantity is scaled to price the short
                // period, and the term must still say 10 — the line can no longer count seats.
                const anchored = await buySubscription(ctx, 'SubCalendar', 1200, {
                    Lines: [{ ProductID: f.Products.SubCalendar, Quantity: 10, UnitPrice: 1200 }],
                });
                Assert(anchored.Saved, `anchored confirm failed: ${anchored.Message}`);
                const [term] = await termsForOrder(ctx, anchored.Order.ID as string);
                Assert(term.IsProrated, 'precondition: the anchored term is prorated');
                AssertEqual(Number(term.Quantity), 10, 'the prorated term records the 10 seats bought');
                const line = await TxOne<{ Quantity: number }>(
                    ctx,
                    `SELECT Quantity FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${anchored.Order.ID}'`,
                );
                Assert(Number(line.Quantity) < 10, `the line carries the proration (${line.Quantity}), which is why the term holds the count`);
            }),
    },
    {
        Id: 'subscriptions.SB32',
        Name: 'SB32: a fractional quantity is refused; a one-person type records more than one seat',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const half = await buySubscription(ctx, 'SubRolling', 1200, {
                    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 2.5, UnitPrice: 1200 }],
                });
                Assert(!half.Saved, 'a quantity of 2.5 seats must be refused');
                Assert(half.Message.includes('whole seats'), `the refusal names whole seats, got: ${half.Message}`);

                const person = await makeContact(ctx, 'SeatHolder');
                const seats = await buySubscription(ctx, 'SubSeat', 300, {
                    Lines: [{ ProductID: f.Products.SubSeat, Quantity: 2, UnitPrice: 300, ShipToPersonID: person }],
                });
                Assert(seats.Saved, `two seats on one line of a one-person type confirm: ${seats.Message}`);
                const [seatTerm] = await termsForOrder(ctx, seats.Order.ID as string);
                AssertEqual(Number(seatTerm.Quantity), 2, 'the term records both seats');
            }),
    },
    {
        // Booking writes the line again after the subscription step has linked it: the journal entry
        // stamp and the running totals. Both used to save a copy loaded before the link existed, and
        // the full-row update put SubscriptionID and the service period back as they were.
        Id: 'subscriptions.SB33',
        Name: "SB33: a confirmed subscription line keeps its subscription link and its term's service period",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const line = { ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 };
                const result = await buySubscription(ctx, 'SubRolling', 1200, { Lines: [line, { ...line }] });
                Assert(result.Saved, `confirm failed: ${result.Message}`);

                const rows = await TxQuery<{
                    ID: string;
                    SubscriptionID: string | null;
                    ServicePeriodStart: string | null;
                    ServicePeriodEnd: string | null;
                    JournalEntryID: string | null;
                    TermSubscriptionID: string;
                    TermStart: string;
                    TermEnd: string;
                }>(
                    ctx,
                    `SELECT ol.ID, ol.SubscriptionID, ol.ServicePeriodStart, ol.ServicePeriodEnd, ol.JournalEntryID,
                            st.SubscriptionID AS TermSubscriptionID, st.StartDate AS TermStart, st.EndDate AS TermEnd
                     FROM ${ORDERS_SCHEMA}.OrderLine ol
                     JOIN ${ORDERS_SCHEMA}.SubscriptionTerm st ON st.OrderLineID = ol.ID
                     WHERE ol.OrderHeaderID = '${result.Order.ID}'`,
                );
                AssertEqual(rows.length, 2, 'one term per line');
                for (const r of rows) {
                    Assert(r.JournalEntryID != null, 'the line was stamped with its booking entry');
                    Assert(
                        SameID(r.SubscriptionID, r.TermSubscriptionID),
                        `the line links to its term's subscription, got ${r.SubscriptionID}`,
                    );
                    Assert(r.ServicePeriodStart != null && r.ServicePeriodEnd != null, 'the line carries a service period');
                    AssertEqual(isoDate(r.ServicePeriodStart!), isoDate(r.TermStart), "the line's period starts with its term");
                    AssertEqual(isoDate(r.ServicePeriodEnd!), isoDate(r.TermEnd), "the line's period ends with its term");

                    // The order the caller still holds says the same, and has nothing left to write.
                    const held = result.Order.Lines.Items.find((l) => SameID(l.ID, r.ID));
                    Assert(held != null, 'the confirmed line is in the order the caller holds');
                    Assert(SameID(held!.SubscriptionID, r.SubscriptionID), 'the held line carries the subscription link');
                    Assert(SameID(held!.JournalEntryID, r.JournalEntryID), 'the held line carries the booking entry');
                    Assert(!held!.Dirty, 'the held line is not dirty after the confirm');
                }
            }),
    },
    {
        Id: 'subscriptions.SB34',
        Name: 'SB34: a stated 6-month period is one 6-month term at the line price, recognized over 6 months',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const got = await buyStatedPeriod(ctx, '2026-07-01', '2026-12-31');
                assertStatedPeriod(got, ['2026-07-01..2026-12-31'], 6);
            }),
    },
    {
        Id: 'subscriptions.SB35',
        Name: 'SB35: a stated 13-month period is a 12-month and a 1-month term, recognized evenly over 13 months',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const got = await buyStatedPeriod(ctx, '2026-07-01', '2027-07-31');
                assertStatedPeriod(got, ['2026-07-01..2027-06-30', '2027-07-01..2027-07-31'], 13);
                AssertEqual(
                    JSON.stringify(got.terms.map((t) => Number(t.Amount))),
                    JSON.stringify([1107.69, 92.31]),
                    'each term carries its months of the price',
                );
            }),
    },
    {
        Id: 'subscriptions.SB36',
        Name: 'SB36: a stated 18-month period is a 12-month and a 6-month term',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const got = await buyStatedPeriod(ctx, '2026-07-01', '2027-12-31');
                assertStatedPeriod(got, ['2026-07-01..2027-06-30', '2027-07-01..2027-12-31'], 18);
            }),
    },
    {
        Id: 'subscriptions.SB37',
        Name: 'SB37: a stated 24-month period is two 12-month terms, and the subscription runs to the stated end',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const got = await buyStatedPeriod(ctx, '2026-07-01', '2028-06-30');
                assertStatedPeriod(got, ['2026-07-01..2027-06-30', '2027-07-01..2028-06-30'], 24);
                Assert(SameID(got.terms[0].SubscriptionID, got.terms[1].SubscriptionID), 'both terms belong to one subscription');

                // Each term recognizes its own year, anchored to it.
                for (const term of got.terms) {
                    AssertEqual(got.releases.filter((r) => SameID(r.TermID, term.ID)).length, 12, `term ${term.TermNumber} recognizes 12 months`);
                }
            }),
    },
    {
        Id: 'subscriptions.SB38',
        Name: 'SB38: a stated 6-month line for a held product extends it by 6 months from the continuation date',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const first = await buySubscription(ctx, 'SubRolling', 1200);
                Assert(first.Saved, `first confirm failed: ${first.Message}`);
                const [held] = await termsForOrder(ctx, first.Order.ID as string);
                AssertEqual(isoDate(held.EndDate), '2027-06-30', 'the held coverage');

                // Stated 2026-07-01 to 2026-12-31: six months. The subscriber already holds the
                // product, so the line extends it; it used to become a 12-month term a year later.
                const got = await buyStatedPeriod(ctx, '2026-07-01', '2026-12-31', 'ExtendExisting');
                AssertEqual(got.terms.length, 1, 'one term');
                const [term] = got.terms;
                Assert(SameID(term.SubscriptionID, held.SubscriptionID), 'it extends the held subscription');
                AssertEqual(Number(term.TermNumber), 2, 'as term 2');
                AssertEqual(isoDate(term.StartDate), '2027-07-01', 'starting the day after the held coverage');
                AssertEqual(isoDate(term.EndDate), '2027-12-31', 'and running the six months stated');
                AssertEqual(got.releases.length, 6, 'recognized over those six months');
                AssertEqual(isoDate(got.line.ServicePeriodEnd), '2027-12-31', 'the line shows the moved end');

                // The moved dates are on the subscription's Extended event, where the order reads them.
                const event = await TxOne<{ EventData: string }>(
                    ctx,
                    `SELECT TOP 1 EventData FROM ${ORDERS_SCHEMA}.SubscriptionEvent
                     WHERE SubscriptionID = '${held.SubscriptionID}' AND EventType = 'Extended'
                       AND RelatedOrderHeaderID = '${got.result.Order.ID}'`,
                );
                const data = JSON.parse(event.EventData) as { RequestedStartDate?: string; TermStartDate?: string; TermEndDate?: string };
                AssertEqual(data.RequestedStartDate, '2026-07-01', 'the stated start is recorded');
                AssertEqual(data.TermStartDate, '2027-07-01', 'with the start it got');
                AssertEqual(data.TermEndDate, '2027-12-31', 'and the end it got');
            }),
    },
    {
        Id: 'subscriptions.SB39',
        Name: "SB39: a length other than the type's term is raised for finance review; the type's own length is not",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Accounting seeds its finance exception types as metadata; create this one when the
                // database has not got it yet. Its Code is all the raise looks for.
                const existing = await TxMaybeOne<{ ID: string }>(
                    ctx,
                    `SELECT ID FROM ${ACCT_SCHEMA}.FinanceExceptionType WHERE Code='SUBSCRIPTION_TERM_LENGTH'`,
                );
                if (!existing) {
                    await createViaEntity(ctx, FINANCE_EXCEPTION_TYPE_ENTITY, {
                        Code: 'SUBSCRIPTION_TERM_LENGTH',
                        Name: 'IT subscription term length',
                        OwningApp: 'orders',
                        IsActive: 1,
                        Configuration: '{}',
                    });
                }
                const exceptionsFor = (orderID: string) =>
                    TxQuery<{ Amount: number; Summary: string; DedupeKey: string }>(
                        ctx,
                        `SELECT fe.Amount, fe.Summary, fe.DedupeKey FROM ${ACCT_SCHEMA}.FinanceException fe
                         JOIN ${ACCT_SCHEMA}.FinanceExceptionType t ON t.ID = fe.FinanceExceptionTypeID
                         WHERE t.Code = 'SUBSCRIPTION_TERM_LENGTH'
                           AND fe.SourceRecordID IN (SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}')`,
                    );

                // SubRolling's list price is the 1,200 the lines carry, so they are priced unchanged.
                await CreateProductPrice(ctx, Fx().Products.SubRolling, 1200);
                const thirteen = await buyStatedPeriod(ctx, '2026-07-01', '2027-07-31');
                const raised = await exceptionsFor(thirteen.result.Order.ID as string);
                AssertEqual(raised.length, 1, '13 months on a 12-month type is raised');
                AssertEqual(Number(raised[0].Amount), 100, 'the month given away, at the list rate');
                Assert(raised[0].Summary.includes('1 month is not charged for'), `summary: ${raised[0].Summary}`);

                const twelve = await buyStatedPeriod(ctx, '2027-08-01', '2028-07-31', 'ExtendExisting');
                AssertEqual((await exceptionsFor(twelve.result.Order.ID as string)).length, 0, '12 months raises nothing');
            }),
    },
    {
        Id: 'subscriptions.SB40',
        Name: 'SB40: Overlapping Subscriptions query pairs SameProduct, SameFamily and SameCategory, flags LaterOverlapAcknowledged, and excludes two different families',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const holderSameProduct = await makeContact(ctx, 'OverlapSameProduct');
                const holderSameFamilyAck = await makeContact(ctx, 'OverlapSameFamilyAck');
                const holderSameFamilyUnack = await makeContact(ctx, 'OverlapSameFamilyUnack');
                const holderSameCategory = await makeContact(ctx, 'OverlapSameCategory');
                const holderTwoFamilies = await makeContact(ctx, 'OverlapTwoFamilies');

                // 1. SameProduct: two concurrent subscriptions to SubRolling for the same person.
                const sp1 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameProduct,
                    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
                });
                Assert(sp1.Saved, `SameProduct first confirm failed: ${sp1.Message}`);
                const sp2 = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameProduct,
                    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
                });
                sp2.Lines[0].SubscriptionAction = 'CreateNew';
                sp2.Order.Status = 'Confirmed';
                Assert(await sp2.Order.Save(), `SameProduct second confirm failed: ${sp2.Order.LatestResult?.CompleteMessage}`);

                // 2. SameFamily with AcknowledgesCoverageOverlap: SubTierStandard + SubTierPremium.
                const sfAck1 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameFamilyAck,
                    Lines: [{ ProductID: f.Products.SubTierStandard, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(sfAck1.Saved, `SameFamily ack first confirm failed: ${sfAck1.Message}`);
                const sfAck2 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameFamilyAck,
                    Lines: [
                        {
                            ProductID: f.Products.SubTierPremium,
                            Quantity: 1,
                            UnitPrice: 500,
                            AcknowledgesCoverageOverlap: true,
                            CoverageOverlapReason: RUN_ALONGSIDE_REASON,
                        },
                    ],
                });
                Assert(sfAck2.Saved, `SameFamily ack second confirm failed: ${sfAck2.Message}`);

                // 3. SameFamily unacknowledged: an overlap where the later line does not carry AcknowledgesCoverageOverlap.
                const sfUnack1 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameFamilyUnack,
                    Lines: [{ ProductID: f.Products.SubTierStandard, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(sfUnack1.Saved, `SameFamily unack first confirm failed: ${sfUnack1.Message}`);
                const sfUnack2 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameFamilyUnack,
                    Lines: [
                        {
                            ProductID: f.Products.SubTierPremium,
                            Quantity: 1,
                            UnitPrice: 500,
                            AcknowledgesCoverageOverlap: true,
                            CoverageOverlapReason: RUN_ALONGSIDE_REASON,
                        },
                    ],
                });
                Assert(sfUnack2.Saved, `SameFamily unack second confirm failed: ${sfUnack2.Message}`);
                await TxQuery(
                    ctx,
                    `UPDATE ${ORDERS_SCHEMA}.OrderLine SET AcknowledgesCoverageOverlap = 0, CoverageOverlapReason = NULL WHERE OrderHeaderID = '${sfUnack2.Order.ID}'`,
                );

                // 4. SameCategory: SubRolling (no family) + SubTierStandard (MEM-TIER family), both in MEM-INDIV on AnnualRolling.
                const sc1 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameCategory,
                    Lines: [{ ProductID: f.Products.SubRolling, Quantity: 1, UnitPrice: 1200 }],
                });
                Assert(sc1.Saved, `SameCategory first confirm failed: ${sc1.Message}`);
                const sc2 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderSameCategory,
                    Lines: [{ ProductID: f.Products.SubTierStandard, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(sc2.Saved, `SameCategory second confirm failed: ${sc2.Message}`);

                // 5. Two different families in the same category and subscription type: must NOT pair.
                const stdShape = await TxOne<{
                    ProductCategoryID: string;
                    ProductTypeID: string;
                    RevenueRecognitionTypeID: string;
                    SubscriptionTypeID: string;
                }>(
                    ctx,
                    `SELECT ProductCategoryID, ProductTypeID, RevenueRecognitionTypeID, SubscriptionTypeID
                       FROM ${ORDERS_SCHEMA}.Product WHERE ID = '${f.Products.SubTierStandard}'`,
                );
                const altFamilyID = await createViaEntity(ctx, SUBSCRIPTION_FAMILY_ENTITY, {
                    CompanyID: f.CoA.ID,
                    Code: 'IT-ALT-FAM',
                    Name: 'IT Alternate Family',
                });
                const altProductID = await createViaEntity(ctx, PRODUCT_ENTITY, {
                    CompanyID: f.CoA.ID,
                    ProductCategoryID: stdShape.ProductCategoryID,
                    ProductTypeID: stdShape.ProductTypeID,
                    RevenueRecognitionTypeID: stdShape.RevenueRecognitionTypeID,
                    SubscriptionTypeID: stdShape.SubscriptionTypeID,
                    SubscriptionFamilyID: altFamilyID,
                    Name: 'IT Alternate Family Band',
                    SKU: `IT-ALT-${randomUUID().slice(0, 8)}`,
                    Status: 'Active',
                });
                await CreateProductPrice(ctx, altProductID, 300);
                await OrdersEngine.Instance.Config(true, ctx.User, ctx.Provider);

                const tf1 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderTwoFamilies,
                    Lines: [{ ProductID: f.Products.SubTierStandard, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(tf1.Saved, `TwoFamilies first confirm failed: ${tf1.Message}`);
                const tf2 = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderDate: JULY_1,
                    BillToPersonID: holderTwoFamilies,
                    Lines: [{ ProductID: altProductID, Quantity: 1, UnitPrice: 300 }],
                });
                Assert(tf2.Saved, `TwoFamilies second confirm failed: ${tf2.Message}`);

                // Run the saved "Overlapping Subscriptions" query against the transaction's rows.
                const runner = new RunQuery(ctx.Provider as unknown as IRunQueryProvider);
                const queryResult = await runner.RunQuery(
                    {
                        QueryName: 'Overlapping Subscriptions',
                        CategoryPath: 'Orders',
                        Parameters: { CompanyID: f.CoA.ID },
                    },
                    ctx.User,
                );
                Assert(queryResult.Success, `Overlapping Subscriptions query failed: ${queryResult.ErrorMessage ?? 'unknown'}`);

                interface OverlapQueryRow {
                    BeneficiaryPersonID: string | null;
                    MatchBasis: string;
                    LaterOverlapAcknowledged: boolean | number | null;
                    LaterOverlapReason: string | null;
                }
                const rows = (queryResult.Results ?? []) as OverlapQueryRow[];
                const forHolder = (personID: string) => rows.filter((r) => SameID(r.BeneficiaryPersonID, personID));

                const sameProductRows = forHolder(holderSameProduct);
                AssertEqual(sameProductRows.length, 1, 'SameProduct holder produces one overlapping pair');
                AssertEqual(sameProductRows[0].MatchBasis, 'SameProduct', 'MatchBasis for identical products');
                Assert(!sameProductRows[0].LaterOverlapAcknowledged, 'SameProduct pair is not flagged as acknowledged');

                const sameFamilyAckRows = forHolder(holderSameFamilyAck);
                AssertEqual(sameFamilyAckRows.length, 1, 'acknowledged SameFamily holder produces one overlapping pair');
                AssertEqual(sameFamilyAckRows[0].MatchBasis, 'SameFamily', 'MatchBasis for two bands of one family');
                Assert(Boolean(sameFamilyAckRows[0].LaterOverlapAcknowledged), 'LaterOverlapAcknowledged is true when the later line acknowledged');
                AssertEqual(sameFamilyAckRows[0].LaterOverlapReason, RUN_ALONGSIDE_REASON, 'LaterOverlapReason carries the line reason');

                const sameFamilyUnackRows = forHolder(holderSameFamilyUnack);
                AssertEqual(sameFamilyUnackRows.length, 1, 'unacknowledged SameFamily holder produces one overlapping pair');
                AssertEqual(sameFamilyUnackRows[0].MatchBasis, 'SameFamily', 'MatchBasis is SameFamily');
                Assert(!sameFamilyUnackRows[0].LaterOverlapAcknowledged, 'LaterOverlapAcknowledged is false when not acknowledged');

                const sameCategoryRows = forHolder(holderSameCategory);
                AssertEqual(sameCategoryRows.length, 1, 'SameCategory holder produces one overlapping pair');
                AssertEqual(sameCategoryRows[0].MatchBasis, 'SameCategory', 'MatchBasis when one product in the category has no family');
                Assert(!sameCategoryRows[0].LaterOverlapAcknowledged, 'SameCategory pair is not flagged as acknowledged');

                const twoFamiliesRows = forHolder(holderTwoFamilies);
                AssertEqual(twoFamiliesRows.length, 0, 'products in two different subscription families never pair');
            }),
    },
];

for (const check of SubscriptionChecks) {
    IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle('subscriptions', {
    Setup: async (ctx) => {
        await CreateOrdersFixture(ctx);
    },
    Teardown: TeardownOrdersFixture,
});
import {
  ORDER_LINE_ENTITY,
  PRODUCT_ENTITY,
  SUBSCRIPTION_FAMILY_ENTITY,
  SUBSCRIPTION_TERM_ENTITY,
  FINANCE_EXCEPTION_TYPE_ENTITY,
} from "../entity-names.js";
