/**
 * @fileoverview The BILLING ENTRY for one instalment: the value entry a non-scheduled order raises
 * at confirm, raised here instead — once per instalment, for that instalment's slice (D92).
 *
 *     Dr  Accounts Receivable          this instalment's share of net + tax + charges
 *         Cr  Unbilled Receivable      the part that relieves revenue already earned (rule 1)
 *         Cr  Deferred Revenue         the rest — billing that runs ahead of performance
 *         Cr  each charge and tax      its share of each
 *
 *     Dr  Customer Deposits            what the customer had already paid ahead of this bill
 *         Cr  Accounts Receivable      the same, so the prepaid part of the bill is settled
 *
 * THE INVOICE POSTS AT FULL VALUE and the deposit is cleared by its own pair of lines (#234
 * review, item 7). An earlier revision netted the prepayment off both sides of the billing entry;
 * that hid the receivable the invoice raises and let the deposit and its netting land on different
 * Deferred accounts. Both legs of the application resolve through the same product walk as the
 * rest of the entry, so the deposit taken at capture and the one cleared here are the same account.
 *
 * THE DISCOUNT IS NOT HERE. It is booked once, with the revenue it reduces. See the long note at
 * its removal site below; the short version is that an entry crediting Deferred gross while the
 * recognition entry credits Sales gross double-debits Sales Discounts, and both entries balance.
 *
 * WHY THE REVENUE SIDE IS NEVER CREDITED HERE, even for an up-front line. Billing is not earning.
 * The revenue side is settled elsewhere — an up-front line credited Sales at confirm, a deferred
 * driver's staged releases credit Sales on their own dates — so crediting Sales again here would
 * recognise the same money twice.
 *
 * WHICH contra account takes the credit is rule 1 of {@link SplitContraLegs}, and it is a real
 * account, not a presentation layer: Unbilled Receivable first, up to the revenue this line has
 * earned ahead of its billing (`max(0, R − B)`), then Deferred for the rest. An earlier revision
 * let Deferred run to a debit balance and left a period-end reclass to present it; D92 keeps both
 * running totals on the line instead, so the balance sheet is right without one.
 *
 * WHY AT INVOICING RATHER THAN ON THE DUE DATE. Forward-dating or a due-date job would make AR
 * appear whether or not anyone actually billed, and the due-with-no-invoice worklist — the control
 * finance relies on — would then report on something the ledger had already assumed. Posting here
 * keeps one thing reliably true: A RECEIVABLE EXISTS BECAUSE WE BILLED SOMEONE.
 *
 * IDEMPOTENCY IS THE CALLER'S. `Orders.IssueInstalmentInvoice` returns early for a row that is
 * already `Invoiced` or `Paid` and never reaches here, so invoicing twice cannot bill twice. This
 * function books what it is asked to book. It runs inside that operation's transaction, and
 * `AccountingEngine` joins the caller's transaction rather than opening its own, so the number,
 * the stamp and the entry commit or roll back together.
 *
 * NO QUERIES HERE. The operation already reads the order, its lines and the company's sibling
 * rows; it passes them in. That keeps the read visible at the call site and this module testable
 * without a database.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { ToISODate, type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity } from '@mj-biz-apps/orders-entities';

import { BuildGLAccountResolver, EntityIDFor, LoadAccountingEngine, SubmitJournalEntryDrafts } from './AccountingBridge.js';
import { SplitExactly } from './BundleBehavior.js';
import {
    GL_ROLE,
    IsRoleNotLinked,
    RefuseUnlinkedCustomerDeposits,
    RefuseUntaggedLines,
    UnbilledReceivableNotLinkedError,
    type GLAccountResolver,
} from './GLAccountResolver.js';
import { SplitContraLegs } from './ContractBalance.js';
import { BuildValueEntryLines, type JELineDraft } from './OrderJournalEntryFactory.js';
import { ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY } from './entity-names.js';

/**
 * The journal entry type this entry is classified as — `InstalmentInvoice` where the target
 * database has it, `OrderBooking` where it does not.
 *
 * Billing an instalment is not the same event as confirming an order, and once confirmation stops
 * booking the whole contract a report has no other way to tell them apart, so orders seeds a
 * distinct type (`metadata/journal-entry-types`, D92).
 *
 * BUT A JSON ROW REACHES A HOST ONLY AT THE RELEASE'S `Metadata_Sync`, and accounting refuses an
 * unseeded code outright (`ENTRY_TYPE_UNKNOWN`). Naming it unconditionally would make every
 * instalment invoice fail on any database the release has not reached — including, today, every
 * developer's. So the code is used only when the row is actually present, and `OrderBooking` (what
 * this entry was classified as before the new type existed) stands in until then, with a warning
 * that says which it used and why.
 */
const INVOICE_ENTRY_TYPE = 'InstalmentInvoice';
const INVOICE_ENTRY_TYPE_FALLBACK = 'OrderBooking';

/**
 * The entry type to name on the draft, given what this database actually has seeded.
 *
 * Exported because the reversal's credit memo classifies itself the same way (D92 §6): it is the
 * other half of an instalment's life, and a second copy of this lookup is how the two would drift
 * into disagreeing about which database has the type seeded.
 */
export async function ResolveInstalmentEntryType(provider: IMetadataProvider, user: UserInfo): Promise<string> {
    const engine = await LoadAccountingEngine(provider, user);
    if (engine.JournalEntryTypeByCode(INVOICE_ENTRY_TYPE)) return INVOICE_ENTRY_TYPE;
    console.warn(
        `Journal entry type '${INVOICE_ENTRY_TYPE}' is not seeded on this database, so installment ` +
            `billing entries are being classified as '${INVOICE_ENTRY_TYPE_FALLBACK}'. The entries are ` +
            `correct and balanced; a report simply cannot tell a bill from a booking until the release ` +
            `that carries orders' journal-entry-types metadata has been applied.`,
    );
    return INVOICE_ENTRY_TYPE_FALLBACK;
}

const money = (n: number): number => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

/**
 * One of the company's live schedule rows, in `InstallmentNumber` order.
 *
 * `Pick`ed from the generated entity rather than hand-declared: a hand-written interface mirroring
 * entity columns drifts from the schema silently, and picking also inherits `Status`'s real domain
 * (`'Canceled' | 'Invoiced' | ...`) instead of a bare `string`, so a typo in a status is a compile
 * error rather than a row that quietly never matches.
 */
export type InstalmentSibling = Pick<
    mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
    'ID' | 'InstallmentNumber' | 'Amount' | 'Status' | 'DocumentNumber'
> & {
    /**
     * Not yet invoiced, but its line allocations say what it will bill (golive #505). The slicing of the
     * other rows takes that as billed, and `BilledSoFar` carries the amounts.
     */
    Committed?: boolean;
};

/** One order line of the invoiced company, as the slice arithmetic reads it. */
export interface InstalmentLineFacts {
    ID: string;
    LineNumber: number;
    ProductName: string;
    /** Negative quantity means the line reverses; its slices mirror, as booking's do (D16). */
    Quantity: number;
    Net: number;
    Tax: number;
    Charges: number;
    Discount: number;
    Gross: number;
    /** The line's `BilledToDate` BEFORE this instalment — rule 1 reads it (D92). */
    BilledToDate: number;
    /** The line's `RecognizedToDate`. Where it exceeds billed, the excess is the contract asset. */
    RecognizedToDate: number;
    ProductID: string;
    ProductCategoryID: string | null;
    ProductTypeID: string;
    Dimensions: Array<{ DimensionID: string; DimensionValueID: string }>;
    /**
     * Charge/tax credits for the WHOLE line, one per charge type; each is sliced the same way the
     * amounts are. The charge type is what an invoice's record of its pieces is keyed on (#681).
     */
    ChargeCredits: Array<{ GLAccountID: string; Amount: number; Label: string; ChargeTypeID: string }>;
}

/** Which amount of a line a slice piece is: the layout {@link SliceLayout} slices, named. */
export type InstalmentBillingPart = 'Net' | 'Unallocated' | 'Charge';

/**
 * What one instalment invoice billed one line for one part, signed as the line is. Recorded when the
 * instalment is invoiced, so later invoices take it as billed instead of slicing it again (#681).
 */
export interface InstalmentBilledPart {
    OrderLineID: string;
    Part: InstalmentBillingPart;
    /** Set for a `Charge` part only. */
    ChargeTypeID: string | null;
    Amount: number;
}

/**
 * What the billing entry did: the journal entry it posted, and what it billed per line.
 *
 * The per-line amounts come back because `BilledToDate` must be advanced by the SAME statements
 * that book the entry, inside the SAME transaction — a total that can drift from the ledger it
 * summarises is worse than no total at all. The caller owns the writes; this owns the arithmetic.
 */
export interface InstalmentInvoiceResult {
    JournalEntryID: string | null;
    /** OrderLineID → what this instalment billed for it (its share of the AR debit). */
    BilledByLine: Map<string, number>;
    /** Every piece this instalment billed, part by part, for the caller to record in the same transaction (#681). */
    BilledParts: InstalmentBilledPart[];
}

/** Everything the billing entry needs, read once by the operation. */
export interface InstalmentInvoiceContext {
    OrderHeaderPaymentScheduleID: string;
    OrderHeaderID: string;
    OrderNumber: string;
    CompanyID: string;
    InstallmentNumber: number;
    DocumentNumber: string;
    Amount: number;
    /** The business day it was invoiced, pinned to midnight UTC (`CalendarDayOrToday`) — the entry's date (#209). */
    InvoiceDay: Date;
    /**
     * Customer deposits this issue turns into settlement of the new receivable: how much the rows'
     * held deposits fell when the row became billed (`DepositReleasedByCompany`), read by the caller
     * around the save that stamps the row. Zero when nothing was prepaid.
     */
    DepositApplied: number;
    /** The company's live rows in `InstallmentNumber` order, including this one. */
    Siblings: InstalmentSibling[];
    /** The company's lines on this order. */
    Lines: InstalmentLineFacts[];
    /**
     * What the company's invoiced siblings already billed of each amount, aligned with
     * `Lines.map(SliceLayout).flat()` (`BilledSoFar` in ./InstalmentBilledSoFar.ts). This instalment is
     * sliced against what each line has left to bill (#681).
     */
    BilledSoFar: number[];
    /**
     * This instalment's piece of every amount, aligned like `BilledSoFar`, when its line allocations
     * decide it (golive #505; `PiecesOfRow` in ./InstalmentAllocation.ts). Absent, the row is sliced
     * across what the lines have left.
     */
    Pieces?: number[];
}

/** This row's index among its siblings. */
function rowIndex(context: InstalmentInvoiceContext): number {
    return context.Siblings.findIndex((s) => s.ID.toLowerCase() === context.OrderHeaderPaymentScheduleID.toLowerCase());
}

/**
 * Every amount an instalment invoice posts for one line, signed by the line: its net, then whatever of
 * its tax and charges no charge credit covers (zero when the allocations are complete), then each
 * charge credit. {@link TiedSlice} slices these, all lines together.
 */
export function SliceLayout(line: Pick<InstalmentLineFacts, 'Quantity' | 'Net' | 'Tax' | 'Charges' | 'ChargeCredits'>): number[] {
    const sign = line.Quantity < 0 ? -1 : 1;
    const credited = money(line.ChargeCredits.reduce((t, c) => t + c.Amount, 0));
    const amounts = [line.Net, money(line.Tax + line.Charges - credited), ...line.ChargeCredits.map((c) => c.Amount)];
    return amounts.map((a) => sign * a);
}

/** The part each of {@link SliceLayout}'s amounts is, in the same order. */
export function SliceLayoutParts(line: Pick<InstalmentLineFacts, 'ID' | 'ChargeCredits'>): Array<Omit<InstalmentBilledPart, 'Amount'>> {
    return [
        { OrderLineID: line.ID, Part: 'Net', ChargeTypeID: null },
        { OrderLineID: line.ID, Part: 'Unallocated', ChargeTypeID: null },
        ...line.ChargeCredits.map((c) => ({ OrderLineID: line.ID, Part: 'Charge' as const, ChargeTypeID: c.ChargeTypeID })),
    ];
}

/**
 * The instalments already invoiced and what they billed of each amount, for {@link TiedSlice}.
 * `Amounts` is aligned with its `totals`; `Invoiced` with its `rows`.
 */
export interface SliceBilledSoFar {
    Amounts: number[];
    Invoiced: boolean[];
}

/**
 * This instalment's piece of every amount, TIED BOTH WAYS (#234 third review, item 1): the pieces
 * of one instalment sum to its schedule row, and each amount's pieces across all instalments sum to
 * that amount.
 *
 * Slicing each amount independently by the row weights keeps the second property but not the
 * first: lines of 1,000 and 250 in three instalments bill 416.68 / 416.66 / 416.66 against rows of
 * 416.67 / 416.67 / 416.66, and a deposit sized from the row then meets a bill a cent short. Here
 * each instalment in turn splits ITS ROW across what is still unbilled of each amount, and the last
 * takes the remainder. The remainders are what makes it tie by construction; splitting the row
 * against what is left (rather than the original totals) is what keeps every piece between zero and
 * the amount it comes from, so no instalment ever carries a negative piece of a positive line.
 *
 * INVOICED ROWS ARE TAKEN AS BILLED (#681). `billed` says which rows are already invoiced and what
 * they billed of each amount; only the rows not yet invoiced are split, against each amount less
 * what it has been billed. Replaying an invoiced row instead re-splits it against the amounts as
 * they stand now, which is not what it billed once an amount change or a return has lowered a line:
 * two 600 lines, four 300 rows, row 1 invoiced 150/150, line A lowered by 225, and the replay bills
 * the rest 259.62 / 415.38, so A ends at 409.62 of 375. Without `billed`, no row is invoiced and
 * every earlier row is replayed, which is right while the amounts have never changed.
 *
 * `totals` are signed (a reversal line's amounts are negative); `rows` are the live rows in
 * `InstallmentNumber` order. Pure.
 */
export function TiedSlice(totals: number[], rows: number[], index: number, billed?: SliceBilledSoFar): number[] {
    const toCents = (n: number): number => Math.round(Number(n) * 100);
    const rowCents = rows.map(toCents);
    if (!(index >= 0 && index < rowCents.length)) throw new Error(`TiedSlice: installment index ${index} is outside ${rowCents.length} rows.`);
    if (rowCents.some((r) => r < 0)) throw new Error('TiedSlice: a schedule row is negative.');
    const invoiced = billed?.Invoiced ?? rows.map(() => false);
    if (invoiced.length !== rows.length || (billed && billed.Amounts.length !== totals.length)) {
        throw new Error('TiedSlice: what was billed does not line up with the rows and amounts it describes.');
    }
    if (invoiced[index]) throw new Error(`TiedSlice: installment index ${index} is already invoiced, so it has nothing left to slice.`);
    const original = totals.map(toCents);
    let remaining = original.map((t, j) => t - toCents(billed?.Amounts[j] ?? 0));
    remaining.forEach((r, j) => {
        if (r * original[j] < 0 || Math.abs(r) > Math.abs(original[j])) {
            throw new Error(
                `An amount of ${original[j] / 100} has already been invoiced ${(original[j] - r) / 100}, more than it now ` +
                    `holds, so what is left cannot be sliced across the remaining installments. Nothing was posted.`,
            );
        }
    });
    const open = rowCents.map((_, i) => i).filter((i) => !invoiced[i]);
    const owed = open.reduce((t, i) => t + rowCents[i], 0);
    const held = remaining.reduce((t, r) => t + r, 0);
    if (owed !== held) {
        throw new Error(
            `The schedule rows not yet invoiced total ${owed / 100} but the lines have ${held / 100} left to bill, so the ` +
                `installments cannot be sliced to tie to their rows. Nothing was posted.`,
        );
    }
    const splitRow = (row: number, left: number[]): number[] =>
        SplitExactly(row / 100, left).map((p) => Math.round(p * 100));
    for (const i of open) {
        if (i >= index) break;
        const pieces = splitRow(rowCents[i], remaining);
        remaining = remaining.map((r, j) => r - pieces[j]);
    }
    const mine = index === open[open.length - 1] ? remaining : splitRow(rowCents[index], remaining);
    mine.forEach((p, j) => {
        if (p * original[j] < 0 || Math.abs(p) > Math.abs(original[j])) {
            throw new Error(`TiedSlice: piece ${p / 100} of amount ${original[j] / 100} is out of range.`);
        }
    });
    return mine.map((c) => c / 100);
}

/**
 * The company's Unbilled Receivable account, or a refusal when nobody has linked one.
 *
 * NOT LINKED IS FATAL here (golive #261), as it is at booking. Crediting Deferred for the whole
 * amount instead balanced and misstated no revenue, but the contract asset this line carries was
 * never relieved and only a server log said so. Only `NotLinked` becomes the explanatory refusal;
 * a cross-company link (D6) or any other failure propagates as it is. Throwing rolls the caller's
 * transaction back, so no document number or `Invoiced` stamp survives the refusal.
 */
async function resolveUnbilled(
    resolver: GLAccountResolver,
    context: InstalmentInvoiceContext,
    line: InstalmentLineFacts,
    amount: number,
    asOf: Date,
): Promise<string> {
    try {
        return await resolver.Resolve(
            GL_ROLE.UnbilledReceivable,
            line.ProductID,
            line.ProductCategoryID,
            context.CompanyID,
            asOf,
            line.ProductTypeID,
        );
    } catch (err) {
        if (!IsRoleNotLinked(err)) throw err;
        throw UnbilledReceivableNotLinkedError(
            `Order ${context.OrderNumber} line ${line.LineNumber}, installment ${context.InstallmentNumber}`,
            context.CompanyID,
            amount,
            err,
        );
    }
}

/**
 * Book the billing entry for one instalment and return its JournalEntryID, or null when there is
 * nothing to bill (fully prepaid, or a zero instalment).
 *
 * WRITES TO THE LEDGER. Throws when accounting refuses the draft, which rolls the caller's
 * transaction — and with it the document number and the `Invoiced` stamp — back.
 */
export async function EmitInstalmentInvoiceEntry(
    context: InstalmentInvoiceContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<InstalmentInvoiceResult> {
    const amount = money(context.Amount);
    if (!(amount > 0)) {
        console.warn(
            `Installment ${context.InstallmentNumber} of order ${context.OrderNumber} has amount ` +
                `${context.Amount}; no billing entry was posted. An installment with no positive amount ` +
                `bills nothing.`,
        );
        return { JournalEntryID: null, BilledByLine: new Map(), BilledParts: [] };
    }

    const index = rowIndex(context);
    if (index < 0) {
        throw new Error(
            `Installment ${context.InstallmentNumber} of order ${context.OrderNumber} was not found ` +
                `among the live rows passed for its company. The billing entry cannot be sliced.`,
        );
    }

    const resolver = await BuildGLAccountResolver(provider, user);
    const asOf = context.InvoiceDay;
    const billedByLine = new Map<string, number>();
    const receivables: LineReceivable[] = [];
    const lines: JELineDraft[] = [];

    // Sliced together so the instalment's AR debit is exactly its row, against what each line has left.
    const layout = context.Lines.map(SliceLayout);
    const allPieces =
        context.Pieces ??
        TiedSlice(
            layout.flat(),
            context.Siblings.map((s) => money(Number(s.Amount ?? 0))),
            index,
            { Amounts: context.BilledSoFar, Invoiced: context.Siblings.map((s) => !!s.DocumentNumber || !!s.Committed) },
        );
    if (context.Pieces) {
        const allocated = Math.round(context.Pieces.reduce((t, p) => t + p, 0) * 100);
        if (context.Pieces.length !== layout.flat().length || allocated !== Math.round(amount * 100)) {
            throw new Error(
                `Installment ${context.InstallmentNumber} of order ${context.OrderNumber} is ${amount.toFixed(2)} for this company but its ` +
                    `line allocations come to ${(allocated / 100).toFixed(2)}. Nothing was posted.`,
            );
        }
    }
    const billedParts: InstalmentBilledPart[] = context.Lines.flatMap(SliceLayoutParts)
        .map((part, k) => ({ ...part, Amount: allPieces[k] }))
        .filter((part) => part.Amount !== 0);
    let at = 0;

    for (const line of context.Lines) {
        // Magnitudes: a reversal line is mirrored once at the end, as booking does (D16).
        const [netPiece, uncreditedPiece, ...creditPieces] = allPieces.slice(at, at + 2 + line.ChargeCredits.length).map((p) => Math.abs(p));
        at += 2 + line.ChargeCredits.length;
        resolver.TakeResolved();
        const resolve = (role: (typeof GL_ROLE)[keyof typeof GL_ROLE]): Promise<string> =>
            resolver.Resolve(role, line.ProductID, line.ProductCategoryID, context.CompanyID, asOf, line.ProductTypeID);

        const arAccount = await resolve(GL_ROLE.AccountsReceivable);
        const deferredAccount = await resolve(GL_ROLE.DeferredRevenue);

        // THE DISCOUNT IS NOT BOOKED HERE — it is booked ONCE, when revenue is recognised.
        //
        // An earlier revision credited Deferred for GROSS and debited the discount slice, while the
        // recognition entry credited Sales gross and debited the discount again. Sales Discounts
        // ended at double the real discount and small credits were stranded in Unbilled and
        // Deferred. Both entries balanced, so nothing caught it (Andrew, #225 review).
        //
        // Billing is not earning, and a discount is a fact about what was EARNED. So the invoice
        // credits NET — what the customer actually owes for this instalment — and the recognition
        // entry carries `Cr Sales gross / Dr Sales Discounts / Dr Deferred-or-Unbilled net`. Passing
        // a null discount account is what makes BuildValueEntryLines credit net and emit no
        // discount line; the shared builder is otherwise identical to booking's.

        // Every amount comes from ONE tied slice (TiedSlice above), so each line's pieces sum across
        // all instalments to that line's full amount AND this instalment's pieces sum to its row.
        // Slicing a discount would have needed care — `net + discount = gross` must hold WITHIN a
        // slice (the counter-example is in ValueEntryLines.test.ts, and booking still relies on that
        // invariant). Not booking the discount here sidesteps it entirely.
        const built = BuildValueEntryLines(
            {
                Net: netPiece,
                // The builder only ever reads Tax + Charges as one sum (the AR debit), and the
                // credits below are those same pieces, so the two sides agree to the cent.
                Tax: money(uncreditedPiece + creditPieces.reduce((t, p) => t + p, 0)),
                Charges: 0,
                // Both zero, and Gross equals Net, because this entry books no discount: with a
                // null discount account the builder credits Net and emits no contra line.
                Discount: 0,
                Gross: netPiece,
            },
            {
                AR: arAccount,
                // The revenue-side contra is split by RULE 1 below; this builds the entry with the
                // whole of it on Deferred and then moves the Unbilled share across, so the AR
                // debit and the charge credits stay exactly what booking would have produced for
                // this slice.
                Credit: deferredAccount,
                CreditLabel: 'Deferred revenue',
                Discount: null,
                ChargeCredits: line.ChargeCredits.map((c, k) => ({ ...c, Amount: creditPieces[k] })),
            },
            line.ProductName,
            line.Dimensions,
        );

        // ── RULE 1 (D92): relieve the line's UNBILLED balance first, then defer the rest ──
        //
        // Where revenue has been recognised ahead of billing, the excess is already sitting in
        // Unbilled Receivable as a contract asset — service delivered that the contract did not yet
        // let us bill. Billing it now converts that asset into a receivable, so the invoice must
        // credit Unbilled down to zero BEFORE it opens any new Deferred. Crediting Deferred for the
        // whole amount would leave the contract asset standing while also deferring revenue that
        // was already earned: both balances wrong, and the entry balancing either way.
        //
        // An order billed in advance — the Blue Cypress norm — has no unbilled balance, so this is
        // a no-op and the entry stays Dr AR / Cr Deferred.
        //
        // THE TOTALS ARE SIGNED — negative on a reversal line, so an origin and its reversals net
        // to zero — but the RULE is about magnitudes: a reversal relieves the same balances in the
        // same order, just in the opposite direction. So the split is computed on absolute values
        // and the whole entry is mirrored once at the end, exactly as the factory handles amounts.
        const contraTotal = money(built.reduce((t, l) => (l.GLAccountID === deferredAccount ? t + (l.CreditAmount ?? 0) : t), 0));
        const legs = SplitContraLegs(
            Math.abs(line.BilledToDate),
            Math.abs(line.RecognizedToDate),
            Math.abs(contraTotal),
            'Invoice',
        );
        if (legs.Unbilled !== 0) {
            const unbilledAccount = await resolveUnbilled(resolver, context, line, legs.Unbilled, asOf);
            for (const l of built) {
                if (l.GLAccountID !== deferredAccount) continue;
                l.CreditAmount = legs.Deferred;
            }
            built.push({
                GLAccountID: unbilledAccount,
                CreditAmount: legs.Unbilled,
                Description: `Unbilled receivable — ${line.ProductName}`,
                Dimensions: line.Dimensions,
            });
        }
        // A link that requires a dimension is obeyed here too (#417): an instalment can be issued
        // long after confirm, against links configured since.
        RefuseUntaggedLines(
            `Order ${context.OrderNumber} line ${line.LineNumber}, installment ${context.InstallmentNumber}`,
            resolver.TakeResolved(),
            built,
        );

        // What this instalment BILLED of this line's revenue — its NET piece, not the AR debit.
        //
        // BilledToDate and RecognizedToDate must be on the SAME basis or the gap between them is
        // meaningless, and `RecognizedToDate` counts revenue: net, after discount, which is what
        // Sales and Deferred are credited. The AR debit is net + tax + charges, and tax and charges
        // credit their own accounts — they never touch Deferred. Advancing B by the AR debit would
        // make `B − R` overstate the deferred balance by the tax and charges on every line, so
        // rule 2 would relieve Deferred for money that was never deferred and open too little
        // Unbilled. Invisible, of course: every entry still balances.
        //
        // Signed by the line, for the same reason the totals are signed at all — a reversal must
        // subtract what its origin added.
        billedByLine.set(line.ID, line.Quantity < 0 ? money(-netPiece) : netPiece);

        if (line.Quantity >= 0) {
            const arDebit = money(built.reduce((t, l) => (l.GLAccountID === arAccount ? t + (l.DebitAmount ?? 0) : t), 0));
            receivables.push({ Line: line, ARAccount: arAccount, ARDebit: arDebit });
        }

        // A reversal line mirrors, exactly as booking mirrors it (D16): the same accounts with the
        // sides swapped at a positive amount, never a negative debit.
        lines.push(
            ...(line.Quantity < 0
                ? built.map((l) => ({ ...l, DebitAmount: l.CreditAmount, CreditAmount: l.DebitAmount }))
                : built),
        );
    }

    lines.push(...(await depositApplicationLines(context, receivables, resolver, asOf)));

    const posted = lines.filter((l) => money(l.DebitAmount ?? 0) !== 0 || money(l.CreditAmount ?? 0) !== 0);
    if (posted.length < 2) {
        console.warn(
            `Installment ${context.InstallmentNumber} of order ${context.OrderNumber} bills nothing, so no ` +
                `journal entry was posted. The document number and the Invoiced stamp still stand.`,
        );
        return { JournalEntryID: null, BilledByLine: billedByLine, BilledParts: billedParts };
    }
    assertBalanced(posted, context);

    const outcome = await SubmitJournalEntryDrafts(
        [
            {
                EffectiveDate: ToISODate(asOf) as string,
                EntryType: await ResolveInstalmentEntryType(provider, user),
                Description:
                    `Order ${context.OrderNumber} installment ${context.InstallmentNumber} invoiced as ` +
                    `${context.DocumentNumber} — billing entry`,
                // D25 provenance points at the SCHEDULE ROW, where instalment identity lives (D87),
                // not at the order, which has many instalments.
                LinkedEntityID: EntityIDFor(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY),
                LinkedRecordID: context.OrderHeaderPaymentScheduleID,
                Lines: posted,
            },
        ],
        `the billing entry for installment ${context.InstallmentNumber} of order ${context.OrderNumber}`,
        provider,
        user,
    );

    const journalEntryID = outcome.Results?.[0]?.JournalEntryID;
    if (!journalEntryID) {
        throw new Error(
            `Accounting reported success but returned no journal entry for the billing entry of ` +
                `installment ${context.InstallmentNumber} of order ${context.OrderNumber}.`,
        );
    }
    return { JournalEntryID: journalEntryID, BilledByLine: billedByLine, BilledParts: billedParts };
}

/** One billed line's receivable: where its AR debit went and how much, for the deposit application. */
interface LineReceivable {
    Line: InstalmentLineFacts;
    ARAccount: string;
    ARDebit: number;
}

/**
 * CASH TAKEN BEFORE THE BILL SETTLES PART OF IT: `Dr Customer Deposits / Cr AR` (#234 review, item 7).
 *
 * The capture credited Customer Deposits because there was no receivable yet. The invoice above has
 * just raised one at full value, so the deposit now settles it. Spread over the lines by their AR
 * debit with `SplitExactly`, so each line's application clears its own receivable on its own AR
 * account, and Customer Deposits resolves per line through the same walk the capture used.
 *
 * Nothing prepaid → no lines and the role is never resolved, so a company that has not linked
 * Customer Deposits can still bill. A deposit with no linked account is refused.
 */
async function depositApplicationLines(
    context: InstalmentInvoiceContext,
    receivables: LineReceivable[],
    resolver: GLAccountResolver,
    asOf: Date,
): Promise<JELineDraft[]> {
    const applied = money(context.DepositApplied);
    if (!(applied > 0)) return [];
    const billed = money(receivables.reduce((t, r) => t + r.ARDebit, 0));
    if (applied > billed) {
        throw new Error(
            `Installment ${context.InstallmentNumber} of order ${context.OrderNumber}: ${applied} of deposits ` +
                `would settle a bill of ${billed}. A deposit cannot settle more than the installment bills; ` +
                `nothing was posted.`,
        );
    }

    const pieces = SplitExactly(applied, receivables.map((r) => r.ARDebit));
    const out: JELineDraft[] = [];
    for (let i = 0; i < receivables.length; i++) {
        if (!(pieces[i] > 0)) continue;
        const { Line: line, ARAccount } = receivables[i];
        resolver.TakeResolved();
        const depositAccount = await RefuseUnlinkedCustomerDeposits(
            () => resolver.Resolve(GL_ROLE.CustomerDeposits, line.ProductID, line.ProductCategoryID, context.CompanyID, asOf, line.ProductTypeID),
            `Order ${context.OrderNumber} installment ${context.InstallmentNumber}`,
            context.CompanyID,
            applied,
        );
        const depositLine: JELineDraft = {
            GLAccountID: depositAccount,
            DebitAmount: pieces[i],
            Description: `Customer deposit applied — ${line.ProductName}`,
            Dimensions: line.Dimensions,
        };
        RefuseUntaggedLines(
            `Order ${context.OrderNumber} line ${line.LineNumber}, installment ${context.InstallmentNumber}`,
            resolver.TakeResolved(),
            [depositLine],
        );
        out.push(
            depositLine,
            {
                GLAccountID: ARAccount,
                CreditAmount: pieces[i],
                Description: `AR settled by customer deposit — ${line.ProductName}`,
                Dimensions: line.Dimensions,
            },
        );
    }
    return out;
}

/** The entry must balance before it is sent, with a message naming the instalment rather than a trigger. */
function assertBalanced(lines: JELineDraft[], context: InstalmentInvoiceContext): void {
    const debits = money(lines.reduce((s, l) => s + (l.DebitAmount ?? 0), 0));
    const credits = money(lines.reduce((s, l) => s + (l.CreditAmount ?? 0), 0));
    if (debits !== credits) {
        throw new Error(
            `The billing entry for installment ${context.InstallmentNumber} of order ` +
                `${context.OrderNumber} does not balance: debits ${debits} vs credits ${credits}. ` +
                `Nothing was booked.`,
        );
    }
}
