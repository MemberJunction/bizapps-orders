/**
 * contract-reversal.checks.ts — the `contract-reversal` bundle (RV1–RV14).
 *
 * REVERSING A SCHEDULED ORDER IS NOT MIRRORING ITS BOOKING ENTRY (D92 §6). A company billed by
 * instalment never posted one — its value reaches the ledger an instalment at a time — so a
 * reversal that mirrored booking would credit the customer for invoices they never received.
 * Three rules replace it, and the order they apply in is the design:
 *
 *   withdraw  the instalments nobody has been billed for, once the whole order is reversed; no entry.
 *             A partial reversal lowers them by the returned units' share instead (#661)
 *   credit    what WAS billed and not yet earned, as `Dr Deferred / Cr AR`, prorated by quantity
 *   refuse    what was earned and not yet billed, rather than stranding it in Unbilled Receivable
 *
 * WHAT IT PROVES
 *   RV1  Andrew's Scenario 1 (with a discount, so net and gross differ): reversed at month five, the
 *        memo is the 900 billed-and-unearned, only the seven releases still to come are mirrored,
 *        the two unissued instalments are withdrawn and the origin's BilledToDate falls by the memo
 *   RV2  a reversal on an order with NO schedule books what it always did — the regression fence
 *   RV3  a line that earned more than it billed refuses the reversal and says which line and how much
 *   RV4  cancelled before the first invoice: four instalments withdrawn and NO entry — nothing to credit
 *   RV5  fully delivered and fully billed: no memo and no entry — nothing is owed back
 *   RV6  4 of 10 then the other 6: memos of 360 and 540, the schedule withdrawn only by the second
 *   RV7  the same two reversals on different dates, with instalment 3 issued between: the first
 *        lowers instalments 3 and 4 to 1,620, and the second memo is 540, because the months the
 *        first one already mirrored back are not earned twice
 *   RV8  a reversal dated BEFORE a confirmed reversal of the same line is refused, naming it; the
 *        same two in date order credit 2,160 then 360 and the origin's billed ties to its revenue
 *   RV9  a subscription line earned ahead of billing (instalment 3 skipped) is refused on the staged
 *        earned figure, naming instalment 3; nothing is cancelled and nothing is booked
 *   RV10 a taxed line billed by instalment, 4 of 10 returned: the memo credits 360 and the return
 *        refunds no tax, because the tax reaches the ledger one instalment at a time (#266)
 *   RV11 a partial return lowers the uninvoiced instalments by the returned units' share of what
 *        they still bill, records it on the returning line, and every later instalment still
 *        invoices; the origin's balance is what its instalments bill, and the return's is its memo (#661)
 *   RV12 two lines on one schedule, half of one returned: the later instalments bill each line what
 *        it has left, not a re-split of the instalments already invoiced (#681)
 *   RV13 a partial return is refused while an uninvoiced instalment is allocated to lines, and goes
 *        through once the allocations are cleared (golive #505)
 *   RV14 cancelling the whole of an allocated order is not refused: its instalments are withdrawn (golive #505)
 *
 * Deterministic. Every check runs inside a rolled-back transaction.
 */
import { Metadata } from '@memberjunction/core';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import { OrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import {
    ACCT_SCHEMA,
    CreateOrdersFixture,
    createViaEntity,
    Fx,
    InRolledBackTransaction,
    ORDERS_SCHEMA,
    TeardownOrdersFixture,
    TxOne,
    TxQuery,
} from '../fixture.js';
import { ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from '../entity-names.js';
import { ApproveLineDiscounts, BuildOrder, ConfirmOrder } from '../order-builder.js';
import { issue, replaceSchedule } from './payment-schedule.checks.js';
import type { RequestedCharge } from '@mj-biz-apps/orders-core-entities-server';

/** The order date every fixture here uses, so "due on the order date" is unambiguous. */
const ORDER_DATE = '2026-07-01';

interface ScheduleRow {
    ID: string;
    InstallmentNumber: number;
    Amount: number;
    Status: string;
    DocumentNumber: string | null;
}

const schedule = (ctx: IntegrationCheckContext, orderID: string) =>
    TxQuery<ScheduleRow>(
        ctx,
        `SELECT ID, InstallmentNumber, Amount, Status, DocumentNumber
           FROM ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule WHERE OrderHeaderID='${orderID}' ORDER BY InstallmentNumber`,
    );

const lineTotals = (ctx: IntegrationCheckContext, orderID: string) =>
    TxQuery<{ ID: string; LineNumber: number; BilledToDate: number; RecognizedToDate: number }>(
        ctx,
        `SELECT ID, LineNumber, BilledToDate, RecognizedToDate
           FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${orderID}' ORDER BY LineNumber`,
    );

/** Every journal line an order's lines produced, by account code. */
const entryLines = (ctx: IntegrationCheckContext, orderID: string) =>
    TxQuery<{ Code: string; Name: string; Debit: number; Credit: number; Description: string }>(
        ctx,
        `SELECT gl.Code, gl.Name, jel.DebitAmount AS Debit, jel.CreditAmount AS Credit, je.Description
           FROM ${ORDERS_SCHEMA}.OrderLine ol
           JOIN ${ACCT_SCHEMA}.vwJournalEntries je ON je.ID = ol.JournalEntryID
           JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
           JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
          WHERE ol.OrderHeaderID = '${orderID}'`,
    );

/** The account a role resolves to for a company, read rather than hardcoded. */
async function accountCodeForRole(ctx: IntegrationCheckContext, role: string, companyID: string): Promise<string> {
    const f = Fx();
    const row = await TxOne<{ Code: string }>(
        ctx,
        `SELECT gl.Code
           FROM ${ACCT_SCHEMA}.GLAccountLink lk
           JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = lk.GLAccountID
           JOIN ${ACCT_SCHEMA}.GLAccountRole r ON r.ID = lk.GLAccountRoleID
          WHERE r.Name = '${role}' AND lk.Status = 'Active'
            AND lk.EntityID = '${f.CompanyEntityID}' AND lk.RecordID = '${companyID}'`,
    );
    Assert(row != null, `the fixture must link a '${role}' account for company ${companyID}`);
    return row!.Code;
}

/** One sale line on a scheduled order. `unitPrice × quantity` is list; the schedule ties to net. */
interface SaleSpec {
    productID: string;
    unitPrice: number;
    quantity?: number;
    discountPct?: number;
    instalments: { InstallmentNumber: number; DueDate: string; Amount: number }[];
    /** A deferred driver earns across a window and refuses to book without one. */
    servicePeriod?: { Start: string; End: string };
    /** Charges stated on the order before confirm. The schedule must then tie to the charged gross. */
    charges?: RequestedCharge[];
}

/**
 * A confirmed order for one line, with the instalments asked for. Confirm issues every instalment
 * due on or before the order date (D92), so a fixture chooses what starts life billed.
 */
async function confirmedOrder(ctx: IntegrationCheckContext, spec: SaleSpec) {
    const f = Fx();
    const draft = await BuildOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        OrderDate: new Date(`${ORDER_DATE}T00:00:00Z`),
        Lines: [
            {
                ProductID: spec.productID,
                Quantity: spec.quantity ?? 1,
                UnitPrice: spec.unitPrice,
                ...(spec.discountPct ? { DiscountPct: spec.discountPct } : {}),
                ServicePeriodStart: spec.servicePeriod?.Start,
                ServicePeriodEnd: spec.servicePeriod?.End,
            },
        ],
        ...(spec.charges ? { Charges: spec.charges } : {}),
    });
    Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
    const orderID = draft.Order.ID as string;
    // A discounted line is a concession the confirm gate holds; these checks are about reversals.
    if (spec.discountPct) await ApproveLineDiscounts(ctx.User, orderID);

    const ids: string[] = [];
    for (const row of spec.instalments) {
        ids.push(
            await createViaEntity(ctx, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, {
                OrderHeaderID: orderID,
                CompanyID: f.CoA.ID,
                InstallmentNumber: row.InstallmentNumber,
                DueDate: new Date(`${row.DueDate}T00:00:00Z`),
                Amount: row.Amount,
            }),
        );
    }

    const md = new Metadata();
    const order = await md.GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
    Assert(await order.Load(orderID), 'header reload must succeed');
    order.Status = 'Confirmed';
    const saved = await order.Save();
    return { orderID, ids, order, saved, message: order.LatestResult?.CompleteMessage ?? '' };
}

/** The reversing order, confirmed. Returns the attempt so a check can assert a refusal. */
async function reverse(
    ctx: IntegrationCheckContext,
    originLineID: string,
    productID: string,
    over: { quantity?: number; orderDate?: string; servicePeriod?: { Start: string; End: string } } = {},
) {
    const f = Fx();
    return ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        OrderType: 'Return',
        BillToOrganizationID: f.Customers.OrganizationID,
        OrderDate: new Date(`${over.orderDate ?? ORDER_DATE}T00:00:00Z`),
        Lines: [
            {
                ProductID: productID,
                Quantity: -(over.quantity ?? 1),
                ReversesOrderLineID: originLineID,
                // The window does not prorate: unwinding a year's subscription unwinds the year.
                ServicePeriodStart: over.servicePeriod?.Start,
                ServicePeriodEnd: over.servicePeriod?.End,
            },
        ],
    });
}

/** Every entry an order's lines produced, other than staged recognition, with its account lines. */
const valueLines = (ctx: IntegrationCheckContext, orderID: string) =>
    TxQuery<{ Code: string; Debit: number; Credit: number; Description: string }>(
        ctx,
        `SELECT gl.Code, jel.DebitAmount AS Debit, jel.CreditAmount AS Credit, je.Description
           FROM ${ACCT_SCHEMA}.vwJournalEntries je
           JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
           JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
          WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) <> 'RevenueRecognition'
            AND je.LinkedRecordID IN
                (SELECT CAST(ID AS NVARCHAR(400)) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}')`,
    );

/** The staged recognition entries an order's lines produced: one row per entry, by date. */
const releases = (ctx: IntegrationCheckContext, orderID: string) =>
    TxQuery<{ D: string; Amount: number }>(
        ctx,
        `SELECT CONVERT(varchar(10), je.EffectiveDate, 23) AS D, SUM(ISNULL(jel.DebitAmount, 0)) AS Amount
           FROM ${ACCT_SCHEMA}.vwJournalEntries je
           JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
          WHERE (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition'
            AND je.LinkedRecordID IN
                (SELECT CAST(ID AS NVARCHAR(400)) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}')
          GROUP BY je.ID, je.EffectiveDate
          ORDER BY D`,
    );

const cents = (n: number) => Math.round(Number(n) * 100) / 100;
const sum = (rows: { Amount: number }[]) => cents(rows.reduce((s, r) => s + Number(r.Amount), 0));

/**
 * Andrew's Scenario 1 at a tenth off: 12,000 list, 10,800 net, a year from the order date, billed
 * 2,700 a quarter in advance. Net ≠ gross on purpose: a memo worked on gross would be 1,000, not 900.
 */
const SCENARIO_1 = (quantity = 1): SaleSpec => ({
    productID: Fx().Products.DeferredA,
    unitPrice: 12_000 / quantity,
    quantity,
    discountPct: 0.1,
    servicePeriod: { Start: '2026-07-01', End: '2027-06-30' },
    instalments: [
        { InstallmentNumber: 1, DueDate: '2026-07-01', Amount: 2700 },
        { InstallmentNumber: 2, DueDate: '2026-10-01', Amount: 2700 },
        { InstallmentNumber: 3, DueDate: '2027-01-01', Amount: 2700 },
        { InstallmentNumber: 4, DueDate: '2027-04-01', Amount: 2700 },
    ],
});

/** Month five of Scenario 1: five 900 releases earned, two instalments billed. */
const MONTH_FIVE = '2026-11-15';

/**
 * Scenario 1 confirmed with instalment 2 issued: 5,400 billed, and five months earned by the
 * reversal date. Asserts the starting position so a later failure cannot be a fixture drift.
 */
async function scenarioOneAtMonthFive(ctx: IntegrationCheckContext, quantity = 1) {
    const sale = await confirmedOrder(ctx, SCENARIO_1(quantity));
    Assert(sale.saved, `confirm: ${sale.message}`);
    Assert((await issue(ctx, sale.ids[1])).Success, 'issue installment 2');
    const [origin] = await lineTotals(ctx, sale.orderID);
    AssertEqual(Number(origin.BilledToDate), 5400, 'two installments billed, on net');
    return { ...sale, originLineID: origin.ID };
}

export const ContractReversalChecks: NamedCheck[] = [
    {
        Id: 'contract-reversal.RV1',
        Name: "RV1: Andrew's Scenario 1 at month five credits the unearned 900, mirrors only the releases to come, and withdraws the rest",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const { orderID, originLineID } = await scenarioOneAtMonthFive(ctx);

                const back = await reverse(ctx, originLineID, f.Products.DeferredA, {
                    orderDate: MONTH_FIVE,
                    servicePeriod: SCENARIO_1().servicePeriod,
                });
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);
                const backID = back.Order.ID as string;

                // The memo: 5,400 billed less 4,500 earned through 1 November. Net, not gross.
                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                const memo = await valueLines(ctx, backID);
                AssertEqual(memo.length, 2, 'the reversal books one two-line entry, the credit memo');
                Assert(memo[0].Description.includes('credit memo'), `and it is the memo, got: ${memo[0].Description}`);
                Assert(memo[0].Description.includes('reversing order'), `naming what it unwinds, got: ${memo[0].Description}`);
                const credit = memo.find((l) => Number(l.Credit ?? 0) > 0)!;
                AssertEqual(credit.Code, ar, 'crediting the receivable');
                AssertEqual(cents(credit.Credit), 900, 'by the billed-and-unearned balance on NET — 1,000 would be gross');
                AssertEqual(cents(memo.find((l) => Number(l.Debit ?? 0) > 0)!.Debit), 900, 'debiting Deferred the same');

                // THE EARNED MONTHS STAY EARNED. Only releases dated after the reversal are mirrored,
                // and they are exactly the origin's releases still to come.
                const originFuture = (await releases(ctx, orderID)).filter((r) => r.D > MONTH_FIVE);
                const mirrored = await releases(ctx, backID);
                AssertEqual(originFuture.length, 7, 'the origin has seven releases after month five');
                AssertEqual(mirrored.length, 7, 'and the reversal mirrors those seven, not all twelve');
                AssertEqual(mirrored.map((r) => r.D).join(','), originFuture.map((r) => r.D).join(','), 'on the same dates');
                AssertEqual(sum(mirrored), 6300, 'for the 6,300 not yet earned');

                // The totals still summarise the ledger: the origin is un-billed by the memo, and the
                // reversing line bills nothing because AR moved by the memo alone.
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 4500, 'origin billed falls by the memo');
                AssertEqual(Number((await lineTotals(ctx, backID))[0].BilledToDate), 0, 'the reversing line billed nothing');

                const after = await schedule(ctx, orderID);
                AssertEqual(after.map((r) => r.Status).join(','), 'Invoiced,Invoiced,Canceled,Canceled', 'the unissued two are withdrawn');
                Assert(after[0].DocumentNumber != null && after[1].DocumentNumber != null, 'the issued two keep their numbers');
            }),
    },
    {
        Id: 'contract-reversal.RV2',
        Name: 'RV2: a reversal on an order with no schedule books exactly what it always did',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const { orderID, saved, message } = await confirmedOrder(ctx, { productID: f.Products.WidgetA, unitPrice: 300, instalments: [] });
                Assert(saved, `confirm: ${message}`);
                const totals = await lineTotals(ctx, orderID);

                const back = await reverse(ctx, totals[0].ID, f.Products.WidgetA);
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);

                // THE FENCE. No schedule means no memo: the reversal mirrors the booking entry, as
                // every return in this system has always done. A credit-memo line here would mean
                // the new path had leaked into the old one.
                const lines = await entryLines(ctx, back.Order.ID as string);
                AssertEqual(
                    lines.filter((l) => l.Description.includes('credit memo')).length,
                    0,
                    'an unscheduled reversal books no credit memo',
                );
                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                AssertEqual(
                    lines.filter((l) => l.Code === ar).reduce((s, l) => s + Number(l.Credit ?? 0), 0),
                    300,
                    'it credits the receivable for the whole line, mirroring what booking debited',
                );
            }),
    },
    {
        Id: 'contract-reversal.RV3',
        Name: 'RV3: a line that earned more than it billed refuses the reversal, naming the line and the amount',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // An UP-FRONT line on a scheduled company earns in full at confirm (Andrew's
                // Scenario 3) while only the instalment due that day is billed — so it starts life
                // with 200 earned and not yet billable, which is a contract asset in Unbilled
                // Receivable. Reversing around it would leave that balance with no contract behind
                // it, so the reversal is refused rather than booked.
                const { orderID, saved, message } = await confirmedOrder(ctx, {
                    productID: f.Products.WidgetA,
                    unitPrice: 300,
                    instalments: [
                        { InstallmentNumber: 1, DueDate: ORDER_DATE, Amount: 100 },
                        { InstallmentNumber: 2, DueDate: '2027-07-01', Amount: 200 },
                    ],
                });
                Assert(saved, `confirm: ${message}`);

                const totals = await lineTotals(ctx, orderID);
                AssertEqual(Number(totals[0].BilledToDate), 100, 'confirm billed the installment due that day');
                AssertEqual(Number(totals[0].RecognizedToDate), 300, 'and an up-front line earned the whole of it');

                const back = await reverse(ctx, totals[0].ID, f.Products.WidgetA);
                Assert(!back.Saved, 'a reversal that would strand an unbilled balance must be refused');
                Assert(
                    back.Message.includes('recognised that has not been billed'),
                    `and must say why, got: ${back.Message}`,
                );
                Assert(back.Message.includes('200.00'), `naming the amount, got: ${back.Message}`);

                // Nothing moved: the refusal happens before booking, not inside it.
                const after = await schedule(ctx, orderID);
                AssertEqual(after[1].Status, 'Scheduled', 'the unissued installment was not withdrawn');
            }),
    },
    {
        Id: 'contract-reversal.RV4',
        Name: 'RV4: cancelled before the first invoice, four installments are withdrawn and nothing is credited',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Andrew's item 1. The service starts after the order date and so does every
                // instalment, so confirm bills nothing. A mirrored value entry here would credit
                // 10,800 to a customer who was never invoiced.
                const window = { Start: '2026-10-01', End: '2027-09-30' };
                const sale = await confirmedOrder(ctx, {
                    ...SCENARIO_1(),
                    servicePeriod: window,
                    instalments: [
                        { InstallmentNumber: 1, DueDate: '2026-10-01', Amount: 2700 },
                        { InstallmentNumber: 2, DueDate: '2027-01-01', Amount: 2700 },
                        { InstallmentNumber: 3, DueDate: '2027-04-01', Amount: 2700 },
                        { InstallmentNumber: 4, DueDate: '2027-07-01', Amount: 2700 },
                    ],
                });
                Assert(sale.saved, `confirm: ${sale.message}`);
                const [origin] = await lineTotals(ctx, sale.orderID);
                AssertEqual(Number(origin.BilledToDate), 0, 'nothing billed yet');

                const back = await reverse(ctx, origin.ID, f.Products.DeferredA, { servicePeriod: window });
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);
                const backID = back.Order.ID as string;

                AssertEqual((await valueLines(ctx, backID)).length, 0, 'no memo and no mirrored value entry');
                AssertEqual((await releases(ctx, backID)).length, 12, 'every release is still to come, so all twelve are mirrored');
                AssertEqual(
                    (await schedule(ctx, sale.orderID)).map((r) => r.Status).join(','),
                    'Canceled,Canceled,Canceled,Canceled',
                    'all four installments are withdrawn',
                );
            }),
    },
    {
        Id: 'contract-reversal.RV5',
        Name: 'RV5: fully delivered and fully billed, a reversal credits nothing and books nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // The other half of item 1. An up-front line earns in full at confirm, and its only
                // instalment is due that day, so it is billed in full too: nothing is owed back.
                const sale = await confirmedOrder(ctx, {
                    productID: f.Products.WidgetA,
                    unitPrice: 300,
                    instalments: [{ InstallmentNumber: 1, DueDate: ORDER_DATE, Amount: 300 }],
                });
                Assert(sale.saved, `confirm: ${sale.message}`);
                const [origin] = await lineTotals(ctx, sale.orderID);
                AssertEqual(Number(origin.BilledToDate), 300, 'billed in full');
                AssertEqual(Number(origin.RecognizedToDate), 300, 'and earned in full');

                const back = await reverse(ctx, origin.ID, f.Products.WidgetA);
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);
                AssertEqual((await valueLines(ctx, back.Order.ID as string)).length, 0, 'no memo and no refund of 300');
                AssertEqual((await schedule(ctx, sale.orderID))[0].Status, 'Invoiced', 'the invoice stands');
                const balance = await TxOne<{ Balance: number }>(ctx, `SELECT Balance FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${back.Order.ID}'`);
                AssertEqual(Number(balance!.Balance), 0, 'and the return owes the customer nothing, not 300 (#661)');
            }),
    },
    {
        Id: 'contract-reversal.RV6',
        Name: 'RV6: reversing 4 of 10 then the other 6 credits 360 then 540, and withdraws the schedule only at the end',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Andrew's item 3. Same contract as RV1 as ten units of 1,200 list. The two memos must
                // sum to RV1's 900; before the fix each credited the whole line's balance.
                const { orderID, originLineID } = await scenarioOneAtMonthFive(ctx, 10);
                const opts = { orderDate: MONTH_FIVE, servicePeriod: SCENARIO_1().servicePeriod };
                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                const memoOf = async (id: string) =>
                    cents((await valueLines(ctx, id)).filter((l) => l.Code === ar).reduce((s, l) => s + Number(l.Credit ?? 0), 0));

                const four = await reverse(ctx, originLineID, f.Products.DeferredA, { ...opts, quantity: 4 });
                Assert(four.Saved, `the first reversal must confirm: ${four.Message}`);
                AssertEqual(await memoOf(four.Order.ID as string), 360, 'four tenths of the 900');
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 5040, 'the origin is un-billed by 360');
                AssertEqual(sum(await releases(ctx, four.Order.ID as string)), 2520, 'and four tenths of the 6,300 to come is mirrored');
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => r.Status).join(','),
                    'Invoiced,Invoiced,Scheduled,Scheduled',
                    'six units remain, so the schedule is left alone',
                );

                const six = await reverse(ctx, originLineID, f.Products.DeferredA, { ...opts, quantity: 6 });
                Assert(six.Saved, `the second reversal must confirm: ${six.Message}`);
                AssertEqual(await memoOf(six.Order.ID as string), 540, 'what is left, not the whole 900 again');
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 4500, 'the origin ends billed for what it earned');
                AssertEqual(Number((await lineTotals(ctx, six.Order.ID as string))[0].BilledToDate), 0, 'the reversing line billed nothing');
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => r.Status).join(','),
                    'Invoiced,Invoiced,Canceled,Canceled',
                    'now the whole order is reversed, the unissued installments are withdrawn',
                );
            }),
    },
    {
        Id: 'contract-reversal.RV7',
        Name: 'RV7: reversing 4 of 10 in November and the other 6 in February credits 360 then 540',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Andrew's second pass. RV6 runs both reversals on one date, where the first one's
                // mirrors all fall after the second and nothing is double-counted. Here the first one's
                // December, January and February mirrors (3 x 360) sit before the second, so counting
                // the origin's releases alone as earned would credit nothing rather than 540.
                //
                // The first reversal lowers instalments 3 and 4 by four tenths of what they had left
                // (#661), so instalment 3 bills the six units kept: 1,620, not 2,700. Before that it
                // billed the whole contract and the second memo credited the overbilling back (1,620);
                // the customer ends billed the same 6,120 net either way.
                const { orderID, ids, originLineID } = await scenarioOneAtMonthFive(ctx, 10);
                const window = SCENARIO_1().servicePeriod;
                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                const memoOf = async (id: string) =>
                    cents((await valueLines(ctx, id)).filter((l) => l.Code === ar).reduce((s, l) => s + Number(l.Credit ?? 0), 0));

                const four = await reverse(ctx, originLineID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod: window, quantity: 4 });
                Assert(four.Saved, `the first reversal must confirm: ${four.Message}`);
                AssertEqual(await memoOf(four.Order.ID as string), 360, 'four tenths of the 900');
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => Number(r.Amount)).join(','),
                    '2700,2700,1620,1620',
                    'the installments not yet invoiced lose four tenths',
                );

                Assert((await issue(ctx, ids[2])).Success, 'issue installment 3 on 1 January');
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 6660, '5,040 plus the lowered 1,620 installment');

                const six = await reverse(ctx, originLineID, f.Products.DeferredA, { orderDate: '2027-02-15', servicePeriod: window, quantity: 6 });
                Assert(six.Saved, `the second reversal must confirm: ${six.Message}`);
                // 6,660 billed, less 7,200 staged through 1 February, plus the 1,080 the first
                // reversal already took back of it.
                AssertEqual(await memoOf(six.Order.ID as string), 540, 'owed 540, not nothing');
                AssertEqual(sum(await releases(ctx, six.Order.ID as string)), 2160, 'six tenths of the four releases after 15 February');
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 6120, 'the origin ends billed for what it kept earned');
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => r.Status).join(','),
                    'Invoiced,Invoiced,Invoiced,Canceled',
                    'the whole order is reversed, so the one unissued installment is withdrawn',
                );
            }),
    },
    {
        Id: 'contract-reversal.RV8',
        Name: 'RV8: a reversal dated before a confirmed reversal of the same line is refused; in date order the two credit 2,160 then 360',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Andrew's third pass, item 1. Instalments 1 to 3 issued for 8,100. The February
                // reversal keeps December to February of its four units as earned; a November one
                // for the other six would credit those three months back again (3,240, not 2,160).
                const window = SCENARIO_1().servicePeriod;
                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                const memoOf = async (id: string) =>
                    cents((await valueLines(ctx, id)).filter((l) => l.Code === ar).reduce((s, l) => s + Number(l.Credit ?? 0), 0));
                const threeIssued = async () => {
                    const sale = await scenarioOneAtMonthFive(ctx, 10);
                    Assert((await issue(ctx, sale.ids[2])).Success, 'issue installment 3');
                    AssertEqual(Number((await lineTotals(ctx, sale.orderID))[0].BilledToDate), 8100, 'three installments billed');
                    return sale;
                };

                // Out of order: refused, nothing booked.
                const a = await threeIssued();
                const feb = await reverse(ctx, a.originLineID, f.Products.DeferredA, { orderDate: '2027-02-15', servicePeriod: window, quantity: 4 });
                Assert(feb.Saved, `the February reversal must confirm: ${feb.Message}`);
                AssertEqual(await memoOf(feb.Order.ID as string), 360, '8,100 less 7,200 earned, four tenths');
                const nov = await reverse(ctx, a.originLineID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod: window, quantity: 6 });
                Assert(!nov.Saved, 'a reversal dated before a confirmed one of the same line must be refused');
                Assert(nov.Message.includes(`order ${feb.Order.OrderNumber}, dated 2027-02-15`), `naming the February reversal, got: ${nov.Message}`);
                AssertEqual(Number((await lineTotals(ctx, a.orderID))[0].BilledToDate), 7740, 'the origin is un-billed by the first memo only');
                AssertEqual(
                    (await schedule(ctx, a.orderID)).map((r) => r.Status).join(','),
                    'Invoiced,Invoiced,Invoiced,Scheduled',
                    'nothing was withdrawn',
                );

                // In date order on a fresh origin: 2,160 then 360, and the ledger ties.
                const b = await threeIssued();
                const six = await reverse(ctx, b.originLineID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod: window, quantity: 6 });
                Assert(six.Saved, `the November reversal must confirm: ${six.Message}`);
                AssertEqual(await memoOf(six.Order.ID as string), 2160, '8,100 less 4,500 earned, six tenths');
                const four = await reverse(ctx, b.originLineID, f.Products.DeferredA, { orderDate: '2027-02-15', servicePeriod: window, quantity: 4 });
                Assert(four.Saved, `the February reversal must confirm: ${four.Message}`);
                AssertEqual(await memoOf(four.Order.ID as string), 360, 'what is left of the four');

                // Billed ties to revenue: the origin's releases less both reversals' mirrors.
                const billed = Number((await lineTotals(ctx, b.orderID))[0].BilledToDate);
                const revenue = cents(
                    sum(await releases(ctx, b.orderID)) - sum(await releases(ctx, six.Order.ID as string)) - sum(await releases(ctx, four.Order.ID as string)),
                );
                AssertEqual(billed, 5580, 'the origin ends billed at 8,100 less 2,520 of memos');
                AssertEqual(revenue, billed, 'and its revenue ties to what it was billed, so Deferred ends at zero');
            }),
    },
    {
        Id: 'contract-reversal.RV9',
        Name: 'RV9: a subscription line earned ahead of billing refuses the cancel, naming the skipped installment',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Andrew's third pass, item 2. Stored RecognizedToDate is zero on a staged line, so
                // only the staged-earned figure shows 7,200 earned against 5,400 billed. Without the
                // refusal the memo clamps to zero and the whole-order cancel withdraws instalment 3,
                // leaving 1,800 of delivered service never billed.
                const { orderID, originLineID } = await scenarioOneAtMonthFive(ctx);
                const back = await reverse(ctx, originLineID, f.Products.DeferredA, {
                    orderDate: '2027-02-15',
                    servicePeriod: SCENARIO_1().servicePeriod,
                });
                Assert(!back.Saved, 'a reversal that would strand earned-but-unbilled revenue must be refused');
                Assert(back.Message.includes('1800.00'), `naming the amount, got: ${back.Message}`);
                Assert(back.Message.includes('Issue installment 3, which was due on 2027-01-01'), `and the installment, got: ${back.Message}`);
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => r.Status).join(','),
                    'Invoiced,Invoiced,Scheduled,Scheduled',
                    'nothing was cancelled',
                );
                AssertEqual(Number((await lineTotals(ctx, orderID))[0].BilledToDate), 5400, 'and nothing was booked against the origin');
            }),
    },
    {
        Id: 'contract-reversal.RV10',
        Name: 'RV10: a taxed line billed by installment, 4 of 10 returned, credits 360 and refunds no tax',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // Scenario 1 as ten units, with 10% tax stated on the order: 10,800 net, 1,080 tax,
                // billed 2,970 a quarter. Tax reaches Sales Tax Payable one instalment at a time, so
                // the tax on the line is the whole contract's. A return that refunded four tenths of
                // it (432) would debit tax never invoiced.
                const spec: SaleSpec = {
                    ...SCENARIO_1(10),
                    charges: [{ Code: 'SalesTax', Rate: 0.1 }],
                    instalments: SCENARIO_1().instalments.map((r) => ({ ...r, Amount: 2970 })),
                };
                const sale = await confirmedOrder(ctx, spec);
                Assert(sale.saved, `confirm: ${sale.message}`);
                Assert((await issue(ctx, sale.ids[1])).Success, 'issue installment 2');
                const origin = await TxOne<{ ID: string; LineTax: number; BilledToDate: number }>(
                    ctx,
                    `SELECT ID, LineTax, BilledToDate FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${sale.orderID}'`,
                );
                AssertEqual(cents(origin!.LineTax), 1080, 'the sale must actually be taxed, or this check proves nothing');
                AssertEqual(Number(origin!.BilledToDate), 5400, 'two installments billed, on net');

                const back = await reverse(ctx, origin!.ID, f.Products.DeferredA, {
                    quantity: 4,
                    orderDate: MONTH_FIVE,
                    servicePeriod: SCENARIO_1().servicePeriod,
                });
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);
                const backID = back.Order.ID as string;

                const ar = await accountCodeForRole(ctx, 'Accounts Receivable', f.CoA.ID);
                const memo = cents(
                    (await valueLines(ctx, backID)).filter((l) => l.Code === ar).reduce((s, l) => s + Number(l.Credit ?? 0), 0),
                );
                AssertEqual(memo, 360, 'four tenths of the 900 billed and not yet earned');

                const returned = await TxOne<{ Tax: number }>(
                    ctx,
                    `SELECT ISNULL(SUM(LineTax), 0) AS Tax FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${backID}'`,
                );
                AssertEqual(cents(returned!.Tax), 0, 'no tax refunded on the return line');
                const taxCharges = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N FROM ${ORDERS_SCHEMA}.OrderCharge c
                       JOIN ${ORDERS_SCHEMA}.ChargeType t ON t.ID = c.ChargeTypeID
                      WHERE c.OrderHeaderID = '${backID}' AND t.Category = 'Tax'`,
                );
                AssertEqual(Number(taxCharges!.N), 0, 'and no tax charge recorded on the return');
                const taxLines = await TxOne<{ N: number }>(
                    ctx,
                    `SELECT COUNT(*) AS N
                       FROM ${ACCT_SCHEMA}.vwJournalEntries je
                       JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE gl.Name = 'Sales Tax Payable'
                        AND je.LinkedRecordID IN
                            (SELECT CAST(ID AS NVARCHAR(400)) FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${backID}')`,
                );
                AssertEqual(Number(taxLines!.N), 0, 'and nothing posted to Sales Tax Payable');
            }),
    },
    {
        Id: 'contract-reversal.RV11',
        Name: 'RV11: returning 4 of 10 lowers the uninvoiced installments to 1,620 each, and both still invoice',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                // #661. Instalments 3 and 4 still bill 5,400 of the line; four tenths of that, 2,160,
                // is what the returned units had not yet been invoiced for. Before the fix they kept
                // billing 2,700 each, and lowering them by hand left a schedule that no longer tied.
                const { orderID, ids, originLineID } = await scenarioOneAtMonthFive(ctx, 10);
                const back = await reverse(ctx, originLineID, f.Products.DeferredA, {
                    orderDate: MONTH_FIVE,
                    servicePeriod: SCENARIO_1().servicePeriod,
                    quantity: 4,
                });
                Assert(back.Saved, `the reversal must confirm: ${back.Message}`);

                const returning = await TxOne<{ ScheduleReduction: number | null }>(
                    ctx,
                    `SELECT ScheduleReduction FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${back.Order.ID}'`,
                );
                AssertEqual(Number(returning!.ScheduleReduction), 2160, 'the returning line records what it took off');
                AssertEqual(
                    (await schedule(ctx, orderID)).map((r) => `${r.Status}:${Number(r.Amount)}`).join(','),
                    'Invoiced:2700,Invoiced:2700,Scheduled:1620,Scheduled:1620',
                    'only the uninvoiced installments are lowered, pro rata',
                );

                const header = async () =>
                    TxOne<{ TotalGross: number; Balance: number }>(ctx, `SELECT TotalGross, Balance FROM ${ORDERS_SCHEMA}.OrderHeader WHERE ID='${orderID}'`);
                AssertEqual(Number((await header())!.TotalGross), 10800, 'the origin keeps its booked lines');
                // The installments now bill 8,640 (10,800 less 2,160), and the return's 360 memo is applied to
                // the origin as the return confirms, so the origin owes 8,280 and the return holds nothing.
                AssertEqual(Number((await header())!.Balance), 8280, 'and owes what its installments bill, less the memo applied to it: 8,640 less 360');
                const returnBalance = await TxOne<{ CreditMemoAmount: number; Balance: number }>(
                    ctx,
                    `SELECT ol.CreditMemoAmount, oh.Balance
                       FROM ${ORDERS_SCHEMA}.OrderHeader oh JOIN ${ORDERS_SCHEMA}.OrderLine ol ON ol.OrderHeaderID = oh.ID
                      WHERE oh.ID='${back.Order.ID}'`,
                );
                AssertEqual(Number(returnBalance!.CreditMemoAmount), 360, 'the returning line records the memo it booked');
                AssertEqual(Number(returnBalance!.Balance), 0, 'and the return holds no credit: its memo, not the 4,320 its line is worth, settled the origin');

                const third = await issue(ctx, ids[2]);
                Assert(third.Success, `installment 3 must invoice against the lowered schedule: ${third.Message ?? ''}`);
                const fourth = await issue(ctx, ids[3]);
                Assert(fourth.Success, `and installment 4: ${fourth.Message ?? ''}`);
                AssertEqual(
                    Number((await lineTotals(ctx, orderID))[0].BilledToDate),
                    8280,
                    '5,040 after the memo, plus the two lowered installments',
                );
            }),
    },
    {
        Id: 'contract-reversal.RV12',
        Name: 'RV12: two lines, half of one returned: the later installments bill each line what it has left',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // #681. Two 4,800 lines in four 2,400 instalments, two invoiced (2,400 of each line), then half
                // of line A returned: its instalments lose 1,200, so 3 and 4 fall to 1,800. Slicing the invoiced
                // instalments again against A's lowered 3,600 billed A 1,542.86 and B 2,057.14 of the 3,600 left;
                // A has 1,200 left to bill and B 2,400. Priced at DeferredA's engine price, 480 a unit, so the
                // confirm needs no concession.
                const f = Fx();
                const servicePeriod = { Start: '2026-07-01', End: '2027-06-30' };
                const line = { ProductID: f.Products.DeferredA, Quantity: 10, UnitPrice: 480, ServicePeriodStart: servicePeriod.Start, ServicePeriodEnd: servicePeriod.End };
                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date(`${ORDER_DATE}T00:00:00Z`),
                    Lines: [line, line],
                });
                Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
                const orderID = draft.Order.ID as string;
                const ids: string[] = [];
                for (const [n, due] of ['2026-07-01', '2026-10-01', '2027-01-01', '2027-04-01'].entries()) {
                    ids.push(
                        await createViaEntity(ctx, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, {
                            OrderHeaderID: orderID,
                            CompanyID: f.CoA.ID,
                            InstallmentNumber: n + 1,
                            DueDate: new Date(`${due}T00:00:00Z`),
                            Amount: 2400,
                        }),
                    );
                }
                const order = await new Metadata().GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await order.Load(orderID), 'header reload must succeed');
                order.Status = 'Confirmed';
                Assert(await order.Save(), `confirm: ${order.LatestResult?.CompleteMessage ?? ''}`);
                Assert((await issue(ctx, ids[1])).Success, 'issue installment 2');
                const [lineA, lineB] = await lineTotals(ctx, orderID);
                AssertEqual(`${Number(lineA.BilledToDate)}/${Number(lineB.BilledToDate)}`, '2400/2400', 'two installments billed each line 2,400');

                const back = await reverse(ctx, lineA.ID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod, quantity: 5 });
                Assert(back.Saved, `the return must confirm: ${back.Message}`);
                const returning = await TxOne<{ ScheduleReduction: number; CreditMemoAmount: number | null }>(
                    ctx,
                    `SELECT ScheduleReduction, CreditMemoAmount FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID='${back.Order.ID}'`,
                );
                AssertEqual(Number(returning!.ScheduleReduction), 1200, 'half of the 2,400 line A still had to bill comes off');
                const memo = Number(returning!.CreditMemoAmount ?? 0);

                for (const id of ids.slice(2)) {
                    const out = await issue(ctx, id);
                    Assert(out.Success, `the lowered installment must invoice: ${out.Message ?? ''}`);
                }
                const [a, b] = await lineTotals(ctx, orderID);
                AssertEqual(Number(a.BilledToDate), cents(2400 - memo + 1200), 'line A: 2,400 billed, less its memo, plus the 1,200 it had left');
                AssertEqual(Number(b.BilledToDate), 4800, 'line B: billed its whole 4,800, no more and no less');

                const recorded = await TxQuery<{ OrderLineID: string; Amount: number }>(
                    ctx,
                    `SELECT b.OrderLineID, b.Amount FROM ${ORDERS_SCHEMA}.InstalmentLineBilling b
                       JOIN ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule s ON s.ID = b.OrderHeaderPaymentScheduleID
                      WHERE s.OrderHeaderID = '${orderID}' AND b.Part = 'Net'`,
                );
                const byLine = (id: string) => sum(recorded.filter((r) => r.OrderLineID.toLowerCase() === id.toLowerCase()));
                AssertEqual(byLine(lineA.ID), 3600, 'the four invoices recorded line A at its 4,800 less the 1,200 returned');
                AssertEqual(byLine(lineB.ID), 4800, 'and line B at its 4,800');
            }),
    },
    {
        Id: 'contract-reversal.RV13',
        Name: 'RV13: a partial return is refused while an uninvoiced installment is allocated, and goes through once the allocations are cleared (golive #505)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // RV12's order: two 4,800 lines in four 2,400 instalments, two invoiced. Instalment 3 is then
                // allocated wholly to line B, which leaves instalment 4 to line A. A return's reduction is spread
                // over the uninvoiced instalments by amount, not by line, so half of line A returned would take
                // 600 off instalment 3 and leave its allocation 600 over. The return is refused until the
                // allocation is cleared.
                const f = Fx();
                const servicePeriod = { Start: '2026-07-01', End: '2027-06-30' };
                const line = { ProductID: f.Products.DeferredA, Quantity: 10, UnitPrice: 480, ServicePeriodStart: servicePeriod.Start, ServicePeriodEnd: servicePeriod.End };
                const draft = await BuildOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date(`${ORDER_DATE}T00:00:00Z`),
                    Lines: [line, line],
                });
                Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
                const orderID = draft.Order.ID as string;
                const dues = ['2026-07-01', '2026-10-01', '2027-01-01', '2027-04-01'];
                const ids: string[] = [];
                for (const [n, due] of dues.entries()) {
                    ids.push(
                        await createViaEntity(ctx, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, {
                            OrderHeaderID: orderID,
                            CompanyID: f.CoA.ID,
                            InstallmentNumber: n + 1,
                            DueDate: new Date(`${due}T00:00:00Z`),
                            Amount: 2400,
                        }),
                    );
                }
                const order = await new Metadata().GetEntityObject<OrderHeaderEntity>(ORDER_HEADER_ENTITY, ctx.User);
                Assert(await order.Load(orderID), 'header reload must succeed');
                order.Status = 'Confirmed';
                Assert(await order.Save(), `confirm: ${order.LatestResult?.CompleteMessage ?? ''}`);
                Assert((await issue(ctx, ids[1])).Success, 'issue installment 2');
                const [lineA, lineB] = await lineTotals(ctx, orderID);

                const rowsWith = (third: Array<{ OrderLineID: string; Amount: number }>) =>
                    dues.map((due, n) => (n === 2 ? { DueDate: due, Amount: 2400, Allocations: third } : { DueDate: due, Amount: 2400 }));
                const allocated = await replaceSchedule(ctx, orderID, rowsWith([{ OrderLineID: lineB.ID, Amount: 2400 }]));
                Assert(allocated.Success, `installment 3 must take line B's 2,400: ${allocated.Message ?? ''}`);

                const refused = await reverse(ctx, lineA.ID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod, quantity: 5 });
                Assert(!refused.Saved, 'the return must be refused while installment 3 is allocated');
                Assert(/allocated to specific lines \(installment 3\)/.test(refused.Message ?? ''), `the refusal names the installment: ${refused.Message}`);
                const untouched = await schedule(ctx, orderID);
                AssertEqual(untouched.map((r) => Number(r.Amount)).join(','), '2400,2400,2400,2400', 'and the schedule is as it was');

                const cleared = await replaceSchedule(ctx, orderID, rowsWith([]));
                Assert(cleared.Success, `clearing the allocation must save: ${cleared.Message ?? ''}`);
                const back = await reverse(ctx, lineA.ID, f.Products.DeferredA, { orderDate: MONTH_FIVE, servicePeriod, quantity: 5 });
                Assert(back.Saved, `with the allocation cleared the return confirms: ${back.Message}`);
                const after = await schedule(ctx, orderID);
                AssertEqual(after.map((r) => Number(r.Amount)).join(','), '2400,2400,1800,1800', 'and its 1,200 comes off installments 3 and 4');
            }),
    },
    {
        Id: 'contract-reversal.RV14',
        Name: 'RV14: cancelling the whole of an order with an allocated installment withdraws its installments as before (golive #505)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // RV4's order, with instalment 3 allocated to its line. Nothing is spread over the instalments
                // when the whole order comes back, so the allocation is no reason to refuse.
                const f = Fx();
                const window = { Start: '2026-10-01', End: '2027-09-30' };
                const dues = ['2026-10-01', '2027-01-01', '2027-04-01', '2027-07-01'];
                const sale = await confirmedOrder(ctx, {
                    ...SCENARIO_1(),
                    servicePeriod: window,
                    instalments: dues.map((DueDate, n) => ({ InstallmentNumber: n + 1, DueDate, Amount: 2700 })),
                });
                Assert(sale.saved, `confirm: ${sale.message}`);
                const [origin] = await lineTotals(ctx, sale.orderID);
                const allocated = await replaceSchedule(
                    ctx,
                    sale.orderID,
                    dues.map((DueDate, n) => (n === 2 ? { DueDate, Amount: 2700, Allocations: [{ OrderLineID: origin.ID, Amount: 2700 }] } : { DueDate, Amount: 2700 })),
                );
                Assert(allocated.Success, `installment 3 must take 2,700 of the line: ${allocated.Message ?? ''}`);

                const back = await reverse(ctx, origin.ID, f.Products.DeferredA, { servicePeriod: window });
                Assert(back.Saved, `the cancellation must confirm: ${back.Message}`);
                AssertEqual(
                    (await schedule(ctx, sale.orderID)).map((r) => r.Status).join(','),
                    'Canceled,Canceled,Canceled,Canceled',
                    'all four installments are withdrawn',
                );
            }),
    },
];

for (const check of ContractReversalChecks) {
    IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle('contract-reversal', {
    Setup: async (ctx) => {
        await CreateOrdersFixture(ctx);
        const { AccountingEngineBase } = await import('@mj-biz-apps/accounting-engine-base');
        await AccountingEngineBase.Instance.Config(true, ctx.User, ctx.Provider);
    },
    Teardown: TeardownOrdersFixture,
});
