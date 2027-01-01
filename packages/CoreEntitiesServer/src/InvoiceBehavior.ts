/**
 * @fileoverview Turning an order into the document you send a customer — the decisions, with no
 * database and no HTML anywhere near them.
 *
 * THERE IS NO INVOICE RECORD, AND THAT IS THE POINT. The confirmed order IS the receivable: it is
 * what the ledger booked, what the aging report ages, and what the customer quotes on the phone. An
 * invoice is that order RENDERED. Storing a second row called `Invoice` would create a number that
 * can disagree with the order it came from, and the day it does, nothing in the system can tell you
 * which one is right. So this module derives; it never writes.
 *
 * (Statements are the opposite case and are deliberately NOT built on this: a statement is a
 * point-in-time snapshot of a customer's position, so re-deriving it later gives you a DIFFERENT
 * document with the same date on it. That one needs storage. This one must not have it.)
 *
 * ONE ORDER, ONE PAYER, ONE INVOICE (D61, golive #311). An order's lines can belong to products of
 * more than one company, but the order is sold, and billed, by the company on its header. So an
 * order produces ONE document — per instalment when it has a schedule — from the order's company,
 * listing every line whatever company owns its product. A/R and revenue stay in each product's
 * company (D13) and cash the order's company receives for another company's lines moves through the
 * intercompany legs; none of that is the customer's business, and none of it is printed.
 *
 * The invariant that matters is that the document sums to the order: `document.Gross ===
 * OrderHeader.TotalGross`. A dropped charge produces an invoice that is internally consistent, adds
 * up perfectly, and undercharges the customer.
 *
 * THE ONE EXCEPTION is an instalment from a schedule written per product company before golive #311, on an
 * order that had already issued under it. Such a row bills only its company's lines, and its
 * document is rebuilt the way it was issued: that company's lines, from that company, under the
 * number it froze. The per-company machinery below (attribution through line allocations, the
 * header company taking what no line claims) exists for that case; for every other order there is
 * one company and it attributes everything to it.
 *
 * THE LADDER MUST TIE. `ListSubtotal − Discounts + Charges + Tax === Gross`, always. The named
 * discount rows are a BREAKDOWN of the line-level discount, not a second source of it — promotions
 * are already baked into `OrderLine.LineTotalNet` by the time an order is confirmed. If the named
 * rows do not account for the whole discount, {@link BuildDocument} emits the difference as an
 * explicit residual row instead of letting the ladder quietly fail to add up.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */

import { UUIDsEqual } from '@memberjunction/global';

import { SplitExactly } from './BundleBehavior.js';

const Money = (n: number): number => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

// ── Inputs ───────────────────────────────────────────────────────────────────────────────────────
// Plain records rather than entities: these are the shapes a reader hands over, and keeping the
// entity types out means every decision below can be exercised in a unit test with a literal.

/** The order header, as far as the document is concerned. */
export interface InvoiceOrderFacts {
    ID: string;
    OrderNumber: string;
    OrderType: string | null;
    OrderDate: string;
    Status: string;
    /** The company on the header — the fallback owner of anything not attributable to a line. */
    CompanyID: string;
    CompanyName: string;
    TotalGross: number;
    AmountPaid: number;
    Balance: number;
    DueDate: string | null;
    /** The customer's own PO/reference, printed so their AP department can match it. */
    ExternalDocumentNumber: string | null;
    /** Set when this order reverses another — the document is then a credit memo. */
    ReversesOrderHeaderID: string | null;
    ReversesOrderNumber: string | null;
    ReversalReason: string | null;
    Description: string | null;
    /** Net days from the terms record, used only when the header carries no due date. */
    PaymentTermsName: string | null;
    PaymentTermsNetDays: number | null;
    /** True when the order was booked as a free / complimentary order ($0 billed, catalog unit prices preserved). */
    IsFreeOrder?: boolean;
    FreeOrderReason?: string | null;
}

/** One order line. Amounts are the engine's, already discounted and already taxed. */
export interface InvoiceLineFacts {
    ID: string;
    LineNumber: number;
    ProductID: string | null;
    ProductName: string;
    ProductSKU: string | null;
    Description: string | null;
    /** The line's invoice text. Printed exactly, in place of the name, description and service period, when present. */
    InvoiceText?: string | null;
    CompanyID: string;
    CompanyName: string;
    Quantity: number;
    UnitPrice: number;
    /** What the price rule set for the line before discount; null when no rule priced it, or on a line written before the column existed. */
    ExtendedAmount: number | null;
    DiscountPct: number;
    DiscountAmount: number;
    LineTotalNet: number;
    ChargeAmount: number;
    LineTax: number;
    LineTotalGross: number;
    ServicePeriodStart: string | null;
    ServicePeriodEnd: string | null;
    ParentOrderLineID: string | null;
    IsRollupParent: boolean;
    ReversesOrderLineID: string | null;
}

/** A header-level charge (shipping, handling, surcharge — and tax, which is a charge like any other). */
export interface InvoiceChargeFacts {
    ID: string;
    Name: string;
    /** `Tax` separates the tax rows from the fee rows on the ladder; nothing else keys off it. */
    Category: string;
    Amount: number;
    Rate: number | null;
    Sequence: number;
    /** Line-level allocations of this charge. Empty means it was never allocated. */
    Allocations: Array<{ OrderLineID: string; Amount: number }>;
}

/** A discount that was applied — a promotion, or a manual adjustment somebody authorised. */
export interface InvoiceAdjustmentFacts {
    ID: string;
    /** Set when the adjustment targets a single line; null when it is order-wide. */
    OrderLineID: string | null;
    PromotionName: string | null;
    PromotionCode: string | null;
    Reason: string | null;
    /** Stored as a positive magnitude of discount. */
    Amount: number;
    Allocations: Array<{ OrderLineID: string; Amount: number }>;
}

/** Money received against this order. */
export interface InvoicePaymentFacts {
    PaymentHeaderID: string;
    PaymentNumber: string;
    PaymentDate: string;
    PaymentTypeName: string | null;
    /** The amount of this payment allocated to THIS order (not the payment's full amount). */
    Amount: number;
    /** Per-line allocations; a null `OrderLineID` means it landed on the order as a whole. */
    Allocations: Array<{ OrderLineID: string | null; Amount: number }>;
}

/** Somewhere to send it and somewhere to send the money back to. */
export interface InvoicePartyFacts {
    Name: string | null;
    AttentionOf: string | null;
    AddressLines: string[];
    Email: string | null;
}

/**
 * Who is asking to be paid: the order's company. `CurrencyCode` belongs here rather than on the
 * order: it is the selling company's functional currency, which is a property of the seller and not
 * of the sale.
 */
export interface InvoiceIssuerFacts {
    CompanyID: string;
    Name: string;
    AddressLines: string[];
    Email: string | null;
    Phone: string | null;
    Website: string | null;
    /** Printed as the registration line — a tax number a buyer's AP department can quote. */
    TaxID: string | null;
    CurrencyCode: string | null;
}

// ── Outputs ──────────────────────────────────────────────────────────────────────────────────────

export type DocumentKind = 'Invoice' | 'Quote' | 'Credit Memo';

/** One row on the printed line table. Children of a bundle hang off their parent. */
export interface InvoiceRow {
    LineID: string;
    LineNumber: number;
    ProductName: string;
    ProductSKU: string | null;
    Description: string | null;
    /** The line's invoice text. A renderer prints it alone, in place of the name, SKU, description and service period. */
    InvoiceText?: string | null;
    Quantity: number;
    UnitPrice: number;
    DiscountAmount: number;
    /**
     * What prints in the amount column. For a rollup parent this is the sum of its children in THIS
     * document — the children then print without amounts, because printing both would show the
     * customer a bundle charged twice.
     */
    Amount: number;
    /** True when the amount belongs to the parent above, so the renderer suppresses the column. */
    IncludedInParent: boolean;
    ServicePeriodStart: string | null;
    ServicePeriodEnd: string | null;
    ReversesOrderLineID: string | null;
    Children: InvoiceRow[];
}

/** A row on the totals ladder, in print order. */
export interface LadderRow {
    Label: string;
    /** Shown after the label in muted type — a promo code, a tax rate. */
    Note: string | null;
    Amount: number;
    Kind: 'Subtotal' | 'Discount' | 'Charge' | 'Tax' | 'Total' | 'Instalment' | 'Payment' | 'Due';
}

/** One order line an instalment is explicitly allocated to bill (golive #505, #510). */
export interface InvoiceInstalmentAllocationFacts {
    OrderLineID: string;
    /** Gross amount this instalment bills of the order line, tax and charges included. */
    Amount: number;
    /** Optional per-allocation invoice text; falls back to OrderLine.InvoiceText, then the product name. */
    InvoiceText?: string | null;
}

/**
 * The instalment a document demands (plan §6, D87).
 *
 * EVERY DOCUMENT HAS ONE. An order with no schedule rows is billed as one implicit instalment for the
 * whole of a company's gross, synthesised by {@link ImplicitInstalment} — so the document code below
 * never asks whether a schedule exists, and an order with no schedule renders exactly as it did.
 */
export interface InvoiceInstalmentFacts {
    CompanyID: string;
    /** 1-based position within the order and company. */
    InstallmentNumber: number;
    /** How many live instalments this company's schedule has. One means "the whole order". */
    InstallmentCount: number;
    DueDate: string | null;
    Amount: number;
    AmountPaid: number;
    /** Frozen at invoicing; null while Scheduled, when the number is derived from position instead. */
    DocumentNumber: string | null;
    /** The schedule's invoice text for this instalment. Printed in place of "Installment 2 of 4" when unallocated, or as the document description/memo when itemized by allocations. */
    InvoiceText?: string | null;
    /**
     * Explicit order-line allocations for this instalment (golive #505, #510). When non-empty on a
     * multi-instalment schedule, the document itemizes one row per allocated order line in line-number order.
     */
    Allocations?: InvoiceInstalmentAllocationFacts[];
    /**
     * What credit memos took off this instalment (#684). The instalment keeps its amount, since the customer
     * holds that invoice, and what is due falls by the credit.
     */
    AmountCredited?: number;
    /** What prints between the total and the amount due: payments, then credits. */
    Payments: Array<{ Label: string; Amount: number }>;
}

/**
 * What an approved amount change took off a whole-order document (#684): its credit memo, and what it took off
 * the instalments not yet invoiced. The order's balance subtracts both, so the document's amount due does too.
 */
export interface InvoiceCreditFacts {
    Label: string;
    Amount: number;
}

/** The whole of one company's share, as one instalment: what every order without a schedule bills. */
export function ImplicitInstalment(input: {
    CompanyID: string;
    Gross: number;
    AmountPaid: number;
    DueDate: string | null;
    Payments: Array<{ Label: string; Amount: number }>;
}): InvoiceInstalmentFacts {
    return {
        CompanyID: input.CompanyID,
        InstallmentNumber: 1,
        InstallmentCount: 1,
        DueDate: input.DueDate,
        Amount: input.Gross,
        AmountPaid: input.AmountPaid,
        DocumentNumber: null,
        Payments: input.Payments,
    };
}

/** One sendable document: an order, or one instalment of it, from the order's company. */
export interface InvoiceDocument {
    Kind: DocumentKind;
    /** `ORD-1005`, or `ORD-1005-2` for the second of several instalments. */
    DocumentNumber: string;
    OrderNumber: string;
    OrderHeaderID: string;
    OrderDate: string;
    DueDate: string | null;
    /** Negative once overdue. Null when nothing is owed or no due date applies. */
    DaysUntilDue: number | null;
    Status: string;
    PaymentStatusLabel: string;

    CompanyID: string;
    CompanyName: string;
    Issuer: InvoiceIssuerFacts;

    BillTo: InvoicePartyFacts;
    ShipTo: InvoicePartyFacts | null;

    TermsLabel: string;
    ExternalDocumentNumber: string | null;
    ReversesOrderNumber: string | null;
    ReversalReason: string | null;
    Description: string | null;

    Rows: InvoiceRow[];
    Ladder: LadderRow[];

    ListSubtotal: number;
    DiscountTotal: number;
    NetTotal: number;
    ChargeTotal: number;
    TaxTotal: number;
    Gross: number;
    AmountPaid: number;
    AmountDue: number;

    Payments: Array<{ PaymentNumber: string; PaymentDate: string; TypeName: string | null; Amount: number }>;

    /**
     * Changes approved after the order was booked that moved its dates or terms and not what is owed,
     * oldest first (golive #221). The document keeps its number; these say it is a revision and what
     * changed. Empty on a document never revised.
     */
    Revisions?: InvoiceRevision[];

    /**
     * Anything the reader had to decide rather than read. Money that could not be attributed to a
     * line, a discount breakdown that did not reconcile — surfaced so it can be asserted against,
     * because each of these produces a document that looks perfectly ordinary.
     */
    Notes: string[];
}

// ── Revisions (golive #221) ──────────────────────────────────────────────────────────────────────

/**
 * An approved concession that changed a booked order's dates or payment terms and not the amount due:
 * a free extension (`Duration`), a moved term (`Shift`), a shortened one (`Shorten`) or new payment
 * terms (`Terms`). Dates are `YYYY-MM-DD`.
 */
export interface InvoiceRevisionFacts {
    DeliveryForm: string;
    /** When it was approved: the revision's date. */
    DecidedAt: string;
    PriorStartDate: string | null;
    PriorEndDate: string | null;
    NewStartDate: string | null;
    NewEndDate: string | null;
    PriorPaymentTerms: string | null;
    NewPaymentTerms: string | null;
}

/** One line of a document's "Revised" section. */
export interface InvoiceRevision {
    /** `YYYY-MM-DD`, the day it was approved. */
    Date: string;
    Text: string;
}

/** Said of every revision: none of them changes what the customer owes. */
export const NO_CHANGE_TO_AMOUNT_DUE = 'No change to amount due.';

/** A calendar day for a sentence, read from its own parts so the host's timezone cannot move it. */
function revisionDay(iso: string | null): string {
    if (!iso) return 'an unrecorded date';
    const [y, m, d] = iso.slice(0, 10).split('-').map(Number);
    return new Date(Date.UTC(y, m - 1, d)).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' });
}

/**
 * The "Revised" section of a document (golive #221, finance's rule: a free extension or a due-date fix
 * is a same-number revision, marked as changing no amount). Oldest first. An instalment's document
 * leaves out payment terms changes, which do not move an instalment's due date.
 */
export function DescribeRevisions(facts: readonly InvoiceRevisionFacts[], forInstalment: boolean): InvoiceRevision[] {
    const out: InvoiceRevision[] = [];
    for (const f of [...facts].sort((a, b) => a.DecidedAt.localeCompare(b.DecidedAt))) {
        let text: string | null = null;
        switch (f.DeliveryForm) {
            case 'Duration':
                text = `Service period extended to ${revisionDay(f.NewEndDate)} at no charge.`;
                break;
            case 'Shift':
                text = `Service period moved to ${revisionDay(f.NewStartDate)} – ${revisionDay(f.NewEndDate)}.`;
                break;
            case 'Shorten':
                text = `Service period shortened to ${revisionDay(f.NewStartDate ?? f.PriorStartDate)} – ${revisionDay(f.NewEndDate ?? f.PriorEndDate)}.`;
                break;
            case 'Terms':
                if (!forInstalment) text = `Payment terms changed from ${f.PriorPaymentTerms ?? 'the previous terms'} to ${f.NewPaymentTerms ?? 'new terms'}.`;
                break;
        }
        if (text) out.push({ Date: f.DecidedAt.slice(0, 10), Text: `${text} ${NO_CHANGE_TO_AMOUNT_DUE}` });
    }
    return out;
}

// ── Decisions ────────────────────────────────────────────────────────────────────────────────────

/**
 * Whether an order can be rendered as a customer-facing document at all, and what it is if so.
 *
 * A VOIDED ORDER IS REFUSED. Not because rendering it is hard, but because the resulting page is a
 * bill for money nobody owes, indistinguishable from a real one once it is a PDF in an inbox. If
 * somebody needs to see a voided order they can look at the order.
 */
export function CanRender(status: string): { OK: boolean; Reason?: string } {
    if (status === 'Voided')
        return {
            OK: false,
            Reason: 'This order is voided — there is nothing to bill, and a voided order rendered as an invoice is indistinguishable from a live one.',
        };
    return { OK: true };
}

/**
 * What kind of document this order is.
 *
 * A reversal is a credit memo even if its total happens to be zero, and a negative total is a credit
 * memo even when nothing was formally reversed — either way the customer is owed, and calling it an
 * invoice would ask them to pay a negative number.
 */
export function DeriveDocumentKind(facts: Pick<InvoiceOrderFacts, 'Status' | 'ReversesOrderHeaderID' | 'TotalGross'>): DocumentKind {
    if (facts.ReversesOrderHeaderID || Number(facts.TotalGross) < 0) return 'Credit Memo';
    if (facts.Status === 'Draft' || facts.Status === 'Quoted') return 'Quote';
    return 'Invoice';
}

/** ISO date arithmetic that does not drift across a DST boundary. */
function dayNumber(iso: string): number {
    const [y, m, d] = String(iso).slice(0, 10).split('-').map(Number);
    return Date.UTC(y, (m ?? 1) - 1, d ?? 1);
}

/** Whole days from `from` to `to`; negative when `to` is in the past. */
export function DaysBetween(from: string, to: string): number {
    return Math.round((dayNumber(to) - dayNumber(from)) / 86_400_000);
}

/**
 * The date payment is due.
 *
 * The header's own `DueDate` wins whenever it is set — it is what the ledger and the aging report
 * use, and a document that computes its own would eventually print a different date than the one
 * the collector is chasing against.
 */
export function DueDateFor(order: Pick<InvoiceOrderFacts, 'DueDate' | 'OrderDate' | 'PaymentTermsNetDays'>): string | null {
    if (order.DueDate) return String(order.DueDate).slice(0, 10);
    const days = order.PaymentTermsNetDays;
    if (days == null || !order.OrderDate) return null;
    return new Date(dayNumber(order.OrderDate) + days * 86_400_000).toISOString().slice(0, 10);
}

/** `Net 30`, or `Due on receipt` when there are no terms — never a blank line on a bill. */
export function TermsLabel(order: Pick<InvoiceOrderFacts, 'PaymentTermsName' | 'PaymentTermsNetDays'>): string {
    if (order.PaymentTermsName) return order.PaymentTermsName;
    if (order.PaymentTermsNetDays != null) return `Net ${order.PaymentTermsNetDays}`;
    return 'Due on receipt';
}

/**
 * How the payment position reads at a glance.
 *
 * Derived from the two amounts rather than copied from `OrderHeader.PaymentStatus`, because this
 * document may cover ONE company of several and the header's status describes the whole order —
 * printing "Paid" on the unpaid half of a split order is exactly the kind of wrong that never gets
 * reported, it just never gets paid.
 */
export function PaymentStatusLabel(gross: number, paid: number): string {
    const due = Money(gross - paid);
    if (gross < 0) return 'Credit';
    if (due <= 0 && gross > 0) return 'Paid';
    if (paid > 0) return 'Partly paid';
    return 'Unpaid';
}

/**
 * The document number.
 *
 * An order prints the ORDER number, unchanged: the customer, the ledger, the aging report and the
 * person answering the phone all say the same string. The company letter (`-A`, `-B`) survives only
 * for an instalment of a schedule written per product company before golive #311 (`total > 1`),
 * so such an order's later instalments cannot collide with what it already issued. Companies are
 * ordered by ID, so the letter is stable across renders.
 */
export function DocumentNumber(orderNumber: string, index: number, total: number): string {
    if (total <= 1) return orderNumber;
    return `${orderNumber}-${String.fromCharCode(65 + index)}`;
}

/** What `ExternalInvoice.DocumentNumber` and `OrderHeader.ExternalDocumentNumber` can hold. */
export const MAX_DOCUMENT_NUMBER_LENGTH = 40;

/**
 * The number a RE-ISSUE carries after a cancel — `ORD-1234-R1`, then `-R2`, `ORD-1234-A-R1` when the
 * order is also split by company.
 *
 * WHY A SUFFIX AND NOT THE OLD NUMBER AGAIN. Craig ruled this on golive #242 for traceability, and
 * the sandbox says he was right for a sharper reason than the one first written down here.
 *
 * This comment used to claim Bill.com keeps an archived invoice's number and refuses the duplicate, so
 * a re-issue HAD to be renumbered. That is false, and it was never tested: spike S4 proved a duplicate
 * against a LIVE invoice is refused and the conclusion about archived ones was extrapolated. Probed
 * directly on 2026-09-29 — create, archive, create the same number again — Bill.com **accepts** it.
 * Live duplicate: "Duplicate invoice number for 00e…". Archived duplicate: 201, a second invoice.
 *
 * Which makes the suffix MORE necessary, not less. If the rail freely reissues the number, then an
 * order cancelled after its invoice went out leaves the customer holding ORD-1234, and a re-issue
 * without a suffix puts a second, different ORD-1234 in front of them. Nothing on either side would
 * flag it. The cancelled invoice stays on file as history, exactly as a cancelled instalment does, and
 * the number has no ledger effect because the receivable was booked when the order was confirmed.
 *
 * `attempts` counts rail invoices this unit has ALREADY SPENT A NUMBER ON — rows carrying an
 * `ExternalInvoiceRef` — not rows that merely failed. A send the rail refused outright created nothing
 * and consumed nothing, so its number is still free and re-issuing reuses it; a send that was created
 * and then archived (a cancel, or a tie check that withdrew it) did consume one.
 *
 * INSTALMENTS NEVER COME HERE. They are refused a re-issue outright (`DecideInvoiceable`): a cancelled
 * instalment is replaced by a new schedule row under the next instalment number, not renumbered.
 */
export function ReissueDocumentNumber(baseNumber: string, attempts: number): string {
    return attempts > 0 ? `${baseNumber}-R${attempts}` : baseNumber;
}

/**
 * The instalment's document number, derived from position — `ORD-1234-2`, or `ORD-1234-B2` for a
 * product company's own row left from a pre-golive-#311 per-company schedule. A one-instalment schedule
 * prints the plain order number, so an order without a schedule is unchanged.
 *
 * ONE FUNCTION, because the format is unconfirmed against what Bill.com and Business Central accept
 * and must be cheap to change. It is computed ONCE, by `Orders.IssueInstalmentInvoice`, and frozen on
 * the row (D87) — never recomputed for a document the customer already holds.
 */
export function InstalmentDocumentNumber(
    orderNumber: string,
    companyIndex: number,
    companyCount: number,
    installmentNumber: number,
    installmentCount: number,
): string {
    const base = DocumentNumber(orderNumber, companyIndex, companyCount);
    if (installmentCount <= 1) return base;
    return companyCount > 1 ? `${base}${installmentNumber}` : `${base}-${installmentNumber}`;
}

/**
 * Spread an amount over companies, in proportion to what each is owed.
 *
 * Used for money that arrived against the ORDER rather than against a line — an order-level payment
 * allocation has no company to belong to. Largest-remainder via {@link SplitExactly}, so the parts
 * sum to the whole exactly: a pro-rata split that loses a cent leaves a document that can never be
 * marked paid.
 */
export function SpreadAcrossCompanies(amount: number, companyGross: Array<{ CompanyID: string; Gross: number }>): Map<string, number> {
    const out = new Map<string, number>();
    if (!companyGross.length) return out;
    const parts = SplitExactly(amount, companyGross.map((c) => Math.max(0, c.Gross)));
    companyGross.forEach((c, i) => out.set(c.CompanyID, parts[i]));
    return out;
}

/**
 * Attribute a header-level amount to companies via its line allocations.
 *
 * ANY UNALLOCATED REMAINDER GOES TO THE HEADER COMPANY, and the caller is told. The alternative —
 * ignoring it — produces documents that are each internally consistent and together bill less than
 * the order. That is the failure this whole module is arranged to prevent, so it cannot be silent.
 *
 * @param lineCompany Line ID -> selling company. Allocations to unknown lines fall through to the
 *   header company too, on the same reasoning.
 */
export function AttributeByLine(
    total: number,
    allocations: Array<{ OrderLineID: string | null; Amount: number }>,
    lineCompany: Map<string, string>,
    headerCompanyID: string,
): { ByCompany: Map<string, number>; Unattributed: number } {
    const byCompany = new Map<string, number>();
    let attributed = 0;

    for (const alloc of allocations) {
        const company = (alloc.OrderLineID && lineCompany.get(alloc.OrderLineID)) || null;
        if (!company) continue;
        byCompany.set(company, Money((byCompany.get(company) ?? 0) + Number(alloc.Amount)));
        attributed = Money(attributed + Number(alloc.Amount));
    }

    const remainder = Money(Number(total) - attributed);
    if (remainder !== 0) {
        byCompany.set(headerCompanyID, Money((byCompany.get(headerCompanyID) ?? 0) + remainder));
    }

    return { ByCompany: byCompany, Unattributed: remainder };
}

/**
 * Build the printed line rows for one company's document, nesting bundle components under the
 * bundle they came from.
 *
 * A ROLLUP PARENT CARRIES NO MONEY OF ITS OWN — the pricing engine zeroes it so the order does not
 * double — so its printed amount is the sum of the children present HERE, and those children print
 * without amounts. A bundle whose components were sold by two companies therefore appears on both
 * documents, each showing only its own share. That looks odd on the page and is the only version
 * that adds up.
 *
 * A child whose parent is not in this document is promoted to the top level rather than dropped,
 * with its own amount intact.
 */
export function BuildRows(lines: InvoiceLineFacts[]): InvoiceRow[] {
    const present = new Set(lines.map((l) => l.ID));
    const childrenOf = new Map<string, InvoiceLineFacts[]>();
    const tops: InvoiceLineFacts[] = [];

    for (const line of lines) {
        const parent = line.ParentOrderLineID;
        if (parent && present.has(parent)) {
            const bucket = childrenOf.get(parent) ?? [];
            bucket.push(line);
            childrenOf.set(parent, bucket);
        } else {
            tops.push(line);
        }
    }

    const toRow = (line: InvoiceLineFacts, includedInParent: boolean): InvoiceRow => {
        const kids = (childrenOf.get(line.ID) ?? []).sort((a, b) => a.LineNumber - b.LineNumber);
        const rolled = line.IsRollupParent;
        const childRows = kids.map((k) => toRow(k, rolled));
        const amount = rolled
            ? Money(kids.reduce((s, k) => s + Number(k.LineTotalNet ?? 0), 0))
            : Money(line.LineTotalNet);

        return {
            LineID: line.ID,
            LineNumber: line.LineNumber,
            ProductName: line.ProductName,
            ProductSKU: line.ProductSKU,
            Description: line.Description,
            InvoiceText: line.InvoiceText?.trim() || null,
            Quantity: Number(line.Quantity),
            UnitPrice: Money(line.UnitPrice),
            DiscountAmount: LineDiscountOf(line),
            Amount: amount,
            IncludedInParent: includedInParent,
            ServicePeriodStart: line.ServicePeriodStart,
            ServicePeriodEnd: line.ServicePeriodEnd,
            ReversesOrderLineID: line.ReversesOrderLineID,
            Children: childRows,
        };
    };

    return tops.sort((a, b) => a.LineNumber - b.LineNumber).map((l) => toRow(l, false));
}

/**
 * What one line lists at, before discount.
 *
 * ROLLUP PARENTS LIST AT NOTHING. The parent of a bundle carries a unit price but is deliberately
 * priced to zero — the components carry the money — so counting `Quantity × UnitPrice` on it as
 * well inflates the subtotal by a whole bundle. The discount line below would then absorb the
 * difference and the ladder would still reach the right total, while showing the customer a
 * fictional list price and a fictional saving.
 *
 * THE LINE'S OWN GROSS, NOT `Quantity × UnitPrice`. A Flat price that does not divide by the quantity
 * stores a rounded unit rate — Flat 100.00 at quantity 3 is 33.33 — and re-multiplying it lists the
 * line at 99.99, so the discount derived below comes out −0.01 and the ladder prints a one-cent
 * Adjustment nobody gave (#579). The rule's figure is stored on the line, and the line's total was
 * computed from it, so the invoice lists that.
 *
 * A line written before that figure was stored has none. When it records no discount and its net is
 * within rounding of quantity × unit price, the net is its list amount: a unit price rounded to
 * cents is off by at most half a cent per unit, so a gap that small is the rounding, not a saving. A
 * larger gap is a discount the columns do not show (see {@link LineDiscountOf}), and quantity × unit
 * price stays the list amount so the ladder still prints it.
 */
export function ListAmountOf(line: InvoiceLineFacts): number {
    if (line.IsRollupParent) return 0;
    if (line.ExtendedAmount !== null && line.ExtendedAmount !== undefined) return Money(Number(line.ExtendedAmount));
    const fromRate = Money(Number(line.Quantity) * Number(line.UnitPrice));
    const net = Money(Number(line.LineTotalNet ?? 0));
    const undiscounted = !Number(line.DiscountPct ?? 0) && !Number(line.DiscountAmount ?? 0);
    // In whole cents, so a gap of exactly half a cent per unit is not lost to floating point.
    if (undiscounted && Math.round(Math.abs(fromRate - net) * 100) <= 0.5 * Math.abs(Number(line.Quantity))) return net;
    return fromRate;
}

/**
 * What one line was discounted by — DERIVED, not read.
 *
 * `OrderLine.DiscountAmount` IS NOT THE DISCOUNT. A discount can be recorded as an amount or as a
 * percentage, and when it is a percentage the amount column stays zero: in the review seed, 15
 * orders carry a discount and 16 lines have a `LineTotalNet` below list with `DiscountAmount = 0`.
 * Trusting the column prints "Subtotal 600.00 / Total 540.00" with no discount row between them —
 * a bill that is off by sixty dollars and looks completely ordinary.
 *
 * List minus net is the discount by definition, whichever way it was entered, and it carries the
 * right sign on a return line without a special case: a credit of −300 discounted by 10.72 has a
 * net of −289.28, so the derived discount is −10.72 and the ladder walks back UP to it.
 */
export function LineDiscountOf(line: InvoiceLineFacts): number {
    if (line.IsRollupParent) return 0;
    return Money(ListAmountOf(line) - Number(line.LineTotalNet ?? 0));
}

/** The list subtotal, before any discount. */
export function ListSubtotalOf(lines: InvoiceLineFacts[]): number {
    return Money(lines.reduce((s, l) => s + ListAmountOf(l), 0));
}

/** The whole discount on this set of lines. */
export function DiscountTotalOf(lines: InvoiceLineFacts[]): number {
    return Money(lines.reduce((s, l) => s + LineDiscountOf(l), 0));
}

/** Assemble the totals ladder in print order, with a residual row when the named discounts fall short. */
export function BuildLadder(input: {
    ListSubtotal: number;
    Discounts: Array<{ Label: string; Note: string | null; Amount: number }>;
    DiscountTotal: number;
    Charges: Array<{ Label: string; Note: string | null; Amount: number; IsTax: boolean }>;
    Gross: number;
    Payments: Array<{ Label: string; Amount: number }>;
    AmountDue: number;
    DueLabel: string;
    /** Printed only when it is one of several. */
    Instalment?: Pick<InvoiceInstalmentFacts, 'InstallmentNumber' | 'InstallmentCount' | 'Amount' | 'DueDate' | 'InvoiceText'> | null;
}): LadderRow[] {
    const rows: LadderRow[] = [{ Label: 'Subtotal', Note: null, Amount: input.ListSubtotal, Kind: 'Subtotal' }];

    let named = 0;
    for (const d of input.Discounts) {
        if (Money(d.Amount) === 0) continue;
        named = Money(named + d.Amount);
        rows.push({ Label: d.Label, Note: d.Note, Amount: -Money(d.Amount), Kind: 'Discount' });
    }

    // The named promotions are a BREAKDOWN of the line-level discount, not a second source of it.
    // When they do not account for all of it — a manual discount typed straight onto a line, an
    // adjustment recorded before this document existed — the difference prints as its own row. The
    // ladder adding up is not negotiable; where the discount came from is a nice-to-have.
    const residual = Money(input.DiscountTotal - named);
    if (residual !== 0) {
        rows.push({ Label: residual > 0 ? 'Discount' : 'Adjustment', Note: null, Amount: -residual, Kind: 'Discount' });
    }

    for (const c of input.Charges) {
        if (Money(c.Amount) === 0 && !c.IsTax) continue;
        rows.push({ Label: c.Label, Note: c.Note, Amount: Money(c.Amount), Kind: c.IsTax ? 'Tax' : 'Charge' });
    }

    rows.push({ Label: 'Total', Note: null, Amount: Money(input.Gross), Kind: 'Total' });

    // The instalment demanded, when the document is one of several. A single instalment IS the
    // total and would print the same figure twice.
    if (input.Instalment && input.Instalment.InstallmentCount > 1) {
        // Invoice text on the schedule is the whole label: the user wrote what the customer should read,
        // so neither the position nor the due date is added to it.
        const text = input.Instalment.InvoiceText?.trim();
        rows.push({
            Label: text || `Installment ${input.Instalment.InstallmentNumber} of ${input.Instalment.InstallmentCount}`,
            Note: text ? null : input.Instalment.DueDate ? `due ${input.Instalment.DueDate}` : null,
            Amount: Money(input.Instalment.Amount),
            Kind: 'Instalment',
        });
    }

    for (const p of input.Payments) {
        if (Money(p.Amount) === 0) continue;
        rows.push({ Label: p.Label, Note: null, Amount: -Money(p.Amount), Kind: 'Payment' });
    }

    rows.push({ Label: input.DueLabel, Note: null, Amount: Money(input.AmountDue), Kind: 'Due' });
    return rows;
}

/**
 * Everything above, in the right order: an order and its satellites become one document, from the
 * order's company (golive #311). An instalment of a pre-golive-#311 per-company schedule is the one case
 * that still renders per company; see the module note.
 *
 * @param asOf The date the document is being produced, used only for the days-until-due countdown.
 */
export function BuildDocuments(input: {
    Order: InvoiceOrderFacts;
    Lines: InvoiceLineFacts[];
    Charges: InvoiceChargeFacts[];
    Adjustments: InvoiceAdjustmentFacts[];
    Payments: InvoicePaymentFacts[];
    BillTo: InvoicePartyFacts;
    ShipTo: InvoicePartyFacts | null;
    /** Company ID -> the trading name to print as the issuer. Falls back to the line's own copy. */
    CompanyNames?: Map<string, string>;
    /** Company ID -> issuer block. A company with no entry still gets a document, with just a name. */
    Issuers?: Map<string, InvoiceIssuerFacts>;
    AsOf: string;
    /**
     * Render only this company's document. Every order has one document, from the order's company,
     * so this narrows only an instalment of a pre-golive-#311 per-company schedule; any other company
     * yields nothing.
     */
    OnlyCompanyID?: string | null;
    /**
     * The instalment to demand. Omit for the implicit one — the whole of each company's gross, due on
     * the header's date — which is what every order without a schedule bills.
     */
    Instalment?: InvoiceInstalmentFacts | null;
    /**
     * Approved amount changes' credits on the order (#684). They lower what the whole-order document asks for;
     * an instalment's own credits come with the instalment instead.
     */
    Credits?: InvoiceCreditFacts[];
    /** Approved changes to the order's dates or terms that left the amount due alone (golive #221). */
    Revisions?: InvoiceRevisionFacts[];
}): InvoiceDocument[] {
    const { Order: order, Charges: charges, Adjustments: adjustments, Payments: payments } = input;

    // ONE DOCUMENT FROM THE ORDER'S COMPANY: every line is attributed to it, so the per-company
    // machinery below produces exactly one document for the header company with no letter. Only an
    // instalment of a product company's own pre-golive-#311 row keeps the lines' own companies, so its
    // document is rebuilt as it was issued.
    const legacyCompanyInstalment = !!input.Instalment && !UUIDsEqual(input.Instalment.CompanyID, order.CompanyID);
    const lines = legacyCompanyInstalment
        ? input.Lines
        : input.Lines.map((l) => ({ ...l, CompanyID: order.CompanyID, CompanyName: order.CompanyName }));

    const kind = DeriveDocumentKind(order);
    const dueDate = DueDateFor(order);
    const revisions = DescribeRevisions(input.Revisions ?? [], !!input.Instalment);
    const terms = TermsLabel(order);

    const lineCompany = new Map(lines.map((l) => [l.ID, l.CompanyID]));

    // Companies in ID order, so a legacy per-company instalment keeps stable -A/-B suffixes across
    // renders; every other document has the order's company alone. An order with no
    // lines still produces one document — for the header company, showing nothing — because an
    // empty invoice is a visible problem and no invoice at all is not.
    const companyIDs = [...new Set(lines.map((l) => l.CompanyID))].sort();
    if (!companyIDs.length) companyIDs.push(order.CompanyID);

    const companyName = (id: string): string =>
        input.CompanyNames?.get(id) || lines.find((l) => l.CompanyID === id)?.CompanyName || order.CompanyName;

    const grossByCompany = companyIDs.map((id) => ({
        CompanyID: id,
        Gross: Money(lines.filter((l) => l.CompanyID === id).reduce((s, l) => s + Number(l.LineTotalGross ?? 0), 0)),
    }));

    // Charges and adjustments are attributed through their line allocations; payments that landed on
    // the order as a whole are spread pro rata. Both are computed ONCE here rather than per company,
    // so every document sees the same split of the same money.
    const notesByCompany = new Map<string, string[]>();
    const note = (companyID: string, text: string): void => {
        const bucket = notesByCompany.get(companyID) ?? [];
        bucket.push(text);
        notesByCompany.set(companyID, bucket);
    };

    const chargeSplit = charges.map((c) => {
        const { ByCompany, Unattributed } = AttributeByLine(c.Amount, c.Allocations, lineCompany, order.CompanyID);
        if (Unattributed !== 0 && companyIDs.length > 1) {
            note(order.CompanyID, `${c.Name} of ${Unattributed.toFixed(2)} was not allocated to any line and is billed by ${companyName(order.CompanyID)}.`);
        }
        return { Charge: c, ByCompany };
    });

    const adjustmentSplit = adjustments.map((a) => {
        const allocations = a.Allocations.length
            ? a.Allocations
            : a.OrderLineID
              ? [{ OrderLineID: a.OrderLineID, Amount: a.Amount }]
              : [];
        const { ByCompany } = AttributeByLine(a.Amount, allocations, lineCompany, order.CompanyID);
        return { Adjustment: a, ByCompany };
    });

    const paymentSplit = payments.map((p) => {
        const lineLevel = p.Allocations.filter((al) => al.OrderLineID);
        const orderLevel = Money(p.Amount - lineLevel.reduce((s, al) => s + Number(al.Amount), 0));
        const { ByCompany } = AttributeByLine(
            Money(p.Amount - orderLevel),
            lineLevel,
            lineCompany,
            order.CompanyID,
        );
        if (orderLevel !== 0) {
            for (const [id, share] of SpreadAcrossCompanies(orderLevel, grossByCompany)) {
                if (share === 0) continue;
                ByCompany.set(id, Money((ByCompany.get(id) ?? 0) + share));
            }
        }
        return { Payment: p, ByCompany };
    });

    const documents: InvoiceDocument[] = [];

    companyIDs.forEach((companyID, index) => {
        const myLines = lines.filter((l) => l.CompanyID === companyID);
        // On a free order, lines keep engine catalog UnitPrice with a 100% discount (DiscountPct = 1),
        // so ListSubtotal shows the catalog value, DiscountTotal offsets 100% of it, and Net/Due = $0.
        const isFreeOrder = !!order.IsFreeOrder;
        const listSubtotal = ListSubtotalOf(myLines);
        const discountTotal = isFreeOrder ? listSubtotal : DiscountTotalOf(myLines);
        const netTotal = isFreeOrder ? 0 : Money(myLines.reduce((s, l) => s + Number(l.LineTotalNet ?? 0), 0));

        // A zero FEE is noise and drops out. A zero TAX row is kept ONLY when this document has no
        // tax to show otherwise: "Sales tax 0.00" tells a customer their exemption was applied, or
        // that this seller has no nexus where the goods went, which is a different statement from a
        // bill that never mentions tax at all.
        //
        // It is dropped once a real tax row exists, because on a split order every jurisdiction's
        // charge appears on BOTH documents and only one of them carries the money — printing the
        // zeroes gives the customer four tax lines, two of them empty, that read as a mistake.
        const attributed = chargeSplit.map(({ Charge, ByCompany }) => ({
            Charge,
            Amount: Money(ByCompany.get(companyID) ?? 0),
        }));
        const hasRealTax = attributed.some((c) => c.Charge.Category === 'Tax' && c.Amount !== 0);
        // And at most ONE of them: an order taxed in three jurisdictions by the other company would
        // otherwise put three empty tax lines on this one.
        const zeroTaxPlaceholder = hasRealTax ? null : attributed.find((c) => c.Charge.Category === 'Tax' && c.Amount === 0);

        const myCharges = attributed
            .filter((entry) => entry.Amount !== 0 || entry === zeroTaxPlaceholder)
            .sort((a, b) => a.Charge.Sequence - b.Charge.Sequence);

        const chargeTotal = Money(myCharges.filter((c) => c.Charge.Category !== 'Tax').reduce((s, c) => s + c.Amount, 0));
        const taxFromCharges = Money(myCharges.filter((c) => c.Charge.Category === 'Tax').reduce((s, c) => s + c.Amount, 0));
        // The lines are the authority for tax — `LineTax` is what the ledger booked. Charge rows of
        // category Tax are how it is BROKEN OUT by jurisdiction; when the two disagree the lines win
        // and the difference prints as an unlabelled tax row rather than silently going missing.
        const taxTotal = Money(myLines.reduce((s, l) => s + Number(l.LineTax ?? 0), 0));

        const gross = Money(myLines.reduce((s, l) => s + Number(l.LineTotalGross ?? 0), 0));

        const myAdjustments = adjustmentSplit
            .map(({ Adjustment, ByCompany }) => ({ Adjustment, Amount: Money(ByCompany.get(companyID) ?? 0) }))
            .filter(({ Amount }) => Amount !== 0);

        const myPayments = paymentSplit
            .map(({ Payment, ByCompany }) => ({ Payment, Amount: Money(ByCompany.get(companyID) ?? 0) }))
            .filter(({ Amount }) => Amount !== 0);

        const amountPaid = Money(myPayments.reduce((s, p) => s + p.Amount, 0));

        // What this document demands. An explicit instalment for another company is not this
        // document's business; anything else is the whole of this company's share, less what approved amount
        // changes credited the order, which belongs to the order's own company.
        const orderCredits = UUIDsEqual(companyID, order.CompanyID) ? (input.Credits ?? []).filter((c) => Money(c.Amount) !== 0) : [];
        const instalment =
            input.Instalment && input.Instalment.CompanyID.toLowerCase() === companyID.toLowerCase()
                ? input.Instalment
                : {
                      ...ImplicitInstalment({
                          CompanyID: companyID,
                          Gross: gross,
                          AmountPaid: amountPaid,
                          DueDate: dueDate,
                          Payments: [
                              ...myPayments.map(({ Payment, Amount }) => ({ Label: `Payment ${Payment.PaymentNumber}`, Amount })),
                              ...orderCredits.map((c) => ({ Label: c.Label, Amount: Money(c.Amount) })),
                          ],
                      }),
                      AmountCredited: Money(orderCredits.reduce((s, c) => s + c.Amount, 0)),
                  };
        const credited = Money(instalment.AmountCredited ?? 0);
        const amountDue = Money(instalment.Amount - instalment.AmountPaid - credited);

        const ladderCharges = myCharges
            .filter((c) => c.Charge.Category !== 'Tax')
            .map((c) => ({ Label: c.Charge.Name, Note: null as string | null, Amount: c.Amount, IsTax: false }));

        const taxRows = myCharges
            .filter((c) => c.Charge.Category === 'Tax')
            .map((c) => ({
                Label: c.Charge.Name,
                Note: c.Charge.Rate != null ? `${(Number(c.Charge.Rate) * 100).toFixed(3).replace(/0+$/, '').replace(/\.$/, '')}%` : null,
                Amount: c.Amount,
                IsTax: true,
            }));

        const taxResidual = Money(taxTotal - taxFromCharges);
        if (taxResidual !== 0) {
            taxRows.push({ Label: 'Sales tax', Note: null, Amount: taxResidual, IsTax: true });
            if (taxFromCharges !== 0) {
                note(companyID, `Tax rows total ${taxFromCharges.toFixed(2)} but the lines carry ${taxTotal.toFixed(2)}; the difference is shown unattributed.`);
            }
        }

        const instalmentAllocations =
            instalment.InstallmentCount > 1 && (instalment.Allocations?.length ?? 0) > 0
                ? instalment.Allocations!
                : [];
        const isItemizedInstalment = kind !== 'Credit Memo' && instalmentAllocations.length > 0;

        let rows: InvoiceRow[];
        let ladder: LadderRow[];
        if (isItemizedInstalment) {
            const matched: Array<{ line: InvoiceLineFacts; alloc: InvoiceInstalmentAllocationFacts }> = [];
            for (const alloc of instalmentAllocations) {
                const line = myLines.find((l) => UUIDsEqual(l.ID, alloc.OrderLineID));
                if (!line) {
                    note(companyID, `Installment ${instalment.InstallmentNumber} allocates line ${alloc.OrderLineID}, which is not on this document.`);
                    continue;
                }
                matched.push({ line, alloc });
            }
            matched.sort((a, b) => a.line.LineNumber - b.line.LineNumber);
            rows = matched.map(({ line, alloc }) => {
                const amount = Money(alloc.Amount);
                return {
                    LineID: line.ID,
                    LineNumber: line.LineNumber,
                    ProductName: line.ProductName,
                    ProductSKU: line.ProductSKU,
                    Description: line.Description,
                    InvoiceText: alloc.InvoiceText?.trim() || line.InvoiceText?.trim() || null,
                    Quantity: 1,
                    UnitPrice: amount,
                    DiscountAmount: 0,
                    Amount: amount,
                    IncludedInParent: false,
                    ServicePeriodStart: line.ServicePeriodStart,
                    ServicePeriodEnd: line.ServicePeriodEnd,
                    ReversesOrderLineID: line.ReversesOrderLineID,
                    Children: [],
                };
            });
            const allocatedTotal = Money(rows.reduce((s, r) => s + r.Amount, 0));
            const instalmentAmount = Money(instalment.Amount);
            if (allocatedTotal !== instalmentAmount) {
                note(
                    companyID,
                    `Allocated lines total ${allocatedTotal.toFixed(2)} but installment ${instalment.InstallmentNumber} is ${instalmentAmount.toFixed(2)} — this document does not add up.`,
                );
            }
            ladder = [
                {
                    Label: `Installment ${instalment.InstallmentNumber} of ${instalment.InstallmentCount}`,
                    Note: instalment.DueDate ? `due ${instalment.DueDate}` : null,
                    Amount: instalmentAmount,
                    Kind: 'Total',
                },
                ...instalment.Payments.filter((p) => Money(p.Amount) !== 0).map((p) => ({
                    Label: p.Label,
                    Note: null as string | null,
                    Amount: -Money(p.Amount),
                    Kind: 'Payment' as const,
                })),
                {
                    Label: 'Amount due',
                    Note: null,
                    Amount: amountDue,
                    Kind: 'Due',
                },
            ];
        } else {
            ladder = BuildLadder({
                ListSubtotal: listSubtotal,
                Discounts: myAdjustments.map(({ Adjustment, Amount }) => {
                    const label = Adjustment.PromotionName ?? Adjustment.Reason ?? 'Discount';
                    return {
                        Label: label,
                        // The code is shown BESIDE the promotion's name, not repeated after it. Many
                        // promotions are named after their code, and "SPRING10 (SPRING10)" reads as a
                        // rendering fault rather than as the reference it is meant to be.
                        Note: Adjustment.PromotionCode && Adjustment.PromotionCode !== label ? Adjustment.PromotionCode : null,
                        Amount,
                    };
                }),
                DiscountTotal: discountTotal,
                Charges: [...ladderCharges, ...taxRows],
                Gross: gross,
                Payments: instalment.Payments,
                AmountDue: amountDue,
                DueLabel: kind === 'Credit Memo' ? 'Credit due you' : 'Amount due',
                Instalment: instalment,
            });

            // The one invariant worth stating on the document itself: the ladder must reach the total.
            const laddered = Money(
                listSubtotal -
                    discountTotal +
                    chargeTotal +
                    taxTotal,
            );
            if (laddered !== gross) {
                note(
                    companyID,
                    `Ladder reaches ${laddered.toFixed(2)} but the lines total ${gross.toFixed(2)} — this document does not add up.`,
                );
            }

            // On an unallocated multi-installment order each installment carries its own invoice
            // text, and the order form locks the lines' text for that reason, so a line's text is not
            // printed on an installment's document. Its rows read as the product, as they would with none.
            rows = BuildRows(instalment.InstallmentCount > 1 ? myLines.map((line) => ({ ...line, InvoiceText: null })) : myLines);
        }

        const documentDescription = isItemizedInstalment
            ? instalment.InvoiceText?.trim() || order.Description
            : order.Description;

        documents.push({
            Kind: kind,
            // A frozen number wins; otherwise derived from position, which for the implicit
            // instalment is exactly the number this document always had.
            DocumentNumber:
                instalment.DocumentNumber ??
                InstalmentDocumentNumber(order.OrderNumber, index, companyIDs.length, instalment.InstallmentNumber, instalment.InstallmentCount),
            OrderNumber: order.OrderNumber,
            OrderHeaderID: order.ID,
            OrderDate: String(order.OrderDate).slice(0, 10),
            DueDate: instalment.DueDate,
            DaysUntilDue: instalment.DueDate && amountDue > 0 ? DaysBetween(input.AsOf, instalment.DueDate) : null,
            Status: order.Status,
            PaymentStatusLabel: isFreeOrder ? 'Free' : PaymentStatusLabel(instalment.Amount, Money(instalment.AmountPaid + credited)),

            CompanyID: companyID,
            CompanyName: companyName(companyID),
            Issuer: input.Issuers?.get(companyID) ?? {
                CompanyID: companyID,
                Name: companyName(companyID),
                AddressLines: [],
                Email: null,
                Phone: null,
                Website: null,
                TaxID: null,
                CurrencyCode: null,
            },

            BillTo: input.BillTo,
            ShipTo: input.ShipTo,

            TermsLabel: terms,
            ExternalDocumentNumber: order.ExternalDocumentNumber,
            ReversesOrderNumber: order.ReversesOrderNumber,
            ReversalReason: order.ReversalReason,
            Description: documentDescription,
            Revisions: revisions,

            Rows: rows,
            Ladder: ladder,

            ListSubtotal: listSubtotal,
            DiscountTotal: discountTotal,
            NetTotal: netTotal,
            ChargeTotal: chargeTotal,
            TaxTotal: taxTotal,
            Gross: gross,
            AmountPaid: instalment.AmountPaid,
            AmountDue: amountDue,

            Payments: myPayments.map(({ Payment, Amount }) => ({
                PaymentNumber: Payment.PaymentNumber,
                PaymentDate: String(Payment.PaymentDate).slice(0, 10),
                TypeName: Payment.PaymentTypeName,
                Amount,
            })),

            Notes: notesByCompany.get(companyID) ?? [],
        });
    });

    // UUIDsEqual, not ===: SQL Server returns uppercase ids while callers routinely carry lower-cased
    // copies, and a case-sensitive match here drops every document and reports the order as having no
    // lines for the company — a wrong answer that looks like a data problem.
    return input.OnlyCompanyID ? documents.filter((d) => UUIDsEqual(d.CompanyID, input.OnlyCompanyID!)) : documents;
}

// ── The credit memo of an amount change (#684) ──────────────────────────────────────────────────

/** Where an amount change's credit memo was applied: an invoiced instalment, or the order billed as a whole. */
export interface CreditMemoApplicationFacts {
    /** The instalment's frozen invoice number; null when the memo credited the order itself. */
    DocumentNumber: string | null;
    Amount: number;
}

/** The credit memo an approved amount change issued, as its approval recorded it. */
export interface AmountChangeMemoFacts {
    DocumentNumber: string;
    /** `YYYY-MM-DD`: the day the change took effect, which is the day the memo is dated. */
    IssuedOn: string;
    Net: number;
    Tax: number;
    Gross: number;
    TermNumber: number;
    SubscriptionNumber: string | null;
    PreviousAmount: number;
    NewAmount: number;
    Applied: CreditMemoApplicationFacts[];
    /** The part the customer asked to have back, which finance refunds. */
    Refund: number;
    /** The part applied to nothing yet: the customer's credit on account. */
    OpenCredit: number;
    /** The line the term was bought on, as the order's own document prints it. */
    LineNumber: number;
    ProductName: string;
    ProductSKU: string | null;
}

/**
 * The customer's document for an amount change's credit memo, built on the order's own document so the issuer,
 * the parties and the order number are the ones the customer already holds.
 *
 * NOT AN ORDER RENDERED. The memo is the approved change itself (#662): no order or instalment carries it, so it
 * is built from what the approval recorded, never recomputed. One row for the term's line, negative; the ladder
 * runs from its net through its tax to its total, then what was applied to an invoice the customer holds; what
 * is left is the credit due to the customer, refunded when they asked for it and otherwise held on account.
 */
export function BuildAmountChangeCreditMemo(orderDocument: InvoiceDocument, memo: AmountChangeMemoFacts): InvoiceDocument {
    const net = Money(memo.Net);
    const tax = Money(memo.Tax);
    const gross = Money(memo.Gross);
    if (Money(net + tax) !== gross) {
        throw new Error(`Credit memo ${memo.DocumentNumber} records ${net.toFixed(2)} and ${tax.toFixed(2)} of tax, which is not its ${gross.toFixed(2)}.`);
    }
    const applied = memo.Applied.filter((a) => Money(a.Amount) !== 0);
    const appliedTotal = Money(applied.reduce((s, a) => s + a.Amount, 0));
    const due = Money(gross - appliedTotal);
    if (due !== Money(memo.Refund + memo.OpenCredit)) {
        throw new Error(
            `Credit memo ${memo.DocumentNumber} is for ${gross.toFixed(2)}, applies ${appliedTotal.toFixed(2)} and leaves ` +
                `${Money(memo.Refund + memo.OpenCredit).toFixed(2)}; those do not add up.`,
        );
    }
    // Negated amounts go through Money so a zero prints as 0, not -0.
    const credit = (n: number): number => Money(-n);
    const term = memo.SubscriptionNumber ? `term ${memo.TermNumber} of ${memo.SubscriptionNumber}` : `term ${memo.TermNumber}`;
    const description = [
        `Credit on order ${orderDocument.OrderNumber}: ${term} lowered from ${Money(memo.PreviousAmount).toFixed(2)} to ` +
            `${Money(memo.NewAmount).toFixed(2)}, from ${memo.IssuedOn}.`,
        memo.Refund > 0 ? `${Money(memo.Refund).toFixed(2)} of it is refunded to you.` : null,
    ]
        .filter(Boolean)
        .join(' ');

    const ladder = BuildLadder({
        ListSubtotal: credit(net),
        Discounts: [],
        DiscountTotal: 0,
        Charges: [{ Label: 'Tax', Note: null, Amount: credit(tax), IsTax: true }],
        Gross: credit(gross),
        // Applied credit walks the total back towards zero, the way a payment walks an invoice down.
        Payments: applied.map((a) => ({
            Label: a.DocumentNumber ? `Applied to invoice ${a.DocumentNumber}` : `Applied to order ${orderDocument.OrderNumber}`,
            Amount: credit(a.Amount),
        })),
        AmountDue: credit(due),
        DueLabel: 'Credit due you',
    });

    return {
        ...orderDocument,
        Kind: 'Credit Memo',
        DocumentNumber: memo.DocumentNumber,
        OrderDate: memo.IssuedOn,
        DueDate: null,
        DaysUntilDue: null,
        PaymentStatusLabel: 'Credit',
        ReversesOrderNumber: null,
        ReversalReason: null,
        Description: description,
        // The memo is its own document; the order's revisions are the order's.
        Revisions: [],
        Rows: [
            {
                LineID: `${memo.DocumentNumber}-1`,
                LineNumber: memo.LineNumber,
                ProductName: memo.ProductName,
                ProductSKU: memo.ProductSKU,
                Description: `Lower amount on ${term}`,
                Quantity: 1,
                UnitPrice: credit(net),
                DiscountAmount: 0,
                Amount: credit(net),
                IncludedInParent: false,
                ServicePeriodStart: null,
                ServicePeriodEnd: null,
                ReversesOrderLineID: null,
                Children: [],
            },
        ],
        Ladder: ladder,
        ListSubtotal: credit(net),
        DiscountTotal: 0,
        NetTotal: credit(net),
        ChargeTotal: 0,
        TaxTotal: credit(tax),
        Gross: credit(gross),
        AmountPaid: credit(appliedTotal),
        AmountDue: credit(due),
        Payments: [],
        Notes: [],
    };
}
