/**
 * Subscription behaviour — the rules engine over `SubscriptionType` (plan D45).
 *
 * PATTERN — deliberately DIFFERENT from RevenueRecognitionDriver (D43):
 *
 *   RevRec is BEHAVIOUR-first. The type row names a driver, and the driver computes everything,
 *   because "how is revenue earned over time" is genuinely an algorithm.
 *
 *   Subscriptions are DATA-first. Anchor dates, cadences, concurrency, grace windows are
 *   CONFIGURATION. So the `SubscriptionType` COLUMNS are the rules, this base class reads them and
 *   implements the standard flows, and `SubscriptionType.DriverClass` is NULLABLE. Supply a driver
 *   only when a customer needs something the columns cannot express — and it SUBCLASSES this class,
 *   inheriting every rule it does not override:
 *
 *       @RegisterClass(SubscriptionBehavior, 'AcmeCalendarYear')
 *       export class AcmeCalendarYear extends SubscriptionBehavior {
 *           protected override ComputeProration(...) { ... }   // everything else inherited
 *       }
 *
 * A driver-only model would have forced a class per permutation of anchor × cadence × concurrency.
 *
 * This class is PURE: it computes dates, amounts, and decisions. It never touches the database and
 * never opens a transaction — `OrderEntityServer` persists the results inside the booking
 * transaction, which keeps transaction management in one place (same discipline as the rev-rec
 * drivers).
 *
 * CONNECTS TO:
 *   TABLE:  __mj_BizAppsOrders.SubscriptionType
 *   CALLER: OrderEntityServer (term creation at confirm)
 */
import { MJGlobal, RegisterClass } from '@memberjunction/global';
import {
    CadenceMonths,
    DefaultTermEnd,
    DefaultTermStart,
    KeptStatedEnd,
    MonthsCovered,
    NextAnchorAfter,
    StatedMonths,
} from '@mj-biz-apps/orders-entities';

// The date arithmetic for a stated period lives in the shared package, so the order screen reads
// the same months confirm does (golive #338). Re-exported for callers that import it from here.
export { MonthsCovered, WholeMonthsBetween } from '@mj-biz-apps/orders-entities';

/** The rules row, as plain data. */
export interface SubscriptionTypeRules {
    ID: string;
    Code: string;
    DriverClass?: string | null;
    SubscriberScope: 'Organization' | 'Person' | 'Either';
    /**
     * WHO derives the benefit — a different question from who HOLDS it, which `SubscriberScope`
     * answers.
     *
     * `Holder` is NOT redundant with `Individual`, though it looks it: it means the benefit follows
     * whoever holds the subscription, which is what a `SubscriberScope='Either'` type needs. Forcing
     * those to `Individual` makes them demand a named person and breaks org purchases outright.
     */
    BenefitModel: 'Holder' | 'Individual' | 'Organization';
    StartMode: 'Immediate' | 'Deferred' | 'CalendarAnchored';
    DeferredStartDays?: number | null;
    AnchorMonth?: number | null;
    AnchorDay?: number | null;
    PartialPeriodMode?: 'Prorate' | 'ChargeFull' | 'ExtendToNextAnchor' | null;
    DefaultTermMonths?: number | null;
    BillingCadence: 'Monthly' | 'Quarterly' | 'Annual' | 'Custom';
    RecognitionCadence: 'Monthly' | 'Quarterly' | 'Annual' | 'MatchBilling';
    CustomCycleDays?: number | null;
    TrialDays: number;
    ConcurrencyMode: 'AllowMultiple' | 'ExtendExisting' | 'RejectDuplicate';
    ReactivationMode: 'ReactivateExisting' | 'AlwaysCreateNew' | 'ReactivateWithinWindow';
    ReactivationWindowDays?: number | null;
    AutoRenewDefault: boolean;
    RenewalLeadDays: number;
    CancellationMode: 'Immediate' | 'EndOfTerm' | 'EndOfBillingPeriod';
    /**
     * `FullRefund` is not a value a subscription type stores. It is reached only when the person
     * cancelling chose it for one cancellation (`RulesForRefund`): the whole term comes back whatever
     * was used and whatever the window.
     */
    CancellationRefundMode: 'NoRefund' | 'ProrateUnused' | 'FullRefundWithinWindow' | 'FullRefund';
    CancellationWindowDays?: number | null;
    GracePeriodDays: number;
}

/** An existing subscription this purchase might attach to. */
export interface ExistingSubscription {
    ID: string;
    Status: string;
    /** Who holds it — an explicit renewal adopts these rather than re-resolving from the line. */
    HolderOrganizationID?: string | null;
    BeneficiaryPersonID?: string | null;
    /** End of the latest term, if any. */
    LatestTermEnd?: Date | null;
    /**
     * For a canceled subscription, the last day its paid coverage actually ran to: a cancelled term's
     * cancellation date rather than the end it was sold with, and nothing for a term cancelled before it
     * started (golive #384). Null when no term covered a day. Absent means `LatestTermEnd`.
     */
    CoverageEnd?: Date | null;
    LatestTermNumber?: number | null;
    /** The gateway's id when a payment gateway bills it (E2b): another order must not change it unseen. */
    ProviderSubscriptionID?: string | null;
    /** Member-facing number, for messages. */
    SubscriptionNumber?: string | null;
}

/** One term a purchase buys. */
export interface PlannedTerm {
    StartDate: Date;
    EndDate: Date;
    TermNumber: number;
    IsProrated: boolean;
    ProrationFactor: number | null;
    /** What this term costs: line amount × proration for a single term, its `Share` of the amount otherwise. */
    Amount: number;
    /**
     * This term's fraction of the line amount, by its length in months. 1 for a purchase that buys
     * one term. The shares of a purchase add up to 1, so the caller can split the line's settled net
     * across its terms the same way.
     */
    Share: number;
}

/** What the caller must do with this purchase. */
export interface SubscriptionDecision {
    Action: 'CreateNew' | 'ExtendExisting' | 'Reactivate' | 'Reject';
    SubscriptionID?: string;
    /** The first term to create; absent only when Action = 'Reject'. Always `Terms[0]`. */
    Term?: PlannedTerm;
    /**
     * Every term this purchase buys, in order (golive #338). One, unless the line states an end past
     * the first term: then one term per type term length (a year on an annual type) up to the stated
     * end, the last one partial when the length does not divide evenly. Absent only when
     * Action = 'Reject'.
     */
    Terms?: PlannedTerm[];
    /**
     * True when the line stated an end and the coverage ends on a DIFFERENT date. That happens only
     * when existing coverage displaced the start (see `StartOverrideIgnored`): the stated length is
     * kept and measured from the continuation date, so the end moves with the start.
     */
    EndOverrideIgnored?: boolean;
    /**
     * Set when the coverage follows a stated end and its length differs from what the type's rules
     * compute (golive #338): the length in months, and the type's term length. A length other than
     * the type's is sold under an exception, so confirm raises it for finance review.
     */
    StatedLength?: { Months: number; TypeMonths: number };
    /** Populated when Action = 'Reject'. */
    RejectReason?: string;
    /**
     * True when a `RequestedStartDate` was supplied and the term begins on a DIFFERENT date,
     * because an extension continues existing coverage and must start the day after it ends.
     *
     * A stated start that matches the continuation date is not reported: the rule and the request
     * agree, so there is nothing to tell anyone.
     *
     * Reported rather than rejected: a renewal line carrying a stated start is a legitimate order
     * — often the same date the original term started — and refusing it would block the renewal
     * over a field the customer never sees. The caller surfaces this so the discrepancy is
     * visible instead of the date silently disappearing.
     */
    StartOverrideIgnored?: boolean;
}

/** The term being canceled, as plain data. */
export interface CancellableTerm {
    StartDate: Date;
    EndDate: Date;
    /** What was charged for this term — the ceiling on any refund. */
    Amount: number;
    TermNumber: number;
}

/**
 * When the person cancelling wants coverage to end, overriding the type's `CancellationMode` for
 * this one cancellation. Absent, the type decides.
 */
export type CancellationTiming = 'Immediate' | 'EndOfTerm';

export const CANCELLATION_TIMINGS: readonly CancellationTiming[] = ['Immediate', 'EndOfTerm'];

/**
 * What the person cancelling chose to give back, overriding the type's `CancellationRefundMode` for
 * this one cancellation. `Full` reverses the whole of the term being cut short; `ProrateUnused`
 * reverses the part after coverage ends. Either way a later term is reversed in full. Absent, the
 * type decides.
 */
export type CancellationRefund = 'Full' | 'ProrateUnused';

export const CANCELLATION_REFUNDS: readonly CancellationRefund[] = ['Full', 'ProrateUnused'];

/**
 * What a cancellation preview says about deferred revenue, beside what it says about money (golive
 * #474). "Nothing is reversed" read as a statement about refunds only; the person cancelling also
 * needs to know whether the revenue still to recognize stays scheduled.
 */
const KEPT_REVENUE =
    "the term's amount stays on the order, and its deferred revenue is still recognized on its schedule.";
const REVERSED_REVENUE =
    'The reversal credits that amount to the order and takes back the matching deferred revenue not yet recognized.';

export interface CancellationContext {
    Rules: SubscriptionTypeRules;
    /** When the customer asked to cancel. */
    RequestDate: Date;
    /** The term whose window covers the request (or the latest one). */
    Term: CancellableTerm;
    /**
     * What has been invoiced for that term, when the caller read it. Only a `NoRefund` type reads it
     * (golive #384): such a term not invoiced yet has no money to keep, so its unused part is reversed.
     * Absent means invoiced, the rule before it was read.
     */
    Billing?: LaterTermBilling;
}

/**
 * How much of a term has been invoiced (#560). An order with no payment schedule is invoiced in full
 * once its invoice went out on the company's rail or anything was paid on it, and at confirm when the
 * company has no rail (golive #384); a scheduled one invoices instalment by instalment.
 *   Invoiced      every live instalment has gone out, or the unscheduled order was sent or paid
 *   NotInvoiced   no instalment has gone out
 *   PartInvoiced  some have and some are still to come
 */
export type LaterTermBilling = 'Invoiced' | 'NotInvoiced' | 'PartInvoiced';

/** A term that starts after the cancelled term's coverage ends (#406). */
export interface LaterTermCancellationContext {
    Rules: SubscriptionTypeRules;
    Term: CancellableTerm;
    /** The cancelled term's `EffectiveDate` — when the subscription's coverage ends. */
    CoverageEndsDate: Date;
    /** What has been invoiced for the term so far. */
    Billing: LaterTermBilling;
}

/**
 * What cancelling actually does. Like {@link SubscriptionDecision} this is COMPUTED ONLY — the
 * caller performs the reversal, updates the rows, and logs the event.
 */
export interface CancellationDecision {
    /** When coverage ends for revenue purposes. Never before the request, never after the term. */
    EffectiveDate: Date;
    /** When ACCESS ends. Equals EffectiveDate plus GracePeriodDays — grace extends access, not revenue. */
    AccessThroughDate: Date;
    /** What to give back. 0 under NoRefund, and never more than the term charged. */
    RefundAmount: number;
    /**
     * Fraction of the term to reverse — the reversal order line's quantity is the NEGATIVE of this
     * (plan D16). Derived from RefundAmount so the reversed revenue and the refunded cash always
     * agree; a term cancelled with no refund reverses nothing.
     */
    ReversalFraction: number;
    /**
     * The exact amount the reversal credits, when it must be a figure and not a rounded fraction of the line
     * (a refund the payment gateway made: the reversal must equal it to the cent). Absent: quantity × price.
     */
    ReversalAmount?: number;
    /**
     * With `ReversalAmount`, for a gateway renewal's refund: what its charge took and what is already credited back, so
     * the reversal's quantity is sized by the shared rule (`CreditReversalQuantity`) from the money still owed back.
     */
    ReversalBasis?: { Paid: number; Credited: number };
    /**
     * `Canceled` when coverage is cut short, `Completed` when the customer simply declines renewal
     * and rides the term out — the difference matters for "why did this lapse" reporting.
     */
    TermStatus: 'Canceled' | 'Completed';
    /** Which rules produced this, in a sentence. Surfaced to the user, so it names the policy. */
    Explanation: string;
    /**
     * The coverage half of `Explanation` alone (when coverage ends and the term's status), without the type's refund
     * rule. A caller that replaces the money with a figure the type did not decide (a payment gateway's refund, D20)
     * explains it from this, so the message never states the type's figure and the replacing one side by side.
     * Absent (a host's own behavior): the caller keeps `Explanation`.
     */
    Coverage?: string;
}

/**
 * Coverage a holder already has for ANOTHER band of the same subscription family, overlapping the
 * term a line is about to create (golive #276).
 *
 * The dedupe lookup matches on `ProductID`, so a different band of one offering is invisible to
 * `ConcurrencyMode`. `Product.SubscriptionFamilyID` names the bands that belong together, and this
 * is what the caller found for them.
 */
export interface CoverageOverlap {
    /** Null when the overlap is with another line of the same order, which has no row yet. */
    SubscriptionID: string | null;
    SubscriptionNumber: string | null;
    ProductName: string;
    /** The overlapping part of that subscription's coverage, as calendar days. */
    CoverageStart: Date;
    CoverageEnd: Date;
    /** The last day that subscription covers, including terms past the new one: a start after it clears the overlap. */
    CoveredThrough: Date;
    /** The `ConcurrencyMode` and code of the other band's subscription type. */
    ConcurrencyMode: SubscriptionTypeRules['ConcurrencyMode'];
    SubscriptionTypeCode: string;
    /** The other band's type's `CancellationMode` and `GracePeriodDays`: when cancelling it would end its coverage. */
    CancellationMode: SubscriptionTypeRules['CancellationMode'];
    GracePeriodDays: number;
    /** True when that subscription can still be cancelled: it exists and is not already Canceled. */
    Cancelable: boolean;
}

export interface CoverageOverlapContext {
    /** The rules of the line being confirmed. */
    Rules: SubscriptionTypeRules;
    /** The family's name, for the message. */
    Family: string;
    /** The line's product, for the message. */
    ProductName: string;
    Overlaps: CoverageOverlap[];
    /** `OrderLine.AcknowledgesCoverageOverlap`. */
    Acknowledged: boolean;
}

/**
 * What confirm does with a line whose term overlaps coverage in its family. The mode is the
 * stricter of the line's type and each overlapping band's type (RejectDuplicate, then
 * ExtendExisting, then AllowMultiple), so the answer does not depend on which band is ordered.
 *
 *   None          nothing overlaps
 *   Allowed       `AllowMultiple` — concurrent coverage is the types' intent
 *   Refused       `RejectDuplicate` — refused whether or not the line acknowledges it
 *   NeedsAck      `ExtendExisting` and the line does not acknowledge it — refused
 *   Acknowledged  `ExtendExisting` and the line acknowledges it — proceeds
 */
export interface CoverageOverlapDecision {
    Outcome: 'None' | 'Allowed' | 'Refused' | 'NeedsAck' | 'Acknowledged';
    /** Null only for `None`. Surfaced to the user, so it names the coverage and the way out. */
    Message: string | null;
}

/**
 * The two roles a subscription has, which `SubscriberScope` alone could not express.
 *
 * A trade-association company membership has an organization and no person — every employee
 * benefits by virtue of the company holding it. An individual membership has a person. A corporate
 * seat has both: the org holds and pays, the person benefits.
 */
export interface SubscriberIdentity {
    OrganizationID?: string | null;
    PersonID?: string | null;
    /**
     * True when the organization was filled in from the person's affiliation rather than stated on
     * the line or the order. A stated organization is a holder; an inferred one may be only the
     * buyer's employer.
     */
    OrganizationInferred?: boolean;
}

/** How a stored subscription is matched on each side: a value, `null` for empty, or `'Any'`. */
export interface SubscriberMatch {
    OrganizationID: string | null;
    PersonID: string | null | 'Any';
    /** Also match a stored subscription with no person, when `PersonID` names one. */
    OrNoPerson?: boolean;
}

export interface SubscriptionPurchaseContext {
    Rules: SubscriptionTypeRules;
    /** Order date — when the purchase happened. */
    PurchaseDate: Date;
    /** The line's net amount before proration. */
    Amount: number;
    /** The active/most-recent subscription for (product, subscriber), if one exists. */
    Existing?: ExistingSubscription | null;
    /**
     * WHO this purchase is for, already resolved from the line's ship-to falling back to the
     * order header. Both sides may be present: a corporate seat is held by the org and benefits a
     * named person.
     */
    Subscriber: SubscriberIdentity;
    /**
     * True when this purchase is a RENEWAL of `Existing` rather than a fresh buy (D55).
     *
     * Renewals bypass `ConcurrencyMode` deliberately. That rule answers "may this subscriber hold a
     * SECOND concurrent subscription?" — and a renewal is not a second one, it is the same one
     * continuing. Without this, a `RejectDuplicate` type would refuse to renew itself: the engine
     * would find an active subscription, apply the concurrency rule, and reject its own renewal
     * order every cycle.
     */
    IsRenewal?: boolean;
    /**
     * A term start stated on the order line, which WINS over `StartMode` (D-TERMSTART).
     *
     * `PurchaseDate` answers "when was this sold" and must stay the order date — the booking
     * journal entry is dated from it. This answers the separate question "when does coverage
     * begin", which an agreement settles independently: an order booked 8/27 can sell a
     * membership running 8/1, 9/1 or 1/1. Deriving both from `OrderDate` conflated the two and
     * left the term start unsettable, so a mid-month sale of a term that everyone agreed starts
     * the 1st recognized revenue from the wrong month.
     *
     * Absent (the common case) the start is derived from `PurchaseDate` through the type's rules,
     * exactly as before. Present, it is taken AS GIVEN — including for `Deferred`, whose
     * `DeferredStartDays` answers "how long after the sale does coverage begin" and has nothing
     * left to say once someone names the date. `CalendarAnchored` also honors it; the anchor still
     * governs the END, so a stated start inside a partial period is prorated the same way any
     * other mid-cycle join is.
     *
     * An EXTENSION ignores it — see `Decide`.
     */
    RequestedStartDate?: Date | null;
    /**
     * The last day of coverage stated on the order line (golive #338). Absent, the type's rules
     * decide the end, exactly as before.
     *
     * Present, the coverage runs to it: a length shorter than the type's term is one short term, and
     * a longer one is one term per type term length with a final partial term, so renewals, price
     * increases and recognition keep the type's rhythm. Proration does not apply: the stated dates
     * are what was sold, and the price is the line's.
     *
     * When existing coverage displaces the start, the stated LENGTH is kept and measured from the
     * continuation date, and `EndOverrideIgnored` reports the moved end.
     */
    RequestedEndDate?: Date | null;
    /**
     * What the line says to do when the subscriber already holds this product
     * (`OrderLine.SubscriptionAction`, golive #299). Absent or null, `ConcurrencyMode` decides.
     *
     * `CreateNew` starts a separate subscription on the line's own dates: a second seat, a second
     * site, a separate program. A `RejectDuplicate` type still refuses it — the line cannot
     * override a type that forbids two. `ExtendExisting` adds a term to the existing subscription
     * even under `AllowMultiple`. Neither applies to a renewal, which always continues the
     * subscription it names.
     */
    RequestedAction?: 'ExtendExisting' | 'CreateNew' | null;
    /**
     * A renewal the payment gateway already charged for (E4, `SanctionGatewayRenewal`). It always
     * continues the subscription it names: an active one is extended, a lapsed or cancelled one is
     * reactivated (never a second subscription, Andrew's rule), and either way the new term starts the
     * day after the last one ended, because that is the period the gateway was paid for.
     */
    GatewayRenewal?: boolean;
}

function money(v: number): number {
    return Math.round((v + Number.EPSILON) * 100) / 100;
}

/**
 * The last day of coverage a decision buys: the end of its last term. Null for a rejection.
 *
 * Use this, not `Term.EndDate`, wherever the question is "how long is this line covered": a line that
 * states an end past the first term buys several terms (golive #338).
 */
export function CoverageEndOf(decision: SubscriptionDecision): Date | null {
    const terms = decision.Terms ?? (decision.Term ? [decision.Term] : []);
    return terms.length ? terms[terms.length - 1].EndDate : null;
}

/** A term as {@link CoverageEndOfTerms} reads it; dates as the database hands them over. */
export interface CoverageTermRow {
    StartDate: Date | string;
    EndDate: Date | string;
    Status: string;
    CancellationEffectiveDate?: Date | string | null;
}

/**
 * The last day a canceled subscription's terms actually covered, or null when none covered a day
 * (golive #384).
 *
 * A term cut short by a cancellation covers through its `CancellationEffectiveDate`, not the end it was
 * sold with; one cancelled on or before its start covers nothing (a cancel before a term begins is
 * stamped effective on its first day). Every other term covers to its `EndDate`.
 */
export function CoverageEndOfTerms(terms: CoverageTermRow[]): Date | null {
    let last: Date | null = null;
    for (const t of terms) {
        const start = utcDay(new Date(t.StartDate));
        let end = utcDay(new Date(t.EndDate));
        if (t.Status === 'Canceled') {
            if (!t.CancellationEffectiveDate) continue;
            const cut = utcDay(new Date(t.CancellationEffectiveDate));
            if (cut.getTime() <= start.getTime()) continue;
            if (cut.getTime() < end.getTime()) end = cut;
        }
        if (!last || end.getTime() > last.getTime()) last = end;
    }
    return last;
}

/**
 * Snap to UTC midnight — the ONLY safe basis for this arithmetic.
 *
 * Every date here is a calendar date, not an instant: `SubscriptionTerm.StartDate`/`EndDate` are
 * SQL `DATE` columns, and a term "starts July 1" regardless of who is looking. But `OrderDate`
 * round-trips through the database as UTC midnight while `new Date(y, m, d)` builds LOCAL midnight,
 * so mixing the two puts them hours apart. West of Greenwich that is enough to make a term END
 * BEFORE IT STARTS — a purchase on the anchor date resolves its "next anchor" to the SAME day it was
 * bought, and `EndDate = anchor − 1 day` lands before the start, violating CK_SubscriptionTerm_Dates.
 *
 * So: normalize at the boundary, and do all shifting in UTC.
 */
function utcDay(d: Date): Date {
    return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
}

function addMonths(d: Date, n: number): Date {
    const day = d.getUTCDate();
    const shifted = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + n, day));
    // Clamp: Jan 31 + 1 month is Feb 28/29, not Mar 2/3.
    if (shifted.getUTCDate() < day) shifted.setUTCDate(0);
    return shifted;
}

function addDays(d: Date, n: number): Date {
    return new Date(d.getTime() + n * 86400000);
}

function daysBetween(a: Date, b: Date): number {
    return Math.round((b.getTime() - a.getTime()) / 86400000);
}

/**
 * The months a line's price covers, when that line bought earlier terms as well as the one starting
 * on `termStart`; null when it bought only that term or states no period (golive #338).
 *
 * A line stating 24 months on a 12-month type buys two terms, and its price covers both. A line
 * whose period starts on the term's own start bought that term alone, whatever its length, so its
 * price is one term's: that keeps a short first term, or a custom-cadence term a few days longer than
 * its whole months, from reading as several.
 */
export function MultiTermLineMonths(
    lineStart: Date | null | undefined,
    lineEnd: Date | null | undefined,
    termStart: Date,
): number | null {
    if (!lineStart || !lineEnd) return null;
    if (utcDay(lineStart).getTime() >= utcDay(termStart).getTime()) return null;
    return MonthsCovered(lineStart, lineEnd);
}

/**
 * The behaviour object for a subscription type: the base class when the type names no driver, or
 * the registered subclass when it does. Throws when the named driver is not registered.
 */
export function SubscriptionBehaviorFor(rules: SubscriptionTypeRules): SubscriptionBehavior {
    if (!rules.DriverClass) return new SubscriptionBehavior();
    const driver = MJGlobal.Instance.ClassFactory.CreateInstance<SubscriptionBehavior>(SubscriptionBehavior, rules.DriverClass);
    if (!driver) {
        throw new Error(
            `Subscription type '${rules.Code}' names driver '${rules.DriverClass}', which is not ` +
                `registered. Register a SubscriptionBehavior subclass under that key.`,
        );
    }
    return driver;
}

/** Calendar date for user-facing explanations. */
function isoDay(d: Date): string {
    return d.toISOString().slice(0, 10);
}

/** Strictest first: a refusal outranks an acknowledgment, which outranks allowing it. */
const CONCURRENCY_STRICTNESS: Record<SubscriptionTypeRules['ConcurrencyMode'], number> = {
    AllowMultiple: 0,
    ExtendExisting: 1,
    RejectDuplicate: 2,
};

/** The strictest of several types' modes. On a tie the first (the line's own type) names it. */
function strictestMode(
    modes: Array<{ Mode: SubscriptionTypeRules['ConcurrencyMode']; Code: string }>,
): { Mode: SubscriptionTypeRules['ConcurrencyMode']; Code: string } {
    return modes.reduce((best, m) => (CONCURRENCY_STRICTNESS[m.Mode] > CONCURRENCY_STRICTNESS[best.Mode] ? m : best));
}

function describeOverlap(o: CoverageOverlap): string {
    const who = o.SubscriptionNumber ?? 'another line of this order';
    return `${who} (${o.ProductName}, ${isoDay(o.CoverageStart)} to ${isoDay(o.CoverageEnd)})`;
}

/**
 * The cancel-first way out, or null when cancelling would not let the line confirm.
 *
 * Only an `Immediate` type ends coverage on the cancellation date; `EndOfTerm` and
 * `EndOfBillingPeriod` keep it running, and that coverage still counts. Grace extends access past
 * the cancellation, and access is what the overlap check reads, so the new band starts after it.
 * Every overlapping band must qualify: one that keeps running still blocks the line.
 */
function cancelFirstHint(overlaps: CoverageOverlap[]): string | null {
    if (!overlaps.every((o) => o.Cancelable && o.CancellationMode === 'Immediate')) return null;
    const numbers = overlaps.map((o) => o.SubscriptionNumber ?? o.SubscriptionID).join(', ');
    const grace = Math.max(0, ...overlaps.map((o) => o.GracePeriodDays ?? 0));
    const when =
        grace > 0
            ? `${grace + 1} days after the cancellation date, once its ${grace}-day grace period ends`
            : 'the day after the cancellation date';
    return `cancel ${numbers} first and start it ${when}`;
}

@RegisterClass(SubscriptionBehavior, 'Default')
export class SubscriptionBehavior {
    /**
     * The one entry point: given the rules and what already exists, decide what to do and compute
     * the term. Override individual `protected` members below to customize a single aspect.
     */
    public Decide(rawContext: SubscriptionPurchaseContext): SubscriptionDecision {
        // Normalize once, here, so every protected method below is guaranteed a calendar date.
        const ctx: SubscriptionPurchaseContext = {
            ...rawContext,
            PurchaseDate: utcDay(rawContext.PurchaseDate),
            // Normalized on the SAME footing as PurchaseDate. A stated start arrives from a SQL
            // `DATE` column and is a calendar date, so leaving it un-snapped reintroduces exactly
            // the local-vs-UTC midnight drift the comment on `utcDay` describes — here it would
            // land a term start hours before the day it names and, on an anchored type, an end
            // before the start.
            RequestedStartDate: rawContext.RequestedStartDate ? utcDay(rawContext.RequestedStartDate) : null,
            RequestedEndDate: rawContext.RequestedEndDate ? utcDay(rawContext.RequestedEndDate) : null,
            Existing: rawContext.Existing
                ? {
                      ...rawContext.Existing,
                      LatestTermEnd: rawContext.Existing.LatestTermEnd ? utcDay(rawContext.Existing.LatestTermEnd) : null,
                      ...(rawContext.Existing.CoverageEnd !== undefined ? { CoverageEnd: rawContext.Existing.CoverageEnd ? utcDay(rawContext.Existing.CoverageEnd) : null } : {}),
                  }
                : rawContext.Existing,
        };

        const scopeError = this.ValidateSubscriberScope(ctx);
        if (scopeError) {
            return { Action: 'Reject', RejectReason: scopeError };
        }

        const action = this.ChooseAction(ctx);
        if (action === 'Reject') {
            return {
                Action: 'Reject',
                RejectReason:
                    `This subscription type (${ctx.Rules.Code}) does not allow a second concurrent ` +
                    `subscription for the same subscriber, and one whose coverage has not ended already exists.` +
                    (ctx.RequestedAction === 'CreateNew'
                        ? ` The line asks for a new subscription, which this type cannot have; extend the existing one instead.`
                        : ''),
            };
        }

        // An extension starts where the existing coverage ends — never overlapping it. That rule
        // outranks a stated start: honoring one here would either overlap the term still running
        // or leave a gap in coverage the customer has already been sold.
        // Reactivating a canceled subscription whose coverage still runs continues that coverage
        // too, rather than starting a second term over the same dates (#737). A gateway renewal of a
        // cancelled subscription continues it even after it lapsed: the gateway charged for the
        // period right after the last term, not one starting on the day the charge was booked.
        const extending =
            action === 'ExtendExisting' ||
            (action === 'Reactivate' &&
                (this.CanceledCoverageRunning(ctx) || (!!ctx.GatewayRenewal && !!ctx.Existing?.LatestTermEnd)));
        // A reactivation over running coverage continues from where that coverage ACTUALLY ends (golive
        // #384); an extension, and a gateway renewal, from the latest term's end as before.
        const reactivatingOverCoverage = action === 'Reactivate' && !ctx.GatewayRenewal && !!ctx.Existing && this.CanceledCoverageRunning(ctx);
        const existingCoverageEnd = !extending ? null : reactivatingOverCoverage ? this.CanceledCoverageEnd(ctx.Existing!) : (ctx.Existing?.LatestTermEnd ?? null);
        const start = existingCoverageEnd
            ? addDays(existingCoverageEnd, 1)
            : utcDay(this.ComputeStartDate(ctx));

        const end = this.ComputeEndDate(ctx, start, extending);
        const { isProrated, factor } = this.ComputeProration(ctx, start, end, extending);
        const firstTermNumber = action === 'CreateNew' ? 1 : (ctx.Existing?.LatestTermNumber ?? 0) + 1;

        const coverageEnd = this.ComputeCoverageEnd(ctx, start, extending);
        const terms: PlannedTerm[] =
            coverageEnd && coverageEnd.getTime() !== end.getTime()
                ? this.SplitCoverage(ctx, start, end, coverageEnd, firstTermNumber)
                : [
                      {
                          StartDate: start,
                          EndDate: end,
                          // A new subscription starts at term 1 even when the subscriber holds another one:
                          // the existing subscription's term count is not this one's.
                          TermNumber: firstTermNumber,
                          IsProrated: isProrated,
                          ProrationFactor: isProrated ? factor : null,
                          Amount: money(ctx.Amount * (isProrated ? factor : 1)),
                          Share: 1,
                      },
                  ];
        const lastEnd = terms[terms.length - 1].EndDate;
        const followsStatedEnd = terms.length > 1 || terms[0].EndDate.getTime() !== end.getTime();

        return {
            Action: action,
            SubscriptionID: action === 'CreateNew' ? undefined : ctx.Existing?.ID,
            // Only when a start was actually stated, existing coverage displaced it, AND the term
            // genuinely begins somewhere else. An extension with no prior term end still runs the
            // ordinary start rules, so it honors the stated date and has nothing to report — and
            // the likeliest thing a diligent order taker types is exactly the continuation date,
            // where the rule and the request agree and there is no discrepancy to report. Warning
            // on that case teaches everyone to skim past the warning.
            StartOverrideIgnored:
                !!ctx.RequestedStartDate &&
                existingCoverageEnd !== null &&
                start.getTime() !== ctx.RequestedStartDate.getTime(),
            EndOverrideIgnored: !!ctx.RequestedEndDate && lastEnd.getTime() !== ctx.RequestedEndDate.getTime(),
            Term: terms[0],
            Terms: terms,
            ...(followsStatedEnd
                ? { StatedLength: { Months: StatedMonths(start, lastEnd), TypeMonths: this.TermMonths(ctx.Rules) } }
                : {}),
        };
    }

    /**
     * The last day of coverage the line asks for, or null when it states no end or one the coverage
     * cannot use (golive #338).
     *
     * Taken as given when the term starts where the line said it would. When existing coverage moved
     * the start, the stated length is kept and measured from the new start: whole months stay whole
     * months (a 6-month line stays 6 months), anything else keeps its day count. A stated end before
     * the start has no length to keep, so the type's rules decide.
     */
    protected ComputeCoverageEnd(ctx: SubscriptionPurchaseContext, start: Date, extending: boolean): Date | null {
        const requestedEnd = ctx.RequestedEndDate;
        if (!requestedEnd) return null;
        // Where the line meant coverage to begin: the stated start, or the start the type's rules
        // derive when the line states none.
        const intendedStart = ctx.RequestedStartDate ?? utcDay(this.ComputeStartDate({ ...ctx, RequestedStartDate: null }));
        if (requestedEnd.getTime() < intendedStart.getTime()) return null;
        if (!extending) return requestedEnd;
        return KeptStatedEnd(intendedStart, requestedEnd, start);
    }

    /**
     * Coverage from `start` through `coverageEnd`, as terms (golive #338): the first term as the type
     * computes it (`firstEnd`), then one term per type term length, each cut at `coverageEnd`. A
     * stated end inside the first term makes a single short term.
     *
     * Not prorated: the stated dates are what was sold and the line's price is its own. Each term's
     * `Share` is its length in months over the whole, so a 13-month line at 11,000 recognizes the
     * same 846.15 a month in both terms.
     */
    protected SplitCoverage(
        ctx: SubscriptionPurchaseContext,
        start: Date,
        firstEnd: Date,
        coverageEnd: Date,
        firstTermNumber: number,
    ): PlannedTerm[] {
        const months = this.TermMonths(ctx.Rules);
        const windows: Array<{ StartDate: Date; EndDate: Date }> = [];
        let termStart = start;
        let termEnd = firstEnd;
        // Bounded: each pass moves `termStart` forward by at least a month.
        while (termEnd.getTime() < coverageEnd.getTime()) {
            windows.push({ StartDate: termStart, EndDate: termEnd });
            termStart = addDays(termEnd, 1);
            termEnd = addDays(addMonths(termStart, months), -1);
        }
        windows.push({ StartDate: termStart, EndDate: coverageEnd });

        const lengths = windows.map((w) => MonthsCovered(w.StartDate, w.EndDate));
        const total = lengths.reduce((a, b) => a + b, 0);
        let allocated = 0;
        return windows.map((w, i) => {
            const last = i === windows.length - 1;
            const share = last ? 1 - lengths.slice(0, -1).reduce((a, b) => a + b / total, 0) : lengths[i] / total;
            // The last term takes the rounding, so the terms add up to the amount exactly.
            const amount = last ? money(ctx.Amount - allocated) : money(ctx.Amount * share);
            allocated = money(allocated + amount);
            return {
                ...w,
                TermNumber: firstTermNumber + i,
                IsProrated: false,
                ProrationFactor: null,
                Amount: amount,
                Share: Math.round(share * 1e9) / 1e9,
            };
        });
    }

    /** The type's term length in months: `DefaultTermMonths`, or the billing cadence's. */
    public TermMonths(rules: SubscriptionTypeRules): number {
        return rules.DefaultTermMonths ?? this.MonthsForCadence(rules.BillingCadence, rules.CustomCycleDays);
    }

    // ─── Overridable pieces ────────────────────────────────────────────────────

    protected ValidateSubscriberScope(ctx: SubscriptionPurchaseContext): string | null {
        const { SubscriberScope, BenefitModel, Code } = ctx.Rules;
        const org = ctx.Subscriber.OrganizationID;
        const person = ctx.Subscriber.PersonID;

        if (!org && !person) {
            return (
                `Subscription type ${Code} needs a subscriber, but neither a ship-to organization nor ` +
                `a ship-to person is set on the order line, and the order header names no customer.`
            );
        }

        if (SubscriberScope === 'Organization' && !org) {
            return `Subscription type ${Code} is organization-only, but no organization was resolved for this line.`;
        }
        if (SubscriberScope === 'Person' && !person) {
            return `Subscription type ${Code} is individual-only, but no person was resolved for this line.`;
        }

        // The benefit model is the stricter of the two rules, so it is checked second.
        if (BenefitModel === 'Organization' && !org) {
            return (
                `Subscription type ${Code} benefits an organization's members, so it must be held by ` +
                `an organization — none was resolved for this line, the order's ship-to, or its customer.`
            );
        }
        // `Holder` needs no extra check: SubscriberScope already guaranteed a holder exists, and
        // the benefit simply follows them.
        if (BenefitModel === 'Individual' && !person) {
            // Note WHERE this can be satisfied from. The person is NOT required on the line: it
            // falls back to the order's ship-to and then its customer, so a bulk order for one
            // recipient states them once on the header. The failure only fires when no person is
            // resolvable ANYWHERE, which genuinely leaves nobody to benefit.
            return (
                `Subscription type ${Code} benefits a named person, but none was resolved from the ` +
                `line's ship-to, the order's ship-to, or the order's customer.`
            );
        }

        return null;
    }

    /**
     * How many seats a subscription line buys, or why the quantity cannot be a seat count (#589).
     *
     * Read from the quantity as ENTERED, before proration scales it to price a short first period;
     * the term stores the result, and entitlement grants and renewals read it from there.
     *
     * A seat is whole: 2.5 seats bills 2.5 × the rate for coverage nobody can hold. Every benefit
     * model records the count as bought; ten staff can still be ten lines, each naming its person
     * (see `DedupeIdentity`).
     */
    public SeatCount(_rules: SubscriptionTypeRules, quantity: number): { Seats: number } | { Error: string } {
        if (!Number.isInteger(quantity) || quantity < 1) {
            return { Error: `a subscription is bought in whole seats, so the quantity must be a whole number of at least 1 (it is ${quantity}).` };
        }
        return { Seats: quantity };
    }

    /**
     * The identity a duplicate is judged against — the heart of the concurrency rule.
     *
     * `Organization` keys on the ORG alone: a company holds ONE membership however many
     * employees benefit, so a second purchase extends it. `Individual` keys on the PAIR, so
     * ten seats bought for ten staff on one order are ten distinct subscriptions rather than ten
     * collisions with each other. Getting this wrong is what made a bulk seat purchase impossible.
     */
    public DedupeIdentity(rules: SubscriptionTypeRules, subscriber: SubscriberIdentity): SubscriberIdentity {
        switch (rules.BenefitModel) {
            case 'Holder':
                // A resolved person keys on the PAIR, a bare org on the org. The organization is
                // usually filled in from the buyer's employer, so "an org is present" does not mean
                // the org holds it: keyed on the org alone, a coworker's purchase would extend this
                // person's subscription and leave the coworker with nothing.
                return { OrganizationID: subscriber.OrganizationID ?? null, PersonID: subscriber.PersonID ?? null };
            case 'Organization':
                // The org holds ONE, however many of its people benefit — so a second purchase
                // extends rather than duplicating.
                return { OrganizationID: subscriber.OrganizationID, PersonID: null };
            case 'Individual':
                // Both sides as resolved. For a seat that is (org, person), so ten staff are ten
                // subscriptions. For a personal membership the org is simply absent, leaving the
                // person as the key.
                return { OrganizationID: subscriber.OrganizationID ?? null, PersonID: subscriber.PersonID };
        }
    }

    /**
     * What a stored subscription must carry to count as the same one as `DedupeIdentity` (#317).
     *
     * A subscription stores the subscriber as resolved, so an org-held one also carries whatever
     * person the order named — a ship-to or bill-to contact. Where the identity drops the person,
     * that stored person is not part of who holds it, and the lookup must not require it to be
     * empty: doing so missed every org-held subscription bought with a contact, and a re-order
     * booked a second subscription for the same dates without `ConcurrencyMode` ever running.
     *
     * A seat under `Individual`, and a `Holder` purchase that resolved a person, keep the person, so
     * subscriptions for different people stay distinct. A personal subscription keeps
     * `HolderOrganizationID IS NULL`, so it never matches an org's.
     *
     * A `Holder` purchase whose organization was stated on the order also matches that
     * organization's subscription stored with no person. One bought with no contact cannot be a
     * coworker's personal subscription, and missing it sold the organization a second one for the
     * same dates. An organization inferred from the person's employer keeps the exact match.
     */
    public DedupeMatch(rules: SubscriptionTypeRules, subscriber: SubscriberIdentity): SubscriberMatch {
        const identity = this.DedupeIdentity(rules, subscriber);
        const organizationID = identity.OrganizationID ?? null;
        const personID = identity.PersonID ?? null;
        if (!organizationID || !personID) {
            return { OrganizationID: organizationID, PersonID: organizationID ? 'Any' : personID };
        }
        const orNoPerson = rules.BenefitModel === 'Holder' && !subscriber.OrganizationInferred;
        return { OrganizationID: organizationID, PersonID: personID, ...(orNoPerson ? { OrNoPerson: true } : {}) };
    }

    protected ChooseAction(ctx: SubscriptionPurchaseContext): SubscriptionDecision['Action'] {
        const existing = ctx.Existing;
        if (!existing) return 'CreateNew';

        // A renewal continues THIS subscription, whatever the concurrency rule says (see IsRenewal).
        // Reactivation still applies below when the subscription has lapsed — a renewal arriving
        // after a lapse should revive it rather than silently extend a dead one.
        const isActive = existing.Status === 'Active' || existing.Status === 'Trialing';
        // The gateway was paid for the next period: continue THIS subscription, whatever the type's
        // reactivation window says.
        if (ctx.GatewayRenewal) return isActive ? 'ExtendExisting' : 'Reactivate';
        if (ctx.IsRenewal && isActive) return 'ExtendExisting';
        // A canceled subscription whose paid coverage has not ended still holds those dates, so a
        // second purchase follows the concurrency rule as it would for a live one (#737). Treating
        // it as lapsed reactivated it with a term over the same window and a second Active grant.
        const covering = isActive || this.CanceledCoverageRunning(ctx);
        // The line's own answer, when it gives one (golive #299). Before this the type's rule was
        // the only answer, so every same-product purchase under `ExtendExisting` became the next
        // term and started a year late.
        if (!ctx.IsRenewal && ctx.RequestedAction === 'CreateNew') {
            if (covering && ctx.Rules.ConcurrencyMode === 'RejectDuplicate') return 'Reject';
            return 'CreateNew';
        }
        if (!ctx.IsRenewal && ctx.RequestedAction === 'ExtendExisting' && isActive) return 'ExtendExisting';
        if (isActive) {
            switch (ctx.Rules.ConcurrencyMode) {
                case 'AllowMultiple': return 'CreateNew';
                case 'ExtendExisting': return 'ExtendExisting';
                case 'RejectDuplicate': return 'Reject';
            }
        }
        // Canceled with coverage still running. Extending it must also undo the cancellation, which
        // is what 'Reactivate' does; `Decide` starts that term the day after the coverage ends.
        if (covering) {
            if (!ctx.IsRenewal && ctx.RequestedAction === 'ExtendExisting') return 'Reactivate';
            switch (ctx.Rules.ConcurrencyMode) {
                case 'AllowMultiple': return 'CreateNew';
                case 'ExtendExisting': return 'Reactivate';
                case 'RejectDuplicate': return 'Reject';
            }
        }

        // Lapsed or canceled — reactivation policy decides.
        switch (ctx.Rules.ReactivationMode) {
            case 'AlwaysCreateNew':
                return 'CreateNew';
            case 'ReactivateExisting':
                return 'Reactivate';
            case 'ReactivateWithinWindow': {
                const window = ctx.Rules.ReactivationWindowDays ?? 0;
                const lastCovered = existing.Status === 'Canceled' ? this.CanceledCoverageEnd(existing) : (existing.LatestTermEnd ?? null);
                const end = lastCovered ? new Date(lastCovered) : null;
                const withinWindow = end != null && daysBetween(end, ctx.PurchaseDate) <= window;
                return withinWindow ? 'Reactivate' : 'CreateNew';
            }
        }
    }

    /**
     * True when the existing subscription is Canceled but its latest term has not ended by the
     * purchase date: a cancellation at end of term keeps the paid coverage running (#737).
     */
    protected CanceledCoverageRunning(ctx: SubscriptionPurchaseContext): boolean {
        const existing = ctx.Existing;
        const end = existing ? this.CanceledCoverageEnd(existing) : null;
        if (!existing || existing.Status !== 'Canceled' || !end) return false;
        return utcDay(end).getTime() >= ctx.PurchaseDate.getTime();
    }

    /**
     * Where a canceled subscription's paid coverage ended: `CoverageEnd` when the caller read it, else
     * the latest term's end. An immediate cancel ends coverage on its effective date, not on the date
     * the term was sold to run to, so a later purchase neither waits for that date nor reopens the
     * subscription over it (golive #384).
     */
    protected CanceledCoverageEnd(existing: ExistingSubscription): Date | null {
        return existing.CoverageEnd !== undefined ? existing.CoverageEnd : (existing.LatestTermEnd ?? null);
    }

    /**
     * A stated start, or else Immediate / Deferred / snap-forward to the calendar anchor.
     *
     * The override lives HERE rather than in `Decide` so that a driver subclass overriding this
     * method decides for itself what a stated start means for its own rules — putting it in
     * `Decide` would apply it before any subclass could see it, silently disabling the one hook
     * that exists for exactly this kind of variation.
     */
    protected ComputeStartDate(ctx: SubscriptionPurchaseContext): Date {
        // Stated on the line and taken as given — the whole point of the field (D-TERMSTART). Note
        // what this does NOT do: it never reads `StartMode`, so no rule quietly shifts a date
        // somebody typed deliberately.
        if (ctx.RequestedStartDate) return ctx.RequestedStartDate;

        // Otherwise the type's StartMode moves the purchase day (`DefaultTermStart`, shared with the
        // order screen); the anchor stays this behavior's to decide.
        return DefaultTermStart(ctx.Rules, ctx.PurchaseDate, (from) => this.NextAnchor(ctx, from));
    }

    /**
     * One term length after `start`, or on a calendar-anchored first term the day before the next
     * anchor (`DefaultTermEnd`, shared with the order screen). The term length and the anchor stay
     * this behavior's to decide.
     */
    protected ComputeEndDate(ctx: SubscriptionPurchaseContext, start: Date, extending: boolean): Date {
        return DefaultTermEnd(ctx.Rules, start, extending, this.TermMonths(ctx.Rules), (from) => this.NextAnchor(ctx, from));
    }

    /**
     * Only `Prorate` actually reduces the amount. `ChargeFull` deliberately charges a whole term for
     * a partial window — the customer pays full freight to join mid-cycle — and
     * `ExtendToNextAnchor` has no partial window at all.
     */
    protected ComputeProration(
        ctx: SubscriptionPurchaseContext,
        start: Date,
        end: Date,
        extending: boolean,
    ): { isProrated: boolean; factor: number } {
        if (extending) return { isProrated: false, factor: 1 };
        if (ctx.Rules.StartMode !== 'CalendarAnchored') return { isProrated: false, factor: 1 };
        if (ctx.Rules.PartialPeriodMode !== 'Prorate') return { isProrated: false, factor: 1 };

        const fullMonths = ctx.Rules.DefaultTermMonths ?? 12;
        const fullDays = daysBetween(start, addMonths(start, fullMonths));
        const actualDays = daysBetween(start, end) + 1;
        if (fullDays <= 0 || actualDays >= fullDays) return { isProrated: false, factor: 1 };

        return { isProrated: true, factor: Math.round((actualDays / fullDays) * 1e6) / 1e6 };
    }

    /** The next occurrence of AnchorMonth/AnchorDay strictly after `from`. */
    protected NextAnchor(ctx: SubscriptionPurchaseContext, from: Date): Date {
        // Strictly after: buying ON the anchor date starts a FULL term at that anchor rather than
        // a zero-length stub ending the day before itself.
        return NextAnchorAfter(ctx.Rules, from);
    }

    protected MonthsForCadence(cadence: SubscriptionTypeRules['BillingCadence'], customDays?: number | null): number {
        return CadenceMonths(cadence, customDays);
    }

    /**
     * Whether a line may create coverage that overlaps another band of its family (golive #276).
     *
     * The type's `ConcurrencyMode` already answers "may this holder have two concurrent
     * subscriptions", so it answers this too — a second band IS a second concurrent subscription.
     * Two bands can carry different types, so the stricter mode of the line's type and each
     * overlapping band's type applies; otherwise holding A and ordering B could be allowed while
     * holding B and ordering A is refused.
     *
     * The one difference from the same-product case is `ExtendExisting`: a different band cannot
     * extend a subscription to another product, and silently creating a second one is what billed
     * the holder twice. So it refuses unless the line says the overlap is intended.
     *
     * The way out the message offers is a start after the existing coverage, or (where the mode
     * permits) marking the line to run alongside it. It offers cancelling the existing subscription
     * first only when that would clear the overlap: a cancelled subscription keeps its coverage
     * through its end date, and that coverage still counts, so only an `Immediate` type, which ends
     * coverage on the cancellation date, qualifies.
     */
    public DecideCoverageOverlap(ctx: CoverageOverlapContext): CoverageOverlapDecision {
        if (ctx.Overlaps.length === 0) return { Outcome: 'None', Message: null };

        const governing = strictestMode([
            { Mode: ctx.Rules.ConcurrencyMode, Code: ctx.Rules.Code },
            ...ctx.Overlaps.map((o) => ({ Mode: o.ConcurrencyMode, Code: o.SubscriptionTypeCode })),
        ]);
        const what =
            `${ctx.ProductName} overlaps coverage this holder already has in subscription family ` +
            `${ctx.Family}: ${ctx.Overlaps.map(describeOverlap).join('; ')}.`;
        const startAfter = isoDay(new Date(Math.max(...ctx.Overlaps.map((o) => utcDay(o.CoveredThrough).getTime()))));
        const cancelFirst = cancelFirstHint(ctx.Overlaps);

        switch (governing.Mode) {
            case 'AllowMultiple':
                return {
                    Outcome: 'Allowed',
                    Message: `${what} Subscription type ${governing.Code} allows concurrent subscriptions, so both will be billed.`,
                };
            case 'RejectDuplicate':
                return {
                    Outcome: 'Refused',
                    Message:
                        `${what} Subscription type ${governing.Code} does not allow concurrent subscriptions. ` +
                        (cancelFirst
                            ? `Start this band after ${startAfter}, or ${cancelFirst}.`
                            : `Start this band after ${startAfter}.`),
                };
            case 'ExtendExisting':
                return ctx.Acknowledged
                    ? {
                          Outcome: 'Acknowledged',
                          Message: `${what} The line is marked to run alongside it, so both will be billed.`,
                      }
                    : {
                          Outcome: 'NeedsAck',
                          Message:
                              `${what} A different band does not extend the existing subscription, so both would be billed. ` +
                              (cancelFirst
                                  ? `Start this band after ${startAfter}, ${cancelFirst}, or mark the line to run alongside it.`
                                  : `Start this band after ${startAfter}, or mark the line to run alongside it.`),
                      };
        }
    }

    /** Months per recognition slice — `MatchBilling` follows the billing cadence. */
    public RecognitionMonths(rules: SubscriptionTypeRules): number {
        const cadence = rules.RecognitionCadence === 'MatchBilling' ? rules.BillingCadence : rules.RecognitionCadence;
        return this.MonthsForCadence(cadence as SubscriptionTypeRules['BillingCadence'], rules.CustomCycleDays);
    }

    // ─── Cancellation (design §5) ──────────────────────────────────────────────
    //
    // The mechanics of a cancellation already work: a reversal order line with a negative quantity
    // produces mirrored journal entries through the ordinary booking path (D16). What was missing is
    // the POLICY — and the raw mechanic is terrible data entry. Amith's case: a subscription running
    // 1/1-12/31, cancelled on 7/1, needs a line of quantity -0.5. The user should pick a DATE; the
    // engine derives the fraction. That is what this computes.

    /**
     * The rules a cancellation runs under when the person cancelling chose a timing. The type's own
     * rules stand when `timing` is absent.
     *
     * Both timings drop the grace period. A chosen timing names the day access ends: the request
     * day for `Immediate`, the term's last day for `EndOfTerm`. Grace is the type's allowance for a
     * term that runs out unrenewed; keeping it here would leave the holder in for `GracePeriodDays`
     * past the day the person cancelling chose, and past the grant's own end, which is where a
     * system that provisions from the grant stops access. Refund mode is never changed here: what to
     * give back is a separate choice, `RulesForRefund`.
     */
    public RulesForTiming(rules: SubscriptionTypeRules, timing?: CancellationTiming | null): SubscriptionTypeRules {
        switch (timing) {
            case 'Immediate':
                return { ...rules, CancellationMode: 'Immediate', GracePeriodDays: 0 };
            case 'EndOfTerm':
                return { ...rules, CancellationMode: 'EndOfTerm', GracePeriodDays: 0 };
            default:
                return rules;
        }
    }

    /**
     * The rules a cancellation runs under when the person cancelling chose what to give back. The
     * type's own refund mode stands when `refund` is absent.
     *
     * A subscription type states what a customer who cancels is owed. An agreed early end is a
     * different event: the two sides settled what comes back, and the type's rule would either keep
     * money the agreement returns or return money the agreement keeps. The choice is made per
     * cancellation and by a caller who has passed the finance gate, so the type's rule stays the
     * default for every cancellation nobody decided otherwise.
     */
    public RulesForRefund(rules: SubscriptionTypeRules, refund?: CancellationRefund | null): SubscriptionTypeRules {
        switch (refund) {
            case 'Full':
                return { ...rules, CancellationRefundMode: 'FullRefund' };
            case 'ProrateUnused':
                return { ...rules, CancellationRefundMode: 'ProrateUnused' };
            default:
                return rules;
        }
    }

    /**
     * Whether a cancellation ends access AT ONCE, rather than at the end of its access-through day.
     *
     * Only an `Immediate` cancel with no grace, and only when it is made for today or an earlier day, or
     * before the term has started (`DecideCancellation` clamps such a request to the term's first day, which
     * would otherwise keep that whole day). Every other cancellation keeps its access-through day in full (end
     * of term, end of a billing period, any grace, and an `Immediate` one requested for a later day), which is
     * also how `EvaluateGrantAccess` reads a cancelled subscription.
     *
     * Pure. `context` is the one `DecideCancellation` was given (its `Rules` after `RulesForTiming`); `today`
     * is the business day.
     *
     * Example (Chicago, last day 31 Dec, cancelled at 7 pm Central): `EndOfTerm` is false, so access runs
     * to 00:00 Central on 1 Jan; `Immediate` is true, so the grants are revoked on the spot. `Immediate`
     * requested for two days from now is false: access runs through that day.
     */
    public EndsAccessOnCancel(context: CancellationContext, decision: CancellationDecision, today: Date): boolean {
        if (context.Rules.CancellationMode !== 'Immediate' || (context.Rules.GracePeriodDays ?? 0) !== 0) return false;
        const requested = utcDay(context.RequestDate).getTime();
        const beforeTerm = requested < utcDay(context.Term.StartDate).getTime();
        return beforeTerm || utcDay(decision.AccessThroughDate).getTime() <= utcDay(today).getTime();
    }

    /**
     * Apply the type's cancellation rules to a request. Pure — computes dates and amounts, touches
     * nothing. Override any protected piece below to change one aspect.
     */
    public DecideCancellation(rawContext: CancellationContext): CancellationDecision {
        const ctx: CancellationContext = {
            ...rawContext,
            RequestDate: utcDay(rawContext.RequestDate),
            Term: {
                ...rawContext.Term,
                StartDate: utcDay(rawContext.Term.StartDate),
                EndDate: utcDay(rawContext.Term.EndDate),
            },
        };

        const effective = this.ClampToTerm(ctx, this.ComputeCancellationDate(ctx));
        const { amount, explanation } = this.ComputeRefund(ctx, effective);
        const uncapped = money(Math.min(Math.max(amount, 0), ctx.Term.Amount));

        // Round the FRACTION to the reversal line's own precision, then derive the refund back from
        // it — not the other way round. `OrderLine.Quantity` is DECIMAL(18,4), so a fraction with
        // more precision than that is silently truncated on insert, and the line total recomputed
        // from the truncated quantity no longer matches the one stored at insert. The immutability
        // trigger sees a "changed" financial column and rejects the very next write to that line.
        // Deriving both numbers from one rounded fraction keeps the reversed revenue and the
        // refunded cash exactly equal, which is the invariant that actually matters.
        const rawFraction = ctx.Term.Amount > 0 ? uncapped / ctx.Term.Amount : 0;
        const fraction = Math.round(rawFraction * 1e4) / 1e4;
        const refund = money(ctx.Term.Amount * fraction);

        return {
            EffectiveDate: effective,
            AccessThroughDate: addDays(effective, ctx.Rules.GracePeriodDays ?? 0),
            RefundAmount: refund,
            ReversalFraction: fraction,
            // Riding the term out is not a cancellation of coverage — the customer got everything
            // they paid for. Only a cut-short term is `Canceled`.
            TermStatus: effective.getTime() >= ctx.Term.EndDate.getTime() ? 'Completed' : 'Canceled',
            Explanation: explanation,
            Coverage: `Coverage ends ${isoDay(effective)} (${ctx.Rules.CancellationMode}).`,
        };
    }

    /**
     * What cancelling does to a LATER term — one that starts after the cancelled term's effective
     * date, such as a renewal already booked (#406). The subscription ends before the term begins,
     * so the term is always `Canceled` and grants no access.
     *
     * The money follows the type's refund mode (#560). `ProrateUnused` and
     * `FullRefundWithinWindow` give the whole term back, because none of it was used and it is
     * inside any window. `NoRefund` keeps what was invoiced: such a term reverses nothing. A
     * `NoRefund` term not invoiced yet is reversed in full, which withdraws its instalments and
     * credits nothing, since there is no money to keep. This policy is provisional until the
     * refund-policy owner confirms it on #560; override to change it.
     */
    public DecideLaterTermCancellation(rawContext: LaterTermCancellationContext): CancellationDecision {
        const start = utcDay(rawContext.Term.StartDate);
        const amount = money(Math.max(rawContext.Term.Amount, 0));
        const coverage =
            `Term ${rawContext.Term.TermNumber} starts ${isoDay(start)}, after coverage ends ` +
            `${isoDay(utcDay(rawContext.CoverageEndsDate))}, so it is canceled`;
        const keeps = rawContext.Rules.CancellationRefundMode === 'NoRefund' && rawContext.Billing !== 'NotInvoiced';
        if (keeps) {
            return {
                EffectiveDate: start,
                AccessThroughDate: start,
                RefundAmount: 0,
                ReversalFraction: 0,
                TermStatus: 'Canceled',
                Explanation: `${coverage}. This subscription type does not refund, so what was invoiced for it is kept, and its revenue is still recognized on its schedule.`,
                Coverage: `${coverage}.`,
            };
        }
        return {
            EffectiveDate: start,
            // Access is the subscription's, decided by the cancelled term; this term grants none.
            AccessThroughDate: start,
            RefundAmount: amount,
            // A term that charged nothing has nothing to reverse, the same rule as DecideCancellation.
            ReversalFraction: amount > 0 ? 1 : 0,
            TermStatus: 'Canceled',
            Explanation:
                rawContext.Rules.CancellationRefundMode === 'NoRefund'
                    ? `${coverage}. Nothing has been invoiced for it yet, so its full ${amount} is reversed, its instalments withdrawn and its scheduled revenue taken back.`
                    : `${coverage} and its full ${amount} reversed, with its scheduled revenue.`,
            Coverage: `${coverage}.`,
        };
    }

    /** When coverage ends, per `CancellationMode`. */
    protected ComputeCancellationDate(ctx: CancellationContext): Date {
        switch (ctx.Rules.CancellationMode) {
            case 'Immediate':
                return ctx.RequestDate;
            case 'EndOfTerm':
                return ctx.Term.EndDate;
            case 'EndOfBillingPeriod':
                return this.EndOfBillingPeriod(ctx);
        }
    }

    /**
     * The last day of the billing cycle the request falls in. Cycles are counted forward from the
     * TERM START, not from the request — a monthly subscription started on the 12th bills on the
     * 12th, and cancelling on the 20th runs to the 11th of the next month.
     */
    protected EndOfBillingPeriod(ctx: CancellationContext): Date {
        const step = this.MonthsForCadence(ctx.Rules.BillingCadence, ctx.Rules.CustomCycleDays);
        let boundary = addMonths(ctx.Term.StartDate, step);
        // Bounded by the term itself, so a mis-configured cadence cannot spin.
        while (boundary.getTime() <= ctx.RequestDate.getTime() && boundary.getTime() < ctx.Term.EndDate.getTime()) {
            boundary = addMonths(boundary, step);
        }
        return addDays(boundary, -1);
    }

    /** Cancellation never resurrects a finished term, and never ends coverage before it began. */
    protected ClampToTerm(ctx: CancellationContext, date: Date): Date {
        if (date.getTime() < ctx.Term.StartDate.getTime()) return ctx.Term.StartDate;
        if (date.getTime() > ctx.Term.EndDate.getTime()) return ctx.Term.EndDate;
        return date;
    }

    /** What to give back, per `CancellationRefundMode`. */
    protected ComputeRefund(
        ctx: CancellationContext,
        effective: Date,
    ): { amount: number; explanation: string } {
        const { Rules: rules, Term: term } = ctx;

        switch (rules.CancellationRefundMode) {
            case 'NoRefund': {
                // "No refund" keeps money the customer was invoiced. A term not invoiced yet has none,
                // so what it has not delivered is reversed, as a later term's is (#560, golive #384):
                // otherwise the order keeps a balance, the revenue stays scheduled and the invoice can
                // still go out for a cancelled term.
                if (ctx.Billing === 'NotInvoiced') return this.UninvoicedRefund(ctx, effective);
                return {
                    amount: 0,
                    explanation:
                        `Coverage ends ${isoDay(effective)} (${rules.CancellationMode}). This subscription ` +
                        `type does not refund, so nothing is reversed: ${KEPT_REVENUE}`,
                };
            }

            case 'FullRefund':
                return {
                    amount: term.Amount,
                    explanation:
                        `Coverage ends ${isoDay(effective)} (${rules.CancellationMode}). A full refund was ` +
                        `chosen for this cancellation, so the term's full ${term.Amount} is reversed. ${REVERSED_REVENUE}`,
                };

            case 'FullRefundWithinWindow': {
                const window = rules.CancellationWindowDays ?? 0;
                const elapsed = daysBetween(term.StartDate, ctx.RequestDate);
                if (elapsed <= window) {
                    return {
                        amount: term.Amount,
                        explanation:
                            `Cancelled ${elapsed} day(s) into the term, within the ${window}-day refund ` +
                            `window — the full ${term.Amount} is refunded and reversed. ${REVERSED_REVENUE}`,
                    };
                }
                return {
                    amount: 0,
                    explanation:
                        `Cancelled ${elapsed} day(s) into the term, past the ${window}-day refund window. ` +
                        `Coverage ends ${isoDay(effective)} with no refund: ${KEPT_REVENUE}`,
                };
            }

            case 'ProrateUnused': {
                // Inclusive day counts on both sides, so a cancellation on the term's first day
                // refunds the whole term rather than all-but-one-day.
                const totalDays = daysBetween(term.StartDate, term.EndDate) + 1;
                const unusedDays = daysBetween(effective, term.EndDate);
                if (totalDays <= 0 || unusedDays <= 0) {
                    return {
                        amount: 0,
                        explanation: `Coverage ends ${isoDay(effective)} with no unused period remaining.`,
                    };
                }
                const fraction = unusedDays / totalDays;
                return {
                    amount: term.Amount * fraction,
                    explanation:
                        `Coverage ends ${isoDay(effective)}; ${unusedDays} of ${totalDays} day(s) go ` +
                        `unused, so ${Math.round(fraction * 1000) / 10}% of the term is refunded. ${REVERSED_REVENUE}`,
                };
            }
        }
    }

    /**
     * What a `NoRefund` term not invoiced yet gives back: all of it when the cancel is asked for before
     * the term starts, else the part after coverage ends, counted as `ProrateUnused` counts it.
     */
    protected UninvoicedRefund(ctx: CancellationContext, effective: Date): { amount: number; explanation: string } {
        const nothingInvoiced = 'Nothing has been invoiced for this term yet, so there is no money to keep';
        if (ctx.RequestDate.getTime() < ctx.Term.StartDate.getTime()) {
            return {
                amount: ctx.Term.Amount,
                explanation: `Coverage ends before the term starts on ${isoDay(ctx.Term.StartDate)}. ${nothingInvoiced}: its full ${ctx.Term.Amount} is reversed and its instalments withdrawn.`,
            };
        }
        const totalDays = daysBetween(ctx.Term.StartDate, ctx.Term.EndDate) + 1;
        const unusedDays = daysBetween(effective, ctx.Term.EndDate);
        if (totalDays <= 0 || unusedDays <= 0) {
            return { amount: 0, explanation: `Coverage ends ${isoDay(effective)} with no unused period remaining.` };
        }
        const fraction = unusedDays / totalDays;
        return {
            amount: ctx.Term.Amount * fraction,
            explanation:
                `Coverage ends ${isoDay(effective)}. ${nothingInvoiced}: the ${unusedDays} of ${totalDays} day(s) not delivered ` +
                `(${Math.round(fraction * 1000) / 10}% of the term) are reversed.`,
        };
    }
}

/**
 * A term that covers the holder under another band of the family, as the lookup reads it: a live
 * term, or a cancelled subscription's term cut at the subscription's end date.
 */
export interface FamilyCoverageTerm {
    SubscriptionID: string | null;
    SubscriptionNumber: string | null;
    ProductName: string;
    StartDate: Date;
    EndDate: Date;
    /** The `ConcurrencyMode` and code of that band's subscription type. */
    ConcurrencyMode: SubscriptionTypeRules['ConcurrencyMode'];
    SubscriptionTypeCode: string;
    /** That band's type's cancellation rules, and whether its subscription can still be cancelled. See {@link CoverageOverlap}. */
    CancellationMode: SubscriptionTypeRules['CancellationMode'];
    GracePeriodDays: number;
    Cancelable: boolean;
}

/**
 * The part of each subscription's coverage that falls inside `[start, end]`, one entry per
 * subscription.
 *
 * Terms are inclusive calendar days, so a term ending the day before `start` does not overlap —
 * that is a contiguous continuation, not double coverage. A subscription with several overlapping
 * terms reports one window from the earliest overlapping day to the latest, which is what the
 * holder is covered for twice. `CoveredThrough` is the last day of any of that subscription's
 * terms, including ones after `end`, so a start after it clears the overlap.
 */
export function OverlappingCoverage(terms: FamilyCoverageTerm[], start: Date, end: Date): CoverageOverlap[] {
    const from = utcDay(start).getTime();
    const to = utcDay(end).getTime();
    // A sibling line has no subscription yet; each sibling is its own entry.
    const keyOf = (term: FamilyCoverageTerm, i: number) => term.SubscriptionID ?? `line:${i}`;

    const coveredThrough = new Map<string, number>();
    terms.forEach((term, i) => {
        const key = keyOf(term, i);
        coveredThrough.set(key, Math.max(coveredThrough.get(key) ?? -Infinity, utcDay(term.EndDate).getTime()));
    });

    const bySubscription = new Map<string, CoverageOverlap>();
    terms.forEach((term, i) => {
        const s = Math.max(utcDay(term.StartDate).getTime(), from);
        const e = Math.min(utcDay(term.EndDate).getTime(), to);
        if (s > e) return;

        const key = keyOf(term, i);
        const seen = bySubscription.get(key);
        if (seen) {
            seen.CoverageStart = new Date(Math.min(seen.CoverageStart.getTime(), s));
            seen.CoverageEnd = new Date(Math.max(seen.CoverageEnd.getTime(), e));
        } else {
            bySubscription.set(key, {
                SubscriptionID: term.SubscriptionID,
                SubscriptionNumber: term.SubscriptionNumber,
                ProductName: term.ProductName,
                CoverageStart: new Date(s),
                CoverageEnd: new Date(e),
                CoveredThrough: new Date(coveredThrough.get(key)!),
                ConcurrencyMode: term.ConcurrencyMode,
                SubscriptionTypeCode: term.SubscriptionTypeCode,
                CancellationMode: term.CancellationMode,
                GracePeriodDays: term.GracePeriodDays,
                Cancelable: term.Cancelable,
            });
        }
    });
    return [...bySubscription.values()];
}

/** Map a subscription-type entity (or a cache row) onto the rules bag `Decide` reads. */
export function SubscriptionTypeRulesFrom(row: SubscriptionTypeRules): SubscriptionTypeRules {
    return {
        ID: row.ID,
        Code: row.Code,
        DriverClass: row.DriverClass ?? null,
        SubscriberScope: row.SubscriberScope,
        BenefitModel: row.BenefitModel,
        StartMode: row.StartMode,
        DeferredStartDays: row.DeferredStartDays ?? null,
        AnchorMonth: row.AnchorMonth ?? null,
        AnchorDay: row.AnchorDay ?? null,
        PartialPeriodMode: row.PartialPeriodMode ?? null,
        DefaultTermMonths: row.DefaultTermMonths ?? null,
        BillingCadence: row.BillingCadence,
        RecognitionCadence: row.RecognitionCadence,
        CustomCycleDays: row.CustomCycleDays ?? null,
        TrialDays: row.TrialDays ?? 0,
        ConcurrencyMode: row.ConcurrencyMode,
        ReactivationMode: row.ReactivationMode,
        ReactivationWindowDays: row.ReactivationWindowDays ?? null,
        AutoRenewDefault: !!row.AutoRenewDefault,
        RenewalLeadDays: row.RenewalLeadDays ?? 0,
        CancellationMode: row.CancellationMode,
        CancellationRefundMode: row.CancellationRefundMode,
        CancellationWindowDays: row.CancellationWindowDays ?? null,
        GracePeriodDays: row.GracePeriodDays ?? 0,
    };
}

/**
 * Which subscription type a product actually uses at confirm. Lives in orders-entities so the
 * screens that decide whether a line is a subscription apply the same rule (golive #339).
 */
export { ResolveSubscriptionTypeID } from '@mj-biz-apps/orders-entities';

/**
 * Which revenue-recognition type a product actually uses at booking.
 *
 * `Product.RevenueRecognitionTypeID` wins when set. Otherwise the product type's
 * `DefaultRevenueRecognitionTypeID`. Null means confirm cannot tell upfront vs over time.
 */
export function ResolveRevenueRecognitionTypeID(
    productRevenueRecognitionTypeID: string | null | undefined,
    typeDefaultRevenueRecognitionTypeID: string | null | undefined,
): string | null {
    const explicit = productRevenueRecognitionTypeID?.trim();
    if (explicit) return explicit;
    const inherited = typeDefaultRevenueRecognitionTypeID?.trim();
    return inherited || null;
}

/** Tree-shaking anchor — the base behaviour must be registered before booking runs. */
export function LoadSubscriptionBehavior(): void {
    // intentionally empty
}
