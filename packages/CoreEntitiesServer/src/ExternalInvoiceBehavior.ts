/**
 * @fileoverview Pure decisions for sending one billing unit to an external rail (Bill.com).
 *
 * A BILLING UNIT is what one rail invoice represents: `(order, order's company, instalment | none)`.
 * An order is invoiced by its own company through that company's rail, whatever company owns each
 * product (golive #311), so the money arrives at the order's company and the intercompany legs
 * move each product company's share. An order without a payment schedule is one unit and
 * becomes invoiceable at Confirmed; an order with a schedule has one unit per row and it becomes
 * invoiceable when `Orders.IssueInstalmentInvoice` has frozen the row's number (design §4.1, golive
 * #242). A product company's own row, left from a pre-golive-#311 per-company schedule, is its own unit on
 * that company's rail.
 *
 * Nothing here does I/O. `Orders.IssueExternalInvoice` reads the order, the document and the
 * existing external-invoice row, then asks these functions what to do — so the rules are testable
 * without a database and readable by the finance people who own them.
 *
 * WHY THE PAYLOAD TIES OR REFUSES. Bill.com computes the invoice total from its lines. If our lines
 * did not sum to the unit's amount, the customer would hold a document for a different figure than
 * our receivable — the failure `InvoiceBehavior` already names: an invoice that adds up perfectly
 * and undercharges the customer. So the tie is checked here, before any network call.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { LocalDay, Today } from '@mj-biz-apps/orders-entities';
import type { InvoiceDocument, InvoiceInstalmentAllocationFacts, InvoiceRow } from './InvoiceBehavior.js';
import { BILLCOM_TRANSIENT } from './BillComInvoiceRail.js';
import { FormatServicePeriod } from './InvoiceDisplay.js';

export type ExternalInvoiceStatus = 'Sending' | 'Sent' | 'Canceled' | 'Failed';

/** The key of a billing unit. `OrderHeaderPaymentScheduleID` is null for a schedule-less unit. */
export interface BillingUnitKey {
    OrderHeaderID: string;
    CompanyID: string;
    OrderHeaderPaymentScheduleID: string | null;
}

/**
 * The instalment-shaped facts of one unit. Structurally the same as PR #220's `InvoiceInstalmentFacts`
 * so that object can be passed straight in once it exists; for a schedule-less unit the caller builds
 * one from the document (`InstallmentCount: 1`, `DocumentNumber: null`).
 */
export interface ExternalInvoiceUnitFacts {
    CompanyID: string;
    /** 1-based within the order and company. */
    InstallmentNumber: number;
    /** One means "the whole order for this company". */
    InstallmentCount: number;
    DueDate: string | null;
    Amount: number;
    /** Frozen by `Orders.IssueInstalmentInvoice`; null for a schedule-less unit, whose number is the document's. */
    DocumentNumber: string | null;
    /** The schedule's invoice text for this instalment. When unallocated it is the whole text of the line; when itemized by allocations it is sent as the invoice-level memo. */
    InvoiceText?: string | null;
    /** Explicit order-line allocations for this instalment (golive #505, #510). When non-empty on a multi-instalment schedule, the rail receives one row per allocated order line in line-number order. */
    Allocations?: InvoiceInstalmentAllocationFacts[];
}

/**
 * The invoice date a rail is sent, as `YYYY-MM-DD`: the BUSINESS calendar day the unit was issued on.
 *
 * `issuedAt` is an instant (an instalment's `InvoicedAt`, or the order's `ConfirmedAt` for a whole-order
 * invoice), not a `date` column, so its UTC day is the wrong one for the whole business evening: a unit
 * issued at 9 PM Eastern would be sent dated tomorrow, a day after the billing entry the ledger books
 * for it. With no instant, or one that cannot be read, the date is today's business day.
 */
export function ExternalInvoiceDate(issuedAt: string | Date | null | undefined): string {
    if (issuedAt == null || issuedAt === '') return Today();
    return LocalDay(new Date(issuedAt)) || Today();
}

export interface ExternalInvoiceLine {
    Description: string;
    Quantity: number;
    UnitPrice: number;
}

export interface ExternalInvoicePayload {
    DocumentNumber: string;
    InvoiceDate: string;
    DueDate: string | null;
    Amount: number;
    Lines: ExternalInvoiceLine[];
    Memo: string | null;
}

export const money = (n: number): number => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

const TIE_TOLERANCE = 0.005;

/**
 * One document + one unit → the lines the rail sends.
 *
 * SCHEDULE-LESS: one line per printed row (a rollup parent prints its children's total, so the
 * children are skipped), then `Charges` and `Tax` as their own lines when non-zero. The row's
 * `Amount` is already net of discount, so `UnitPrice = Amount / Quantity`; when that does not
 * multiply back to the cent the row collapses to one unit at the row amount, with the quantity in
 * the description — the customer sees the right money either way.
 *
 * INSTALMENT (unallocated): one line, for the instalment amount, under the frozen number. The full
 * order value and the "2 of 4" ladder are on OUR document; the rail's invoice is the amount now due.
 * When the schedule row has invoice text, that text is the line.
 *
 * INSTALMENT (allocated to order lines, golive #510): one line per allocated order line, sorted by
 * `OrderLine.LineNumber` ascending, each at quantity 1 and the allocation's gross amount, tying to the
 * instalment amount. Row wording falls back from `allocation.InvoiceText` → `orderLine.InvoiceText` →
 * product name (with service period). When the instalment itself has `InvoiceText`, it is sent as the
 * invoice-level `Memo` in place of `doc.Description`.
 *
 * INVOICE TEXT. A row or an instalment that has invoice text sends that text as its line, exactly
 * as written, in place of everything described here.
 *
 * SERVICE PERIOD. Bill.com's invoice template has no field for it, so it rides in the line text in
 * the format our own document prints: a row's period after its name, and on an instalment line the
 * span of the order's rows (earliest start to latest end).
 */
export function BuildExternalInvoicePayload(
    doc: InvoiceDocument,
    unit: ExternalInvoiceUnitFacts,
    invoiceDate: string,
    /**
     * Money captured against THIS unit, from `PaidOnBillingUnit`. Pass it: `doc.AmountPaid` is what
     * the document prints, which for an instalment of a pre-golive-#311 per-company schedule is a pro-rata
     * share of the order's payments, not what was paid on the unit. Omitted only by tests that
     * construct a document directly.
     */
    paidOnUnit?: number,
): { OK: true; Payload: ExternalInvoicePayload } | { OK: false; Reason: string } {
    if (doc.Kind !== 'Invoice') {
        return { OK: false, Reason: `${doc.DocumentNumber} is a ${doc.Kind.toLowerCase()}, not an invoice, and cannot be sent to the rail.` };
    }
    const amount = money(unit.Amount);
    if (!(amount > 0)) {
        return { OK: false, Reason: `${doc.DocumentNumber} has nothing owed (${amount}); there is no invoice to send.` };
    }

    if (unit.InstallmentCount > 1) {
        if (!unit.DocumentNumber) {
            return {
                OK: false,
                Reason: `Installment ${unit.InstallmentNumber} of ${unit.InstallmentCount} on ${doc.OrderNumber} has no frozen document number; issue it (Orders.IssueInstalmentInvoice) before sending it to the rail.`,
            };
        }
        const allocations = unit.Allocations ?? [];
        if (allocations.length > 0) {
            const rowsByID = indexRowsByLineID(doc.Rows);
            const matched: Array<{ alloc: InvoiceInstalmentAllocationFacts; row: InvoiceRow }> = [];
            for (const alloc of allocations) {
                const row = rowsByID.get(String(alloc.OrderLineID).trim().toLowerCase());
                if (!row) {
                    return {
                        OK: false,
                        Reason: `${unit.DocumentNumber} allocates order line ${alloc.OrderLineID}, which is not on the document; refusing rather than sending an incomplete invoice.`,
                    };
                }
                const allocAmount = money(alloc.Amount);
                if (!(allocAmount > 0)) {
                    return {
                        OK: false,
                        Reason: `${unit.DocumentNumber} has an allocation of ${allocAmount.toFixed(2)} for line ${row.LineNumber}, which does not tie to a billable amount.`,
                    };
                }
                matched.push({ alloc, row });
            }
            matched.sort((a, b) => a.row.LineNumber - b.row.LineNumber || a.row.LineID.localeCompare(b.row.LineID));
            const lines: ExternalInvoiceLine[] = matched.map(({ alloc, row }) => ({
                Description: allocatedLineText(alloc, row),
                Quantity: 1,
                UnitPrice: money(alloc.Amount),
            }));
            const total = money(lines.reduce((s, l) => s + money(l.Quantity * l.UnitPrice), 0));
            if (Math.abs(total - amount) > TIE_TOLERANCE) {
                return {
                    OK: false,
                    Reason: `${unit.DocumentNumber} lines total ${total.toFixed(2)}, which does not tie to the unit amount ${amount.toFixed(2)}. Refusing rather than sending a customer an invoice for the wrong figure.`,
                };
            }
            return {
                OK: true,
                Payload: {
                    DocumentNumber: unit.DocumentNumber,
                    InvoiceDate: invoiceDate,
                    DueDate: unit.DueDate,
                    Amount: amount,
                    Lines: lines,
                    Memo: unit.InvoiceText?.trim() || doc.Description,
                },
            };
        }
        return {
            OK: true,
            Payload: {
                DocumentNumber: unit.DocumentNumber,
                InvoiceDate: invoiceDate,
                DueDate: unit.DueDate,
                Amount: amount,
                Lines: [
                    {
                        Description: instalmentLineText(unit, doc),
                        Quantity: 1,
                        UnitPrice: amount,
                    },
                ],
                Memo: doc.Description,
            },
        };
    }

    // An order billed as a whole is sent for its GROSS, so money already applied to it would be
    // billed twice — a checkout deposit, an early check. Bill.com has no "payment received" line we
    // can trust to net it, so this unit is refused and a person decides (design §5.1, review finding 6).
    const applied = money(paidOnUnit ?? doc.AmountPaid);
    if (applied > TIE_TOLERANCE) {
        return {
            OK: false,
            Reason: `${doc.DocumentNumber} already has ${applied.toFixed(2)} applied; sending the full ${amount.toFixed(2)} to the rail would bill the customer twice. Record the balance by hand or issue a schedule.`,
        };
    }
    const lines: ExternalInvoiceLine[] = [];
    for (const row of doc.Rows) lines.push(...rowLines(row));
    if (money(doc.ChargeTotal) !== 0) lines.push({ Description: 'Charges', Quantity: 1, UnitPrice: money(doc.ChargeTotal) });
    if (money(doc.TaxTotal) !== 0) lines.push({ Description: 'Tax', Quantity: 1, UnitPrice: money(doc.TaxTotal) });

    // ROUND EACH LINE, THEN SUM — the order every invoice system totals in, ours and the rail's.
    // Summing raw products instead drifts: `rowLines` derives a unit price from an already-rounded
    // line amount, so a fractional quantity leaves a sub-cent tail on every line. Three lines of
    // 2.5 × 13.33 summed raw give 99.98 against a unit amount of 99.99, and since both sides are
    // cent-quantised the 0.005 tolerance is exact equality — a correctly priced order was refused
    // and parked as Failed for good.
    const total = money(lines.reduce((s, l) => s + money(l.Quantity * l.UnitPrice), 0));
    if (Math.abs(total - amount) > TIE_TOLERANCE) {
        return {
            OK: false,
            Reason: `${doc.DocumentNumber} lines total ${total.toFixed(2)}, which does not tie to the unit amount ${amount.toFixed(2)}. Refusing rather than sending a customer an invoice for the wrong figure.`,
        };
    }
    return {
        OK: true,
        Payload: {
            DocumentNumber: unit.DocumentNumber ?? doc.DocumentNumber,
            InvoiceDate: invoiceDate,
            DueDate: unit.DueDate ?? doc.DueDate,
            Amount: amount,
            Lines: lines,
            Memo: doc.Description,
        },
    };
}

function rowLines(row: InvoiceRow): ExternalInvoiceLine[] {
    // A child whose amount is printed on its parent carries no money of its own.
    if (row.IncludedInParent) return [];
    const amount = money(row.Amount);
    if (amount === 0) return [];
    // Invoice text on the line is the whole text: nothing is added to it, not the product, the
    // description, the service period or the quantity a collapsed row would otherwise carry.
    const text = row.InvoiceText?.trim() || null;
    const name = row.Description ? `${row.ProductName} — ${row.Description}` : row.ProductName;
    const period = FormatServicePeriod(row.ServicePeriodStart, row.ServicePeriodEnd);
    const qty = Number(row.Quantity) || 1;
    const unit = money(amount / qty);
    if (qty > 0 && Math.abs(money(unit * qty) - amount) <= TIE_TOLERANCE) {
        return [{ Description: text ?? withPeriod(name, period), Quantity: qty, UnitPrice: unit }];
    }
    return [{ Description: text ?? withPeriod(`${name} (×${qty})`, period), Quantity: 1, UnitPrice: amount }];
}

function indexRowsByLineID(rows: InvoiceRow[]): Map<string, InvoiceRow> {
    const byID = new Map<string, InvoiceRow>();
    const visit = (row: InvoiceRow): void => {
        byID.set(row.LineID.trim().toLowerCase(), row);
        row.Children.forEach(visit);
    };
    rows.forEach(visit);
    return byID;
}

/**
 * The text of one itemized row on an allocated instalment invoice (golive #510):
 * allocation InvoiceText → order line InvoiceText → product name (with description/service period).
 */
function allocatedLineText(alloc: InvoiceInstalmentAllocationFacts, row: InvoiceRow): string {
    const text = alloc.InvoiceText?.trim() || row.InvoiceText?.trim() || null;
    if (text) return text;
    const name = row.Description ? `${row.ProductName} — ${row.Description}` : row.ProductName;
    const period = FormatServicePeriod(row.ServicePeriodStart, row.ServicePeriodEnd);
    return withPeriod(name, period);
}

/**
 * The text of an instalment's one line. When the schedule row has invoice text, that text is the
 * whole line: the user wrote what the customer should read, and nothing is added to it, not the
 * position, the order or the service period. Without it the line names the position and the order,
 * with the span of the order's rows. The row's Description is an internal note and is never sent.
 */
function instalmentLineText(unit: ExternalInvoiceUnitFacts, doc: InvoiceDocument): string {
    const text = unit.InvoiceText?.trim();
    if (text) return text;
    return withPeriod(`Installment ${unit.InstallmentNumber} of ${unit.InstallmentCount} — order ${doc.OrderNumber}`, orderSpan(doc.Rows));
}

function withPeriod(text: string, period: string | null): string {
    return period ? `${text} (${period})` : text;
}

/** Earliest start to latest end across every row, children included. ISO dates compare as strings. */
function orderSpan(rows: InvoiceRow[]): string | null {
    let start: string | null = null;
    let end: string | null = null;
    const visit = (r: InvoiceRow): void => {
        const s = r.ServicePeriodStart?.slice(0, 10) ?? null;
        const e = r.ServicePeriodEnd?.slice(0, 10) ?? null;
        if (s && (!start || s < start)) start = s;
        if (e && (!end || e > end)) end = e;
        r.Children.forEach(visit);
    };
    rows.forEach(visit);
    return FormatServicePeriod(start, end);
}

export type InvoiceableCode =
    | 'OK'
    | 'ALREADY_SENT'
    | 'IN_FLIGHT'
    | 'HAS_HISTORY'
    | 'NOT_CONFIRMED'
    | 'NAME_THE_INSTALMENT'
    | 'INSTALMENT_NOT_INVOICED';

export interface InvoiceableDecision {
    Verdict: 'Issue' | 'AlreadySent' | 'Refuse';
    Code: InvoiceableCode;
    Reason: string;
}

/**
 * May this unit be sent now? History first (a `Sent` row answers regardless of anything else), then
 * the order, then the schedule rules.
 */
export function DecideInvoiceable(i: {
    OrderStatus: string;
    HasSchedule: boolean;
    ScheduleRowStatus: string | null;
    ScheduleRowNamed: boolean;
    ExistingStatus: ExternalInvoiceStatus | null;
    /**
     * Whether any row for this unit holds a rail invoice reference — whether the rail has ever held
     * an invoice for it. A send refused before the rail created anything (no customer email, a number
     * too long) leaves a `Failed` row with no reference, and sending after that is not a re-issue.
     */
    UnitReachedRail: boolean;
    AllowReissue: boolean;
}): InvoiceableDecision {
    switch (i.ExistingStatus) {
        case 'Sent':
            return { Verdict: 'AlreadySent', Code: 'ALREADY_SENT', Reason: 'This unit already has a live invoice on the rail.' };
        case 'Sending':
            // A claim is kept when a send could not be confirmed (a timeout, a dropped socket), so this
            // state also means "the rail may or may not hold an invoice for this unit". Automatic retry
            // must never resolve that — it is how the customer gets two invoices — but a person who has
            // looked in Bill.com must be able to, and `AllowReissue` is how they say so.
            if (!i.AllowReissue) {
                return {
                    Verdict: 'Refuse',
                    Code: 'IN_FLIGHT',
                    Reason:
                        'A send for this unit is in flight, or was interrupted before the rail confirmed it. Check the rail: if the ' +
                        'invoice is there, record its reference against this unit; if it is not, send again with AllowReissue.',
                };
            }
            break;
        case 'Canceled':
            // AN INSTALMENT IS NEVER RE-ISSUED — Craig's ruling on golive #242, Jeremy agreeing. The
            // replacement comes from a new `Scheduled` row carrying the next instalment number.
            //
            // This used to add that the old number "cannot come back anyway" because the rail refuses a
            // duplicate. It does not: probed 2026-09-29, Bill.com accepts a number once the invoice
            // holding it is archived. So nothing technical stops a re-issue under the frozen number —
            // which is precisely why this refusal has to be here rather than left to the rail to make.
            if (i.ScheduleRowNamed) {
                return {
                    Verdict: 'Refuse',
                    Code: 'HAS_HISTORY',
                    Reason:
                        'This installment was cancelled on the rail and keeps its number as history. Installments are never re-issued: ' +
                        'cancel the installment itself to raise a credit memo and a replacement row, which bills under the next number.',
                };
            }
            if (!i.AllowReissue) {
                return {
                    Verdict: 'Refuse',
                    Code: 'HAS_HISTORY',
                    Reason: 'This unit was previously canceled on the rail. Re-issuing is a deliberate act: send again with AllowReissue.',
                };
            }
            break;
        case 'Failed':
            // NOTHING ON THE RAIL, NOTHING TO BILL TWICE. A Failed row without a reference is a send
            // refused before the rail created an invoice — by this module, or by the rail answering
            // no — so the next send is a first send and needs no AllowReissue. A timed-out send does
            // not land here: it keeps its `Sending` claim until a person resolves it. (Before
            // 2026-09-22 a timeout was written Failed; such a row could have an invoice on the rail.)
            if (!i.UnitReachedRail) break;
            if (!i.AllowReissue) {
                return {
                    Verdict: 'Refuse',
                    Code: 'HAS_HISTORY',
                    Reason: `This unit was previously ${i.ExistingStatus.toLowerCase()} on the rail. Re-issuing is a deliberate act: send again with AllowReissue.`,
                };
            }
            break;
        default:
            break;
    }
    if (i.OrderStatus !== 'Confirmed') {
        return { Verdict: 'Refuse', Code: 'NOT_CONFIRMED', Reason: `The order is ${i.OrderStatus}; only a Confirmed order has a receivable to invoice.` };
    }
    if (i.HasSchedule && !i.ScheduleRowNamed) {
        return {
            Verdict: 'Refuse',
            Code: 'NAME_THE_INSTALMENT',
            Reason: 'This order is billed in installments; issue the installment from the Billing worklist, which names the schedule row.',
        };
    }
    if (i.ScheduleRowNamed && i.ScheduleRowStatus !== 'Invoiced') {
        return {
            Verdict: 'Refuse',
            Code: 'INSTALMENT_NOT_INVOICED',
            Reason: `The installment is ${i.ScheduleRowStatus ?? 'unknown'}; it must be Invoiced (its number frozen) before it can be sent to the rail.`,
        };
    }
    return { Verdict: 'Issue', Code: 'OK', Reason: 'the unit is invoiceable and unsent' };
}

export type CancelCode = 'OK' | 'NOT_SENT' | 'HAS_PAYMENT' | 'PAYMENT_PENDING_ON_RAIL';

/**
 * May this rail invoice be withdrawn? Blocked, not warned, when money has been applied: a paid
 * invoice follows the refund path (O-US5), not this one (golive #147).
 */
export function DecideCancel(i: {
    Status: ExternalInvoiceStatus;
    PaidAmountOnUnit: number;
    /** The rail's view, when it could be read; null when it could not. */
    ExternalDueAmount: number | null;
    ExternalTotal: number | null;
}): { OK: boolean; Code: CancelCode; Reason: string } {
    if (i.Status !== 'Sent') {
        return { OK: false, Code: 'NOT_SENT', Reason: `Only a Sent invoice can be cancelled; this one is ${i.Status}.` };
    }
    if (money(i.PaidAmountOnUnit) > 0) {
        return {
            OK: false,
            Code: 'HAS_PAYMENT',
            Reason: `${money(i.PaidAmountOnUnit).toFixed(2)} has been applied against this unit. A paid or part-paid invoice is reversed through the refund path, not cancelled.`,
        };
    }
    if (i.ExternalDueAmount !== null && i.ExternalTotal !== null && money(i.ExternalDueAmount) < money(i.ExternalTotal)) {
        return {
            OK: false,
            Code: 'PAYMENT_PENDING_ON_RAIL',
            Reason: `The rail shows ${money(i.ExternalTotal - i.ExternalDueAmount).toFixed(2)} applied or scheduled against this invoice that has not been polled yet. Run the payment poll, then decide.`,
        };
    }
    return { OK: true, Code: 'OK', Reason: 'nothing has been paid against this invoice' };
}

/** Whether the sweep should try a failed send again. Same vocabulary as the rail's `Transient`. */
export function ClassifyIssueFailure(reason: string | null | undefined): 'Transient' | 'Permanent' {
    if (!reason) return 'Permanent';
    // A refusal this module wrote is a fact about the unit, whatever numbers it happens to contain.
    if (PERMANENT_REFUSAL.test(reason)) return 'Permanent';
    return BILLCOM_TRANSIENT.test(reason) ? 'Transient' : 'Permanent';
}

/** The reasons `BuildExternalInvoicePayload` and the rail emit for facts about the unit itself. */
const PERMANENT_REFUSAL = /does not tie|not on the document|already has .* applied|has nothing owed|not an invoice|no frozen document number|requires a customer email|no bill-to party/i;

export type AdoptCode = 'OK' | 'ARCHIVED' | 'WRONG_DOCUMENT' | 'TIE_FAILED';

/**
 * May this rail invoice be adopted onto the claimed unit? The three ways a typed reference goes wrong.
 *
 * A person resolving a send that never confirmed is reading a list of invoices on the rail and copying
 * an id. Every check here exists because the total alone cannot catch the mistake:
 *
 *   · ARCHIVED — and this is the one the total is BLIND to. A previously cancelled invoice for this
 *     very unit ties to the penny by construction, so a total check waves it through; adopting it
 *     marks the unit Sent against a document the customer does not hold, after which the sweep skips
 *     it, `CanSend` refuses it, and the order is never billed with nothing reporting why.
 *   · WRONG_DOCUMENT — the rail carries OUR document number on the invoice we send, so a reference
 *     belonging to somebody else's invoice identifies itself. Only applied when the rail reports a
 *     number; a rail that does not falls back to the total.
 *   · TIE_FAILED — the figure, which is the send path's own check arrived at from the other direction.
 */
export function DecideAdoption(i: {
    ExternalInvoiceRef: string;
    DocumentNumber: string | null;
    UnitAmount: number;
    RailArchived: boolean;
    RailInvoiceNumber: string | null;
    RailTotal: number;
    /**
     * What the provider row calls itself, so the refusal a person reads names the system they are
     * looking at. Taken as an argument rather than patched into the message afterwards: the caller
     * used to do that with a case-sensitive `String.replace`, which silently missed the one message
     * that opened with a capital and left it saying "The rail" — the generic word this package exists
     * to keep off the screen.
     */
    RailName?: string;
}): { OK: boolean; Code: AdoptCode; Reason: string } {
    const ref = i.ExternalInvoiceRef;
    const doc = (i.DocumentNumber ?? '').trim();
    const rail = (i.RailName ?? '').trim() || 'the invoicing rail';

    if (i.RailArchived) {
        return {
            OK: false,
            Code: 'ARCHIVED',
            Reason:
                `${ref} is archived on ${rail} — the customer does not hold it. Adopting it would mark ${doc || 'this unit'} sent ` +
                `against a withdrawn document, and the unit would never be billed. If ${rail} holds nothing live for this unit, re-issue it instead.`,
        };
    }

    const railNumber = (i.RailInvoiceNumber ?? '').trim();
    if (railNumber && doc && railNumber.toUpperCase() !== doc.toUpperCase()) {
        return {
            OK: false,
            Code: 'WRONG_DOCUMENT',
            Reason:
                `${ref} is numbered ${railNumber} on ${rail}, not ${doc}. That is a different document — adopting it would point this ` +
                `receivable at somebody else's invoice, and the payment against it would be captured onto this order.`,
        };
    }

    const total = money(i.RailTotal);
    const amount = money(i.UnitAmount);
    if (Math.abs(total - amount) > TIE_TOLERANCE) {
        return {
            OK: false,
            Code: 'TIE_FAILED',
            Reason:
                `${rail} totals ${ref} at ${total.toFixed(2)} but ${doc || 'this unit'} is ${amount.toFixed(2)}. ` +
                `Refusing rather than tying this receivable to a customer document for a different figure.`,
        };
    }
    return { OK: true, Code: 'OK', Reason: `${ref} is live on ${rail}, numbered ${railNumber || doc}, and ties at ${total.toFixed(2)}.` };
}
