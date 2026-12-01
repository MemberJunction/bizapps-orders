/**
 * schedule-replace — `Orders.ReplacePaymentSchedule` sets an order's schedule from a list (golive #290).
 *
 * Sales calls it when a deal closes Won and whenever a won deal's schedule changes, so the deal's
 * instalments become the order's. These checks drive the real operation against real orders.
 *
 * WHAT IT PROVES
 *   RP1  four rows on an order not yet confirmed become four Scheduled rows numbered by due date, under
 *        the order's company; the same list again writes nothing
 *   RP2  on a draft, a list that does not tie to the order's lines is saved with a warning (golive #507)
 *   RP3  a row with no amount is refused by name
 *   RP4  on a confirmed order, the instalment invoiced at confirm is kept with its number and the rest
 *        are re-dated and re-amounted in place
 *   RP5  a list that changes the invoiced instalment is refused, naming it, and nothing is written
 *   RP6  a confirmed order billed in full without a schedule cannot be given one
 *   RP7  a preview reports the schedule and writes nothing
 *   RP8  a not-yet-invoiced instalment a payment names cannot be removed or re-dated
 *        (PAID_ROW_CHANGED, nothing written); raising another row's amount around it goes through
 *        and the payment stays on the same row
 *   RP9  a confirmed order billed by its schedule cannot have the schedule removed (SCHEDULE_REQUIRED)
 *   RP10 an instalment's invoice text is saved, kept when a caller that does not send it repeats the
 *        schedule, printed on the instalment's document in place of "Installment 2 of 4", and cleared
 *        when sent empty
 *   RP11 a caller that re-dates an instalment without sending its invoice text is told the text was
 *        removed; once an instalment is invoiced its text cannot be changed by a direct save
 *
 * Deterministic. Every check runs inside a rolled-back transaction.
 *
 * CONNECTS TO:
 *   CODE: ReplacePaymentScheduleOperation · PaymentScheduleReplacement · ScheduleShortfalls
 */
import { BaseRemotableOperation } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import type { OrdersReplacePaymentScheduleInput, OrdersReplacePaymentScheduleOutput } from '@mj-biz-apps/orders-entities';
import { ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from '../entity-names.js';
import { CreateOrdersFixture, CreateProductPrice, Fx, InRolledBackTransaction, TeardownOrdersFixture, TxOne } from '../fixture.js';
import { BuildOrder } from '../order-builder.js';
import { BuildInvoiceDocuments, type OrderHeaderPaymentScheduleEntityServer } from '@mj-biz-apps/orders-core-entities-server';
import { issue, pay, schedule, scheduledOrder } from './payment-schedule.checks.js';

const FOUR = [
    { DueDate: '2026-07-01', Amount: 2500 },
    { DueDate: '2026-10-01', Amount: 2500 },
    { DueDate: '2027-01-01', Amount: 2500 },
    { DueDate: '2027-04-01', Amount: 2500.03 },
];

async function replace(ctx: IntegrationCheckContext, input: OrdersReplacePaymentScheduleInput): Promise<OrdersReplacePaymentScheduleOutput> {
    const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<OrdersReplacePaymentScheduleInput, OrdersReplacePaymentScheduleOutput>>(
        BaseRemotableOperation,
        'Orders.ReplacePaymentSchedule',
    );
    Assert(op != null, "'Orders.ReplacePaymentSchedule' is not registered");
    const result = await op!.Execute(input, { provider: ctx.Provider, user: ctx.User });
    Assert(result.Success, `ReplacePaymentSchedule did not execute: ${result.ErrorMessage ?? 'unknown'}`);
    return result.Output!;
}

/** A saved, unconfirmed order for one product at `gross`. */
async function draftOrder(ctx: IntegrationCheckContext, gross: number): Promise<string> {
    const f = Fx();
    await CreateProductPrice(ctx, f.Products.WidgetA, gross);
    const draft = await BuildOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        OrderDate: new Date('2026-07-01T00:00:00Z'),
        Lines: [{ ProductID: f.Products.WidgetA, Quantity: 1, UnitPrice: gross }],
    });
    Assert(await draft.Order.Save(), `draft must save: ${draft.Order.LatestResult?.CompleteMessage ?? ''}`);
    return draft.Order.ID as string;
}

/** Two instalments due after any date a check runs on, so confirm issues neither. */
const FUTURE_TWO = [
    { InstallmentNumber: 1, DueDate: '2027-03-01', Amount: 5000 },
    { InstallmentNumber: 2, DueDate: '2027-06-01', Amount: 5000.03 },
];

/** A returned row's invoice text. The cast goes once the operation's types are regenerated. */
const invoiceTextOf = (row: OrdersReplacePaymentScheduleOutput['Rows'][number]): string | null =>
    (row as { InvoiceText?: string | null }).InvoiceText ?? null;

const shape = (rows: Awaited<ReturnType<typeof schedule>>) =>
    rows.map((r) => `${r.InstallmentNumber}:${r.DueDate}:${Number(r.Amount).toFixed(2)}:${r.Status}`).join(' | ');

export const ScheduleReplaceChecks: NamedCheck[] = [
    {
        Id: 'schedule-replace.RP1',
        Name: 'RP1: four rows become four Scheduled rows by due date, and the same list again writes nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await draftOrder(ctx, 10000.03);
                const out = await replace(ctx, { OrderHeaderID: orderID, Rows: [...FOUR].reverse() });
                Assert(out.Success, `replace: ${out.Message}`);
                AssertEqual(out.Written, 4, 'four rows written');
                const rows = await schedule(ctx, orderID);
                AssertEqual(
                    shape(rows),
                    '1:2026-07-01:2500.00:Scheduled | 2:2026-10-01:2500.00:Scheduled | 3:2027-01-01:2500.00:Scheduled | 4:2027-04-01:2500.03:Scheduled',
                    'numbered by due date, whatever order they were sent in',
                );
                Assert(rows.every((r) => r.CompanyID.toLowerCase() === Fx().CoA.ID.toLowerCase()), "every row is the order company's");

                const again = await replace(ctx, { OrderHeaderID: orderID, Rows: FOUR });
                Assert(again.Success && !again.Changed, `the same list again changes nothing: ${again.Message}`);
                AssertEqual(shape(await schedule(ctx, orderID)), shape(rows), 'schedule unchanged');
            }),
    },
    {
        Id: 'schedule-replace.RP2',
        Name: 'RP2: a draft keeps a list that does not tie, with a warning saying by how much (golive #507)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A draft's lines are still moving, so its schedule may be short of them; the confirm is
                // where it must tie (payment-schedule.PS1 and PS-Y), and a confirmed order's always must (RP4).
                const orderID = await draftOrder(ctx, 10000.03);
                const out = await replace(ctx, { OrderHeaderID: orderID, Rows: FOUR.slice(0, 3).concat({ DueDate: '2027-04-01', Amount: 2500.02 }) });
                Assert(out.Success, `saved: ${out.Message}`);
                const warning = String((out as { Warning?: string | null }).Warning ?? '');
                Assert(warning.includes('0.01 unscheduled'), `the warning says by how much: ${warning}`);
                AssertEqual((await schedule(ctx, orderID)).length, 4, 'the four rows were written');
            }),
    },
    {
        Id: 'schedule-replace.RP3',
        Name: 'RP3: a row with no amount is refused by name',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await draftOrder(ctx, 10000.03);
                const out = await replace(ctx, {
                    OrderHeaderID: orderID,
                    Rows: [FOUR[0], { DueDate: '2026-10-01', Amount: Number.NaN }],
                });
                AssertEqual(out.Code, 'INVALID_ROW', `refused: ${out.Message}`);
                Assert(String(out.Message).includes('Row 2'), `names the row: ${out.Message}`);
            }),
    },
    {
        Id: 'schedule-replace.RP4',
        Name: 'RP4: on a confirmed order the invoiced instalment is kept and the rest change in place',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(
                    ctx,
                    [
                        { InstallmentNumber: 1, DueDate: '2026-07-01', Amount: 2500 },
                        { InstallmentNumber: 2, DueDate: '2026-10-01', Amount: 7500.03 },
                    ],
                    { gross: 10000.03 },
                );
                Assert(built.saved, `confirm: ${built.message}`);
                const before = await schedule(ctx, built.orderID);
                AssertEqual(before[0].Status, 'Invoiced', 'confirm issued the instalment due on the order date');

                const out = await replace(ctx, { OrderHeaderID: built.orderID, Rows: FOUR });
                Assert(out.Success, `replace: ${out.Message}`);
                AssertEqual(out.Kept, 1, 'one instalment kept');
                const after = await schedule(ctx, built.orderID);
                AssertEqual(
                    shape(after),
                    '1:2026-07-01:2500.00:Invoiced | 2:2026-10-01:2500.00:Scheduled | 3:2027-01-01:2500.00:Scheduled | 4:2027-04-01:2500.03:Scheduled',
                    'the invoiced row stays first and the rest follow by date',
                );
                AssertEqual(after[0].DocumentNumber, before[0].DocumentNumber, 'the invoiced number is unchanged');
                AssertEqual(after[1].ID, before[1].ID, 'the Scheduled row was changed in place, not replaced');
            }),
    },
    {
        Id: 'schedule-replace.RP5',
        Name: 'RP5: a list that changes the invoiced instalment is refused, naming it',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(
                    ctx,
                    [
                        { InstallmentNumber: 1, DueDate: '2026-07-01', Amount: 2500 },
                        { InstallmentNumber: 2, DueDate: '2026-10-01', Amount: 7500.03 },
                    ],
                    { gross: 10000.03 },
                );
                Assert(built.saved, `confirm: ${built.message}`);
                const before = shape(await schedule(ctx, built.orderID));
                const out = await replace(ctx, {
                    OrderHeaderID: built.orderID,
                    Rows: [
                        { DueDate: '2026-07-01', Amount: 3000 },
                        { DueDate: '2026-10-01', Amount: 7000.03 },
                    ],
                });
                AssertEqual(out.Code, 'INVOICED_ROW_CHANGED', `refused: ${out.Message}`);
                Assert(String(out.Message).includes('Instalment 1'), `names the instalment: ${out.Message}`);
                AssertEqual(shape(await schedule(ctx, built.orderID)), before, 'nothing written');
            }),
    },
    {
        Id: 'schedule-replace.RP6',
        Name: 'RP6: a confirmed order billed in full without a schedule cannot be given one',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(ctx, [], { gross: 10000.03 });
                Assert(built.saved, `confirm: ${built.message}`);
                const out = await replace(ctx, { OrderHeaderID: built.orderID, Rows: FOUR });
                AssertEqual(out.Code, 'BILLED_WITHOUT_SCHEDULE', `refused: ${out.Message}`);
                AssertEqual((await schedule(ctx, built.orderID)).length, 0, 'nothing written');
            }),
    },
    {
        Id: 'schedule-replace.RP7',
        Name: 'RP7: a preview reports the schedule and writes nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await draftOrder(ctx, 10000.03);
                const out = await replace(ctx, { OrderHeaderID: orderID, Rows: FOUR, Preview: true });
                Assert(out.Success && out.WasPreview, `preview: ${out.Message}`);
                AssertEqual(out.Rows.length, 4, 'four rows reported');
                Assert(out.Rows.every((r) => r.OrderHeaderPaymentScheduleID === null), 'none of them exists yet');
                AssertEqual((await schedule(ctx, orderID)).length, 0, 'nothing written');
            }),
    },
    {
        Id: 'schedule-replace.RP8',
        Name: 'RP8: an instalment a payment names cannot be removed or re-dated',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(ctx, FUTURE_TWO, { gross: 10000.03 });
                Assert(built.saved, `confirm: ${built.message}`);
                const paid = await pay(ctx, built.orderID, 1000, built.ids[1]);
                Assert(paid.Saved, `payment naming instalment 2: ${paid.Message}`);
                const before = shape(await schedule(ctx, built.orderID));

                const removed = await replace(ctx, { OrderHeaderID: built.orderID, Rows: [{ DueDate: '2027-03-01', Amount: 10000.03 }] });
                AssertEqual(removed.Code, 'PAID_ROW_CHANGED', `removing it is refused: ${removed.Message}`);
                Assert(String(removed.Message).includes('Instalment 2'), `names the instalment: ${removed.Message}`);

                const moved = await replace(ctx, {
                    OrderHeaderID: built.orderID,
                    Rows: [
                        { DueDate: '2027-03-01', Amount: 5000 },
                        { DueDate: '2027-07-01', Amount: 5000.03 },
                    ],
                });
                AssertEqual(moved.Code, 'PAID_ROW_CHANGED', `re-dating it is refused: ${moved.Message}`);
                AssertEqual(shape(await schedule(ctx, built.orderID)), before, 'nothing written');

                const raised = await replace(ctx, {
                    OrderHeaderID: built.orderID,
                    Rows: [
                        { DueDate: '2027-03-01', Amount: 4000 },
                        { DueDate: '2027-06-01', Amount: 6000.03 },
                    ],
                });
                Assert(raised.Success, `raising it goes through: ${raised.Message}`);
                const after = await schedule(ctx, built.orderID);
                AssertEqual(after[1].ID.toLowerCase(), built.ids[1].toLowerCase(), 'instalment 2 is the same row');
                AssertEqual(Number(after[1].AmountPaid), 1000, 'and still carries the payment');
            }),
    },
    {
        Id: 'schedule-replace.RP9',
        Name: 'RP9: a confirmed order billed by its schedule cannot have it removed',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(ctx, FUTURE_TWO, { gross: 10000.03 });
                Assert(built.saved, `confirm: ${built.message}`);
                const before = shape(await schedule(ctx, built.orderID));
                const out = await replace(ctx, { OrderHeaderID: built.orderID, Rows: [] });
                AssertEqual(out.Code, 'SCHEDULE_REQUIRED', `refused: ${out.Message}`);
                AssertEqual(shape(await schedule(ctx, built.orderID)), before, 'nothing written');
            }),
    },
    {
        Id: 'schedule-replace.RP10',
        Name: "RP10: an instalment's invoice text is saved, kept by a caller that does not send it, printed on the document, and cleared when sent empty",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const orderID = await draftOrder(ctx, 10000.03);
                const TEXT = 'Second half of the license fee';
                const withText = FOUR.map((r, i) => (i === 1 ? { ...r, InvoiceText: `  ${TEXT} ` } : r));
                const set = await replace(ctx, { OrderHeaderID: orderID, Rows: withText });
                Assert(set.Success, `set: ${set.Message}`);
                AssertEqual(set.Rows.map((r) => invoiceTextOf(r) ?? '').join('|'), `|${TEXT}||`, 'the text is on the second instalment, trimmed');

                // A caller that knows nothing about invoice text (the deal's schedule) repeats the list.
                const again = await replace(ctx, { OrderHeaderID: orderID, Rows: FOUR });
                Assert(again.Success, `again: ${again.Message}`);
                AssertEqual(again.Written, 0, 'nothing is written');
                AssertEqual(invoiceTextOf(again.Rows[1]), TEXT, 'the text is kept');

                const rows = await schedule(ctx, orderID);
                const built = await BuildInvoiceDocuments(orderID, ctx.Provider, ctx.User, { AsOf: '2026-07-01', PaymentScheduleID: rows[1].ID });
                Assert(built.Success, `document: ${built.Message}`);
                const instalment = built.Documents[0].Ladder.find((r) => r.Kind === 'Instalment');
                AssertEqual(instalment?.Label, TEXT, 'the document prints the text in place of "Installment 2 of 4"');
                AssertEqual(instalment?.Note ?? null, null, 'and adds nothing to it');
                const plain = await BuildInvoiceDocuments(orderID, ctx.Provider, ctx.User, { AsOf: '2026-07-01', PaymentScheduleID: rows[0].ID });
                AssertEqual(plain.Documents[0].Ladder.find((r) => r.Kind === 'Instalment')?.Label, 'Installment 1 of 4', 'an instalment without text prints the standard wording');

                const cleared = await replace(ctx, { OrderHeaderID: orderID, Rows: FOUR.map((r, i) => (i === 1 ? { ...r, InvoiceText: '' } : r)) });
                Assert(cleared.Success, `clear: ${cleared.Message}`);
                AssertEqual(invoiceTextOf(cleared.Rows[1]), null, 'sent empty, the text is cleared');
            }),
    },
    {
        Id: 'schedule-replace.RP11',
        Name: 'RP11: text dropped by a re-dated row is reported, and an invoiced instalment keeps its text against a direct save',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const built = await scheduledOrder(ctx, FUTURE_TWO, { gross: 10000.03 });
                Assert(built.saved, `confirm: ${built.message}`);
                const rows = FUTURE_TWO.map((r) => ({ DueDate: r.DueDate, Amount: r.Amount }));
                const set = await replace(ctx, { OrderHeaderID: built.orderID, Rows: rows.map((r, i) => ({ ...r, InvoiceText: `Part ${i + 1}` })) });
                Assert(set.Success, `set: ${set.Message}`);

                const redated = await replace(ctx, { OrderHeaderID: built.orderID, Rows: [rows[0], { ...rows[1], DueDate: '2027-07-01' }] });
                Assert(redated.Success, `re-date: ${redated.Message}`);
                AssertEqual(invoiceTextOf(redated.Rows[0]), 'Part 1', 'the untouched instalment keeps its text');
                AssertEqual(invoiceTextOf(redated.Rows[1]), null, 'the re-dated one loses it');
                const warning = String((redated as { Warning?: string | null }).Warning ?? '');
                Assert(warning.includes('Instalment 2') && warning.includes('invoice text'), `the warning names it: ${warning}`);

                Assert((await issue(ctx, built.ids[0])).Success, 'issue instalment 1');
                const row = await ctx.Provider.GetEntityObject<OrderHeaderPaymentScheduleEntityServer>(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ctx.User);
                Assert(await row.Load(built.ids[0]), 'load the invoiced instalment');
                row.InvoiceText = 'Changed after invoicing';
                const saved = await row.Save();
                AssertEqual(saved, false, 'the change is refused');
                Assert(String(row.LatestResult?.CompleteMessage ?? '').includes('invoice text cannot change'), `and says why: ${row.LatestResult?.CompleteMessage}`);
                const stored = await TxOne<{ InvoiceText: string | null }>(ctx, `SELECT InvoiceText FROM __mj_BizAppsOrders.OrderHeaderPaymentSchedule WHERE ID='${built.ids[0]}'`);
                AssertEqual(stored.InvoiceText, 'Part 1', 'the invoiced instalment still has its text');
            }),
    },
];

for (const check of ScheduleReplaceChecks) {
    IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle('schedule-replace', {
    Setup: async (ctx) => {
        await CreateOrdersFixture(ctx);
    },
    Teardown: TeardownOrdersFixture,
});
