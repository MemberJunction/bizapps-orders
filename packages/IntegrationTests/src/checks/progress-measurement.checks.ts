/**
 * progress-measurement — percentage-of-completion by attested catch-up (AIDP-26 · golive #241 · plan Part F, D90).
 *
 * WHY IT EXISTS
 * The three shipped rev-rec types compute their whole schedule at booking. A project's revenue is
 * not knowable then: it follows how much of the work is done. `Orders.RecordProgress` takes a dated,
 * signed observation of cumulative percent complete and posts the difference from what is already
 * recognised, so revenue moves forwards AND backwards through one subtraction and ties exactly at
 * 100%. Every failure mode here is a quiet one — an entry that balances but is wrong — so the checks
 * hold the arithmetic to the cent.
 *
 * WHAT IT PROVES
 *   PM1  40% → 70% → 55% → 100% posts four entries summing exactly to the line, the third NEGATIVE,
 *        the fourth landing the odd cent; RecognizedToDateAfter agrees with the ledger at every step
 *   PM2  a POC line books Dr AR / Cr Deferred Revenue and stages NO recognition entries
 *   PM3  Preview: true writes nothing — observation rows and journal entries both unchanged
 *   PM4  a posted observation refuses modification (the trigger is the floor; DELETE shares its branch)
 *   PM5  an unchanged percent is a success that writes no entry
 *   PM6  a non-POC line, and an observation dated on or before the last one, are refused
 *   PM7  Andrew's Scenario 4 end to end on a SCHEDULED project — nine steps, each entry's contra
 *        legs and the line's running totals exactly as his table states them, closing at zero
 *   PM8  the same nine steps with tax on the order, which is what makes the BASIS observable: both
 *        running totals move by net while AR moves by net + tax and the tax account by the tax
 *   PM9  a POC project billed by INSTALMENT appears on the attestation screen — it books no entry
 *        of its own at confirm, so a worklist keyed on one hid the case the screen exists for
 *   PM10 a REVERSAL line stores its recognition NEGATIVE, so an origin and its reversal net to zero
 *   PM11 a DISCOUNTED project credits Sales the gross share and debits Sales Discounts its share on
 *        every attestation, closing at exactly the discount once the line reaches 100%
 *   PM12 a date two or more months before the current month WARNS and still posts; the prior month
 *        and earlier this month do not, and a Posted batch in the month adds no warning (golive #316)
 *   PM13 a Posted observation can only be written by the operation — hand-insert and Draft→Posted
 *        are both refused, by the entity guard and by the trigger respectively
 *   PM14 and the operation itself still posts, so the guard admits exactly one writer
 *   PM15 a user whose ONLY role is Engagement Lead attests: the observation and its entry land
 *   PM16 a UI-only user is refused before anything is written — observation and ledger counts unchanged
 *   PM17 an Account Director (OverrideAny, no Attest) is refused too, so the two grants are separable
 *   PM18 a date after today WARNS and still posts; today does not
 *   PM19 a mistyped future date is recoverable: a supervisor supersedes it, the reversal nets it to
 *        zero ON ITS OWN DATE, the replacement catches up from the restored total, and the next
 *        month's ordinary attestation is accepted again
 *   PM20 supersede without the grant is refused and writes nothing
 *   PM21 only the latest observation can be superseded, so nothing is reversed twice — and the
 *        filtered unique index refuses a second row naming the same observation
 *   PM22 the worklist's "last attested" is the replacement, not the superseded row
 *   PM23 a mistyped 100% leaves the default worklist but not the complete one, and is superseded ON
 *        ITS OWN DATE; a second ordinary row on that date is still refused by the filtered index
 *   PM24 an invoice posted between the mistake and the supersede: revenue nets to zero on the
 *        mistaken date, the contra legs need not, and the line's end balances match a control line
 *        that was never mistyped
 *   PM25 finance's books-closed-through date (golive #316): a measurement date on or before it is
 *        refused on preview and post, supersede included; a supersede of an observation in a closed
 *        month books its reversal on the first open day, while the replacement's catch-up posts on
 *        the date entered, and preview and post agree on the dates
 *
 *   PM26 progress is recorded on a line another app has frozen (a closed deal's): the line's
 *        RecognizedToDate is Orders' own running total, not an edit to what was sold
 *
 * Every attestation here is made as an Engagement Lead-only user, never the System owner, so each
 * check also proves the role is enough on its own.
 *
 * Deterministic. Every check runs inside a rolled-back transaction.
 *
 * CONNECTS TO:
 *   CODE: RecordProgressOperation · OrderJournalEntryFactory.BuildProgressDraft · RevenueRecognition.ComputeCatchUp
 *         ProgressSupersede
 *   DB:   V202609260200__v5.13.0__OrderLineProgressMeasurement.sql
 *         V202610020800__v5.23.x__OrderLineProgressMeasurement_Supersede.sql
 */
import { BaseRemotableOperation, UserInfo, UserRoleInfo } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration';
import {
    CreateProductPrice,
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
import { RegisterOrderLineEditVeto, Today } from '@mj-biz-apps/orders-entities';
import { ConfirmOrder } from '../order-builder.js';
import { ORDER_HEADER_ENTITY, ORDER_LINE_ENTITY, ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY } from '../entity-names.js';
import { issue, scheduledOrder, type Instalment } from './payment-schedule.checks.js';

const SALES = '40100';
const DEFERRED = '21301';
const AR = '11201';
/** The contract asset: revenue earned ahead of billing (D92 rule 2). */
const UNBILLED = '11300';
/** Contra-revenue. Under #225 the discount is booked once, at recognition — never on the invoice. */
const DISCOUNTS = '41000';
/** Sales tax payable — the account that separates the net basis from the AR debit. */
const TAX = '21500';

/** Day 1 of the month `offset` months from the one containing `isoDate`, on the date's own parts. */
function monthStart(isoDate: string, offset: number): string {
    const [y, m] = isoDate.slice(0, 10).split('-').map(Number);
    const d = new Date(Date.UTC(y, m - 1 + offset, 1));
    return d.toISOString().slice(0, 10);
}

function dayBefore(isoDate: string): string {
    const [y, m, d] = isoDate.slice(0, 10).split('-').map(Number);
    return new Date(Date.UTC(y, m - 1, d - 1)).toISOString().slice(0, 10);
}

function dayAfter(isoDate: string): string {
    const [y, m, d] = isoDate.slice(0, 10).split('-').map(Number);
    return new Date(Date.UTC(y, m - 1, d + 1)).toISOString().slice(0, 10);
}

interface RecordOutput {
    Success: boolean;
    Message?: string;
    FutureDateWarning?: string | null;
    BackDatedWarning?: string | null;
    SupersededMeasurementID?: string | null;
    ReversalAmount?: number;
    ReversalJournalEntryID?: string | null;
    ReversalDate?: string | null;
    CatchUpDate?: string | null;
    Preview: boolean;
    RecognizedToDateBefore?: number;
    RecognizedToDateAfter?: number;
    RecognitionAmount?: number;
    OrderLineProgressMeasurementID?: string | null;
    JournalEntryID?: string | null;
}
interface RecordInput {
    OrderLineID: string;
    MeasurementDate: string;
    PercentComplete: number;
    Preview?: boolean;
    SupersedesMeasurementID?: string | null;
}

function operation<I, O>(key: string) {
    const op = MJGlobal.Instance.ClassFactory.CreateInstance<BaseRemotableOperation<I, O>>(BaseRemotableOperation, key);
    Assert(op != null, `'${key}' is not registered`);
    return op!;
}

/**
 * The context user with every role replaced by the one named — the same person, holding only that
 * role, so `AttestedByUserID` still points at a real user row. The role comes from synced metadata:
 * a missing one means `mj sync push` has not run against this database.
 */
function withOnlyRole(ctx: IntegrationCheckContext, roleName: string): UserInfo {
    const role = ctx.Provider.Roles.find((r) => r.Name === roleName);
    Assert(role != null, `role '${roleName}' is not in metadata — run mj sync push for this app`);
    const userRole = new UserRoleInfo({ UserID: ctx.User.ID, RoleID: role!.ID, Role: role!.Name });
    return new UserInfo(ctx.Provider, { ...ctx.User, UserRoles: [userRole] });
}

async function record(ctx: IntegrationCheckContext, input: RecordInput, user = withOnlyRole(ctx, 'Engagement Lead')): Promise<RecordOutput> {
    const result = await operation<RecordInput, RecordOutput>('Orders.RecordProgress').Execute(input, { provider: ctx.Provider, user });
    Assert(result.Success, `RecordProgress did not execute: ${result.ErrorMessage ?? 'unknown'}`);
    return result.Output!;
}

/** A booked $1,000.01 project line — the odd cent is the point. Returns the line id. */
async function bookedProjectLine(ctx: IntegrationCheckContext, productID = Fx().Products.PocA, unitPrice = 1000.01) {
    const f = Fx();
    const result = await ConfirmOrder(ctx.User, {
        CompanyID: f.CoA.ID,
        BillToOrganizationID: f.Customers.OrganizationID,
        OrderDate: new Date('2026-07-01T00:00:00Z'),
        Lines: [{ ProductID: productID, Quantity: 1, UnitPrice: unitPrice, ServicePeriodStart: '2026-07-01', ServicePeriodEnd: '2026-12-31' }],
    } as Parameters<typeof ConfirmOrder>[1]);
    Assert(result.Saved, `confirm failed: ${result.Message}`);
    const orderID = result.Order.ID as string;
    const lineID = result.Lines[0].ID as string;
    const headerEntity = ctx.Provider.EntityByName(ORDER_HEADER_ENTITY);
    const lineEntity = ctx.Provider.EntityByName(ORDER_LINE_ENTITY);
    for (const [ent, recID] of [
        [headerEntity, orderID],
        [lineEntity, lineID],
    ] as const) {
        if (!ent?.ID) continue;
        // Grant read visibility inside the rolled-back check transaction so Engagement Lead /
        // Orders Revenue Supervisor test personas satisfy RecordAccess RLS on Order Headers,
        // Order Lines, and Order Line Progress Measurements in GetProgressWorklist.
        const key = recID.toLowerCase();
        await TxQuery(
            ctx,
            `IF NOT EXISTS (
                 SELECT 1 FROM __mj.RecordAccessGrant
                 WHERE EntityID = '${ent.ID}' AND RecordUUID = '${recID}' AND PrincipalType = N'Everyone'
             )
             INSERT INTO __mj.RecordAccessGrant
                 (EntityID, RecordUUID, RecordKey, PrincipalType, PrincipalID, CanRead, CanUpdate, CanDelete, CanShare,
                  MaxVisibilityTier, InheritUpHierarchy, PropagatesToLinked, SourceKind, SourceEntityID, SourceRecordKey)
             VALUES
                 ('${ent.ID}', '${recID}', '${key}', N'Everyone', NULL, 1, 0, 0, 0,
                  1, 0, 1, N'Owner', '${ent.ID}', '${key}')`,
        );
    }
    return { orderID, lineID };
}

/** Every recognition entry on the line as a SIGNED amount: + when Sales is credited, − when debited. */
async function recognitionEntries(ctx: IntegrationCheckContext, lineID: string) {
    return TxQuery<{ ID: string; EffectiveDate: string; Signed: number }>(
        ctx,
        `SELECT je.ID, CONVERT(varchar(10), je.EffectiveDate, 23) AS EffectiveDate,
                (SELECT SUM(ISNULL(jel.CreditAmount, 0)) - SUM(ISNULL(jel.DebitAmount, 0))
                   FROM ${ACCT_SCHEMA}.JournalEntryLine jel JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                  WHERE jel.JournalEntryID = je.ID AND gl.Code = '${SALES}') AS Signed
           FROM ${ACCT_SCHEMA}.vwJournalEntries je
          WHERE je.LinkedRecordID = '${lineID}'
            AND (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition'
          ORDER BY je.EffectiveDate`,
    );
}

const observations = (ctx: IntegrationCheckContext, lineID: string) =>
    TxQuery<{ ID: string; MeasurementDate: string; PercentComplete: number; RecognizedToDateBefore: number; RecognizedToDateAfter: number; RecognitionAmount: number; JournalEntryID: string | null; Status: string }>(
        ctx,
        `SELECT ID, CONVERT(varchar(10), MeasurementDate, 23) AS MeasurementDate, PercentComplete, RecognizedToDateBefore, RecognizedToDateAfter, RecognitionAmount, JournalEntryID, Status
           FROM ${ORDERS_SCHEMA}.OrderLineProgressMeasurement WHERE OrderLineID = '${lineID}' ORDER BY MeasurementDate`,
    );

const cents = (n: number) => Math.round(n * 100) / 100;

/**
 * An attester who can also supersede, holding Engagement Lead AND Orders Revenue Supervisor, built the
 * way {@link withOnlyRole} builds a single-role user. The supervisor role is additive — a supersede is
 * itself an attestation, so it needs Attest as well.
 *
 * ANOTHER ACTIVE USER, not the context user (golive #397): the person who records progress on an
 * order may not replace it there, and every other check records as the context user.
 */
async function supervisor(ctx: IntegrationCheckContext): Promise<UserInfo> {
    const other = await TxOne<{ ID: string }>(ctx, `SELECT TOP 1 ID FROM __mj.[User] WHERE IsActive = 1 AND ID <> '${ctx.User.ID}' ORDER BY ID`);
    Assert(other != null, 'the supervisor needs a second active user');
    const roles = ['Engagement Lead', 'Orders Revenue Supervisor'].map((name) => {
        const role = ctx.Provider.Roles.find((r) => r.Name === name);
        Assert(role != null, `role '${name}' is not in metadata — run mj sync push for this app`);
        return new UserRoleInfo({ UserID: other!.ID, RoleID: role!.ID, Role: role!.Name });
    });
    return new UserInfo(ctx.Provider, { ...ctx.User, ID: other!.ID, Name: 'Revenue Supervisor', UserRoles: roles });
}

interface WorklistOutput {
    Success: boolean;
    Message?: string;
    CanSupersede: boolean;
    Rows: Array<{
        OrderLineID: string;
        LastMeasurementID?: string | null;
        LastMeasurementDate?: string | null;
        LastPercentComplete: number;
        RecordBlockedReason?: string | null;
        SupersedeBlockedReason?: string | null;
    }>;
}

/** The worklist's whole output, including the supersede flag the rows-only helper below drops. */
async function worklistOutput(ctx: IntegrationCheckContext, user = withOnlyRole(ctx, 'Engagement Lead')): Promise<WorklistOutput> {
    const result = await operation<{ IncludeComplete?: boolean }, WorklistOutput>('Orders.GetProgressWorklist').Execute({ IncludeComplete: true }, { provider: ctx.Provider, user });
    Assert(result.Success, `GetProgressWorklist did not execute: ${result.ErrorMessage ?? 'unknown'}`);
    return result.Output!;
}

const lineTotal = (ctx: IntegrationCheckContext, lineID: string) =>
    TxOne<{ RecognizedToDate: number }>(ctx, `SELECT RecognizedToDate FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`);

/** The refusal for a date in a month finance has closed (golive #316). */
const CLOSED_BOOKS = 'This month has already been closed by finance. Please contact them to proceed.';

/** Set the line's company's books-closed-through date, or clear it. Rolled back with the check. */
async function closeBooksThrough(ctx: IntegrationCheckContext, lineID: string, date: string | null): Promise<void> {
    const { CompanyID } = await TxOne<{ CompanyID: string }>(ctx, `SELECT CompanyID FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`);
    const rows = await TxQuery<{ ID: string }>(ctx, `SELECT ID FROM ${ACCT_SCHEMA}.AccountingCompanyProfile WHERE ID = '${CompanyID}'`);
    AssertEqual(rows.length, 1, "the line's company has an accounting profile");
    await TxQuery(
        ctx,
        `UPDATE ${ACCT_SCHEMA}.AccountingCompanyProfile SET BooksClosedThroughDate = ${date ? `'${date}'` : 'NULL'} WHERE ID = '${CompanyID}'`,
    );
}


/* ────────────────────────────────────────────────────────────────────────────
 * Andrew's Scenario 4 (#227): a $100,000 project on four quarterly instalments of $25,000 in
 * advance, attested monthly, including a backward slide at month 7.
 *
 * It lives here rather than in `payment-schedule` because what it exercises is RULE 2 CHOOSING ITS
 * CONTRA ACCOUNT — the same table `ContractBalance.test.ts` proves arithmetically, driven end to end
 * through real confirms, real invoices and real attestations, so the two cannot agree on paper while
 * disagreeing in the ledger.
 *
 * AMOUNTS ARE DEBIT-POSITIVE, which is why his credits appear as negatives: one convention for every
 * account makes a step's four assertions readable side by side. `Deferred` and `Unbilled` are the
 * legs the two rules produce; `Billed` and `Recognized` are the line's running totals AFTER the
 * step, exactly as his table states them.
 * ──────────────────────────────────────────────────────────────────────────── */

/**
 * Four quarters in advance. Instalment 1 falls on the order date, so confirm issues it (D92).
 *
 * The amounts are the CHARGED gross, because that is what the schedule ties to — so a 10% tax turns
 * Andrew's 25,000 instalments into 27,500 while his table's numbers stay the net ones.
 */
const quarterly = (taxRate: number): Instalment[] =>
    [1, 2, 3, 4].map((n) => ({
        InstallmentNumber: n,
        DueDate: ['2026-07-01', '2026-10-01', '2027-01-01', '2027-04-01'][n - 1],
        Amount: cents(25_000 * (1 + taxRate)),
    }));

interface ScenarioStep {
    Kind: 'invoice' | 'attest';
    Label: string;
    /** `invoice` only — which instalment to issue. */
    Instalment?: number;
    /** `attest` only. */
    Date?: string;
    Percent?: number;
    AR?: number;
    Sales?: number;
    Deferred: number;
    Unbilled: number;
    Billed: number;
    Recognized: number;
}

const SCENARIO_4: ScenarioStep[] = [
    { Kind: 'invoice', Label: 'Order confirmed — installment 1 issued', Instalment: 1, AR: 25_000, Deferred: -25_000, Unbilled: 0, Billed: 25_000, Recognized: 0 },
    { Kind: 'attest', Label: 'Month 1, attested 40%', Date: '2026-07-31', Percent: 0.4, Sales: -40_000, Deferred: 25_000, Unbilled: 15_000, Billed: 25_000, Recognized: 40_000 },
    { Kind: 'invoice', Label: 'Quarter 2 invoice', Instalment: 2, AR: 25_000, Deferred: -10_000, Unbilled: -15_000, Billed: 50_000, Recognized: 40_000 },
    { Kind: 'attest', Label: 'Month 5, attested 45%', Date: '2026-11-30', Percent: 0.45, Sales: -5_000, Deferred: 5_000, Unbilled: 0, Billed: 50_000, Recognized: 45_000 },
    { Kind: 'invoice', Label: 'Quarter 3 invoice', Instalment: 3, AR: 25_000, Deferred: -25_000, Unbilled: 0, Billed: 75_000, Recognized: 45_000 },
    { Kind: 'attest', Label: 'Month 7, attested 40%', Date: '2027-01-31', Percent: 0.4, Sales: 5_000, Deferred: -5_000, Unbilled: 0, Billed: 75_000, Recognized: 40_000 },
    { Kind: 'attest', Label: 'Month 9, attested 90%', Date: '2027-03-31', Percent: 0.9, Sales: -50_000, Deferred: 35_000, Unbilled: 15_000, Billed: 75_000, Recognized: 90_000 },
    { Kind: 'invoice', Label: 'Quarter 4 invoice', Instalment: 4, AR: 25_000, Deferred: -10_000, Unbilled: -15_000, Billed: 100_000, Recognized: 90_000 },
    { Kind: 'attest', Label: 'Month 12, attested 100%', Date: '2027-06-30', Percent: 1, Sales: -10_000, Deferred: 10_000, Unbilled: 0, Billed: 100_000, Recognized: 100_000 },
];

/** Attest one step and return the entry it posted. */
async function attestStep(ctx: IntegrationCheckContext, lineID: string, step: ScenarioStep): Promise<string> {
    const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: step.Date!, PercentComplete: step.Percent! });
    Assert(out.Success, `${step.Label}: ${out.Message}`);
    Assert(!!out.JournalEntryID, `${step.Label}: an entry was written`);
    return out.JournalEntryID!;
}

/** Issue one instalment and return its entry — or, for instalment 1, the one confirm already posted. */
async function invoiceStep(ctx: IntegrationCheckContext, scheduleID: string): Promise<string> {
    const before = await TxOne<{ JournalEntryID: string | null; Status: string }>(
        ctx,
        `SELECT JournalEntryID, Status FROM ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule WHERE ID = '${scheduleID}'`,
    );
    // Instalment 1 is already Invoiced: confirm issues everything due on or before the order date,
    // through this same path. Issuing it again would be refused, quite correctly (PS-E).
    if (before.Status !== 'Scheduled') {
        Assert(!!before.JournalEntryID, 'an installment issued at confirm carries its billing entry');
        return before.JournalEntryID!;
    }
    await issue(ctx, scheduleID);
    const after = await TxOne<{ JournalEntryID: string | null }>(
        ctx,
        `SELECT JournalEntryID FROM ${ORDERS_SCHEMA}.OrderHeaderPaymentSchedule WHERE ID = '${scheduleID}'`,
    );
    Assert(!!after.JournalEntryID, 'invoicing an installment writes its billing entry');
    return after.JournalEntryID!;
}

/** One entry's movement per account, DEBITS LESS CREDITS, so every step reads in one convention. */
const entryLegs = (ctx: IntegrationCheckContext, journalEntryID: string) =>
    TxQuery<{ Code: string; Net: number }>(
        ctx,
        `SELECT gl.Code, SUM(ISNULL(jel.DebitAmount, 0)) - SUM(ISNULL(jel.CreditAmount, 0)) AS Net
           FROM ${ACCT_SCHEMA}.JournalEntryLine jel
           JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
          WHERE jel.JournalEntryID = '${journalEntryID}'
          GROUP BY gl.Code`,
    );

const netOn = (legs: Array<{ Code: string; Net: number }>, code: string): number =>
    cents(legs.filter((l) => l.Code === code).reduce((sum, l) => sum + Number(l.Net), 0));

const lineTotals = (ctx: IntegrationCheckContext, lineID: string) =>
    TxOne<{ BilledToDate: number; RecognizedToDate: number }>(
        ctx,
        `SELECT BilledToDate, RecognizedToDate FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`,
    );


/**
 * Drive Andrew's nine steps against a real scheduled project and assert every leg of every entry.
 *
 * WHY IT RUNS TWICE, ONCE WITH TAX. Untaxed, the line's net, its gross and its instalment amount are
 * all 100,000, so the check cannot tell which of those `BilledToDate` is measured on — it passes on
 * either basis, which makes it decorative about the one thing D92 most needs pinned. `BilledToDate`
 * had two writers on different bases and nothing compared them, and that is exactly how the defect
 * this pair now guards survived review. With a charge on the order the three quantities separate:
 * AR moves by net + tax, the tax account by tax, and BOTH running totals by net alone.
 *
 * The untaxed walk is kept because it is the one a reviewer can read line by line against Andrew's
 * comment; the taxed one is the one that would fail if a writer ever changed basis.
 */
async function walkScenario4(ctx: IntegrationCheckContext, taxRate: number): Promise<void> {
    const { orderID, ids, saved, message } = await scheduledOrder(ctx, quarterly(taxRate), {
        gross: 100_000,
        productID: Fx().Products.PocA,
        ...(taxRate ? { charges: [{ Code: 'SalesTax', Rate: taxRate }] } : {}),
    });
    Assert(saved, `the scheduled project must confirm: ${message}`);
    const lineID = (await TxQuery<{ ID: string }>(ctx, `SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`))[0].ID;

    for (const step of SCENARIO_4) {
        const journalEntryID =
            step.Kind === 'attest' ? await attestStep(ctx, lineID, step) : await invoiceStep(ctx, ids[step.Instalment! - 1]);
        const legs = await entryLegs(ctx, journalEntryID);
        const where = `${step.Label}${taxRate ? ' (taxed)' : ''}`;

        // AR carries the tax; the contra legs and Sales never do — revenue is earned on net.
        const netAR = step.AR ?? 0;
        AssertEqual(netOn(legs, AR), cents(netAR * (1 + taxRate)), `${where}: Accounts Receivable moves by net + tax`);
        AssertEqual(netOn(legs, TAX), cents(-netAR * taxRate), `${where}: the tax account moves by the tax alone`);
        AssertEqual(netOn(legs, SALES), step.Sales ?? 0, `${where}: Sales`);
        AssertEqual(netOn(legs, DEFERRED), step.Deferred, `${where}: Deferred Revenue`);
        AssertEqual(netOn(legs, UNBILLED), step.Unbilled, `${where}: Unbilled Receivable`);
        AssertEqual(cents(legs.reduce((sum, l) => sum + Number(l.Net), 0)), 0, `${where}: the entry balances`);

        // AND THE TOTALS DO NOT MOVE WITH IT. This is the assertion the untaxed walk cannot make.
        const totals = await lineTotals(ctx, lineID);
        AssertEqual(cents(Number(totals.BilledToDate)), step.Billed, `${where}: BilledToDate moves by NET`);
        AssertEqual(cents(Number(totals.RecognizedToDate)), step.Recognized, `${where}: RecognizedToDate moves by NET`);
    }

    // WHERE THE CONTRACT ENDS UP is the point of the whole table: billed in full, earned in full, and
    // neither contra account holding anything. A model that merely balanced every entry could still
    // strand a balance here.
    const final = await lineTotals(ctx, lineID);
    AssertEqual(cents(Number(final.BilledToDate)), 100_000, 'billed in full, on the net basis whatever the tax');
    AssertEqual(cents(Number(final.RecognizedToDate)), 100_000, 'earned in full');
    AssertEqual(
        cents(Number(final.BilledToDate) - Number(final.RecognizedToDate)),
        0,
        'so the line holds nothing in Deferred Revenue and nothing in Unbilled Receivable',
    );
}


interface WorklistRow {
    OrderLineID: string;
    OrderNumber: string;
    LineNumber: number;
    RecognizedToDate: number;
    LastPercentComplete: number;
}

/** The attestation screen's list, read the way the screen reads it. */
async function worklist(ctx: IntegrationCheckContext): Promise<WorklistRow[]> {
    const result = await operation<{ MaxCount?: number }, { Success: boolean; Message?: string; Rows: WorklistRow[] }>(
        'Orders.GetProgressWorklist',
    ).Execute({ MaxCount: 500 }, { provider: ctx.Provider, user: ctx.User });
    Assert(result.Success, `GetProgressWorklist did not execute: ${result.ErrorMessage ?? 'unknown'}`);
    Assert(result.Output!.Success, `GetProgressWorklist reported failure: ${result.Output!.Message}`);
    return result.Output!.Rows;
}

export const ProgressMeasurementChecks: NamedCheck[] = [
    {
        Id: 'progress-measurement.PM1',
        Name: 'PM1: 40% → 70% → 55% → 100% posts four entries summing to the line, the third NEGATIVE, the last landing the cent',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const steps: Array<[string, number]> = [['2026-07-31', 0.4], ['2026-08-31', 0.7], ['2026-09-30', 0.55], ['2026-10-31', 1]];
                for (const [date, pct] of steps) {
                    const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: date, PercentComplete: pct });
                    Assert(out.Success, `${date} @ ${pct}: ${out.Message}`);
                    Assert(!!out.JournalEntryID, `${date}: an entry was written`);
                    // Belt and braces: the materialised After agrees with the ledger after every step.
                    const ledger = cents((await recognitionEntries(ctx, lineID)).reduce((s, e) => s + Number(e.Signed), 0));
                    AssertEqual(ledger, out.RecognizedToDateAfter, `${date}: RecognizedToDateAfter agrees with the sum of posted recognition`);
                }
                const entries = await recognitionEntries(ctx, lineID);
                AssertEqual(entries.length, 4, 'four entries, one per observation');
                const amounts = entries.map((e) => cents(Number(e.Signed)));
                AssertEqual(JSON.stringify(amounts), JSON.stringify([400, 300.01, -150, 450]), 'the deltas, in order');
                Assert(amounts[2] < 0, 'the backward slide is a NEGATIVE delta — a mirrored entry, not a reversal path');
                AssertEqual(cents(amounts.reduce((s, a) => s + a, 0)), 1000.01, 'and they sum EXACTLY to the line, odd cent included');
                const rows = await observations(ctx, lineID);
                AssertEqual(JSON.stringify(rows.map((r) => Number(r.RecognitionAmount))), JSON.stringify(amounts), 'each observation carries the delta it posted');
                AssertEqual(rows.every((r) => r.Status === 'Posted' && r.JournalEntryID != null), true, 'every observation is Posted and points at its entry');
            }),
    },
    {
        Id: 'progress-measurement.PM2',
        Name: 'PM2: a POC line books Dr AR / Cr Deferred Revenue and stages NO recognition entries',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                AssertEqual((await recognitionEntries(ctx, lineID)).length, 0, 'nothing is staged at booking — the schedule is not knowable yet');
                const booking = await TxQuery<{ Code: string; DebitAmount: number; CreditAmount: number }>(
                    ctx,
                    `SELECT gl.Code, jel.DebitAmount, jel.CreditAmount
                       FROM ${ORDERS_SCHEMA}.OrderLine ol
                       JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = ol.JournalEntryID
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE ol.ID = '${lineID}'`,
                );
                AssertEqual(Number(booking.find((l) => l.Code === AR)?.DebitAmount), 1000.01, 'AR debited for the line');
                AssertEqual(Number(booking.find((l) => l.Code === DEFERRED)?.CreditAmount), 1000.01, 'the credit parks in Deferred Revenue');
                AssertEqual(booking.some((l) => l.Code === SALES), false, 'and nothing touches Sales until progress is attested');
            }),
    },
    {
        Id: 'progress-measurement.PM3',
        Name: 'PM3: Preview: true writes nothing — observation rows and journal entries both unchanged',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const jeCount = () => TxOne<{ N: number }>(ctx, `SELECT COUNT(*) AS N FROM ${ACCT_SCHEMA}.JournalEntry`);
                const before = await jeCount();
                const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4, Preview: true });
                Assert(out.Success, out.Message ?? '');
                AssertEqual(out.Preview, true, 'the output says it was a preview');
                AssertEqual(out.RecognitionAmount, 400, 'and shows what WOULD post');
                AssertEqual(out.JournalEntryID ?? null, null, 'no entry id');
                AssertEqual(out.OrderLineProgressMeasurementID ?? null, null, 'no observation id');
                AssertEqual((await observations(ctx, lineID)).length, 0, 'no observation row');
                AssertEqual((await jeCount()).N, before.N, 'no journal entry anywhere');
            }),
    },
    {
        Id: 'progress-measurement.PM4',
        Name: 'PM4: a posted observation refuses modification',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                Assert(out.Success, out.Message ?? '');
                // Raw SQL on purpose: the trigger is the floor that holds even when the entity layer is
                // bypassed. ONE attempt per check — the trigger enforces itself with ROLLBACK TRANSACTION,
                // which aborts the check's ambient transaction along with it (the PS6 precedent). DELETE
                // goes through the identical branch of the same trigger.
                let refused = false;
                try {
                    await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderLineProgressMeasurement SET PercentComplete = 0.9 WHERE ID = '${out.OrderLineProgressMeasurementID}'`);
                } catch (e) {
                    refused = /immutable/i.test(String(e));
                }
                Assert(refused, 'restating a posted percent must be refused by the DB, and the refusal must say why');
            }),
    },
    {
        Id: 'progress-measurement.PM5',
        Name: 'PM5: an unchanged percent is a success that writes no entry',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                Assert((await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 })).Success, 'first observation');
                const again = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.4 });
                Assert(again.Success, `a zero delta is not a failure: ${again.Message}`);
                AssertEqual(again.RecognitionAmount, 0, 'delta zero');
                AssertEqual(again.JournalEntryID ?? null, null, 'no entry written');
                Assert(!!again.OrderLineProgressMeasurementID, 'but the observation itself is recorded — the signer said "still 40%"');
                AssertEqual((await recognitionEntries(ctx, lineID)).length, 1, 'still one entry on the line');
                const rows = await observations(ctx, lineID);
                AssertEqual(rows.length, 2, 'two observations');
                AssertEqual(rows[1].JournalEntryID, null, 'the second points at no entry');
            }),
    },
    {
        Id: 'progress-measurement.PM6',
        Name: 'PM6: a non-POC line, and an observation dated on or before the last one, are refused',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const straight = await bookedProjectLine(ctx, f.Products.DeferredA, 1200);
                const refused = await record(ctx, { OrderLineID: straight.lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.5 });
                AssertEqual(refused.Success, false, 'a straight-line deferred line takes no observation');
                Assert((refused.Message ?? '').includes('at booking'), `and says why: ${refused.Message}`);
                AssertEqual((await observations(ctx, straight.lineID)).length, 0, 'nothing written');

                const { lineID } = await bookedProjectLine(ctx);
                Assert((await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.5 })).Success, 'August posts');
                const backdated = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.6 });
                AssertEqual(backdated.Success, false, 'July cannot be restated after August has posted');
                Assert((backdated.Message ?? '').includes('Corrections happen forward'), `and says why: ${backdated.Message}`);
                AssertEqual((await recognitionEntries(ctx, lineID)).length, 1, 'only the August entry exists');
            }),
    },
    {
        Id: 'progress-measurement.PM7',
        Name: "PM7: Andrew's Scenario 4 end to end — nine steps on a scheduled project, every contra leg where his table says",
        RequiresMutation: true,
        Fn: async (ctx) => InRolledBackTransaction(ctx, () => walkScenario4(ctx, 0)),
    },
    {
        Id: 'progress-measurement.PM8',
        Name: 'PM8: the same nine steps with tax on the order — both running totals move by NET while AR moves by net + tax',
        RequiresMutation: true,
        Fn: async (ctx) => InRolledBackTransaction(ctx, () => walkScenario4(ctx, 0.1)),
    },
    {
        Id: 'progress-measurement.PM9',
        Name: 'PM9: a POC project billed by installment APPEARS on the attestation screen — the case the screen exists for',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A scheduled POC line books no value entry at confirm (D92), so it carries no
                // JournalEntryID. The worklist used to require one, which hid exactly this line —
                // and hid it by absence, which is the kind of wrong that reports nothing at all.
                const { orderID, saved, message } = await scheduledOrder(ctx, quarterly(0), {
                    gross: 100_000,
                    productID: Fx().Products.PocA,
                });
                Assert(saved, `the scheduled project must confirm: ${message}`);
                const lineID = (await TxQuery<{ ID: string; JournalEntryID: string | null }>(ctx, `SELECT ID, JournalEntryID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`))[0];
                AssertEqual(lineID.JournalEntryID, null, 'the premise: a scheduled POC line has no booking entry of its own');

                const rows = await worklist(ctx);
                const mine = rows.find((r) => r.OrderLineID.toLowerCase() === lineID.ID.toLowerCase());
                Assert(mine != null, `the scheduled project must be listed: ${JSON.stringify(rows.map((r) => r.OrderNumber))}`);
                AssertEqual(mine!.RecognizedToDate, 0, 'nothing attested yet');

                // And the number the screen shows comes off the LINE, so it cannot drift from what
                // the operation reads when the attestation is posted.
                await record(ctx, { OrderLineID: lineID.ID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                const after = (await worklist(ctx)).find((r) => r.OrderLineID.toLowerCase() === lineID.ID.toLowerCase());
                AssertEqual(after!.RecognizedToDate, 40_000, 'the screen reads recognised-to-date from the order line');
                AssertEqual(
                    after!.RecognizedToDate,
                    cents(Number((await TxOne<{ RecognizedToDate: number }>(ctx, `SELECT RecognizedToDate FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID.ID}'`)).RecognizedToDate)),
                    'and it is the same number, not a second running total that agrees by luck',
                );
            }),
    },
    {
        Id: 'progress-measurement.PM10',
        Name: 'PM10: a REVERSAL line stores RecognizedToDate negative, so an origin and its reversal net to zero',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const f = Fx();
                const origin = await bookedProjectLine(ctx);
                await record(ctx, { OrderLineID: origin.lineID, MeasurementDate: '2026-07-31', PercentComplete: 1 });
                const originTotal = cents(Number((await TxOne<{ R: number }>(ctx, `SELECT RecognizedToDate AS R FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${origin.lineID}'`)).R));
                AssertEqual(originTotal, 1000.01, 'the origin recognised its whole value');

                const ret = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    OrderType: 'Return',
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-08-01T00:00:00Z'),
                    Lines: [
                        {
                            ProductID: f.Products.PocA,
                            Quantity: -1,
                            UnitPrice: 1000.01,
                            ReversesOrderLineID: origin.lineID,
                            ServicePeriodStart: '2026-07-01',
                            ServicePeriodEnd: '2026-12-31',
                        },
                    ],
                } as Parameters<typeof ConfirmOrder>[1]);
                Assert(ret.Saved, `the return must confirm: ${ret.Message}`);
                const reversalLineID = ret.Lines[0].ID as string;

                // Attesting the reversal FORWARD unwinds the sale: the entry mirrors, and the stored
                // total has to go the other way with it. Adding the delta unsigned made a reversal
                // line's recognition climb — an entry that unwound revenue beside a total that said
                // more had been earned, each correct on its own and contradicting each other.
                const out = await record(ctx, { OrderLineID: reversalLineID, MeasurementDate: '2026-08-31', PercentComplete: 1 });
                Assert(out.Success, `attesting the reversal: ${out.Message}`);

                const stored = cents(Number((await TxOne<{ R: number }>(ctx, `SELECT RecognizedToDate AS R FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${reversalLineID}'`)).R));
                AssertEqual(stored, -1000.01, 'the reversal line stores its recognition NEGATIVE');
                AssertEqual(cents(originTotal + stored), 0, 'so the origin and its reversal net to nothing');

                // The entry itself was already right; this is the half that was not.
                const entries = await recognitionEntries(ctx, reversalLineID);
                AssertEqual(entries.length, 1, 'one catch-up entry on the reversal line');
                AssertEqual(cents(Number(entries[0].Signed)), -1000.01, 'and it takes revenue back OUT of Sales');
            }),
    },
    {
        Id: 'progress-measurement.PM11',
        Name: 'PM11: a DISCOUNTED project credits Sales the gross share and debits the discount its share, every attestation',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Sold for 1,000.00 at 10% off: earns 900.00, and the 100.00 difference is
                // contra-revenue that #225 books ONCE, at recognition. So every catch-up has to
                // carry its slice of it — otherwise the discount sits in Deferred Revenue after the
                // project reaches 100%, and every entry still balances on the way there.
                const f = Fx();
                // Priced at the catalog price, so the price is no concession. The line discount is
                // one, and ConfirmOrder records its Approved Price concession before confirming.
                await CreateProductPrice(ctx, f.Products.PocA, 1000);
                const result = await ConfirmOrder(ctx.User, {
                    CompanyID: f.CoA.ID,
                    BillToOrganizationID: f.Customers.OrganizationID,
                    OrderDate: new Date('2026-07-01T00:00:00Z'),
                    Lines: [{ ProductID: f.Products.PocA, Quantity: 1, UnitPrice: 1000, DiscountPct: 0.1, ServicePeriodStart: '2026-07-01', ServicePeriodEnd: '2026-12-31' }],
                } as Parameters<typeof ConfirmOrder>[1]);
                Assert(result.Saved, `confirm failed: ${result.Message}`);
                const lineID = result.Lines[0].ID as string;

                // A third of the way: Sales takes the GROSS third, the discount its third, and the
                // contra legs only the net third — the percent applies to what the line EARNS.
                const first = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 1 / 3 });
                Assert(first.Success, `first attestation: ${first.Message}`);
                const legs1 = await entryLegs(ctx, first.JournalEntryID!);
                AssertEqual(netOn(legs1, SALES), -333.33, 'Sales is credited the gross share');
                AssertEqual(netOn(legs1, DISCOUNTS), 33.33, 'and Sales Discounts is debited its share of the same third');
                AssertEqual(netOn(legs1, DEFERRED), 300, 'while the contra leg moves by the NET third — what the line earns');
                AssertEqual(cents(legs1.reduce((sum, l) => sum + Number(l.Net), 0)), 0, 'the entry balances');

                await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 1 });

                // AT 100% THE SLICES HAVE TO CLOSE EXACTLY, which is why the discount share is taken
                // as the difference between two rounded running totals rather than as a proportion
                // of each delta: a third of 100.00 does not divide, and a per-delta rounding would
                // strand the cent with nothing left to correct it.
                const all = await TxQuery<{ Code: string; Net: number }>(
                    ctx,
                    `SELECT gl.Code, SUM(ISNULL(jel.DebitAmount,0)) - SUM(ISNULL(jel.CreditAmount,0)) AS Net
                       FROM ${ACCT_SCHEMA}.vwJournalEntries je
                       JOIN ${ACCT_SCHEMA}.JournalEntryLine jel ON jel.JournalEntryID = je.ID
                       JOIN ${ACCT_SCHEMA}.GLAccount gl ON gl.ID = jel.GLAccountID
                      WHERE je.LinkedRecordID = '${lineID}'
                        AND (SELECT Code FROM ${ACCT_SCHEMA}.JournalEntryType WHERE ID = je.EntryTypeID) = 'RevenueRecognition'
                      GROUP BY gl.Code`,
                );
                AssertEqual(netOn(all, SALES), -1000, 'gross revenue over the project is what it was sold for');
                AssertEqual(netOn(all, DISCOUNTS), 100, 'the discount is booked exactly once, in full, to the cent');
                AssertEqual(netOn(all, DEFERRED), 900, 'and Deferred Revenue is relieved of exactly what the line earns');
                AssertEqual(
                    cents(Number((await TxOne<{ R: number }>(ctx, `SELECT RecognizedToDate AS R FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`)).R)),
                    900,
                    'the running total tracks NET, not gross — it is what has been earned',
                );
            }),
    },
    {
        Id: 'progress-measurement.PM12',
        Name: 'PM12: a date two or more months back WARNS and still posts; the prior month, this month and a posted batch do not',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const companyID = (await TxOne<{ CompanyID: string }>(ctx, `SELECT CompanyID FROM ${ORDERS_SCHEMA}.OrderLine WHERE ID = '${lineID}'`)).CompanyID;
                // Relative to the BUSINESS today the operation reads, so the check holds in any month.
                const today = Today();
                const twoBack = monthStart(today, -2);
                const priorEnd = dayBefore(monthStart(today, 0));

                // A Posted batch in both months, the way daily batches leave every past month. A
                // posted batch says nothing about whether finance has closed the month, so it adds
                // no warning.
                for (const [n, date] of [[1, twoBack], [2, priorEnd]] as const) {
                    await TxQuery(
                        ctx,
                        `INSERT INTO ${ACCT_SCHEMA}.JournalEntryBatch (JournalEntryBatchNumber, CompanyID, PostingDate, TargetSystem, BatchedByUserID, Status, PostedAt)
                         VALUES ('PM12-B${n}', '${companyID}', '${date}', 'BusinessCentral', '${ctx.User.ID}', 'Posted', SYSDATETIMEOFFSET())`,
                    );
                }

                const preview = await record(ctx, { OrderLineID: lineID, MeasurementDate: twoBack, PercentComplete: 0.2, Preview: true });
                Assert(preview.Success, `a back-dated preview must not fail: ${preview.Message}`);
                Assert(new RegExp(twoBack).test(String(preview.BackDatedWarning ?? '')), `the warning names the date: ${JSON.stringify(preview.BackDatedWarning)}`);
                AssertEqual(preview.FutureDateWarning ?? null, null, 'a past date is not a future date');

                const posted = await record(ctx, { OrderLineID: lineID, MeasurementDate: twoBack, PercentComplete: 0.2 });
                Assert(posted.Success, `a back-dated date must not block the post: ${posted.Message}`);
                Assert(!!posted.JournalEntryID, 'the entry is written');
                Assert(!!posted.BackDatedWarning, 'and the live output carries the warning, so the screen can show it after the fact');
                AssertEqual(JSON.stringify(posted).includes('PM12-B'), false, 'no batch is named: a posted batch is not a closed month');

                // The prior month is the ordinary attestation month, posted batch or not.
                const prior = await record(ctx, { OrderLineID: lineID, MeasurementDate: priorEnd, PercentComplete: 0.4 });
                Assert(prior.Success, prior.Message ?? '');
                AssertEqual(prior.BackDatedWarning ?? null, null, 'the prior month does not warn');
                AssertEqual(prior.FutureDateWarning ?? null, null, 'nor is it a future date');
                AssertEqual('ClosedPeriodWarning' in prior, false, 'the posted-batch warning is gone from the output');

                // Earlier this month (here, today) is ordinary too: a project can finish mid-month.
                const current = await record(ctx, { OrderLineID: lineID, MeasurementDate: today, PercentComplete: 0.6, Preview: true });
                Assert(current.Success, current.Message ?? '');
                AssertEqual(current.BackDatedWarning ?? null, null, 'this month does not warn');
                AssertEqual(current.FutureDateWarning ?? null, null, 'and today is not after today');
            }),
    },
    {
        Id: 'progress-measurement.PM13',
        Name: 'PM13: nothing but the operation can post an observation — hand-inserted Posted, and Draft→Posted, are both refused',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);

                // A Posted row carries a recognition amount and a journal entry id, and what makes
                // those true is that the entry was written in the same transaction. Hand-writing one
                // asserts revenue the ledger never saw — and the subledger and the ledger are read by
                // different reports, so neither would contradict the other.
                let refusedInsert = '';
                try {
                    await createViaEntity(ctx, ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY, {
                        OrderLineID: lineID,
                        MeasurementDate: new Date('2026-09-30T00:00:00Z'),
                        PercentComplete: 0.9,
                        MethodCode: 'ManualAttestation',
                        AttestedByUserID: ctx.User.ID,
                        RecognitionAmount: 900,
                        Status: 'Posted',
                    });
                } catch (e) {
                    refusedInsert = String(e);
                }
                Assert(/only be posted by Orders.RecordProgress/i.test(refusedInsert), `hand-inserting a Posted row must be refused: ${refusedInsert || 'it was allowed'}`);

                // A Draft row is fine — it claims nothing.
                const draftID = await createViaEntity(ctx, ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY, {
                    OrderLineID: lineID,
                    MeasurementDate: new Date('2026-09-30T00:00:00Z'),
                    PercentComplete: 0.9,
                    MethodCode: 'ManualAttestation',
                    AttestedByUserID: ctx.User.ID,
                    Status: 'Draft',
                });
                Assert(!!draftID, 'a Draft observation is allowed');

                // Promoting it is refused in the DATABASE, not just the entity layer: no legitimate
                // path performs that update, so the trigger can refuse it outright without needing to
                // know its caller — and a bypassed class cannot reach past it.
                let refusedPromote = '';
                try {
                    await TxQuery(ctx, `UPDATE ${ORDERS_SCHEMA}.OrderLineProgressMeasurement SET Status = 'Posted' WHERE ID = '${draftID}'`);
                } catch (e) {
                    refusedPromote = String(e);
                }
                Assert(/Draft to Posted/i.test(refusedPromote), `promoting Draft to Posted must be refused by the DB: ${refusedPromote || 'it was allowed'}`);
            }),
    },
    {
        Id: 'progress-measurement.PM14',
        Name: 'PM14: and the operation itself still posts — the guard admits exactly one writer',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // The other half of PM13, kept separate because its transaction survives: a guard
                // that refused everything would pass PM13 on its own and break the feature.
                const { lineID } = await bookedProjectLine(ctx);
                const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                Assert(out.Success, `the operation must still be able to post: ${out.Message}`);
                const rows = await observations(ctx, lineID);
                AssertEqual(rows.length, 1, 'one observation');
                AssertEqual(rows[0].Status, 'Posted', 'written Posted, by the one writer allowed to');
                Assert(!!rows[0].JournalEntryID, 'with the entry it was written beside');
            }),
    },
    {
        Id: 'progress-measurement.PM15',
        Name: 'PM15: a user whose only role is Engagement Lead can attest — the observation and its entry land',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const lead = withOnlyRole(ctx, 'Engagement Lead');
                AssertEqual(lead.UserRoles.length, 1, 'the attester holds exactly one role');
                const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 }, lead);
                Assert(out.Success, `an Engagement Lead must be able to attest: ${out.Message}`);
                const rows = await observations(ctx, lineID);
                AssertEqual(rows.length, 1, 'the observation row landed');
                AssertEqual(rows[0].JournalEntryID, out.JournalEntryID, 'carrying the entry it posted');
                const entries = await recognitionEntries(ctx, lineID);
                AssertEqual(entries.length, 1, 'and the recognition entry is in the ledger');
                AssertEqual(cents(Number(entries[0].Signed)), 400, 'for 40% of the line');
            }),
    },
    ...(['UI', 'Account Director'] as const).map((roleName, i) => ({
        Id: `progress-measurement.PM${16 + i}`,
        Name:
            roleName === 'UI'
                ? 'PM16: a UI-only user is refused before anything is written'
                : 'PM17: an Account Director (OverrideAny, no Attest) cannot attest — the two grants are separable',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const counts = () =>
                    TxOne<{ Obs: number; JE: number; JEL: number }>(
                        ctx,
                        `SELECT (SELECT COUNT(*) FROM ${ORDERS_SCHEMA}.OrderLineProgressMeasurement) AS Obs,
                                (SELECT COUNT(*) FROM ${ACCT_SCHEMA}.JournalEntry) AS JE,
                                (SELECT COUNT(*) FROM ${ACCT_SCHEMA}.JournalEntryLine) AS JEL`,
                    );
                const before = await counts();
                const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 }, withOnlyRole(ctx, roleName));
                Assert(!out.Success, `a ${roleName} user must not be able to attest`);
                Assert(/Engagement Lead role/.test(out.Message ?? ''), `the refusal names the role that can: ${out.Message}`);
                const after = await counts();
                AssertEqual(after.Obs, before.Obs, 'no observation row was written');
                AssertEqual(after.JE, before.JE, 'no journal entry was written');
                AssertEqual(after.JEL, before.JEL, 'no journal entry line was written');
            }),
    })),
    {
        Id: 'progress-measurement.PM18',
        Name: 'PM18: a date after today WARNS and still posts; today does not',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const today = Today();
                const current = await record(ctx, { OrderLineID: lineID, MeasurementDate: today, PercentComplete: 0.2, Preview: true });
                Assert(current.Success, current.Message ?? '');
                AssertEqual(current.FutureDateWarning ?? null, null, 'today is not a future date');

                // Tomorrow warns even inside the current month: the test is today, not the month end.
                const tomorrow = await record(ctx, { OrderLineID: lineID, MeasurementDate: dayAfter(today), PercentComplete: 0.2, Preview: true });
                Assert(new RegExp(dayAfter(today)).test(String(tomorrow.FutureDateWarning ?? '')), `tomorrow warns: ${JSON.stringify(tomorrow.FutureDateWarning)}`);

                const ahead = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2099-12-31', PercentComplete: 0.4 });
                Assert(ahead.Success, `forward dating must not be blocked: ${ahead.Message}`);
                Assert(!!ahead.JournalEntryID, 'the entry is written');
                Assert(/2099-12-31/.test(String(ahead.FutureDateWarning ?? '')), `the warning names the date: ${JSON.stringify(ahead.FutureDateWarning)}`);
                AssertEqual(ahead.BackDatedWarning ?? null, null, 'a future date is not back-dated');
            }),
    },
    {
        Id: 'progress-measurement.PM19',
        Name: 'PM19: a mistyped future date is superseded — reversed on its own date, replaced from the restored total, and the line unfrozen',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                Assert((await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 })).Success, 'July at 40%');
                // August typed with the wrong year.
                const typo = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2027-08-31', PercentComplete: 0.7 });
                Assert(typo.Success, typo.Message ?? '');

                // The trap: the real August is refused, because it is "before" the typo.
                const frozen = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.55 });
                AssertEqual(frozen.Success, false, 'an ordinary observation dated before the typo is still refused');

                const fixed = await record(
                    ctx,
                    { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.55, SupersedesMeasurementID: typo.OrderLineProgressMeasurementID },
                    await supervisor(ctx),
                );
                Assert(fixed.Success, `the supersede must post: ${fixed.Message}`);
                AssertEqual(fixed.SupersededMeasurementID?.toLowerCase(), typo.OrderLineProgressMeasurementID?.toLowerCase(), 'it names the row it replaced');
                AssertEqual(fixed.ReversalAmount, -300.01, "the reversal is the typo's own delta, negated");
                AssertEqual(fixed.ReversalDate, '2027-08-31', "finance has not closed the typo's month, so the reversal keeps its date");
                AssertEqual(fixed.CatchUpDate, '2026-08-31', 'and the catch-up posts on the date the supervisor entered');
                Assert(!!fixed.ReversalJournalEntryID && !!fixed.JournalEntryID, 'two entries: the reversal and the catch-up');
                AssertEqual(fixed.RecognizedToDateBefore, 400, 'the catch-up starts from what July left');
                AssertEqual(fixed.RecognitionAmount, 150.01, 'and posts only its own delta');

                const entries = await recognitionEntries(ctx, lineID);
                const onTypoDate = entries.filter((e) => e.EffectiveDate === '2027-08-31').map((e) => cents(Number(e.Signed)));
                AssertEqual(JSON.stringify(onTypoDate.sort((a, b) => a - b)), JSON.stringify([-300.01, 300.01]), "the typo's period nets to zero on its own date");
                AssertEqual(cents(entries.reduce((s, e) => s + Number(e.Signed), 0)), 550.01, 'the ledger holds exactly 55%');
                AssertEqual(Number((await lineTotal(ctx, lineID)).RecognizedToDate), 550.01, "and so does the line's running total");

                const rows = await observations(ctx, lineID);
                const replaced = rows.find((r) => r.ID.toLowerCase() === typo.OrderLineProgressMeasurementID!.toLowerCase());
                AssertEqual(replaced?.Status, 'Posted', 'the replaced row is untouched — still Posted, still immutable');
                AssertEqual(Number(replaced?.RecognitionAmount), 300.01, 'with its original amount');

                // And the line accepts the next month again, with no supervisor involved.
                const september = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-09-30', PercentComplete: 0.6 });
                Assert(september.Success, `the next ordinary attestation must be accepted: ${september.Message}`);
            }),
    },
    {
        Id: 'progress-measurement.PM20',
        Name: 'PM20: supersede without the grant is refused and writes nothing',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const first = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2027-07-31', PercentComplete: 0.4 });
                Assert(first.Success, first.Message ?? '');
                const before = (await recognitionEntries(ctx, lineID)).length;
                const refused = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4, SupersedesMeasurementID: first.OrderLineProgressMeasurementID });
                AssertEqual(refused.Success, false, 'refused without the authorization');
                Assert(/Progress\.Supersede|Orders Revenue Supervisor/.test(refused.Message ?? ''), `the refusal names the grant: ${refused.Message}`);
                AssertEqual((await observations(ctx, lineID)).length, 1, 'no observation written');
                AssertEqual((await recognitionEntries(ctx, lineID)).length, before, 'no entry written');
            }),
    },
    {
        Id: 'progress-measurement.PM21',
        Name: 'PM21: only the latest observation can be superseded, so nothing is reversed twice',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const july = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                const august = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.5 });
                Assert(july.Success && august.Success, 'two observations');

                {
                    const lead = await supervisor(ctx);
                    const older = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-15', PercentComplete: 0.45, SupersedesMeasurementID: july.OrderLineProgressMeasurementID }, lead);
                    AssertEqual(older.Success, false, 'an observation with a later one on top of it cannot be superseded');
                    Assert(/Only the latest observation/.test(older.Message ?? ''), older.Message ?? '');

                    const once = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-30', PercentComplete: 0.5, SupersedesMeasurementID: august.OrderLineProgressMeasurementID }, lead);
                    Assert(once.Success, `the latest can: ${once.Message}`);
                    const twice = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-29', PercentComplete: 0.5, SupersedesMeasurementID: august.OrderLineProgressMeasurementID }, lead);
                    AssertEqual(twice.Success, false, 'and not a second time');
                }
                AssertEqual(Number((await lineTotal(ctx, lineID)).RecognizedToDate), 500.01, "one reversal, not two: the line stands at 50%");

                // The database floor, last because a failed statement ends the check's usefulness.
                let refused = '';
                try {
                    await TxQuery(
                        ctx,
                        `INSERT INTO ${ORDERS_SCHEMA}.OrderLineProgressMeasurement (OrderLineID, MeasurementDate, PercentComplete, MethodCode, Status, SupersedesMeasurementID)
                         VALUES ('${lineID}', '2026-08-28', 0.5, 'ManualAttestation', 'Draft', '${august.OrderLineProgressMeasurementID}')`,
                    );
                } catch (e) {
                    refused = String(e);
                }
                Assert(/UQ_OLPM_Supersedes|duplicate key/i.test(refused), `a second row naming the same observation must be refused by the DB: ${refused || 'it was allowed'}`);
            }),
    },
    {
        Id: 'progress-measurement.PM22',
        Name: 'PM22: the worklist shows the replacement as last attested, not the superseded row',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                const typo = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2027-07-31', PercentComplete: 0.9 });
                Assert(typo.Success, typo.Message ?? '');
                AssertEqual((await worklistOutput(ctx)).CanSupersede, false, 'the screen is told the attester cannot supersede');

                AssertEqual((await worklistOutput(ctx, await supervisor(ctx))).CanSupersede, true, 'and the supervisor can');
                const fixed = await record(
                    ctx,
                    { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4, SupersedesMeasurementID: typo.OrderLineProgressMeasurementID },
                    await supervisor(ctx),
                );
                Assert(fixed.Success, fixed.Message ?? '');

                const row = (await worklistOutput(ctx)).Rows.find((r) => r.OrderLineID.toLowerCase() === lineID.toLowerCase());
                Assert(row != null, 'the line is on the worklist');
                AssertEqual(row!.LastMeasurementID?.toLowerCase(), fixed.OrderLineProgressMeasurementID?.toLowerCase(), 'last is the replacement');
                AssertEqual(row!.LastMeasurementDate, '2026-07-31', 'with its date');
                AssertEqual(row!.LastPercentComplete, 0.4, 'and its percent');
            }),
    },
    {
        Id: 'progress-measurement.PM23',
        Name: 'PM23: a mistyped 100% is found on the complete worklist and superseded on its own date; the filtered index still guards ordinary rows',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const { lineID } = await bookedProjectLine(ctx);
                Assert((await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 })).Success, 'July at 40%');
                const typo = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 1 });
                Assert(typo.Success, typo.Message ?? '');

                // The screen's default list omits a line at 100%; the complete list is where it is found.
                const onDefault = (await worklist(ctx)).some((r) => r.OrderLineID.toLowerCase() === lineID.toLowerCase());
                AssertEqual(onDefault, false, 'a line attested at 100% leaves the default worklist');
                const onComplete = (await worklistOutput(ctx, await supervisor(ctx))).Rows.find((r) => r.OrderLineID.toLowerCase() === lineID.toLowerCase());
                AssertEqual(onComplete?.LastMeasurementID?.toLowerCase(), typo.OrderLineProgressMeasurementID?.toLowerCase(), 'but is on the complete one, naming the row to supersede');

                // Same date, right percent: a wrong percent is corrected on the day it was attested.
                const fixed = await record(
                    ctx,
                    { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.55, SupersedesMeasurementID: typo.OrderLineProgressMeasurementID },
                    await supervisor(ctx),
                );
                Assert(fixed.Success, `a replacement may carry the replaced date: ${fixed.Message}`);
                AssertEqual(fixed.ReversalAmount, -600.01, "the 100%'s own delta, negated");
                AssertEqual(Number((await lineTotal(ctx, lineID)).RecognizedToDate), 550.01, 'the line stands at 55%');
                const onAugust = (await recognitionEntries(ctx, lineID)).filter((e) => e.EffectiveDate === '2026-08-31').map((e) => cents(Number(e.Signed)));
                AssertEqual(cents(onAugust.reduce((sum, a) => sum + a, 0)), 150.01, 'August carries +600.01, −600.01 and +150.01 — net, the 15 points it really moved');
                const back = (await worklist(ctx)).find((r) => r.OrderLineID.toLowerCase() === lineID.toLowerCase());
                AssertEqual(back?.LastPercentComplete, 0.55, 'and the line is back on the default worklist at 55%');

                // An ordinary row on that date still collides with the superseded one: the index is
                // filtered to rows that replace nothing, and the superseded row is one of them.
                let refused = '';
                try {
                    await TxQuery(
                        ctx,
                        `INSERT INTO ${ORDERS_SCHEMA}.OrderLineProgressMeasurement (OrderLineID, MeasurementDate, PercentComplete, MethodCode, Status)
                         VALUES ('${lineID}', '2026-08-31', 0.6, 'ManualAttestation', 'Draft')`,
                    );
                } catch (e) {
                    refused = String(e);
                }
                Assert(/UQ_OLPM_Period|duplicate key/i.test(refused), `a second ordinary row on a used date must be refused by the DB: ${refused || 'it was allowed'}`);
            }),
    },
    {
        Id: 'progress-measurement.PM24',
        Name: 'PM24: an invoice between the mistake and the supersede — revenue nets to zero on the mistaken date, and end balances match a line never mistyped',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // Two identical quarterly projects. The control is attested correctly; the other is
                // attested with the year mistyped, invoiced, then superseded.
                const project = async () => {
                    const { orderID, ids, saved, message } = await scheduledOrder(ctx, quarterly(0), { gross: 100_000, productID: Fx().Products.PocA });
                    Assert(saved, `the scheduled project must confirm: ${message}`);
                    const lineID = (await TxQuery<{ ID: string }>(ctx, `SELECT ID FROM ${ORDERS_SCHEMA}.OrderLine WHERE OrderHeaderID = '${orderID}'`))[0].ID;
                    return { lineID, ids, entries: [await invoiceStep(ctx, ids[0])] };
                };
                const attest = async (p: { lineID: string; entries: string[] }, date: string, percent: number, user?: UserInfo, supersedes?: string | null) => {
                    const out = await record(ctx, { OrderLineID: p.lineID, MeasurementDate: date, PercentComplete: percent, SupersedesMeasurementID: supersedes ?? null }, user);
                    Assert(out.Success, `${date} @ ${percent}: ${out.Message}`);
                    for (const id of [out.ReversalJournalEntryID, out.JournalEntryID]) if (id) p.entries.push(id);
                    return out;
                };
                const balances = async (entries: string[]) => {
                    const legs = (await Promise.all(entries.map((id) => entryLegs(ctx, id)))).flat();
                    return { Sales: netOn(legs, SALES), Deferred: netOn(legs, DEFERRED), Unbilled: netOn(legs, UNBILLED), AR: netOn(legs, AR) };
                };

                const control = await project();
                await attest(control, '2026-07-31', 0.4);
                control.entries.push(await invoiceStep(ctx, control.ids[1]));
                await attest(control, '2026-11-30', 0.45);

                const mistyped = await project();
                await attest(mistyped, '2026-07-31', 0.4);
                const typo = await attest(mistyped, '2027-11-30', 0.45);
                // Billing moves between the mistake and its correction: 25,000 → 50,000.
                mistyped.entries.push(await invoiceStep(ctx, mistyped.ids[1]));
                const fixed = await attest(mistyped, '2026-11-30', 0.45, await supervisor(ctx), typo.OrderLineProgressMeasurementID);

                // Revenue on the mistaken date nets to zero; the contra legs do not have to, because
                // the reversal is split from billing as it stands at the supersede.
                const typoLegs = [...(await entryLegs(ctx, typo.JournalEntryID!)), ...(await entryLegs(ctx, fixed.ReversalJournalEntryID!))];
                AssertEqual(netOn(typoLegs, SALES), 0, 'Sales nets to zero on the mistaken date');
                AssertEqual(netOn(typoLegs, UNBILLED), 5_000, 'the mistake opened Unbilled (billed 25,000, earned 45,000)');
                AssertEqual(netOn(typoLegs, DEFERRED), -5_000, 'and the reversal, after the second invoice, comes back through Deferred');

                // WHERE THE LINE ENDS UP is the claim: exactly where the correct attestation put it.
                const [c, m] = [await balances(control.entries), await balances(mistyped.entries)];
                AssertEqual(JSON.stringify(m), JSON.stringify(c), `end balances match the control line (control ${JSON.stringify(c)})`);
                const [ct, mt] = [await lineTotals(ctx, control.lineID), await lineTotals(ctx, mistyped.lineID)];
                AssertEqual(cents(Number(mt.RecognizedToDate)), cents(Number(ct.RecognizedToDate)), 'RecognizedToDate matches');
                AssertEqual(cents(Number(mt.BilledToDate)), cents(Number(ct.BilledToDate)), 'BilledToDate matches');
            }),
    },
    {
        Id: 'progress-measurement.PM25',
        Name: "PM25: a date on or before finance's books-closed-through date is refused, supersede included; a closed reversal moves to the first open day",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // An ordinary attestation into a closed month is refused on both paths and writes nothing.
                const fresh = await bookedProjectLine(ctx);
                await closeBooksThrough(ctx, fresh.lineID, '2026-08-31');
                for (const preview of [true, false]) {
                    const out = await record(ctx, { OrderLineID: fresh.lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.4, Preview: preview });
                    AssertEqual(out.Success, false, `a closed-month date is refused (preview ${preview})`);
                    AssertEqual(out.Message, CLOSED_BOOKS, 'with the agreed message');
                }
                AssertEqual((await observations(ctx, fresh.lineID)).length, 0, 'nothing was written');
                const open = await record(ctx, { OrderLineID: fresh.lineID, MeasurementDate: '2026-09-01', PercentComplete: 0.4, Preview: true });
                Assert(open.Success, `the first open day is accepted: ${open.Message}`);
                // Reopened, so the next line can be attested in July and August before August closes.
                await closeBooksThrough(ctx, fresh.lineID, null);
                const reopened = await record(ctx, { OrderLineID: fresh.lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.4, Preview: true });
                Assert(reopened.Success, `with nothing closed the same date is accepted: ${reopened.Message}`);

                const { lineID } = await bookedProjectLine(ctx);
                Assert((await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 })).Success, 'July at 40%');
                // August typed at 70% instead of 55%, and then finance closes August.
                const typo = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-08-31', PercentComplete: 0.7 });
                Assert(typo.Success, typo.Message ?? '');
                await closeBooksThrough(ctx, lineID, '2026-08-31');

                const lead = await supervisor(ctx);
                const supersede = (date: string, preview: boolean) =>
                    record(
                        ctx,
                        { OrderLineID: lineID, MeasurementDate: date, PercentComplete: 0.55, SupersedesMeasurementID: typo.OrderLineProgressMeasurementID, Preview: preview },
                        lead,
                    );
                for (const preview of [true, false]) {
                    const intoAugust = await supersede('2026-08-31', preview);
                    AssertEqual(intoAugust.Success, false, `a supersede dated into closed August is refused (preview ${preview})`);
                    AssertEqual(intoAugust.Message, CLOSED_BOOKS, 'with the agreed message');
                }

                const preview = await supersede('2026-09-30', true);
                Assert(preview.Success, `the preview must succeed: ${preview.Message}`);
                AssertEqual(preview.ReversalDate, '2026-09-01', 'August is closed, so the reversal moves to the first open day');
                AssertEqual(preview.CatchUpDate, '2026-09-30', 'and the catch-up posts on the date entered');
                Assert(/revenue on 2026-09-01 \(moved from 2026-08-31: finance has closed the books through 2026-08-31/.test(String(preview.Message ?? '')), `the preview message says the reversal moved and why: ${preview.Message}`);
                Assert(!/posted batch/.test(String(preview.Message ?? '')), 'and does not mention a posted batch');

                const fixed = await supersede('2026-09-30', false);
                Assert(fixed.Success, `the supersede must post: ${fixed.Message}`);
                AssertEqual(fixed.ReversalDate, '2026-09-01', 'preview and post agree on the reversal date');
                AssertEqual(fixed.CatchUpDate, '2026-09-30', 'and on the catch-up date');
                AssertEqual(fixed.ReversalAmount, -300.01, "the reversal is the typo's own delta, negated");
                AssertEqual(fixed.RecognitionAmount, 150.01, 'the replacement catches up from the restored 40%');

                const entries = await recognitionEntries(ctx, lineID);
                const on = (date: string) => entries.filter((e) => e.EffectiveDate === date).map((e) => cents(Number(e.Signed))).sort((a, b) => a - b);
                AssertEqual(JSON.stringify(on('2026-09-01')), JSON.stringify([-300.01]), 'the reversal is booked on the first open day');
                AssertEqual(JSON.stringify(on('2026-09-30')), JSON.stringify([150.01]), 'the catch-up on the date entered');
                AssertEqual(JSON.stringify(on('2026-08-31')), JSON.stringify([300.01]), 'nothing new posts into closed August: only the typo is there');
                AssertEqual(cents(entries.reduce((sum, e) => sum + Number(e.Signed), 0)), 550.01, 'the ledger holds exactly 55%');
                AssertEqual(Number((await lineTotal(ctx, lineID)).RecognizedToDate), 550.01, "and so does the line's running total");
            }),
    },
    {
        Id: 'progress-measurement.PM26',
        Name: "PM26: progress is recorded on a line another app has frozen, and the line's RecognizedToDate moves",
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                // A deal closed Won freezes its order's lines through the line-edit veto. Recording
                // progress advances the line's RecognizedToDate, which is Orders' own bookkeeping. The
                // veto goes on after the order books, and refuses everything it is asked.
                const { lineID } = await bookedProjectLine(ctx);
                let asked = 0;
                RegisterOrderLineEditVeto({
                    MayEdit: async () => {
                        asked++;
                        return 'This deal is closed. Set the status back to Open before changing what was sold.';
                    },
                });
                try {
                    const out = await record(ctx, { OrderLineID: lineID, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                    Assert(out.Success, `progress must record with the line frozen: ${out.Message}`);
                    AssertEqual(cents(Number((await lineTotals(ctx, lineID)).RecognizedToDate)), 400, 'the line carries what was recognised');
                    AssertEqual(asked, 0, 'the veto was never asked: this is not an edit to what was sold');
                } finally {
                    RegisterOrderLineEditVeto(null);
                }
            }),
    },
    {
        Id: 'progress-measurement.PM27',
        Name: 'PM27: one person does not both record and replace progress on the same order (golive #397)',
        RequiresMutation: true,
        Fn: async (ctx) =>
            InRolledBackTransaction(ctx, async () => {
                const lead = await supervisor(ctx);
                const rowFor = async (lineID: string) => (await worklistOutput(ctx, lead)).Rows.find((r) => r.OrderLineID.toLowerCase() === lineID.toLowerCase());

                // The supervisor recorded progress on this order, so may not replace it.
                const mine = (await bookedProjectLine(ctx)).lineID;
                const recorded = await record(ctx, { OrderLineID: mine, MeasurementDate: '2026-07-31', PercentComplete: 0.4 }, lead);
                Assert(recorded.Success, recorded.Message ?? '');
                const refused = await record(ctx, { OrderLineID: mine, MeasurementDate: '2026-07-31', PercentComplete: 0.45, SupersedesMeasurementID: recorded.OrderLineProgressMeasurementID }, lead);
                AssertEqual(refused.Success, false, 'the recorder may not replace on the same order');
                Assert(/You recorded progress on order/.test(refused.Message ?? ''), `the refusal says why: ${refused.Message}`);
                AssertEqual((await observations(ctx, mine)).length, 1, 'no observation written');
                const mineRow = await rowFor(mine);
                Assert(!!mineRow?.SupersedeBlockedReason, 'the worklist tells the screen to hide Replace');
                AssertEqual(mineRow?.RecordBlockedReason ?? null, null, 'and still lets them record');

                // The attester recorded on this order and the supervisor replaced it, so the supervisor may not record there.
                const theirs = (await bookedProjectLine(ctx)).lineID;
                const attested = await record(ctx, { OrderLineID: theirs, MeasurementDate: '2026-07-31', PercentComplete: 0.4 });
                Assert(attested.Success, attested.Message ?? '');
                const replaced = await record(ctx, { OrderLineID: theirs, MeasurementDate: '2026-07-31', PercentComplete: 0.45, SupersedesMeasurementID: attested.OrderLineProgressMeasurementID }, lead);
                Assert(replaced.Success, `a different person may replace: ${replaced.Message}`);
                const after = await record(ctx, { OrderLineID: theirs, MeasurementDate: '2026-08-31', PercentComplete: 0.5 }, lead);
                AssertEqual(after.Success, false, 'the replacer may not record on the same order');
                Assert(/You replaced a progress entry on order/.test(after.Message ?? ''), `the refusal says why: ${after.Message}`);
                const theirsRow = await rowFor(theirs);
                Assert(!!theirsRow?.RecordBlockedReason, 'the worklist tells the screen why posting is off');
                AssertEqual(theirsRow?.SupersedeBlockedReason ?? null, null, 'and still lets them replace');
                const attesterAgain = await record(ctx, { OrderLineID: theirs, MeasurementDate: '2026-08-31', PercentComplete: 0.5 });
                Assert(attesterAgain.Success, `the attester keeps recording: ${attesterAgain.Message}`);
            }),
    },
];

for (const check of ProgressMeasurementChecks) {
    IntegrationCheckRegistry.Instance.Register(check);
}

IntegrationCheckRegistry.Instance.RegisterLifecycle('progress-measurement', {
    Setup: async (ctx) => {
        await CreateOrdersFixture(ctx);
    },
    Teardown: TeardownOrdersFixture,
});
