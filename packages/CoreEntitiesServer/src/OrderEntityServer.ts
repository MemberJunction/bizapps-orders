/**
 * OrderEntityServer — the server-only Order subclass that makes booking atomic (plan D12).
 *
 * On the FIRST transition into `Confirmed` (plan D8), one transaction covers:
 *
 *     order header  →  its lines  →  one JE per line  →  each line's JournalEntryID stamp
 *
 * Any failure rolls the whole thing back. A confirmed order without its journal entries is
 * invalid state, so there is deliberately no partial-success path and no compensation logic.
 *
 * The JE set is written by accounting's `Accounting.CreateJournalEntries`, whose own transaction
 * NESTS inside ours as savepoints — so the single outer commit here covers the order row and
 * every entry. (This is why no TransactionGroup plumbing is needed; nesting composes.)
 *
 * PROVIDER DISCIPLINE (plan D12): everything uses `this.ProviderToUse` — the entity's own
 * provider — throughout. A fresh global `Metadata` inside the transaction path would open a
 * SECOND connection that cannot see our uncommitted work, silently breaking atomicity.
 *
 * IDEMPOTENCY: booking keys off `ConfirmedAt`. Once set, re-saving a confirmed order updates the
 * row normally and never re-books. `OrderLine.JournalEntryID` is additionally NULL→value-once at
 * the database level (trigger 51008), so a double-book is refused by the DB even if this class
 * were bypassed.
 *
 * CONNECTS TO:
 *   FACTORY:  OrderJournalEntryFactory (./OrderJournalEntryFactory.ts)
 *   RESOLVER: GLAccountResolver (./GLAccountResolver.ts)
 *   OP:       'Accounting.CreateJournalEntries' (@mj-biz-apps/accounting-core-entities-server)
 */
import {
    BaseEntity,
    BaseEntityResult,
    CompositeKey,
    DatabaseProviderBase,
    EntityDeleteOptions,
    EntityPermissionType,
    EntitySaveOptions,
    IMetadataProvider,
    IRunViewProvider,
    LogError,
    LogStatus,
    Metadata,
    RunView,
    UserInfo,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
} from '@memberjunction/core';
import { MJGlobal, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { UserCache } from '@memberjunction/generic-database-provider';
import { RunViewsBatch } from './run-views-batch.js';
import {
    ADDRESS_SNAPSHOT_FIELDS,
    BuildAddressSnapshot,
    OrderHeaderEntity,
    OrderLineEntity,
    mjBizAppsOrdersEventOrderLineEntity,
    mjBizAppsOrdersOrderCheckoutAnswerEntity,
    mjBizAppsOrdersOrderLineEntity,
    type AddressLike,
    mjBizAppsOrdersOrderLinePriceComponentEntity,
    mjBizAppsOrdersPaymentDetailEntity,
    mjBizAppsOrdersPaymentLineEntity,
    mjBizAppsOrdersPaymentTypeEntity,
    mjBizAppsOrdersSubscriptionEntity,
    mjBizAppsOrdersSubscriptionEventEntity,
    mjBizAppsOrdersSubscriptionTermEntity,
    ToISODate,
    IsEditable,
    REVIEWED_HEADER_FIELDS,
    REVIEWED_LINE_FIELDS,
    type OrderReviewChangeFacts,
    HostOrderConfirmVeto,
    ResolveOrderConfirmRefusal,
    HostOrderLineEditVeto,
    ResolveOrderLineEditRefusal,
    RunAlongsideRefusal,
    IsProductReplacedWithoutPriceEdit,
    MarkLinePriceStated,
    InitialPaymentDay,
    ExplainInstalmentsBeforeMovedTerms,
    ExplainUnansweredHeldLines,
    FindInstalmentsBeforeMovedTerms,
    FindUnansweredHeldLines,
    IsSystemOrderOrigin,
    type MovedTermLine,
} from '@mj-biz-apps/orders-entities';
import { CalendarDayOrToday } from './calendar-day.js';
import { ApplyAccountCreditOperation, PlanReturnNetting, type ReversalCredit } from './ApplyAccountCreditOperation.js';
import { WithReturnSettlement } from './ReversalAuthority.js';
import { StampSubscriptionCanceled, StampTerm } from './CancelSubscriptionOperation.js';
import { PaymentHeaderEntityServer } from './PaymentHeaderEntityServer.js';
import { ResolveLineParty } from './LineParty.js';
import { GLAccountResolver } from './GLAccountResolver.js';
import { BuildGLAccountResolver, EntityIDFor, LoadAccountingEngine, ResolveAccountingOperation, ResolverEntities } from './AccountingBridge.js';
import { MarkAsOrdersOwnWrite, OrderLineEntityServer } from './OrderLineEntityServer.js';
import { InstalmentsToCancel, RefuseCancellingPaidInstalments, RefuseEarlierThanPriorReversal, RefuseEarnedNotBilled } from './ContractBalance.js';
import { InheritedTerms, MirroredTaxCharges, RefreshedDiscountAmount, ValidateReversal, type MirroredTaxCharge } from './ReversalBehavior.js';
import { IsWholeOrderReversed, LoadOriginTaxCharges, LoadReversalContext, type ReversalContext } from './ReversalResolver.js';
import { BookingErrorLogText, DescribeBookingErrors } from './booking-errors.js';
import { CreateEntitlementGrants, RevokeGrantsForReturn } from './EntitlementEngine.js';
import { ProviderBilledPurchaseVerdict } from './ProviderBilledSubscriptions.js';
import { IsCancellationReversal, IsGatewayRenewal, IsMoneyOnlyReversal, SanctionProviderBilledChange } from './SubscriptionEntityServer.js';
import { HasOutboundConsumers, RecordOutboundEvent } from './OutboundEvents.js';
import { BusinessDay, LoadOrderPaymentFacts } from './PaymentGatedAccess.js';
import { IssueGiftCards } from './GiftCardEngine.js';
import { ExpandBundleLines, type ExpandableLine } from './BundleEngine.js';
import { OrdersSettings } from './OrdersSettings.js';
import { OrderJournalEntryFactory, type CreditMemoForLine, type OrderLineDraft } from './OrderJournalEntryFactory.js';
import { EscapeSQLString, RequireUUID, RequireUUIDs } from './sql-guards.js';
import { ExplainMissingAttendees, LoadLinesWithAttendee, LoadProductsRequiringAttendees } from './AttendeeRequirement.js';
import { FindUnapprovedConcessions, type ConcessionLineFacts } from './ConcessionGate.js';
import { RaisePriceBelowEngineExceptions } from './PriceBelowEngineExceptions.js';
import { CheckNoDealConfirm, CheckOrderReviewAtConfirm, CheckOrderReviewOnChange, type ReviewOrderInput } from './OrderReview.js';
import { IsSystemOriginWrite, OriginWriteRefusal } from './SystemOrderOrigin.js';
import { RaiseTermLengthExceptions, type StatedLengthLine } from './TermLengthExceptions.js';
import { DimensionDefaultResolver } from './DimensionDefaultResolver.js';
import { DeriveLineDimensions, type DimensionVocabulary } from './LineDimensionRules.js';
import { MergeDerivedTags, MergeLineDimensions, type LineDimensionTag } from './LineDimensionMerge.js';
import type { mjBizAppsOrdersOrderLineDimensionEntity } from '@mj-biz-apps/orders-entities';
import type { DisplacedTermStartEventData } from '@mj-biz-apps/orders-entities';
import { ChildLinesFirst, DescendantLines } from '@mj-biz-apps/orders-entities';
import { DisplacedStartEventData } from './displaced-start-event.js';
import { ORDER_LINE_DIMENSION_ENTITY } from './entity-names.js';
import {
    MergeOrderRollups,
    ORDER_ROLLUP_FIELDS,
    type OrderRollups,
    type ResolvedOrderRollups,
} from './OrderRollupBehavior.js';
import { AddDays, ResolveDueDate, type CustomerTermsFacts } from './PaymentTermsBehavior.js';
import { PaymentTermsChangeGranted } from './PaymentTermsSanction.js';
import { ExplainShortfalls, InstalmentsToIssueAtConfirm, ScheduleCoverage, ScheduleShortfalls, type ScheduleTimingFacts } from './PaymentScheduleBehavior.js';
import { LowerInstalments } from './AmountChange.js';
import { PlanReduction } from './AmountChangePlan.js';
import { OrderStillToBill, ReturnScheduleReduction } from './ReversalScheduleReduction.js';
import { ReadInstalmentLineBillings } from './InstalmentBilledSoFar.js';
import { AllocationLinesOf, AllocationProblems, OpenAllocationRefusal, ReadInstalmentBillingFacts } from './InstalmentAllocation.js';
import { IssueInstalment } from './IssueInstalmentInvoiceOperation.js';
import {
    ORDER_CONCESSION_ENTITY,
    ORDER_HEADER_ENTITY,
    ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
    SUBSCRIPTION_FAMILY_ENTITY,
} from './entity-names.js';
import type { OrderHeaderPaymentScheduleEntityServer } from './OrderHeaderPaymentScheduleEntityServer.js';
import { CheckOrderBillToName, LoadBillToName } from './RailCustomerNameLimit.js';
import { Today, AllocateProRata, AuthorizeManualDiscount, DeletePromotionAdjustments, DeleteTaxCharges, LineGross, LoadOrdersEngine, NetAfterDiscount, OrderPricingService, OrdersEngine, ReadStandingDiscounts, ReadStatedTaxCharges, ResolvePrice, ResolveTax, ResolveTaxability, RunCharges, RunPromotions, SplitChargesByLine, WriteAdjustments, WriteCharges, type ComputeChargesResult, type ManualDiscountRequest, type PromotableLine, type PromotionRunResult, type RequestedCharge, type ResolvedPrice, type ResolvedTaxability, type StackingMode, type TaxAddress, type TaxabilityCategoryLevel } from '@mj-biz-apps/orders-entities';

const CUSTOMER_PAYMENT_TERMS_ENTITY = 'MJ_BizApps_Orders: Customer Payment Terms';
const ORDER_COMPANY_POLICY_ENTITY = 'MJ_BizApps_Orders: Order Company Policies';
import {
    SubscriptionBehavior,
    ResolveSubscriptionTypeID,
    SubscriptionTypeRulesFrom,
    type SubscriberIdentity,
    type SubscriberMatch,
    type ExistingSubscription,
    type SubscriptionDecision,
    type SubscriptionTypeRules,
    OverlappingCoverage,
    CoverageEndOf,
    type CoverageOverlap,
    type CoverageOverlapDecision,
    type FamilyCoverageTerm,
} from './SubscriptionBehavior.js';

interface ProductRow {
    ID: string;
    Name: string;
    SubscriptionTypeID?: string | null;
    ProductTypeID?: string | null;
    RevenueRecognitionTypeID: string;
    CompanyID: string;
    /** `Product.SubscriptionFamilyID` — the bands of one offering share it (golive #276). */
    SubscriptionFamilyID?: string | null;
}

/** A subscription line whose term overlaps coverage in its family, as a preview reports it. */
export interface LineCoverageOverlap {
    Line: mjBizAppsOrdersOrderLineEntity;
    Decision: CoverageOverlapDecision;
    Overlaps: CoverageOverlap[];
}

/**
 * Terms created during a confirm, and the recognition cadence each line inherits from its type. A line
 * that states an end past its first term has several terms, in order (golive #338).
 */
interface SubscriptionMaterialization {
    TermsByLine: Map<string, Array<{ ID: string; StartDate: Date; EndDate: Date; Amount: number; Quantity: number }>>;
    RecognitionMonthsByLine: Map<string, number>;
}

const ORDER_ENTITY = 'MJ_BizApps_Orders: Order Headers';
const CHARGE_TYPE_ENTITY = 'MJ_BizApps_Orders: Charge Types';
// bizapps-common names its entities with DOTS, not the underscores the other apps use.
const COMMON_ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const ORDER_CHECKOUT_ANSWER_ENTITY = 'MJ_BizApps_Orders: Order Checkout Answers';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
const PRODUCT_CATEGORY_ENTITY = 'MJ_BizApps_Orders: Product Categories';
/** IsA Disjoint child of Product (BO-D37) — present only for products that ARE events. */
const EVENT_PRODUCT_ENTITY = 'MJ_BizApps_Orders: Event Products';
const COMPANY_ENTITY = 'MJ: Companies';
const PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';
const PAYMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Payment Lines';
const PAYMENT_DETAIL_ENTITY = 'MJ_BizApps_Orders: Payment Details';
/** Carries `RequiresReference`, which decides whether a tender needs a check/wire number. */
const PAYMENT_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Types';
const SUBSCRIPTION_ENTITY = 'MJ_BizApps_Orders: Subscriptions';
const SUBSCRIPTION_EVENT_ENTITY = 'MJ_BizApps_Orders: Subscription Events';
const RELATIONSHIP_ENTITY = 'MJ_BizApps_Common: Relationships';
const COMMON_SCHEMA = '__mj_BizAppsCommon';
const SUBSCRIPTION_TERM_ENTITY = 'MJ_BizApps_Orders: Subscription Terms';

/** Statuses at or beyond the booking lock (plan D8/D9). */
const BOOKED_STATUSES = new Set(['Confirmed']);

/**
 * What has to come out before a removed DRAFT line can be deleted — child before parent, because
 * an allocation points at its adjustment. See `deleteLineDependents` for why the list stops here.
 */
const REMOVED_LINE_DEPENDENT_ENTITIES = [
    'MJ_BizApps_Orders: Order Concessions',
    'MJ_BizApps_Orders: Order Line Price Components',
    'MJ_BizApps_Orders: Order Charge Allocations',
    'MJ_BizApps_Orders: Order Adjustment Allocations',
    'MJ_BizApps_Orders: Order Adjustments',
    'MJ_BizApps_Orders: Order Line Dimensions',
    // What instalments are allocated to the line (golive #505). The instalment is then short of its
    // amount, which the confirm refuses until the schedule is put right.
    'MJ_BizApps_Orders: Instalment Line Allocations',
] as const;

/** Per-table ceiling on one removed line's dependent rows. Reaching it is a refusal, not a page. */
const DEPENDENT_ROW_CAP = 1000;

/**
 * The subset of `AccountingEngineBase` this class uses. Declared structurally so the accounting
 * peer stays an optional, dynamically-imported dependency at build time.
 */
interface AccountingEngineSurface {
    ConfigEx: (o: { contextUser: UserInfo; provider: IMetadataProvider }) => Promise<unknown>;
    /** Returns the matched link (account lives on `Link.GLAccountID`) plus its dimensions. */
    ResolveLinkedAccount: (
        entityId: string,
        recordId: string,
        role: string,
        asOf: Date,
    ) => { Link?: { GLAccountID?: string } } | null;
    GLAccountByID: (id: string) => { CompanyID?: string } | undefined;
}

/** Shape of the result accounting returns for the JE set. */
/**
 * Normalize a GUID for use as a Map key.
 *
 * SQL Server returns `UNIQUEIDENTIFIER` uppercased, while an ID that arrived from a caller (or from
 * `randomUUID()`) is lowercase. Both name the same row, and SQL compares them correctly — but a JS
 * `Map` does not, so any lookup that crosses the boundary between "value I was handed" and "value
 * that came back from the database" MUST go through here. Every place this was skipped produced the
 * same failure shape: a silent miss that looks like missing data rather than a key mismatch.
 */
const uuidKey = (id: string | null | undefined): string => (id ?? '').toLowerCase();

/** How live a subscription is, lowest first: the order a re-purchase prefers among several. */
const subscriptionStatusRank = (status: string): number =>
    status === 'Active' || status === 'Trialing' ? 0 : status === 'Paused' ? 1 : status === 'Canceled' ? 2 : 3;

/** A line's subscription decision, carried from the pre-insert pass to the persistence pass. */
interface SubscriptionDecisionForLine {
    Product: ProductRow;
    Rules: SubscriptionTypeRules;
    Decision: SubscriptionDecision;
    /** Resolved once during the decision pass so persistence uses the same answer. */
    Subscriber: SubscriberIdentity;
    /** The resolved behaviour — reused for RecognitionMonths so a driver's override still applies. */
    Behavior: SubscriptionBehavior;
    /**
     * Product + subscriber identity, as the type's BenefitModel defines a duplicate.
     *
     * Carried from the decision pass so persistence can tell that two lines of the
     * SAME order are the same subscription — the decision pass can only synthesise
     * a placeholder for the second one, because the first is not written yet.
     */
    DedupeKey: string;
    /**
     * The start the line stated before the confirm, or null. Kept because the confirm overwrites
     * `ServicePeriodStart` with the settled term, and a displaced start is recorded on the
     * subscription's `Extended` event (golive #299).
     */
    RequestedStart: Date | null;
    /** The end the line stated before the confirm, or null; kept for the same reason (golive #338). */
    RequestedEnd: Date | null;
    /**
     * The gateway id a cancelled, gateway-billed subscription carried, when this line reactivates it
     * as a fresh start (E2b, `ProviderBilledPurchaseVerdict`): retired from the subscription on
     * reactivation, so the checkout hand-over creates a new gateway subscription.
     */
    RetireGatewaySubscriptionID?: string;
    /**
     * True when this line books a renewal the payment gateway already charged (E4): reactivating a
     * cancelled gateway-billed subscription is then sanctioned, and its gateway id is kept.
     */
    GatewayRenewal?: boolean;
    /**
     * Seats the line bought, from its quantity BEFORE `prepareLines` prorates it (#589). Written on
     * the term, where entitlement grants and renewals read it.
     */
    Seats: number;
}

/**
 * Stands in for a subscription an EARLIER LINE OF THIS ORDER is about to create.
 *
 * The concurrency rules are evaluated against `ExistingSubscription`, which is a
 * database row — so with two lines for the same subscription in one order, the
 * second line saw nothing and decided `CreateNew` too. That silently produced two
 * concurrent subscriptions with identical terms under `ExtendExisting`, and
 * bypassed `RejectDuplicate` entirely. Feeding the sibling's pending decision back
 * in as `Existing` lets the SAME rule code handle the within-order case as the
 * across-order one, rather than duplicating the concurrency logic.
 */
const PENDING_SIBLING_ID = '__pending-sibling__';

interface CreateJournalEntriesResult {
    Success: boolean;
    Results?: Array<{ Success: boolean; JournalEntryID?: string; EntryNumber?: string }>;
    Errors?: Array<{ Code: string; Message: string; DraftIndex?: number; LineIndex?: number }>;
}

/** One confirmation-stamp field's value and baseline, captured before a booking save. */
interface ConfirmationStampState {
    Name: string;
    Value: unknown;
    OldValue: unknown;
}

@RegisterClass(BaseEntity, ORDER_ENTITY)
export class OrderEntityServer extends OrderHeaderEntity {
    /** An approved Terms concession, applied by ./PaymentTermsChange.ts, is the only change to a confirmed order's terms. */
    protected override PaymentTermsChangeSanctioned(): boolean {
        return PaymentTermsChangeGranted(this);
    }

    /** Price decompositions produced during this save, written once the lines have IDs (D69). */
    private _priceComponents = new Map<mjBizAppsOrdersOrderLineEntity, ResolvedPrice>();
    /** Lines the renewal pass priced, with the price it wrote; see {@link MarkRenewalPriced}. */
    private _renewalPricedLines = new Map<mjBizAppsOrdersOrderLineEntity, number>();

    /**
     * Record that the renewal pass priced this line (golive #304).
     *
     * A renewal is priced from the prior term, not today's list: a lapsed discount, a grandfathered
     * price raised by the annual increase. That can sit below the engine's price, and it is the
     * price finance chose, not a concession someone typed. While the line still carries the price
     * the pass wrote, the concession gate and the below-engine review treat it as engine-priced.
     * Change the price and both judge it as usual.
     */
    public MarkRenewalPriced(line: mjBizAppsOrdersOrderLineEntity): void {
        this._renewalPricedLines.set(line, Number(line.UnitPrice));
        MarkLinePriceStated(line);
    }

    /**
     * When `Orders.SpawnRenewals` places a renewal as of a specific day, it records that day here so
     * `issueDueInstalments` measures the renewal lead window from the pass's as-of day.
     */
    private _renewalAsOfDay: string | null = null;

    public SetRenewalAsOfDay(day: string | null): void {
        this._renewalAsOfDay = day;
    }

    /** Whether the marks the renewal pass persisted for this order have been read into the map above. */
    private _persistedRenewalMarksLoaded = false;

    /**
     * Read back the marks for a renewal order saved by an EARLIER object: the pass leaves a draft for a
     * person to confirm from the order form, and that confirm runs in a fresh entity whose map is
     * empty. Without this, the pass's own price reads as a typed one and the concession gate refuses
     * the confirm the pass would have made without question (golive #304 would have come back).
     *
     * The persisted record is the `RenewalOrderSpawned` event the pass writes per renewed subscription
     * in the same transaction as the order, carrying the unit price it placed. A line that renews that
     * subscription at that price is the pass's line, unedited. A read that fails leaves the line
     * unmarked, which is the cautious side: the gate then judges it as a stated price.
     */
    private async loadPersistedRenewalMarks(): Promise<void> {
        if (this._persistedRenewalMarksLoaded || !this.IsSaved) return;
        this._persistedRenewalMarksLoaded = true;
        const lines = this.Lines.Items.filter((line) => !!line.RenewsSubscriptionID && !this._renewalPricedLines.has(line));
        if (!lines.length) return;
        try {
            const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
            const result = await rv.RunView<{ SubscriptionID: string; EventData: string | null }>(
                {
                    EntityName: SUBSCRIPTION_EVENT_ENTITY,
                    ExtraFilter: `RelatedOrderHeaderID='${RequireUUID(String(this.ID), 'OrderHeaderID')}' AND EventType='RenewalOrderSpawned'`,
                    Fields: ['SubscriptionID', 'EventData'],
                    ResultType: 'simple',
                },
                this.ContextCurrentUser,
            );
            if (!result.Success) throw new Error(result.ErrorMessage || 'the renewal events could not be read');
            const placed = new Map<string, number>();
            for (const row of result.Results) {
                try {
                    const data = JSON.parse(row.EventData ?? '{}') as { UnitPrice?: number };
                    if (data.UnitPrice != null && Number.isFinite(Number(data.UnitPrice))) placed.set(String(row.SubscriptionID).toLowerCase(), Number(data.UnitPrice));
                } catch {
                    /* an event without readable data marks nothing */
                }
            }
            for (const line of lines) {
                const price = placed.get(String(line.RenewsSubscriptionID).toLowerCase());
                if (price != null) this._renewalPricedLines.set(line, price);
            }
        } catch (err) {
            LogError(`Order ${this.OrderNumber ?? this.ID}: the renewal pass's price marks could not be read: ${err instanceof Error ? err.message : String(err)}`);
        }
    }

    /** True for a line the renewal pass priced whose price is unchanged; matched by entity or saved ID. */
    private isUneditedRenewalPrice(line: { ID?: string | null; UnitPrice: number | null }): boolean {
        for (const [marked, price] of this._renewalPricedLines) {
            const same =
                marked === line || (!!line.ID && marked.IsSaved && marked.ID.toLowerCase() === String(line.ID).toLowerCase());
            if (same) return Math.abs(Number(line.UnitPrice ?? 0) - price) < 0.005;
        }
        return false;
    }

    /**
     * The hand-entered rule, less the lines the renewal pass priced. A renewal order keeps Origin
     * `Direct`, so the shared rule reads it as typed; but a $0 renewal (a complimentary term, a
     * product now priced at zero) is the price the pass chose, and refusing it would roll back the
     * renewal and leave the subscription due on every later run. Once someone changes the price the
     * line is judged like any other, the same rule the concession gate and order review follow.
     */
    public override UnpricedLines(): OrderHeaderEntity['Lines']['Items'] {
        return super.UnpricedLines().filter((line) => !this.isUneditedRenewalPrice(line));
    }
    /** Why a line owes no tax, by line index — written as a zero-amount component (D73). */
    private _taxReasons = new Map<number, string>();
    private _manualDiscounts: ManualDiscountRequest[] = [];
    private _charges: RequestedCharge[] = [];
    /**
     * The total the CALLER was shown, if they want the confirm to refuse when it no longer matches.
     *
     * Between a user reading a total and pressing Confirm, a promotion can expire or a rate can
     * change, and without a guard the order books at the new number in silence. `Orders.ConfirmOrder`
     * accepted `ExpectedGrossTotal` for exactly this and then read it nowhere — a guard that reads as
     * enforced and is not, which is the failure mode this codebase keeps finding.
     *
     * It was implemented once by running an ENTIRE second booking through a rolled-back transaction
     * purely to learn the total, and removed because that cost was not acceptable. Its correct home
     * was always inside the booking transaction, where the real gross exists anyway — which is where
     * it now lives. Left null, nothing changes.
     */
    public ExpectedGrossTotal: number | null = null;

    /**
     * The business day the instalments this confirm issues are invoiced on, `YYYY-MM-DD` (#831).
     * Left null they are invoiced today. `Orders.SpawnRenewals` sets its as-of day, so a catch-up
     * run dates the instalment entry on the day the schedule row's due date was counted from.
     */
    public InstalmentInvoiceDay: string | null = null;

    /**
     * Set by `Orders.SpawnRenewals` on a renewal it places confirmed: this confirm issues the
     * renewal's one schedule row whatever its due date (golive #477). Left false, a renewal issues
     * only the rows due inside its lead window (#963). See `InstalmentsToIssueAtConfirm`.
     */
    public IssueRenewalScheduleAtConfirm = false;

    /**
     * Promotion and charge decisions made by `prepareLines` and consumed by `savePendingLines`.
     *
     * They are decided while the lines are still in memory — a Confirmed line is frozen by trigger
     * 51003 — but the ROWS they produce need line keys, so writing them waits until after the
     * inserts. The two halves used to be one method; they were split when companion validation
     * moved the deadline for a complete line ahead of the header save.
     */
    private _pendingPromotions: PromotionRunResult | null = null;
    private _pendingCharges: ComputeChargesResult | null = null;
    /**
     * The saved lines whose promotions this save re-decides, so the saver replaces their earlier
     * promotion rows. Empty unless `prepareLines` handed the walk their standing discounts.
     */
    private _promotionsReDecidedFor: string[] = [];

    /** Codes that resolved to nothing usable, so the caller can tell the customer WHY. */
    private _unusableCodes: Array<{ Code: string; Reason: string }> = [];

    /** Each reversal line's tax, mirrored from its origin by `applyReversalOrigin` (D16). */
    private _settledTax = new Map<mjBizAppsOrdersOrderLineEntity, MirroredTaxCharge[]>();

    /**
     * Addresses a reversal took from the order it reverses, with the origin's snapshot of each, keyed
     * by the record and its snapshot field. `stampAddressSnapshots` copies the origin's snapshot
     * rather than re-reading an Address row that may have been edited since the sale.
     */
    private _inheritedAddresses = new Map<BaseEntity, Map<string, { AddressID: string; Snapshot: string | null }>>();

    // `PromotionCodes` is not declared here any more. It is a COMPANION on the shared subclass, so
    // the browser has it too — which is the entire point: a code typed on screen used to be priced
    // into the preview and then dropped at confirm, because only the server could hold one.
    //
    // Server-side callers that used to assign an array now push through the companion:
    //     order.PromotionCodes.Codes = ['SUMMER20'];

    /**
     * Ad-hoc discounts with a stated reason, each gated by the applying user's SalesAuthority.
     *
     * Named `Requested…` for the same reason as {@link RequestedCharges}: `Adjustments` is the
     * collection holding what the engine decided, and a request is not that.
     */
    public get RequestedDiscounts(): ManualDiscountRequest[] {
        return this._manualDiscounts;
    }
    public set RequestedDiscounts(value: ManualDiscountRequest[]) {
        this._manualDiscounts = value ?? [];
    }

    /**
     * Charges to apply to this order (D71) — shipping, handling, tax layers. Computed AFTER
     * promotions, because a charge's basis is the discounted line.
     *
     * NOT named `Charges`: that is now the related-record COLLECTION on the generated class, which
     * holds the rows the engine wrote. This is the request channel a server-side caller uses — the
     * two meet in `drainStagedPricingRequests`, which reads staged rows into exactly this shape. A
     * browser has only the collection, because it cannot name a charge type by code.
     */
    public get RequestedCharges(): RequestedCharge[] {
        return this._charges;
    }
    public set RequestedCharges(value: RequestedCharge[]) {
        this._charges = value ?? [];
    }

    /**
     * Codes that did not apply, and why — 'no such code', 'not currently running', 'this customer
     * does not qualify'. Silence is the wrong answer here: a customer who typed a code needs to be
     * told it did nothing, and told what to do about it.
     */
    public get UnusablePromotionCodes(): Array<{ Code: string; Reason: string }> {
        return this._unusableCodes;
    }

    // `Lines` is not declared here any more. It is a RelatedRecordCollection on the GENERATED class,
    // emitted from the `RelatedRecordCollection` metadata on the 'Order Headers → Order Lines'
    // relationship — so both tiers have it, and the browser can compose an order and ship the whole
    // graph in one `MJ.SaveEntityGraph` call.
    //
    // What it replaced: a `_lines` array plus a getter/setter pair that existed only on the server.
    // Callers assigned a whole array; they now add through the collection (`Lines.Create()` /
    // `Lines.Add()`), which stamps the foreign key and the line number for them, and tracks removals
    // so a dropped line is deleted rather than left orphaned pointing at its order.

    // ─── Validation ────────────────────────────────────────────────────────────

    /**
     * WITHOUT THIS, NOTHING BELOW RUNS.
     *
     * `BaseEntity.DefaultSkipAsyncValidation` returns **true** — `Save()` calls `Validate()` always
     * but reaches `ValidateAsync()` only when a subclass opts in. This class never did, so its
     * entire async validation block was dead code from the day it was written: the "an order
     * entering the booked state must have something to book" rule never fired, and neither did the
     * loop that surfaces each line's `ValidateAsync` failures against the order.
     *
     * That is not a theory. Saving an order straight to Confirmed with ZERO lines succeeded and
     * produced ORD-000030 — a confirmed order with nothing on it. `ProductPriceEntityServer` is the
     * only class in this package that got this right, and its comment says exactly why.
     *
     * The failure mode is the dangerous kind: the rule reads as enforced, reviews as enforced, and
     * is not. If you add a `ValidateAsync` to any entity here, add this override with it.
     */
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    /**
     * The one order rule that CANNOT be decided without the database.
     *
     * The payer rule, the status-transition guard and the has-lines rule for a loaded collection all
     * moved to `OrderHeaderEntity.Validate()`, so the browser now refuses those before a round trip.
     * What is left here is the case the browser genuinely cannot answer: an order that is already
     * saved, being confirmed, whose `Lines` collection was never loaded. In memory that is
     * indistinguishable from an empty order — and answering "empty" would refuse a perfectly good
     * confirm of an order whose lines are sitting on disk.
     *
     * Per-line validation is no longer fanned out by hand. `Lines` is a companion, and
     * `BaseEntity.Save()` validates every companion — including pending removals — before the first
     * row is written, attributing failures by position (`Lines[3].Quantity`).
     */
    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();

        // The DEFINITIVE has-something-to-book check: nothing in memory AND nothing on disk.
        //
        // Both halves are required. Asking only about the collection refuses a confirm of a saved
        // order whose lines were never loaded; asking only the database refuses a brand-new order
        // whose lines exist solely in memory — and `Add()` does not mark a collection loaded, so
        // `IsLoaded` cannot stand in for either question.
        if (
            this.willBookOnThisSave() &&
            this.Lines.Count === 0 &&
            (await this.countPersistedLines()) === 0
        ) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'Status',
                    `Order ${this.OrderNumber ?? ''} cannot be confirmed with no lines — there would be nothing to book.`,
                    this.Status,
                    ValidationErrorType.Failure,
                ),
            );
        }

        for (const message of await this.checkEventAttendees()) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('Status', message, this.Status, ValidationErrorType.Failure));
        }

        for (const message of await this.checkBillToNameFitsRails()) {
            result.Success = false;
            const field = this.BillToOrganizationID ? 'BillToOrganizationID' : 'BillToPersonID';
            result.Errors.push(new ValidationErrorInfo(field, message, this.BillToOrganizationID ?? this.BillToPersonID, ValidationErrorType.Failure));
        }

        await this.refuseVetoedConfirm(result);

        return result;
    }

    /**
     * An event that requires attendee information books one seat per line, each line naming its
     * attendee (see `AttendeeRequirement`).
     *
     * GATED ON `willBookOnThisSave()`, like the rules around it: a draft is saved while its
     * attendees are still being entered, and an order that has booked is never re-judged.
     *
     * Reads `Lines` as held: the booking save loads the collection before validation runs, so on
     * the save this guards the collection is the whole order. A line's attendee is the event row in
     * memory when there is one, and otherwise the row on disk.
     */
    private async checkEventAttendees(): Promise<string[]> {
        if (!this.willBookOnThisSave() || this.Lines.Count === 0) return [];
        const provider = this.ProviderToUse as unknown as IRunViewProvider;
        const lines = this.Lines.Items;

        const requiring = await LoadProductsRequiringAttendees(lines.map((l) => l.ProductID), provider, this.ContextCurrentUser);
        if (requiring.size === 0) return [];

        const eventRowInMemory = (line: mjBizAppsOrdersOrderLineEntity): mjBizAppsOrdersEventOrderLineEntity | null => {
            const child = line.ISAChild ?? (line instanceof OrderLineEntity ? line.Extension.Entity : null);
            return child instanceof mjBizAppsOrdersEventOrderLineEntity ? child : null;
        };
        const onDisk = await LoadLinesWithAttendee(
            lines.filter((l) => l.IsSaved && requiring.has(uuidKey(l.ProductID)) && !eventRowInMemory(l)).map((l) => l.ID),
            provider,
            this.ContextCurrentUser,
        );

        return ExplainMissingAttendees(
            lines.map((line) => {
                const inMemory = eventRowInMemory(line);
                return {
                    LineNumber: line.LineNumber,
                    ProductID: line.ProductID,
                    Quantity: line.Quantity,
                    Exempt: !!line.ReversesOrderLineID || !!line.ParentOrderLineID,
                    HasAttendee: inMemory ? !!inMemory.PersonID : onDisk.has(uuidKey(line.ID)),
                };
            }),
            requiring,
        );
    }

    /**
     * The bill-to name must fit the customer fields of every invoice rail a selling company on
     * this order invoices through (bc-aidp-next-golive#280). The rail creates its customer from
     * that name, so a name it cannot hold would otherwise fail at send time, days later.
     *
     * Checked when the payer is set or changed and when the order books, so an existing draft
     * edited for any other reason is not refused. The send checks again for anything saved before.
     */
    private async checkBillToNameFitsRails(): Promise<string[]> {
        const payerChanged = !this.IsSaved || !!this.GetFieldByName('BillToOrganizationID')?.Dirty || !!this.GetFieldByName('BillToPersonID')?.Dirty;
        if (!payerChanged && !this.willBookOnThisSave()) return [];
        const companyIDs = this.sellingCompanyIDs();
        if (companyIDs.length === 0) return [];
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const billTo = await LoadBillToName(this.BillToOrganizationID, this.BillToOrganizationID ? null : this.BillToPersonID, provider, this.ContextCurrentUser);
        return billTo ? CheckOrderBillToName(companyIDs, billTo, provider, this.ContextCurrentUser) : [];
    }

    /**
     * ASKS ANOTHER APP WHETHER THIS ORDER MAY BOOK (bc-aidp-next-golive#323).
     *
     * Orders enforces its own rules above. This is the seam for a rule it cannot know: Sales closes a
     * deal Won, which mints this order, and the deal is then REOPENED. Twenty seconds later the order
     * was confirmed from the order screen and booked — a booking entry, a subscription and twelve
     * recognition entries — leaving an Open deal at 75% sitting on a booked order. Sales already
     * refuses the reverse, so this is the direction nothing checked.
     *
     * GATED ON `willBookOnThisSave()`, the same gate as the no-lines check above, so an ordinary edit
     * to a confirmed order never consults it and a host with no vetoer pays nothing.
     *
     * FROM the saved status, not the pending one: a vetoer asked "may this confirm" should be told
     * where the order IS, not where this save wants it to go.
     *
     * Failure is a REFUSAL, decided in `ResolveOrderConfirmRefusal` rather than here — a vetoer that
     * throws has not said yes, and booking on "could not tell" reaches the outcome this prevents by
     * another route.
     */
    private async refuseVetoedConfirm(result: ValidationResult): Promise<void> {
        if (!this.willBookOnThisSave()) return;
        const veto = HostOrderConfirmVeto();
        // An unsaved order has no id for a vetoer to look anything up BY, and nothing can point at
        // it yet: the only link is `Deal.OrderID`, which a deal cannot set before this row exists.
        // So there is nothing to ask about, rather than a question being skipped.
        if (!veto || !this.ID) return;

        const refusal = await ResolveOrderConfirmRefusal(
            veto,
            {
                OrderHeaderID: this.ID,
                FromStatus: String(this.GetFieldByName('Status')?.OldValue ?? this.Status ?? ''),
                ContextUser: this.ContextCurrentUser ?? null,
            },
            `Order ${this.OrderNumber ?? ''} was not confirmed.`,
        );
        if (!refusal) return;

        result.Success = false;
        result.Errors.push(new ValidationErrorInfo('Status', refusal, this.Status, ValidationErrorType.Failure));
    }

    /** The header's company and every company a line in memory sells for, without duplicates. */
    private sellingCompanyIDs(): string[] {
        const byKey = new Map<string, string>();
        for (const id of [this.CompanyID, ...this.Lines.Items.map((line) => line.CompanyID)]) {
            if (id && !byKey.has(id.toLowerCase())) byKey.set(id.toLowerCase(), id);
        }
        return [...byKey.values()];
    }

    // ─── Save Override ─────────────────────────────────────────────────────────

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        // REFUSE AN ILLEGAL STATUS MOVE BEFORE ANYTHING ELSE HAPPENS.
        //
        // The CHECK constraint enforces the legal SET and never enforced the legal MOVES, so
        // `Fulfilled -> Draft` and `Voided -> Confirmed` both saved: a voided order could come back
        // to life, keep the journal entries its reversal had already unwound, and be shipped. Every
        // row valid, the constraint satisfied, nothing looking.
        //
        // Checked HERE rather than in the operations because this is the one path every write goes
        // through — the operations, a workflow, a form, a fixture. A rule enforced anywhere else is a
        // rule that holds until somebody saves an entity directly, which is the failure this codebase
        // has now found three times.
        if (!this.passesStatusTransition()) return false;

        // ORIGIN IS SET BY THE PROCESS THAT CREATES THE ORDER, never by the person saving it. Order
        // review exempts the system origins (golive #320 §5), so a writable Origin was a way round it.
        if (!this.passesOriginGuard()) return false;

        // CONFIRMEDAT AND CONFIRMEDBYUSERID ARE WRITTEN ONLY BY THE BOOKING SAVE (#915, #969).
        if (!this.passesConfirmationStampGuard()) return false;

        // A CHANGE THAT SENDS THE ORDER TO REVIEW (golive #320 §5) is read before the party defaults
        // below fill anything in, so it sees only what the caller changed. It raises the review before
        // the write: a spare task for a save that then fails is the safe side of the trade.
        if (!(await this.passesOrderReviewOnChange())) return false;

        await this.ApplySavePartyDefaults();

        const booking = this.willBookOnThisSave();

        // A form that saved the draft and then confirmed reloads the HEADER only. Booking needs the
        // collection before the gates below, which read the lines (a renewal-only order is exempt from
        // review and the no-deal check), and before it decides subscriptions.
        if (booking && this.IsSaved && !this.Lines.IsLoaded) await this.Lines.Load();
        // A renewal draft the pass left: its price marks live in the event it wrote, not in this object.
        if (booking && this.IsSaved) await this.loadPersistedRenewalMarks();

        // NO CONFIRM AHEAD OF A CONCESSION'S APPROVAL. Checked before anything is priced or booked,
        // for the same reason as the status move above: a refused confirm must change nothing.
        if (booking && !(await this.passesConcessionGate())) return false;

        // A REMOVAL ANOTHER APP REFUSES FAILS THE SAVE, before anything is written (#799).
        if (!booking && !(await this.passesRemovalVeto())) return false;
        // AND ONE THE PERSON MAY NOT MAKE, before the cleanup runs as the system user (golive #461).
        if (!this.passesCleanupRight('remove lines from', EntityPermissionType.Update)) return false;

        // NO CONFIRM AHEAD OF AN ORDER REVIEW (golive #320 §5), once concessions are decided, so the
        // reviewer sees the order as it will book. Off until a host switches a trigger on.
        // ONLY THE ROLES THE NoDealConfirmRoles SETTING NAMES CONFIRM AN ORDER NO DEAL CREATED (golive
        // #390), ahead of the review so a confirm the user may not make raises no review. Off by default.
        if (booking && !(await this.passesNoDealConfirmGate())) return false;
        if (booking && !(await this.passesOrderReviewGate())) return false;

        // ORDINARY PATH — no booking, and no line work to do.
        //
        // The test is DIRTINESS, not emptiness. It used to read `this._lines.length === 0`, which
        // worked only because `_lines` was a staging buffer that was emptied after every save: an
        // order that had just been saved had no lines in memory, so the next trivial save took this
        // branch by accident.
        //
        // `Lines` is a live collection now (`ClearAfterSave: false`), so it still holds the order's
        // lines afterwards, and asking about emptiness would send every subsequent edit — changing
        // Notes, say — down the full booking walk: expanding bundles, re-pricing, re-deciding
        // promotions, charges and tax for lines nobody touched.
        //
        // `Dirty` is the question that was always meant: it rolls up the collection, so it is true
        // when a line was added, edited or removed and false when the lines are merely present.
        // That also distinguishes a case emptiness never could — lines loaded but untouched.
        //
        // An UNSAVED header still has to mint `OrderNumber` (NOT NULL). That lives on the
        // full path below, inside the transaction, so a brand-new Draft with no lines must
        // not take this shortcut. Existing drafts with no line edits (Notes, payer, …) can.
        //
        // A STAGED CHARGE OR DISCOUNT IS LINE WORK THAT THE LINES DO NOT SHOW. It is requested on a
        // collection, so it dirties no line, and without this clause the shortcut skipped the drain
        // and the whole pricing walk with it — see `hasStagedPricingRequests`.
        if (!booking && !this.Lines.Dirty && this.IsSaved && !this.hasStagedPricingRequests()) {
            // A HEADER-ONLY UPDATE MUST NOT CARRY THE CALLER'S IDEA OF THE ROLLUPS.
            //
            // This is the path a browser takes to change Notes or a payer, and it is where the
            // damage used to happen. `SaveEntityGraphOperation.rebuildRoot` loads the row and then
            // overlays the client's fields on top, so a client holding a stale `Balance = null`
            // reinstates that NULL here — and `spUpdateOrderHeader` obeys it, via `@Balance_Clear=1`,
            // by erasing a total the trigger computed correctly. Re-reading the row first means the
            // rollups this save sends are the rollups the row already holds, so the write is a no-op
            // on those four columns no matter what the caller believed about them.
            await this.refreshRolledUpTotals();
            try {
                if (this.IsBookedOrder) await this.stampAddressSnapshots('fill');
                return await super.Save(options);
            } finally {
                this.addressSnapshotsStamped = false;
            }
        }

        // WHEN IT IS DUE, DECIDED ONCE AND STORED (D83) — AND RESOLVED BEFORE THE TRANSACTION OPENS.
        //
        // `DueDate` is what the aging report ages, what the collections worklist filters on and what
        // the invoice prints, so it is settled at confirm rather than derived per reader; three
        // surfaces deriving it independently is how they end up disagreeing about one date.
        //
        // It runs OUTSIDE the transaction because it is three reads of seeded lookups and nothing
        // more. Inside, those round trips sat in the critical section of every confirm, and the
        // volume bundle — eighty orders back to back — started losing one or two to request
        // timeouts. Booking already holds locks across the ledger; lengthening it to look up terms
        // that cannot change mid-save was avoidable load for no gain.
        //
        // The values land on `this`, so they are persisted by the same `super.Save()` as everything
        // else and remain atomic with the booking.
        if (booking) await this.resolveDueDate();
        // A LINE FOR A PRODUCT THE CUSTOMER ALREADY HOLDS MUST SAY WHAT IT IS (golive #467). Reads
        // only, so outside the transaction like the due date above. A refusal reads like every other
        // confirm refusal: `false`, with the reason on `LatestResult`, not a throw.
        if (booking) {
            try {
                await this.refuseUnansweredHeldLines();
            } catch (err) {
                LogError(`OrderEntityServer.Save refused order ${this.OrderNumber ?? this.ID}: ${err}`);
                this.RegisterResultHistoryEntry(this.buildFailureResult(err));
                return false;
            }
        }

        const dbProvider = this.ProviderToUse as unknown as DatabaseProviderBase;

        // Latch it BEFORE ConfirmedAt is stamped, so the validation that runs inside the
        // `super.Save()` below still knows this is the booking save. Cleared in `finally` — an
        // entity object can be re-saved, and a stale latch would make a later ordinary update
        // re-run the booking-only rules. See `bookingInFlight`.
        this.bookingInFlight = booking;
        const priorConfirmationStamp = this.captureConfirmationStamp();

        try {
            await dbProvider.BeginTransaction();

            // REMOVALS FIRST, before anything renumbers or writes a line.
            //
            // `SkipRelatedCollections` below opts this save out of MJ's standard collection pass,
            // and that pass is where a removed child gets deleted — deliberately BEFORE the
            // retained ones are written, because a removed child may still hold a unique key a
            // re-sequenced sibling is about to take (`relatedRecordCollection.ts`, ContributeSaveWork).
            // Taking over the writes without taking over the deletes left the removals queued and
            // unissued: the deleted row kept LineNumber 1, the replacement was re-stamped to 1, and
            // UQ_OrderLine_OrderHeader_LineNumber refused it. Worse, a removal with nothing added
            // raised no error at all and simply left the row on disk (golive #187).
            //
            // It runs HERE rather than inside `savePendingLines` for two reasons: `expandBundles`
            // renumbers the survivors just below, so the numbers must already be free; and a
            // successful `super.Save()` can call `AcceptChanges()` on the collection (when an embed
            // makes it a graph save; otherwise the commit below does it), which empties
            // `Removed` — by the time the line writers run there may be nothing left to read.
            // AND THE ROW'S TOTALS NOW WIN, because the delete just moved them.
            //
            // `trg_OrderLine_RollupTotals` fires on DELETE and recalculates the header's four
            // rollup columns on the ROW. `this` still carries whatever the client sent, so the
            // `super.Save()` below would write those stale figures straight back over the
            // correction. Adding a replacement line hides it — that insert re-fires the trigger and
            // the row ends up right — but a removal that empties the order inserts nothing
            // afterwards, and the stale total is what sticks: measured as an order with no lines
            // and a header still reading $45.
            //
            // Same hazard and same remedy as the header-only path above, for the same reason: a
            // figure the database owns must not be reinstated from what the caller believed.
            if (await this.deleteRemovedLines()) {
                await this.refreshRolledUpTotals();
            }

            // Capture BEFORE any header write. A draft that is being confirmed already has a PK
            // and persisted lines; a brand-new confirm does not. The two paths write lines at
            // different times — see persistPreparedLines below.

            // THE HEADER + EMBEDS, not the lines. `SkipRelatedCollections` is load-bearing.
            //
            // `Lines` is a companion now, so an ordinary `super.Save()` would build a save plan,
            // see more than one node, and persist the lines here as part of the graph. That is the
            // right behaviour for a plain composite and completely wrong for this path: the lines
            // have not been expanded, priced, discounted, charged or taxed yet — all of that runs
            // below, and it has to, because it needs the header's key and the subscription
            // decisions.
            //
            // The failure would not have been obvious either. The lines would insert at their raw
            // quantities against an order that is already Confirmed, and `savePendingLines()` would
            // then try to UPDATE them with the resolved prices — which trigger 51003 refuses,
            // because a booked line is frozen. The error surfaces as an INSERT-EXEC rollback naming
            // neither the line nor the rule.
            //
            // `IsGraphNodeSave` is the wrong flag here: it skips *every* companion, including the
            // InitialPaymentDetail embed. `SkipRelatedCollections` persists embeds and leaves
            // collections for `persistPreparedLines` below.
            //
            // It does NOT suppress companion VALIDATION, and it should not: MJ validates every
            // companion from the parent's save so a cross-record invariant sees the whole graph
            // before the first row lands. That is the right guarantee — but it moves a deadline.
            // The lines are now validated HERE, before any line's own `Save()` runs, so every field
            // a line DERIVES rather than accepts has to exist by this point:
            //
            //   CompanyID — stamped from the product by OrderLineEntityServer
            //   UnitPrice — resolved by the pricing walk below
            //
            // Both are NOT NULL and neither is ever authored by a caller, so leaving them until
            // after the header save failed every confirm with "Company cannot be null" and then
            // "Unit Price cannot be null" — on columns nobody sets by hand.
            //
            // Hence the whole IN-MEMORY preparation phase runs first: bundles expand into real
            // lines, subscription decisions settle the quantities, and each line is priced. None of
            // it writes a row, and none of it needs the header's key — the collection stamps the
            // foreign key itself.
            await this.expandBundles();
            // EVERY LINE'S PRODUCT IN THE CATALOG CACHE, reloaded once if any is missing (golive #301).
            // Subscription decisions, the company stamp, dimension tags and booking all read the
            // product from `OrdersEngine`; a product written outside this process since it started
            // was invisible to all of them. One reload here serves the whole save.
            await OrdersEngine.Instance.EnsureProducts(
                this.Lines.Items.map((l) => l.ProductID),
                this.ContextCurrentUser as UserInfo,
                this.ProviderToUse as unknown as IMetadataProvider,
            );
            const decisions: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine> =
                booking ? await this.decideSubscriptions() : new Map();
            // Ahead of pricing, so an ordinary line on a reversal order is taxed at the address the
            // order will show. Reversal lines take their tax from their origin and ignore it.
            await this.inheritReversalAddresses();
            await this.prepareLines(decisions);

            // THE ADDRESS AS SOLD, copied onto the order at the first confirm (golive #263).
            //
            // HERE, before either line write below: a draft's existing lines are written while the
            // header is still Draft, and `trg_OrderLine_ImmutableAfterConfirm` (51016) refuses the
            // line snapshot once the header is Confirmed. Inside the transaction, so it reads the same
            // Address rows the tax resolution in `prepareLines` just read.
            if (booking) await this.stampAddressSnapshots('confirm');
            else if (this.IsBookedOrder) await this.stampAddressSnapshots('fill');

            // CONFIRM-AFTER-DRAFT: the lines already exist. `prepareLines` just prorated them
            // (membership qty 1 → 0.3836). If the header flips to Confirmed first, trigger 51003
            // freezes Quantity/LineTotal* and the UPDATE rolls back inside INSERT-EXEC — the
            // error that names neither the line nor the rule. Write those updates WHILE the
            // header is still Draft. A brand-new confirm INSERTs lines after the header; the
            // trigger is UPDATE/DELETE only, so that path is safe.
            const headerAlreadyPersisted = this.IsSaved;
            if (booking && headerAlreadyPersisted) {
                await this.persistPreparedLines(options, decisions);
            }

            if (booking) {
                this.stampConfirmation();
            }
            if (!headerAlreadyPersisted && !this.OrderNumber) {
                this.OrderNumber = await this.assignOrderNumber();
            }

            const savedHeader = await super.Save({ ...options, SkipRelatedCollections: true });
            if (!savedHeader) {
                throw new Error(
                    `Failed to save order header: ${this.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }

            if (!headerAlreadyPersisted || !booking) {
                await this.persistPreparedLines(options, decisions);
            }

            // THE PRICE THE CALLER WAS SHOWN STILL HOLDS — checked here, inside the transaction,
            // where the real gross already exists.
            //
            // The lines are written by now, so `trg_OrderLine_RollupTotals` has maintained
            // OrderHeader.TotalGross from what actually landed rather than from anything this
            // process computed. Throwing rolls the whole booking back: no journal entries, no
            // subscription, no sequence number consumed.
            //
            // Half a penny is the tolerance for the same reason it is elsewhere in this codebase:
            // the money columns are DECIMAL(18,2), so a penny is the unit of account and anything
            // finer is an artefact of summing in binary floating point.
            if (this.ExpectedGrossTotal != null) {
                const actual = (await this.readBalanceFromRow()).TotalGross ?? 0;
                if (Math.abs(actual - this.ExpectedGrossTotal) >= 0.005) {
                    throw new Error(
                        `The order total changed before it was confirmed: you were shown ` +
                            `${this.ExpectedGrossTotal.toFixed(2)} and it now comes to ${actual.toFixed(2)}. ` +
                            `Nothing has been booked. Review the order and confirm again.`,
                    );
                }
            }

            await this.saveCheckoutAnswers(options);

            if (booking) {
                const lines = await this.loadLinesForBooking();

                // A LINE BOOKED BELOW ITS ENGINE PRICE WITH NO APPROVED CONCESSION IS RECORDED FOR
                // FINANCE (golive #279). The gate above refuses most of these; this catches the ones
                // that book anyway — see `raisePriceBelowEngineExceptions`. Here, once every line is
                // written and priced, and inside the transaction: a raise that fails rolls the
                // booking back rather than losing the exception.
                await this.raisePriceBelowEngineExceptions(lines);
                // A SUBSCRIPTION SOLD FOR A LENGTH OTHER THAN ITS TYPE'S TERM is recorded for finance
                // too (golive #338), on the same terms: refuses nothing, fails the booking if the raise
                // fails.
                await this.raiseTermLengthExceptions(lines, decisions);

                // THE SCHEDULE MUST TIE (plan §4.3). Per company, the instalments must sum to exactly
                // what the lines just landed as — checked here, inside the transaction, because the
                // per-company gross does not exist until the lines are written. Throwing rolls the
                // whole confirm back: no journal entries, no subscription, no sequence number spent.
                // An order with no schedule rows has nothing to check and books exactly as before.
                const scheduleRows = await this.verifyScheduleTies(lines);
                // AND IT MUST NOT FALL DUE BEFORE A TERM THE CONFIRM MOVED (golive #467). Before
                // `issueDueInstalments`, which would otherwise invoice those rows today.
                this.refuseInstalmentsBeforeMovedTerms(lines, decisions, scheduleRows);

                // Subscriptions before booking: a term must exist so recognition entries can anchor
                // to it (D46) and use its anchored/prorated window rather than raw line dates.
                // EACH REVERSING LINE'S ORIGIN, READ ONCE (Andrew, #237). Cadence, credit memo,
                // entitlements and the schedule all need it, and four reads per line was four
                // chances to see the origin in four different states.
                const reversals = await this.loadReversalContexts(lines);
                const subs = await this.materializeSubscriptions(lines, decisions, reversals, options);
                await this.bookLines(lines, options, subs, scheduleRows, reversals);
                this.adoptBookedLineState(lines);

                // ISSUE WHAT IS ALREADY DUE (D92). A company billed by instalment books no value at
                // confirm — except the instalments whose due date has already arrived, usually the
                // first. Those are billed now, through the SAME act a person triggers later, so the
                // document number, the stamps and the entry are identical whichever route issued
                // them. Inside this transaction: a confirm that fails must leave no invoiced row.
                //
                // AFTER bookLines, deliberately. Booking is what puts an up-front line's revenue on
                // the ledger, and rule 1 reads BilledToDate, so issuing first would price the
                // contra split against a total that the same confirm is about to change.
                await this.issueDueInstalments(scheduleRows);
                await this.createInitialPayment(options);

                // ENTITLEMENTS LAST, and INSIDE this transaction (D27/D76).
                //
                // Last because it needs everything above: persisted lines to point at, terms for a
                // subscription-scoped validity window, and — for `OnPaidInFull` timing — the balance
                // that `createInitialPayment` has just moved.
                //
                // Inside, because access and the receivable are the same decision. An order that
                // booked revenue and failed to grant access has charged for nothing; one that granted
                // access without booking has given something away. So a failure here rolls the confirm
                // back rather than being logged and shrugged at.
                await this.grantEntitlements(lines, subs, options);

                // And the mirror: a returned line takes its access with it, unless the reversal credits money only
                // (D20: a gateway refund of a renewal, which is not a cancel).
                await this.settleAccessForReversals(lines, reversals, options);

                // What a return had not yet been invoiced for comes off the origin's instalments
                // (#661). Before the cancel below, which withdraws them all on a whole-order return:
                // the reductions are measured against the instalments as they stand.
                await this.reduceOriginSchedules(lines, reversals, options);
                this.adoptBookedLineState(lines);

                // A reversed order stops billing (D92 §6). Inside, for the same reason as the two
                // above: an order that credits the customer back and keeps invoicing them every
                // quarter has done half a reversal, and the half that is left is the half that
                // takes money.
                await this.cancelOriginInstalments(lines, reversals, options);

                // GIFT CARDS, alongside entitlements and for the same reason. Selling a gift card
                // that never mints an instrument has taken money for nothing, so a failure here
                // rolls the confirm back rather than being logged. Handles both directions: an
                // ordinary line issues, a reversal line voids what the origin issued.
                await this.issueGiftCards(lines, options);

                // A FULLY RETURNED SUBSCRIPTION LINE ENDS ITS TERM, and the subscription once nothing
                // else keeps it open (golive #379). Without this the subscription stayed Active after its
                // order came back, and the customer's next order for the product became its next term.
                await this.cancelReturnedSubscriptions(lines, reversals);

                // A RETURN SETTLES WHAT IT REVERSES (golive #379): its credit pays down the origin's
                // open balance, so neither order is left showing money owed or held. Last, once every
                // write above has moved the rollups it reads.
                await this.netCreditAgainstOrigin(lines, reversals);
            }

            // LAST WRITE WINS, AND THE DATABASE DID THE LAST WRITE.
            //
            // Everything above that touched a line or a payment moved a rollup the triggers own, and
            // `this` has not heard about any of it — the header was written before the lines existed.
            // Adopt the row's values before the transaction closes, or the entity handed back to the
            // caller carries a NULL Balance that renders as a dash and erases itself on the next save.
            await this.refreshRolledUpTotals();

            // THE OUTBOUND EVENT, LAST AND INSIDE (#293). Written in this transaction so it exists
            // exactly when the confirm commits; sent after it, by the dispatcher. First confirm only:
            // `booking` is false on every later save of a confirmed order, so a re-save never fires.
            // Sales only, renewals included: a return, cancellation, amendment or credit is not a
            // purchase, and its effect on access reaches consumers as GrantStatusChanged.
            if (booking && this.OrderType === 'Sale') await this.recordOrderConfirmedEvent(options);

            await dbProvider.CommitTransaction();
            // A REQUESTED DISCOUNT IS CONSUMED BY THE SAVE THAT APPLIED IT. Its adjustment row and the
            // line's stored discount now carry it, and the next walk starts from those. Left in place, a
            // second save of this object (the confirm after a draft) granted it again. Cleared only once
            // committed, so a save that rolls back can be retried with the same requests.
            this._manualDiscounts = [];
            // A REQUESTED CHARGE IS CONSUMED BY THE SAVE THAT APPLIED IT. Its rows now carry it: a
            // stated tax is read back from them by `statedTaxForRePricing`, and any other charge keeps
            // its rows and its line's `ChargeAmount`, which a walk that does not see it leaves alone.
            // Left in place, a second save of this object (the confirm after a draft) wrote the
            // charge again and booking credited it twice. Cleared only once committed, so a save
            // that rolls back can be retried with the same requests.
            this._charges = [];
            // A REMOVED LINE IS CONSUMED BY THE SAVE THAT DELETED IT. `deleteRemovedLines` issued the
            // deletes itself, and the header save skips collections, so MJ clears `Lines.Removed` only
            // when an embed happens to turn that save into a graph save. Left in place, the removal
            // kept `Lines.Dirty` true: every later save of this object took the full line walk, and a
            // confirm on a collection that was built rather than loaded asked `Lines.Load()` to
            // discard it, which MJ refuses (#1045). Cleared only once committed, so a save that rolls
            // back can be retried with the same removals.
            this.Lines.AcceptChanges();
            return true;
        } catch (err) {
            LogError(`OrderEntityServer.Save failed for order ${this.OrderNumber ?? this.ID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after OrderEntityServer.Save error: ${rollbackErr}`);
            }
            // Surface WHY. Without this the caller gets a bare `false` and `LatestResult` still
            // holds the header's SUCCESSFUL save — so a subscription rule rejection or an
            // unresolvable GL account reads as "it just didn't work". The UI, the API and the
            // integration suite all need the reason; the log is not a return value.
            if (booking) {
                this.restoreConfirmationStamp(priorConfirmationStamp);
            }
            this.RegisterResultHistoryEntry(this.buildFailureResult(err));
            return false;
        } finally {
            this.bookingInFlight = false;
            this.confirmationStamped = false;
            this.addressSnapshotsStamped = false;
        }
    }

    /**
     * Turn a thrown booking error into the `BaseEntityResult` a caller can read off `LatestResult`.
     * The message is the error's own text — GLAccountResolver and SubscriptionBehavior both write
     * messages meant for a human, so passing them through beats a generic "save failed".
     */
    private buildFailureResult(err: unknown): BaseEntityResult {
        const result = new BaseEntityResult();
        result.Success = false;
        result.Type = this.IsSaved ? 'update' : 'create';
        result.Message = err instanceof Error ? err.message : String(err);
        // Do not also set `Error` to the same Error — CompleteMessage concatenates
        // Message + Error.message and the user sees the refusal twice.
        result.OriginalValues = this.Fields.map(f => ({ FieldName: f.Name, Value: f.OldValue }));
        result.NewValues = this.Fields.map(f => ({ FieldName: f.Name, Value: f.Value }));
        result.StartedAt = new Date();
        result.EndedAt = new Date();
        return result;
    }

    /**
     * Resolve and store this order's due date, walking the terms rungs (D83).
     *
     * A STATED DUE DATE IS LEFT ALONE. `PaymentTermsBehavior` reports whether the answer came from
     * the caller, and a stated date is never recomputed — that is how a contracts app supplies terms
     * Orders has no way to derive, and how a negotiated date survives the next save.
     *
     * The resolved TERMS are recorded alongside the date when the order did not name them, so the
     * invoice can print "Net 30" rather than inferring it back out of an interval.
     *
     * A failure here does not fail the confirm. Booking is the irreversible step and money has
     * already moved in the ledger; refusing it because a lookup could not be read would be a far
     * worse outcome than an order that falls back to due-on-receipt and says so in the log.
     *
     * Public so `Orders.SpawnRenewals` can settle the terms on its order before it states the renewal's
     * due date, the day before the new term starts (golive #477). A renewal DRAFT
     * passes the terms of the order it renews (`PriorPaymentTermsTypeID`), which answer only when
     * the customer has no terms of their own (golive #477).
     */
    public async resolveDueDate(options: { PriorPaymentTermsTypeID?: string | null } = {}): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const orderDate = this.OrderDate ? new Date(this.OrderDate).toISOString().slice(0, 10) : null;
        if (!orderDate) return;

        try {
            await LoadOrdersEngine(provider, user);
            const terms = new Map(
                OrdersEngine.Instance.PaymentTermsTypes.map((t) => [
                    String(t.ID).toLowerCase(),
                    { PaymentTermsTypeID: String(t.ID), NetDays: t.NetDays ?? null },
                ]),
            );

            const [customerTerms, companyDefault] = await Promise.all([
                this.customerPaymentTerms(provider, user),
                this.companyDefaultTerms(provider, user, terms),
            ]);

            const resolution = ResolveDueDate({
                // `OldValue` is what is on disk. On the confirm save the caller may have set a date
                // moments ago, so the CURRENT value is what "stated" means here.
                StatedDueDate: this.DueDate ? new Date(this.DueDate).toISOString().slice(0, 10) : null,
                StatedPaymentTermsTypeID: this.PaymentTermsTypeID ?? null,
                OrderDate: orderDate,
                CompanyID: this.CompanyID ?? null,
                CustomerTerms: customerTerms,
                PriorOrderTerms: options.PriorPaymentTermsTypeID ? (terms.get(options.PriorPaymentTermsTypeID.toLowerCase()) ?? null) : null,
                CompanyDefault: companyDefault,
                TermsByID: terms,
            });

            if (resolution.WasStated) return;
            if (resolution.DueDate) this.DueDate = new Date(resolution.DueDate);
            if (resolution.PaymentTermsTypeID) {
                this.PaymentTermsTypeID = resolution.PaymentTermsTypeID;
            }
        } catch (err) {
            LogError(
                `Order ${this.OrderNumber ?? this.ID}: could not resolve payment terms (${err}). ` +
                    `The order is due on receipt; configure CustomerPaymentTerms or the selling company's ` +
                    `default terms to change that.`,
            );
            if (!this.DueDate) this.DueDate = new Date(orderDate);
        }
    }

    /** This buyer's negotiated terms, joined to their net days. */
    private async customerPaymentTerms(provider: IMetadataProvider, user: UserInfo): Promise<CustomerTermsFacts[]> {
        const orgID = this.BillToOrganizationID;
        const personID = this.BillToPersonID;
        if (!orgID && !personID) return [];

        const clause = orgID
            ? `OrganizationID = '${RequireUUID(orgID, 'BillToOrganizationID')}'`
            : `PersonID = '${RequireUUID(personID as string, 'BillToPersonID')}'`;

        const rv = new RunView(provider as unknown as IRunViewProvider);
        const result = await rv.RunView<{
            PaymentTermsTypeID: string;
            CompanyID: string | null;
            StartedAt: string | null;
            EndedAt: string | null;
            Status: string;
        }>(
            {
                EntityName: CUSTOMER_PAYMENT_TERMS_ENTITY,
                ExtraFilter: `${clause} AND Status = 'Active'`,
                // ORDER IS PART OF THE CONTRACT, not a convenience. `BestCustomerTerms` picks the
                // most recently started row, and without an ORDER BY the rows arrive in whatever
                // order the engine chooses — so a bug that simply kept the FIRST row would give the
                // right answer or the wrong one depending on the plan, and a test could pass twice
                // and fail on the third run. Oldest first makes "keep the first" always wrong, which
                // is what makes the guard against it meaningful.
                OrderBy: 'StartedAt',
                ResultType: 'simple',
            },
            user,
        );
        if (!result?.Success) return [];

        const byID = new Map(OrdersEngine.Instance.PaymentTermsTypes.map((t) => [String(t.ID).toLowerCase(), t]));
        return (result.Results ?? []).map((row) => ({
            PaymentTermsTypeID: row.PaymentTermsTypeID,
            NetDays: byID.get(String(row.PaymentTermsTypeID).toLowerCase())?.NetDays ?? null,
            CompanyID: row.CompanyID ?? null,
            StartedAt: row.StartedAt ? new Date(row.StartedAt).toISOString() : null,
            EndedAt: row.EndedAt ? new Date(row.EndedAt).toISOString() : null,
            Status: row.Status,
        }));
    }

    /**
     * The selling company's default terms — the last step of the due-date walk before "due on
     * receipt" (D83).
     *
     * Reads `OrderCompanyPolicy`, NOT accounting's `AccountingCompanyProfile`.
     *
     * It used to read the latter, and accounting removed that column (their issue #22) on grounds
     * this codebase agrees with: accounting records what was owed and when, but deciding WHEN AN
     * ORDER IS DUE is a selling decision, so the default belongs to the app that makes it. Orders
     * kept reading the removed column, so every order whose customer had no negotiated terms failed
     * the walk with `Invalid column name 'DefaultPaymentTermsTypeID'` — six integration checks, and
     * in production the entire company-default step.
     *
     * `OrderCompanyPolicy` is the right home and needed no new table: it is already the per-company
     * orders policy row, IS-A `__mj.Company` so its ID *is* the company ID, and a company with no
     * row simply takes the defaults — which here means falling through to due on receipt.
     */
    private async companyDefaultTerms(
        provider: IMetadataProvider,
        user: UserInfo,
        terms: Map<string, { PaymentTermsTypeID: string; NetDays: number | null }>,
    ): Promise<{ PaymentTermsTypeID: string; NetDays: number | null } | null> {
        if (!this.CompanyID) return null;
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const result = await rv.RunView<{ DefaultPaymentTermsTypeID: string | null }>(
            {
                EntityName: ORDER_COMPANY_POLICY_ENTITY,
                ExtraFilter: `ID = '${RequireUUID(this.CompanyID, 'CompanyID')}'`,
                ResultType: 'simple',
            },
            user,
        );
        const id = result?.Results?.[0]?.DefaultPaymentTermsTypeID;
        return id ? (terms.get(String(id).toLowerCase()) ?? null) : null;
    }

    /**
     * Refuse an illegal status move BEFORE this save does anything, and say why.
     *
     * ONLY the lifecycle verdict is asked here, deliberately. `super.Save()` runs the full
     * `Validate()` later, and that is the right place for the rest of it: `Validate()` includes the
     * generated NOT NULL field checks, and `OrderNumber`, `Company` and every line's `UnitPrice` are
     * populated BY this save — minted from the sequence, or resolved by the pricing walk below. An
     * attempt to run all of `Validate()` up front refused every confirm in the suite with
     * "Order Number cannot be null", on fields the save was about to fill in.
     *
     * The transition check has no such dependency: it reads the persisted `Status` against the new
     * one, and both are known before anything runs. Asking it here is what makes integration check
     * OS4 hold — a refused move must change nothing on disk and book nothing, and by the time
     * control reaches `super.Save()` this method has already priced lines, decided promotions and
     * charges, minted an order number and posted journal entries.
     *
     * The booking rules that DO need the full record — a payer, something to book — live on
     * `OrderHeaderEntity.Validate()` and fire inside `super.Save()`, where `bookingInFlight` keeps
     * `willBookOnThisSave()` answering true even though `ConfirmedAt` has just been stamped.
     *
     * Reports through `LatestResult`, the same shape every other refusal on this path uses, so a
     * caller gets the reason rather than a bare `false`.
     */
    private passesStatusTransition(): boolean {
        const verdict = this.statusTransitionVerdict();
        if (verdict.Allowed) return true;

        this.RegisterResultHistoryEntry(
            this.buildFailureResult(new Error(this.statusTransitionRefusal(verdict))),
        );
        return false;
    }


    /**
     * Refuse the confirm while a concession on this order awaits a decision, or a line's typed price
     * gives away value no approved concession covers (golive #222). The order itself saves; only
     * the move to Confirmed waits, so the work is kept and the concession stays visible as a queue.
     */
    private async passesConcessionGate(): Promise<boolean> {
        const problems = await this.concessionGateProblems();
        if (problems.length === 0) return true;

        this.RegisterResultHistoryEntry(
            this.buildFailureResult(
                new Error(
                    `Order ${this.OrderNumber ?? ''} cannot be confirmed yet: ${problems.join('; ')}. A concession ` +
                        `must be approved before the customer is committed to it.`,
                ),
            ),
        );
        return false;
    }

    /**
     * Ask the host's order-line edit veto about every saved line this save would delete (#799).
     *
     * The line's own `Delete()` asks too, but it runs inside the save's transaction, where a refusal
     * could only surface as a thrown "Failed to delete removed order line" with the vetoer's words
     * buried in it. Asking here, before the transaction, fails the save with those words as its
     * message. A bundle's components count: `deleteRemovedLines` deletes them with the bundle.
     *
     * Not while booking: that is Orders confirming its own order, which the line loop exempts too.
     */
    private async passesRemovalVeto(): Promise<boolean> {
        const veto = HostOrderLineEditVeto();
        if (!veto || !this.ID || !this.Lines.Removed.length) return true;

        const removed = new Set(this.Lines.Removed);
        for (const parent of this.Lines.Removed) {
            for (const child of DescendantLines(parent, this.Lines.Items)) removed.add(child);
        }
        const refusals: string[] = [];
        for (const line of removed) {
            if (!line.IsSaved || !line.ID) continue;
            const refusal = await ResolveOrderLineEditRefusal(
                veto,
                {
                    OrderHeaderID: this.ID,
                    OrderLineID: line.ID,
                    Kind: 'delete',
                    ContextUser: this.ContextCurrentUser ?? null,
                },
                'Nothing was deleted.',
            );
            if (refusal) refusals.push(`Line ${line.LineNumber ?? ''}: ${refusal}`);
        }
        if (!refusals.length) return true;

        this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusals.join('; '))));
        return false;
    }

    /**
     * What the concession gate would refuse this order's confirm for, without confirming (golive #340).
     * Writes nothing. Loads the saved lines first when they are not in memory, so a freshly loaded
     * order is judged on the lines confirm would book. `Orders.ConfirmReadiness` answers with this.
     */
    public async PreviewConcessionProblems(): Promise<string[]> {
        if (this.IsSaved && !this.Lines.IsLoaded) await this.Lines.Load();
        // The same marks confirm reads: a draft the renewal pass left is judged on the pass's own
        // prices here too, or the form's Confirm stays disabled on an order the save would book.
        await this.loadPersistedRenewalMarks();
        return this.concessionGateProblems();
    }

    /** The gate's problems, one clause each as `FindUnapprovedConcessions` words them. None without a context user. */
    private async concessionGateProblems(): Promise<string[]> {
        const user = this.ContextCurrentUser;
        if (!user) return [];
        return FindUnapprovedConcessions(
            this.IsSaved ? this.ID : null,
            this.concessionLineFacts(),
            true,
            this.ProviderToUse as unknown as IMetadataProvider,
            user,
        );
    }

    /**
     * Refuse a write of `Origin` that no system process made (./SystemOrderOrigin.ts). Applies with or
     * without review switched on: an Origin written while review was off would be trusted once it is on.
     */
    private passesOriginGuard(): boolean {
        const stored = this.GetFieldByName('Origin')?.OldValue;
        const refusal = OriginWriteRefusal({
            IsSaved: this.IsSaved,
            Origin: this.Origin ?? null,
            StoredOrigin: typeof stored === 'string' ? stored : null,
            MarkedBySystem: IsSystemOriginWrite(this),
        });
        if (!refusal) return true;
        this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusal)));
        return false;
    }

    /**
     * Refuse caller writes to `ConfirmedAt` or `ConfirmedByUserID` before any booking or review work runs (#915, #969).
     * On a booking save, `ConfirmedByUserID` sent by a graph payload is overwritten by `stampConfirmation()`,
     * whereas `ConfirmedAt` set by a caller is always refused.
     */
    private passesConfirmationStampGuard(): boolean {
        if (this.confirmationStamped) return true;
        const booking = this.willBookOnThisSave();
        for (const name of ['ConfirmedAt', 'ConfirmedByUserID'] as const) {
            if (name === 'ConfirmedByUserID' && (booking || this.MoneyLocked)) continue;
            if (this.safeFieldDirty(name)) {
                this.RegisterResultHistoryEntry(
                    this.buildFailureResult(
                        new Error(`${name} is stamped by the server when the order is confirmed and cannot be set directly.`),
                    ),
                );
                return false;
            }
        }
        return true;
    }

    private safeFieldDirty(name: string): boolean {
        if (Array.isArray((this as { Fields?: unknown }).Fields)) {
            const found = this.Fields.find((f) => f.Name === name);
            if (found) return found.Dirty === true;
        }
        try {
            return this.GetFieldByName(name)?.Dirty === true;
        } catch {
            return false;
        }
    }

    /**
     * Refuse the confirm while the order's review is outstanding, and send an order that hit a review
     * trigger with no review to one (golive #320 §5). Like the concession gate, a refusal refuses the
     * whole save, not only the move to Confirmed: nothing else the save carried is written either. A
     * save with no context user is not reviewed: there is nobody to route the review as, and the
     * processes that save without one are not direct entry.
     */
    private async passesOrderReviewGate(): Promise<boolean> {
        const user = this.ContextCurrentUser;
        if (!user) return true;
        const refusal = await CheckOrderReviewAtConfirm(this.reviewOrderInput(), {
            Provider: this.ProviderToUse as unknown as IMetadataProvider,
            User: user,
        });
        if (!refusal) return true;
        this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusal)));
        return false;
    }

    /** Refuse a confirm of an order with no deal by a user outside the NoDealConfirmRoles setting (golive #390). */
    private async passesNoDealConfirmGate(): Promise<boolean> {
        const user = this.ContextCurrentUser;
        if (!user) return true;
        const refusal = await CheckNoDealConfirm(this.reviewOrderInput(), {
            Provider: this.ProviderToUse as unknown as IMetadataProvider,
            User: user,
        });
        if (!refusal) return true;
        this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusal)));
        return false;
    }

    /**
     * A save of an unconfirmed order that changes its bill-to, company, prices or service dates sends a
     * deal-created or already-reviewed order (back) to review, and an edit to a renewal's carried-forward
     * price sends any order there (golive #320 §5). Refuses the save only when such a review could not be
     * raised.
     */
    private async passesOrderReviewOnChange(): Promise<boolean> {
        const user = this.ContextCurrentUser;
        if (!user || !this.IsSaved) return true;
        const savedStatus = String(this.GetFieldByName('Status')?.OldValue ?? this.Status ?? '');
        if (!IsEditable(savedStatus)) return true;

        const change: OrderReviewChangeFacts = {
            HeaderFieldsChanged: REVIEWED_HEADER_FIELDS.filter((f) => this.GetFieldByName(f)?.Dirty === true),
            // A renewal line still at the price the renewal pass wrote is not a hand edit (golive #304).
            LinesChanged: this.Lines.Items.filter((line) => line.IsSaved && !this.isUneditedRenewalPrice(line))
                .map((line) => ({
                    LineNumber: line.LineNumber ?? null,
                    Fields: REVIEWED_LINE_FIELDS.filter((f) => line.GetFieldByName(f)?.Dirty === true),
                    RenewsSubscriptionID: line.RenewsSubscriptionID ?? null,
                }))
                .filter((line) => line.Fields.length > 0),
            LinesAdded: this.Lines.Items.filter((line) => !line.IsSaved && !line.ParentOrderLineID && !line.ReversesOrderLineID).length,
            LinesRemoved: this.Lines.Removed.filter((line) => line.IsSaved).length,
        };
        if (change.HeaderFieldsChanged.length === 0 && change.LinesChanged.length === 0 && change.LinesAdded === 0 && change.LinesRemoved === 0) {
            return true;
        }
        const refusal = await CheckOrderReviewOnChange(this.reviewOrderInput(), change, {
            Provider: this.ProviderToUse as unknown as IMetadataProvider,
            User: user,
        });
        if (!refusal) return true;
        this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusal)));
        return false;
    }

    /** The order as the review reads it (golive #320 §5). */
    private reviewOrderInput(): ReviewOrderInput {
        const items = this.Lines.Items;
        return {
            OrderHeaderID: this.IsSaved ? this.ID : null,
            OrderNumber: this.OrderNumber ?? null,
            Origin: this.Origin ?? null,
            ReversesOrderHeaderID: this.ReversesOrderHeaderID ?? null,
            Lines: this.concessionLineFacts().map((facts, i) => ({
                ...facts,
                ServicePeriodStart: ToISODate(items[i].ServicePeriodStart),
                ServicePeriodEnd: ToISODate(items[i].ServicePeriodEnd),
                RenewalPriceEdited: this.isEditedRenewalPrice(items[i]),
            })),
        };
    }

    /** True for a line the renewal pass priced in this object whose price has since been changed. */
    private isEditedRenewalPrice(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this._renewalPricedLines.has(line) && !this.isUneditedRenewalPrice(line);
    }

    /** The lines in memory as the concession gate and the order review read them, in `Lines.Items` order. */
    private concessionLineFacts(): ConcessionLineFacts[] {
        return this.Lines.Items.map((line) => ({
            ID: line.IsSaved ? line.ID : null,
            LineNumber: line.LineNumber ?? null,
            ParentOrderLineID: line.ParentOrderLineID ?? null,
            ReversesOrderLineID: line.ReversesOrderLineID ?? null,
            ProductID: line.ProductID,
            OrderHeaderID: this.IsSaved ? this.ID : null,
            Quantity: line.Quantity,
            UnitPrice: line.UnitPrice,
            ProductPriceID: line.ProductPriceID,
            DiscountPct: line.DiscountPct,
            RenewsSubscriptionID: line.RenewsSubscriptionID ?? null,
            // A renewal line's price is the renewal pass's own decision (golive #304), not a stated one.
            // A saved line whose product changed without a price edit is about to be re-priced (#907).
            PriceStated:
                !this.isUneditedRenewalPrice(line) &&
                !IsProductReplacedWithoutPriceEdit(line) &&
                (line.IsSaved || line.GetFieldByName('UnitPrice')?.Dirty === true || (line.UnitPrice ?? 0) > 0),
            LineTotalNet: line.IsRollupParent ? 0 : this.pendingLineNet(line),
        }));
    }

    /**
     * Record every line of this booking that is priced below its engine price with no Approved
     * concession covering it (finance exception type 4, golive #279). Refuses nothing.
     *
     * `passesConcessionGate` already holds most such confirms. What still books: a save with no
     * context user, which skips the gate; and a line the gate judged against state this save then
     * changed — it runs before bundle expansion, proration and pricing, and prices a saved order
     * against its header as last persisted, so a bill-to or order date changed in the confirming
     * save itself is not what it saw. This runs on the lines and header as booked.
     */
    private async raisePriceBelowEngineExceptions(lines: mjBizAppsOrdersOrderLineEntity[]): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser ?? null;
        await RaisePriceBelowEngineExceptions(
            {
                OrderHeaderID: this.ID,
                OrderNumber: this.OrderNumber ?? null,
                Lines: lines.map((line) => ({
                    ID: line.ID,
                    LineNumber: line.LineNumber ?? null,
                    ParentOrderLineID: line.ParentOrderLineID ?? null,
                    ReversesOrderLineID: line.ReversesOrderLineID ?? null,
                    ProductID: line.ProductID,
                    OrderHeaderID: this.ID,
                    Quantity: line.Quantity,
                    UnitPrice: line.UnitPrice,
                    ProductPriceID: line.ProductPriceID,
                    DiscountPct: line.DiscountPct,
                    RenewsSubscriptionID: line.RenewsSubscriptionID ?? null,
                    PriceStated: !this.isUneditedRenewalPrice(line),
                    CompanyID: line.CompanyID,
                })),
                BusinessDay: () => BusinessDay(provider, user as UserInfo),
            },
            provider,
            user,
        );
    }

    /**
     * Record every subscription line of this booking whose stated period gives it a length other than
     * its type's term (golive #338). Refuses nothing; see `TermLengthExceptions`.
     */
    private async raiseTermLengthExceptions(
        lines: mjBizAppsOrdersOrderLineEntity[],
        decisions: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
    ): Promise<void> {
        const byID = new Map(lines.map((l) => [uuidKey(l.ID), l]));
        const stated: StatedLengthLine[] = [];
        for (const [pending, decided] of decisions) {
            const length = decided.Decision.StatedLength;
            const terms = decided.Decision.Terms;
            const line = pending.ID ? byID.get(uuidKey(pending.ID)) : undefined;
            if (!length || !terms?.length || !line) continue;
            stated.push({
                ID: line.ID,
                LineNumber: line.LineNumber ?? null,
                ProductName: decided.Product.Name,
                CompanyID: line.CompanyID,
                ProductID: line.ProductID,
                OrderHeaderID: this.ID,
                Quantity: line.Quantity,
                UnitPrice: line.UnitPrice,
                ProductPriceID: line.ProductPriceID,
                PriceStated: !this.isUneditedRenewalPrice(line),
                LineTotalNet: Number(line.LineTotalNet ?? 0),
                CoverageStart: terms[0].StartDate,
                CoverageEnd: terms[terms.length - 1].EndDate,
                Months: length.Months,
                TypeMonths: length.TypeMonths,
            });
        }
        if (stated.length === 0) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser ?? null;
        await RaiseTermLengthExceptions(
            {
                OrderHeaderID: this.ID,
                OrderNumber: this.OrderNumber ?? null,
                Lines: stated,
                BusinessDay: () => BusinessDay(provider, user as UserInfo),
            },
            provider,
            user,
        );
    }

    // ─── Booking ───────────────────────────────────────────────────────────────

    // `bookingInFlight` and `willBookOnThisSave()` moved to OrderHeaderEntity (both `protected`),
    // because the rules that consult them — must have a payer, must have something to book — are
    // decidable without the database and now run on both tiers.

    /**
     * WHEN AND BY WHOM this order was booked, written by the booking save and by nothing else.
     *
     * The confirmer is the save's context user, never a value the caller sent: a graph save overlays
     * the client's fields onto the row (`SaveEntityGraphOperation.rebuildRoot`), so a
     * `ConfirmedByUserID` arriving on the payload is overwritten here rather than trusted. The
     * finance exception review uses it to keep a person from clearing an exception raised against an
     * order they confirmed themselves (golive #279).
     *
     * A booking run by an unattended process records whichever user that process runs as — the
     * renewal job's user for a renewal, for instance. With no context user at all it records NULL
     * rather than failing the booking: a reader already has to treat NULL as "not known", because
     * every order booked before the column existed carries it.
     *
     * Once `ConfirmedAt` is set both are final: `ConfirmedByUserID` is refused at `Validate()`
     * (ORDER_HEADER_MONEY_FIELDS) and by trigger 51017.
     */
    protected stampConfirmation(): void {
        this.confirmationStamped = true;
        this.ConfirmedAt = new Date();
        this.ConfirmedByUserID = this.ContextCurrentUser?.ID ?? null;
    }

    /** Restore pre-stamp confirmation fields if the booking save throws and rolls back (#969). */
    private restoreConfirmationStamp(prior: ConfirmationStampState[]): void {
        // Value AND OldValue: the booking save may have re-baselined OldValue before it threw, and a
        // restored field left dirty would make a retry on this object fail the caller-stamp guard.
        for (const state of prior) {
            const field = this.Fields.find((f) => f.Name === state.Name);
            if (!field) continue;
            field.Value = state.Value;
            field.RestoreOldValue(state.OldValue);
        }
    }

    /** The two stamp fields as they stand before the booking save, for {@link restoreConfirmationStamp}. */
    private captureConfirmationStamp(): ConfirmationStampState[] {
        const fields = Array.isArray((this as { Fields?: unknown }).Fields) ? this.Fields : [];
        return fields
            .filter((f) => f.Name === 'ConfirmedAt' || f.Name === 'ConfirmedByUserID')
            .map((f) => ({ Name: f.Name, Value: f.Value, OldValue: f.OldValue }));
    }

    /**
     * Settle every line's money IN MEMORY. Writes nothing.
     *
     * EVERY in-memory decision happens before any row goes down. That ordering is forced rather
     * than tidy: a Confirmed line is frozen by trigger 51003, and because the CRUD procs run under
     * INSERT-EXEC, a trigger rollback raises 'Cannot use the ROLLBACK statement within an
     * INSERT-EXEC statement' — an error naming neither the line nor the rule it broke. So anything
     * that changes a line's money must be settled BEFORE the insert, not corrected after it.
     *
     * Split out of `savePendingLines` and hoisted ahead of the header save when `Lines` became a
     * related-record collection: MJ validates companions from the parent's save, so a line has to be
     * complete — `CompanyID` stamped, `UnitPrice` resolved, both NOT NULL and neither ever authored
     * by a caller — before that save runs, not after it.
     */
    private async prepareLines(
        decisions?: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
    ): Promise<void> {
        // Lines whose money came from the line they reverse (D16) rather than from the price table.
        // The pricing service is told to leave these alone.
        const settledFromOrigin = new Set<mjBizAppsOrdersOrderLineEntity>();
        this._settledTax = new Map();

        for (const line of this.Lines.Items) {
            // Scale the QUANTITY, not DiscountPct: a short first period is not a concession, and
            // routing it through the discount field would corrupt discount reporting and post the
            // difference to the Sales Discounts contra account, where it does not belong.
            // Rounded to 4dp — `OrderLine.Quantity`'s scale — so the stored value and any later
            // recomputation of the line total agree exactly.
            const decided = decisions?.get(line);
            const term = decided?.Decision.Term;
            if (term?.IsProrated && term.ProrationFactor != null) {
                line.Quantity = Math.round(line.Quantity * term.ProrationFactor * 1e4) / 1e4;
            }
            if (term) {
                if (term.StartDate) line.ServicePeriodStart = term.StartDate;
                // The end of the whole coverage: a line that states an end past its first term buys
                // several terms, and the line covers all of them (golive #338).
                const coverageEnd = CoverageEndOf(decided!.Decision);
                if (coverageEnd) line.ServicePeriodEnd = coverageEnd;
            }

            // Events carry their own service period — the event happens when it happens.
            await this.applyEventServicePeriod(line);

            // A REVERSAL is settled from its origin, not from the price table (D16). This must come
            // before pricing: `ComputeAmount` refuses a negative quantity outright — "which volume
            // band does -5 land in?" has no answer — so a reversal that reached the pricing engine
            // would fail there, with a message about quantity rather than about the return.
            const inheritedFromOrigin = await this.applyReversalOrigin(line);

            // Price after proration has settled the quantity — quantity bands and tiers are a
            // function of the quantity actually being bought, so pricing a pre-prorated quantity
            // would band on a number that never reaches the line.
            //
            // NOT for negative quantities. A negative line with no origin is refused by the line's
            // own validation, which names `ReversesOrderLineID` and tells the reader what would make
            // it legal — but pricing runs first and `ComputeAmount` throws about volume bands
            // instead, replacing a message that helps with one that does not.
            if (inheritedFromOrigin) settledFromOrigin.add(line);

            // The line's OWN derived fields — CompanyID from the product, and the computed totals.
            // Normally done inside `OrderLineEntityServer.Save()`; hoisted here for the same reason
            // the rest of this method is, so the line is complete before companion validation sees
            // it. Idempotent, so its own `Save()` re-deriving them below changes nothing.
            const serverLine = line as unknown as { PrepareForSave?: () => Promise<void> };
            if (typeof serverLine.PrepareForSave === 'function') {
                await serverLine.PrepareForSave();
            } else if (line.ISAParent) {
                const parentServerLine = line.ISAParent as unknown as { PrepareForSave?: () => Promise<void> };
                if (typeof parentServerLine.PrepareForSave === 'function') {
                    await parentServerLine.PrepareForSave();
                }
            }
        }

        // A BROWSER ASKS FOR CHARGES AND DISCOUNTS THROUGH THE COLLECTIONS, so drain them into the
        // request arrays before pricing runs. See `drainStagedPricingRequests` for why the rows are
        // consumed rather than saved as they arrive.
        await this.drainStagedPricingRequests();
        const standingDiscounts = await this.standingDiscountsForRePricing();
        const restatedTax = await this.statedTaxForRePricing();

        // PRICING, PROMOTIONS, CHARGES AND TAX — one call to the service that also answers
        // `Orders.PriceOrder`, so the number the screen shows and the number the ledger books come
        // from the same code rather than from two implementations that agree until they do not.
        const pricing = await new OrderPricingService({
            Provider: this.ProviderToUse as unknown as IMetadataProvider,
            User: this.ContextCurrentUser as UserInfo,
        }).Price(
            {
                OrderHeaderID: this.ID ?? null,
                CompanyID: this.CompanyID,
                BillToPersonID: this.BillToPersonID ?? null,
                BillToOrganizationID: this.BillToOrganizationID ?? null,
                OrderDate: this.OrderDate ?? null,
                ShipToAddressID: this.ShipToAddressID ?? null,
                Lines: [...this.Lines.Items],
                PromotionCodes: this.PromotionCodes.Codes,
                ManualDiscounts: this._manualDiscounts,
                Booking: this.willBookOnThisSave(),
                Charges: restatedTax.length ? [...this._charges, ...restatedTax] : this._charges,
                SettledTax: this._settledTax,
                StandingDiscounts: standingDiscounts,
            },
            settledFromOrigin,
        );

        this._unusableCodes = pricing.UnusableCodes;
        this._taxReasons = pricing.TaxReasons;
        this._priceComponents = pricing.PriceComponents;
        this._pendingPromotions = pricing.Promotions;
        this._pendingCharges = pricing.Charges;
    }

    /**
     * The non-promotion discount on each saved line, when this save re-decides the order's promotions.
     *
     * The codes ride the order object, so a draft saved with a code and then confirmed runs the
     * promotion engine twice. The confirm must REPLACE the draft's promotion rows rather than add a
     * second set, and keep what is not a promotion's: manual discounts are requests consumed once and
     * are not re-decided. Undefined, and nothing is replaced, when no code is presented, when the
     * order is new, or when its money is frozen.
     */
    private async standingDiscountsForRePricing(): Promise<Map<mjBizAppsOrdersOrderLineEntity, number> | undefined> {
        this._promotionsReDecidedFor = [];
        if (!this.PromotionCodes.Codes.length || !this.IsSaved || this.MoneyLocked) return undefined;
        const saved = this.Lines.Items.filter((line) => line.IsSaved);
        if (!saved.length) return undefined;

        const byID = await ReadStandingDiscounts(
            this.ID,
            saved.map((line) => line.ID),
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
        const out = new Map<mjBizAppsOrdersOrderLineEntity, number>();
        for (const line of saved) {
            const kept = byID.get(String(line.ID).toLowerCase());
            if (kept === undefined) continue;
            out.set(line, kept);
            this._promotionsReDecidedFor.push(line.ID);
        }
        return out.size ? out : undefined;
    }

    /**
     * The tax a caller stated on this saved order, as requests for this walk — see `ReadStatedTaxCharges`.
     *
     * The walk re-resolves tax on every save and the saver replaces the tax rows to match, so a stated
     * or overridden tax that is not restated is lost at the next save. A request in memory does not
     * survive a reload, so it is read back from the rows. Nothing on a new order, or on one whose
     * money is frozen, whose tax rows are never replaced.
     */
    private async statedTaxForRePricing(): Promise<RequestedCharge[]> {
        if (!this.IsSaved || this.MoneyLocked) return [];
        const lines = this.Lines.Items;
        if (!lines.some((line) => line.IsSaved)) return [];
        return ReadStatedTaxCharges(
            this.ID,
            lines.map((line) => (line.IsSaved ? line.ID : null)),
            [...this._settledTax.keys()].filter((line) => line.IsSaved).map((line) => line.ID),
            this._charges.map((c) => c.Code),
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
    }

    /**
     * Write the lines that `prepareLines` settled, plus the adjustment rows that need their keys.
     */
    /**
     * Write the adjustment and allocation rows once the lines have real IDs.
     *
     * These only ADD rows — the frozen line is never touched again, which is what keeps this clear
     * of the immutability trigger. A re-decided saved line has its earlier promotion rows removed
     * first, in `savePendingLines`.
     */
    private async writePromotionRecords(
        run: PromotionRunResult,
        persisted: mjBizAppsOrdersOrderLineEntity[],
    ): Promise<void> {
        if (!run.Applications.length) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        // Positional keys become real IDs.
        const applications = run.Applications.map((a) => ({
            ...a,
            OrderLineID: a.OrderLineID != null ? (persisted[Number(a.OrderLineID)]?.ID ?? null) : null,
        }));

        await WriteAdjustments(this.ID, applications, new Map(), [], user?.ID ?? null, provider, user);
    }

    /** Net for a line that has not been saved yet — mirrors OrderLineEntityServer's own formula. */
    private pendingLineNet(line: mjBizAppsOrdersOrderLineEntity): number {
        // Via LineGross for the same reason the other two sites do: a subscription sold
        // on a Flat rule must price its TERM at the flat amount, not at a re-multiplied
        // unit rate, or the term, the line and the journal entry disagree by pennies and
        // deferred revenue never clears to zero.
        return NetAfterDiscount(
            LineGross(Number(line.Quantity ?? 0), Number(line.UnitPrice ?? 0), this.resolvedExtendedFor(line)),
            Math.round(Number(line.DiscountPct ?? 0) * 1e4) / 1e4,
            Number(line.DiscountAmount ?? 0),
        );
    }

    /**
     * The exact extended amount a price rule computed for this line, if one did.
     *
     * `_priceComponents` is populated by the pricing pass in this same save, so this
     * is the authority for a line priced now. A line priced on an earlier save carries
     * its figure in `ExtendedAmount`, which the pricing walk has already cleared if the
     * line was edited past it.
     */
    private resolvedExtendedFor(line: mjBizAppsOrdersOrderLineEntity): number | null {
        return this._priceComponents.get(line)?.ExtendedAmount ?? line.ExtendedAmount ?? null;
    }

    /** Persist priced lines and the component/charge rows that need their IDs. */
    private async persistPreparedLines(
        options?: EntitySaveOptions,
        decisions?: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
    ): Promise<void> {
        // Before the lines save: saving them writes this save's zero-tax reason components, which a
        // later delete would take with the superseded rows.
        await this.deleteSupersededPriceComponents();
        await this.savePendingLines(options, decisions);
        await this.savePriceComponents(options);
    }

    /**
     * Delete a Draft or Quoted order with its lines and the rows its draft saves wrote (#843).
     *
     * `spDeleteOrderHeader` deletes only the header, and none of the foreign keys into it cascades,
     * so a draft with lines failed on FK_OrderLine_OrderHeader. The lines go the way a removed draft
     * line goes (`deleteLineDependents`, then the line, components before their bundle), then the
     * order-level rows a draft's save writes, then the header, in one transaction.
     *
     * A Confirmed or Voided order is refused: a booked order is corrected by a reversal order, and a
     * voided one is the record of that decision. Rows only booking or checkout writes (payment
     * intents, a checkout session's draft link, access overrides) are not deleted here; an order that
     * has them still fails on that row's foreign key.
     */
    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const status = String(this.GetFieldByName('Status')?.OldValue ?? this.Status ?? '');
        if (this.IsSaved && !IsEditable(status)) {
            this.RegisterResultHistoryEntry(
                this.buildDeleteFailure(
                    `Order ${this.OrderNumber ?? ''} is ${status}, so it cannot be deleted. Only a Draft or ` +
                        `Quoted order can be deleted; a confirmed order is corrected with a reversal order.`,
                ),
            );
            return false;
        }
        if (!this.IsSaved) return super.Delete(options);
        if (!this.passesCleanupRight('delete', EntityPermissionType.Delete)) return false;

        const dbProvider = this.ProviderToUse as unknown as DatabaseProviderBase;
        try {
            await dbProvider.BeginTransaction();
            await this.deleteDraftOrderRows();
            if (!(await super.Delete(options))) {
                await dbProvider.RollbackTransaction();
                return false;
            }
            await dbProvider.CommitTransaction();
            return true;
        } catch (err) {
            LogError(`OrderEntityServer.Delete failed for order ${this.OrderNumber ?? this.ID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after OrderEntityServer.Delete error: ${rollbackErr}`);
            }
            this.RegisterResultHistoryEntry(this.buildDeleteFailure(err instanceof Error ? err.message : String(err)));
            return false;
        }
    }

    /** {@link buildFailureResult}, typed as a delete. */
    private buildDeleteFailure(message: string): BaseEntityResult {
        const result = this.buildFailureResult(new Error(message));
        result.Type = 'delete';
        return result;
    }

    /** Every row a draft order's saves wrote that points at it, children before parents. See {@link Delete}. */
    private async deleteDraftOrderRows(): Promise<void> {
        const orderID = RequireUUID(this.ID, 'OrderHeaderID');
        const byOrder = `OrderHeaderID='${orderID}'`;

        const lines = await this.loadRowsForDelete<mjBizAppsOrdersOrderLineEntity>('MJ_BizApps_Orders: Order Lines', byOrder);
        for (const line of ChildLinesFirst(lines)) {
            await this.deleteLineDependents(line);
            if (!(await this.deleteAsCleanupUser(line))) {
                throw new Error(`Failed to delete order line ${line.LineNumber}: ${ExtractEntityErrorMessage(line)}`);
            }
        }

        // Order-level rows: concessions (payment terms), adjustments and charges with their
        // allocations, checkout answers and the payment schedule.
        await this.deleteRowsForDelete('MJ_BizApps_Orders: Order Concessions', byOrder);
        const adjustments = await this.loadRowsForDelete<BaseEntity>('MJ_BizApps_Orders: Order Adjustments', byOrder);
        if (adjustments.length) {
            await this.deleteRowsForDelete(
                'MJ_BizApps_Orders: Order Adjustment Allocations',
                `OrderAdjustmentID IN (${adjustments.map((a) => `'${RequireUUID(String(a.Get('ID')), 'OrderAdjustmentID')}'`).join(',')})`,
            );
            await this.deleteEach('MJ_BizApps_Orders: Order Adjustments', adjustments);
        }
        const charges = await this.loadRowsForDelete<BaseEntity>('MJ_BizApps_Orders: Order Charges', byOrder);
        if (charges.length) {
            await this.deleteRowsForDelete(
                'MJ_BizApps_Orders: Order Charge Allocations',
                `OrderChargeID IN (${charges.map((c) => `'${RequireUUID(String(c.Get('ID')), 'OrderChargeID')}'`).join(',')})`,
            );
            await this.deleteEach('MJ_BizApps_Orders: Order Charges', charges);
        }
        await this.deleteRowsForDelete('MJ_BizApps_Orders: Order Checkout Answers', byOrder);
        await this.deleteRowsForDelete('MJ_BizApps_Orders: Order Header Payment Schedules', byOrder);
    }

    private async loadRowsForDelete<T extends BaseEntity>(entityName: string, filter: string): Promise<T[]> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<T>(
            { EntityName: entityName, ExtraFilter: filter, ResultType: 'entity_object', MaxRows: DEPENDENT_ROW_CAP },
            this.cleanupUser(),
        );
        if (!result?.Success) {
            throw new Error(`Failed to read ${entityName} for order ${this.OrderNumber ?? ''}: ${result?.ErrorMessage ?? 'unknown error'}`);
        }
        const rows = result.Results ?? [];
        // A guard, not a page size: deleting the first thousand would fail the header's delete later.
        if (rows.length >= DEPENDENT_ROW_CAP) {
            throw new Error(
                `Order ${this.OrderNumber ?? ''} has ${DEPENDENT_ROW_CAP} or more ${entityName} rows; ` +
                    `refusing to delete it rather than clearing only part of them.`,
            );
        }
        return rows;
    }

    private async deleteRowsForDelete(entityName: string, filter: string): Promise<void> {
        await this.deleteEach(entityName, await this.loadRowsForDelete<BaseEntity>(entityName, filter));
    }

    private async deleteEach(entityName: string, rows: BaseEntity[]): Promise<void> {
        for (const row of rows) {
            // A concession goes with its draft order, decided or not, as it goes with a draft line.
            if ('WithdrawWithDraftLine' in row) (row as { WithdrawWithDraftLine: boolean }).WithdrawWithDraftLine = true;
            if (!(await row.Delete())) {
                throw new Error(
                    `Failed to delete ${entityName} for order ${this.OrderNumber ?? ''}: ${ExtractEntityErrorMessage(row)}`,
                );
            }
        }
    }

    /**
     * The user a draft's cleanup reads and deletes as, once {@link passesCleanupRight} has passed.
     *
     * The rows a removed draft line or a deleted draft order leaves behind — the line itself, its
     * price components, dimensions, concessions, adjustments and allocations — are written by
     * Orders' own saves and never edited by hand, so the business roles hold Create and Update on
     * them and not Delete. Deleting them as the signed-in user refused every line removal for those
     * roles (golive #461). The person's right is checked once, at the order, and the deletes that
     * follow are Orders' own. The change log names the system user as the deleter; the order's own
     * save names the person.
     */
    private cleanupUser(): UserInfo {
        const system = UserCache.Instance.GetSystemUser();
        if (!system) throw new Error('Deleting a draft order line needs the MJ system user, and the user cache does not hold it.');
        return system;
    }

    /** Delete `row` as {@link cleanupUser}, then give it back its own user. */
    private async deleteAsCleanupUser(row: BaseEntity): Promise<boolean> {
        const own = row.ContextCurrentUser;
        row.ContextCurrentUser = this.cleanupUser();
        try {
            return await row.Delete();
        } finally {
            row.ContextCurrentUser = own;
        }
    }

    /**
     * Whether the signed-in user may make this change at all, asked before the cleanup runs as the
     * system user. Removing a line needs Update on the order and on its lines; deleting a draft
     * order needs Delete on the order. A save with no saved line removed asks nothing.
     */
    private passesCleanupRight(verb: string, onOrder: EntityPermissionType): boolean {
        const removing = onOrder === EntityPermissionType.Update;
        if (removing && !this.Lines.Removed.some((line) => line.IsSaved)) return true;
        const user = this.ContextCurrentUser;
        const lineRight = () =>
            !!(this.ProviderToUse as unknown as IMetadataProvider).EntityByName(ORDER_LINE_ENTITY)?.GetUserPermisions(user!).CanUpdate;
        const allowed = !!user && this.CheckPermissions(onOrder, false) && (!removing || lineRight());
        if (allowed) return true;
        const message = `You do not have permission to ${verb} order ${this.OrderNumber ?? ''}. Nothing was changed.`;
        this.RegisterResultHistoryEntry(removing ? this.buildFailureResult(new Error(message)) : this.buildDeleteFailure(message));
        return false;
    }

    /**
     * Issue the deletes this save's line pass would otherwise never issue (golive #187).
     *
     * Only lines that reached the database are here to delete: a line added and removed in the same
     * editing session was dropped from `removed` at `Remove()` time by MJ itself, so this does not
     * re-invent that.
     *
     * Removing a line from a BOOKED order is already refused at validation
     * (`OrderHeaderEntity.refuseBookedMoneyEdits`, which counts `Lines.Removed`), so everything that
     * arrives here belongs to a draft. That is what keeps the dependent list below short.
     *
     * @returns whether any row was deleted — the caller re-reads the header's rollups when so,
     * because the delete moved them on the row. See the call site.
     */
    private async deleteRemovedLines(): Promise<boolean> {
        if (!this.Lines.Removed.length) return false;
        // A REMOVED BUNDLE TAKES ITS COMPONENTS WITH IT (#793). `OrderHeaderEntity.RemoveLine` does
        // this for the editor; a caller that removed only the bundle through `Lines.Remove` left its
        // components in the collection, still naming it through the non-cascading
        // FK_OrderLine_ParentOrderLine. They are removed here too, and every delete runs child first.
        for (const parent of [...this.Lines.Removed]) {
            for (const child of DescendantLines(parent, this.Lines.Items)) this.Lines.Remove(child);
        }
        const removed = ChildLinesFirst(this.Lines.Removed.filter((line) => line.IsSaved));
        if (!removed.length) return false;

        for (const line of removed) {
            await this.deleteLineDependents(line);
            /**
             * The same rule as the two save loops, for the same reason. Removing a line is a write to
             * it, and outside booking this loop is as likely to be a person on the deal workspace as
             * Orders itself — so the veto is asked. While booking it is Orders confirming its own
             * order, and a refusal there would block the close that creates the record being protected.
             *
             * `passesRemovalVeto` has already asked before the transaction opened and failed the save
             * with the vetoer's words (#799); a refusal here is only a vetoer that changed its answer
             * in between, and that throws.
             */
            const serverLine = line as unknown as { BypassExternalEditVeto?: boolean };
            serverLine.BypassExternalEditVeto = this.bookingInFlight;
            if (!(await this.deleteAsCleanupUser(line))) {
                throw new Error(
                    `Failed to delete removed order line ${line.LineNumber}: ${ExtractEntityErrorMessage(line)}`,
                );
            }
        }
        return true;
    }

    /**
     * Clear the rows that point at a removed draft line, so its own delete is not refused.
     *
     * `spDeleteOrderLine` is a bare `DELETE ... WHERE ID = @ID` and not one of the thirteen foreign
     * keys into `OrderLine` cascades, so a line that has been saved even once — which means it has
     * price components — cannot be deleted until these come out first.
     *
     * The list is only what a DRAFT line's own save path writes, child before parent. Subscriptions,
     * terms, entitlement grants, payment lines and gift-card accounts are all written at BOOKING,
     * and a booked order refuses removals outright, so they cannot be reached from here. An
     * `EventOrderLine` is an IS-A child rather than a dependent row, and `BaseEntity.Delete()`
     * already walks that chain itself.
     *
     * Deletes go through the entity so the change log sees them; the repo has no raw-DELETE
     * precedent and this is not the place to start one. They run as the system user — see
     * {@link cleanupUser}.
     */
    private async deleteLineDependents(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const filter = `OrderLineID='${RequireUUID(line.ID, 'OrderLineID')}'`;

        for (const entityName of REMOVED_LINE_DEPENDENT_ENTITIES) {
            const result = await rv.RunView<BaseEntity>(
                {
                    EntityName: entityName,
                    ExtraFilter: filter,
                    ResultType: 'entity_object',
                    MaxRows: DEPENDENT_ROW_CAP,
                },
                this.cleanupUser(),
            );
            const rows = result?.Results ?? [];
            // The cap is a guard, not a page size: silently deleting the first thousand and leaving
            // the rest would fail the line's own delete with an opaque FK error a row later.
            if (rows.length >= DEPENDENT_ROW_CAP) {
                throw new Error(
                    `Order line ${line.LineNumber} has ${DEPENDENT_ROW_CAP} or more ${entityName} rows; ` +
                        `refusing to delete it rather than clearing only part of them.`,
                );
            }
            for (const row of rows) {
                // A concession on a draft line goes with the line, decided or not: the line it priced
                // no longer exists, and the order has committed no customer to it.
                if ('WithdrawWithDraftLine' in row) row.WithdrawWithDraftLine = true;
                // An adjustment refuses a direct delete; it goes with the line it discounted.
                if ('RemovedByOrderSave' in row) row.RemovedByOrderSave = true;
                if (!(await row.Delete())) {
                    throw new Error(
                        `Failed to delete ${entityName} for removed order line ${line.LineNumber}: ` +
                            `${ExtractEntityErrorMessage(row)}`,
                    );
                }
            }
        }
    }

    private async savePendingLines(
        options?: EntitySaveOptions,
        decisions?: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
    ): Promise<void> {
        const pending = this._pendingPromotions;
        const charges = this._pendingCharges;

        const persisted: mjBizAppsOrdersOrderLineEntity[] = [];
        for (const line of this.Lines.Items) {
            const serverLine = line as unknown as { BypassBookedCheck?: boolean; BypassExternalEditVeto?: boolean };
            serverLine.BypassBookedCheck = true;
            /**
             * ONLY WHILE BOOKING, and the two flags part company here.
             *
             * `BypassBookedCheck` is safe to set unconditionally on this loop: it means "the booked-parent
             * rule already ran at the header", and it did. `BypassExternalEditVeto` means "this write is
             * Orders' own", and THIS LOOP CANNOT CLAIM THAT — it runs on any header save with dirty
             * lines, including one a person started from the deal workspace's Add/Remove buttons.
             *
             * Setting it unconditionally put golive#206 item 1's defect back on a different screen: the
             * deal form's grid refused a line on a locked deal while the workspace, one screen over,
             * saved the whole order and was never asked. Item 1 says "whichever screen or API path it
             * comes from".
             *
             * Booking is the case that genuinely is Orders' own work — the deal close confirms the order,
             * and the freeze is not in place yet when it does. Nothing at the header level runs the
             * external veto, so outside booking this loop has to let the line be asked.
             */
            serverLine.BypassExternalEditVeto = this.bookingInFlight;
            const saved = await line.Save(options);
            if (!saved) {
                throw new Error(
                    `Failed to save order line ${line.LineNumber}: ${ExtractEntityErrorMessage(line)}`,
                );
            }
            persisted.push(line);
        }
        await this.saveTaxReasons(persisted);
        await this.stampLineDimensions(persisted, decisions, options);
        // The lines are NOT emptied here any more. `this._lines = []` drained a staging buffer that
        // existed because the old wire format shipped a draft and discarded it. The collection is
        // declared `ClearAfterSave: false`, so it stays a live view of what was just persisted —
        // carrying the server-assigned keys — which is what a UI bound straight to `order.Lines`
        // needs, and what the caller gets back from a graph save.

        // The adjustment and charge rows need line IDs, so they follow the insert — but they only ADD
        // rows and never touch the frozen line again.
        // A PROMOTION RE-DECIDED ON A SAVED LINE REPLACES ITS EARLIER ROWS, for the reason tax does
        // below: the draft's own save wrote them, and this walk's would sit beside them. Only the
        // lines `standingDiscountsForRePricing` named, whose discount the walk restated without the
        // old promotion; manual discount rows stay.
        await this.deletePromotionRecords();
        if (pending) await this.writePromotionRecords(pending, persisted);
        // EXCEPT TAX, which this walk re-resolved for every line. A saved draft already holds the tax
        // rows its own save wrote; adding this walk's beside them credits the tax twice at booking
        // while the line's `LineTax` shows it once, and the confirm is refused as unbalanced. So the
        // earlier rows go first — even when this walk found no tax at all, since an order re-priced
        // to an exempt address owes none. Never on an order whose money is already frozen.
        if (!this.MoneyLocked) await this.deleteTaxRecords(persisted);
        if (charges) await this.writeChargeRecords(charges, persisted);
    }






    /** Remove the promotion rows an earlier save wrote for the re-decided lines — see `DeletePromotionAdjustments`. */
    private async deletePromotionRecords(): Promise<void> {
        const lineIDs = this._promotionsReDecidedFor ?? [];
        if (!lineIDs.length) return;
        await DeletePromotionAdjustments(
            this.ID,
            lineIDs,
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
        this._promotionsReDecidedFor = [];
    }

    /** Remove the tax rows an earlier save wrote for these lines — see `DeleteTaxCharges`. */
    private async deleteTaxRecords(persisted: mjBizAppsOrdersOrderLineEntity[]): Promise<void> {
        await DeleteTaxCharges(
            this.ID,
            persisted.map((line) => line.ID),
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
    }

    /** Write the charge and allocation rows once the lines have real IDs. */
    private async writeChargeRecords(
        result: ComputeChargesResult,
        persisted: mjBizAppsOrdersOrderLineEntity[],
    ): Promise<void> {
        if (!result.Charges.length) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        await WriteCharges(
            this.ID,
            result,
            (positional) => persisted[Number(positional)]?.ID ?? null,
            user?.ID ?? null,
            provider,
            user,
        );
    }

    /**
     * Create the grants this order's lines confer (D27/D76).
     *
     * Delegates entirely to `EntitlementEngine`; what lives here is the mapping from the order's own
     * entities to the structural shape the engine takes, plus the payment facts the timing rule needs.
     *
     * The payment facts are re-read from the row rather than trusted from memory: `createInitialPayment`
     * has just run, and the rollup triggers (D41) moved `AmountPaid`/`Balance` on the ROW without
     * telling this object. A payment-gated grant reading a stale balance would sit Suspended on an
     * order that is already paid. They come from the same loader the payment path re-decides with,
     * so a grant is born under the rule that will later move it.
     */
    private async grantEntitlements(
        lines: mjBizAppsOrdersOrderLineEntity[],
        subs: SubscriptionMaterialization,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        const asOf = await BusinessDay(provider, user);
        const payment = (await LoadOrderPaymentFacts([this.ID], provider, user, asOf)).get(this.ID.toLowerCase());
        if (!payment) {
            throw new Error(`Order ${this.OrderNumber ?? this.ID} could not be re-read to decide its entitlement grants.`);
        }

        await CreateEntitlementGrants(
            {
                ID: this.ID,
                // Not the `date`-column defect the other sites carry — `GrantedOn` becomes the
                // grant's `ValidFrom`/`ValidTo`, which are `DATETIMEOFFSET`. It is the same
                // INCONSISTENCY, though: with an order date the grant started at that day's
                // midnight, without one it started at whatever instant the confirm happened to run.
                OrderDate: await CalendarDayOrToday(this.OrderDate, provider, user),
                Payment: payment,
                ShipToPersonID: this.ShipToPersonID ?? null,
                ShipToOrganizationID: this.ShipToOrganizationID ?? null,
                BillToPersonID: this.BillToPersonID ?? null,
                BillToOrganizationID: this.BillToOrganizationID ?? null,
            },
            lines.map((l) => ({
                ID: l.ID,
                ProductID: l.ProductID,
                Quantity: Number(l.Quantity ?? 0),
                ShipToPersonID: l.ShipToPersonID ?? null,
                ShipToOrganizationID: l.ShipToOrganizationID ?? null,
                RenewsSubscriptionID: l.RenewsSubscriptionID ?? null,
                // Choices added to the line in this graph are the truth before they commit; a line
                // holding none here is left for the engine to read.
                Choices: l.Choices?.Count
                    ? l.Choices.Items.map((c) => ({ GroupKey: c.GroupKey, OptionValue: c.OptionValue }))
                    : undefined,
            })),
            subs.TermsByLine,
            provider,
            user,
            options,
        );
    }

    /**
     * Turn any bundle line into a parent plus its component children (D32/D41/D45).
     *
     * Delegates to `BundleEngine`; what lives here is making a fresh line entity the way this class
     * does, and giving the parent an ID before either row is written so the children can point at it
     * at INSERT time rather than through a later update the immutability trigger would refuse.
     */
    /**
     * Turn charge and adjustment rows a CLIENT staged into the engine's request arrays.
     *
     * ## Why this exists
     *
     * `Charges` and `Adjustments` are related-record collections so a browser can ask for a shipping
     * charge or an ad-hoc discount and have it cross the wire with the order. Before them these were
     * transient arrays only the server could fill, so once `OrderDraft` was deleted a promotion code
     * or a manual discount typed on screen showed up in the PRICE PREVIEW and then vanished at
     * confirm — the screen and the ledger disagreeing, silently, which is the one failure this app
     * spends most of its guard rails preventing.
     *
     * ## Why the staged rows are CONSUMED rather than saved as they arrive
     *
     * A staged row is a REQUEST, and it is not the same object as the record the engine writes. A
     * client can fill in three of a charge's fifteen fields — the type, an amount or rate, and a
     * reason for an override. `BasisAmount`, the per-line allocations, the tax jurisdiction and the
     * sequence are all decided by the pricing walk, and the allocations cannot even be written until
     * the lines have IDs. Letting the graph write the row as it arrived would put a half-formed
     * charge in the transaction and then need a second write to correct it — with a window in
     * between where the order carries a charge with no basis.
     *
     * So the rows are read as requests and removed, and `WriteCharges` / the promotion writer produce
     * the authoritative rows exactly as they always have. The engine is untouched by this change,
     * which matters: it is the part with 373 integration checks against it.
     *
     * On the way OUT the collections mean what they say — `Charges.Load()` on a saved order returns
     * what the engine decided. Request on the way in, record on the way out.
     */
    /**
     * Whether anything is waiting for the pricing walk that the LINES cannot reveal.
     *
     * The header-only shortcut asks whether the lines are dirty, which was the whole question while
     * charges and discounts could only be requested by a server-side caller that was confirming an
     * order anyway. A browser stages them on the collections instead, and staging one touches no
     * line — so opening a saved Draft, discounting a line and saving took the shortcut, skipped this
     * drain, and handed the staged row to `super.Save` as an ordinary related record: an
     * `OrderAdjustment` inserted with no authority, no allocation and no change to the line's
     * `DiscountAmount`, or refused outright by the table. The screen said the concession would apply
     * on save, and it did not.
     *
     * UNSAVED ROWS, not `Dirty`. `Dirty` is also true when a row the ENGINE wrote is edited or
     * removed, and those are not requests — the drain ignores them, and routing that save down the
     * full walk would re-price every line nobody touched. What this asks is exactly what
     * {@link drainStagedPricingRequests} consumes.
     */
    private hasStagedPricingRequests(): boolean {
        if (this._manualDiscounts.length > 0 || this._charges.length > 0) return true;
        return this.Adjustments.Items.some((a) => !a.IsSaved) || this.Charges.Items.some((c) => !c.IsSaved);
    }

    private async drainStagedPricingRequests(): Promise<void> {
        const staged = this.Charges.Items.filter((c) => !c.IsSaved);
        if (staged.length) {
            const codes = await this.chargeTypeCodesByID(staged.map((c) => c.ChargeTypeID));
            const requests: RequestedCharge[] = [];
            for (const row of staged) {
                const code = codes.get(String(row.ChargeTypeID ?? '').toLowerCase());
                if (!code) {
                    // Refused rather than dropped. A charge type that does not resolve is a request
                    // the customer will not be billed for, and silently ignoring it is how an order
                    // ships without its freight.
                    throw new Error(
                        `Charge type '${row.ChargeTypeID}' does not exist, so the charge cannot be applied.`,
                    );
                }
                requests.push({
                    Code: code,
                    Amount: row.Amount ?? null,
                    Rate: row.Rate ?? null,
                    OverrideReason: row.OverrideReason ?? null,
                    ...(row.IsOverridden ? { OverrideAmount: row.Amount ?? null } : {}),
                });
                this.Charges.Remove(row);
            }
            this._charges = [...this._charges, ...requests];
        }

        const stagedAdjustments = this.Adjustments.Items.filter((a) => !a.IsSaved);
        for (const row of stagedAdjustments) {
            // Only MANUAL adjustments can be staged. One naming a promotion is the engine's own
            // output being handed back to it, which would double the discount.
            if (row.PromotionID || row.PromotionCodeID) {
                throw new Error(
                    'A promotion adjustment cannot be supplied on an order — present the code and let ' +
                        'the engine decide whether it applies, to whom, and for how much.',
                );
            }
            this._manualDiscounts = [
                ...this._manualDiscounts,
                {
                    OrderLineID: row.OrderLineID ?? null,
                    Amount: row.Amount ?? null,
                    Reason: row.Reason ?? '',
                } as ManualDiscountRequest,
            ];
            this.Adjustments.Remove(row);
        }
    }

    /** `ChargeType.ID` → `Code`, for the staged rows only. One read, not one per row. */
    private async chargeTypeCodesByID(ids: Array<string | null | undefined>): Promise<Map<string, string>> {
        const out = new Map<string, string>();
        const unique = [...new Set(ids.map((i) => String(i ?? '').trim()).filter(Boolean))];
        if (!unique.length) return out;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ID: string; Code: string }>(
            {
                EntityName: CHARGE_TYPE_ENTITY,
                ExtraFilter: `ID IN (${unique.map((id) => `'${EscapeSQLString(id)}'`).join(',')})`,
                ResultType: 'simple',
            },
            this.ContextCurrentUser as UserInfo,
        );
        for (const row of res.Results ?? []) out.set(String(row.ID).toLowerCase(), row.Code);
        return out;
    }

    private async expandBundles(): Promise<void> {
        if (!this.Lines.Count) return;

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        // A parent needs an ID the children can name. Unsaved lines may not have one yet, and the
        // database default would only assign it at insert — too late for the child rows going down
        // in the same batch.
        for (const line of this.Lines.Items) {
            // `Set`, not `line.ID = …`: the primary key is ReadOnly on the generated class and has
            // no setter. BaseEntity allows exactly one write to a ReadOnly field on a new record,
            // which is what mints the id here.
            if (!line.ID) line.Set('ID', crypto.randomUUID().toUpperCase());
        }

        // ExpandBundleLines APPENDS to the array it is handed, and `Lines.Items` is readonly by
        // design — push/splice would bypass the FK stamping, sequence maintenance and removal
        // tracking the collection exists to guarantee. So it expands a working copy and the children
        // it created are attached through `Add()`, which stamps OrderHeaderID for us.
        const working = [...this.Lines.Items];
        const before = working.length;
        await ExpandBundleLines(
            working,
            async () => {
                const row = await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(
                    'MJ_BizApps_Orders: Order Lines',
                    user,
                );
                row.NewRecord();
                row.Set('ID', crypto.randomUUID().toUpperCase());  // ReadOnly PK — see above
                return row;
            },
            provider,
            user,
        );
        if (working.length === before) return;

        for (const child of working.slice(before)) {
            this.Lines.Add(child);
        }

        // REORDER AND RENUMBER. Children are appended to the end of the collection, so without this
        // a two-bundle order interleaves as parent, parent, child, child, child, child — unreadable
        // on an invoice and impossible to group by eye. Putting each child directly beneath its
        // parent is also what `UQ_OrderLine_OrderHeader_LineNumber` needs: the children arrive with
        // no LineNumber at all, and the column is NOT NULL.
        const byParent = new Map<string, mjBizAppsOrdersOrderLineEntity[]>();
        const roots: mjBizAppsOrdersOrderLineEntity[] = [];
        for (const line of this.Lines.Items) {
            const parentID = line.ParentOrderLineID;
            if (parentID) {
                const k = parentID.toLowerCase();
                if (!byParent.has(k)) byParent.set(k, []);
                byParent.get(k)!.push(line);
            } else {
                roots.push(line);
            }
        }

        const ordered: mjBizAppsOrdersOrderLineEntity[] = [];
        for (const root of roots) {
            ordered.push(root);
            for (const child of byParent.get((root.ID ?? '').toLowerCase()) ?? []) ordered.push(child);
        }
        // Anything whose parent is not on this order still has to be saved rather than dropped.
        for (const line of this.Lines.Items) if (!ordered.includes(line)) ordered.push(line);

        // ASSIGNED LAST, and deliberately after every `Add()` above.
        //
        // The collection declares `Sequence: { Field: 'LineNumber', From: 1 }`, and MJ's
        // `applySequence()` re-stamps LineNumber by ARRAY INDEX on every `Add()` and `Create()`. So
        // numbering the lines before attaching the bundle children would have been silently undone
        // by the next `Add()`. It does not run at save time, which makes this explicit pass the last
        // writer.
        //
        // The collection's in-memory order stays "originals, then children", which no longer
        // matters: `OrderBy: 'LineNumber ASC'` is what it reloads by, so the parent/child grouping
        // is what every reader sees.
        ordered.forEach((line, i) => {
            line.LineNumber = i + 1;
        });
    }

    /**
     * Mint the stored-value instruments this order's gift-card lines sell (D44).
     *
     * Delegates to `GiftCardEngine`; what lives here is the mapping from the order's entities to the
     * shape the engine takes. The engine is idempotent against the database, so a re-save of an
     * already confirmed order issues nothing — which matters because a second set of cards would be
     * free money that reconciles perfectly, with the accounts present and the ledger balanced.
     *
     * `IssuingCompanyID` is the ORDER's company rather than any line's. A gift card is a claim on
     * the entity that sold it, and on a multi-company order the seller is the header's company even
     * where a line's product belongs to a sibling.
     */
    private async issueGiftCards(
        lines: mjBizAppsOrdersOrderLineEntity[],
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        await IssueGiftCards(
            {
                ID: this.ID,
                IssuingCompanyID: this.CompanyID,
                ShipToPersonID: this.ShipToPersonID ?? null,
                ShipToOrganizationID: this.ShipToOrganizationID ?? null,
                BillToPersonID: this.BillToPersonID ?? null,
                BillToOrganizationID: this.BillToOrganizationID ?? null,
            },
            lines.map((l) => ({
                ID: l.ID,
                ProductID: l.ProductID,
                Quantity: Number(l.Quantity ?? 0),
                UnitPrice: Number(l.UnitPrice ?? 0),
                LineTotalNet: Number(l.LineTotalNet ?? 0),
                LineNumber: l.LineNumber ?? null,
                ReversesOrderLineID:
                    l.ReversesOrderLineID ?? null,
                ShipToPersonID: l.ShipToPersonID ?? null,
                ShipToOrganizationID: l.ShipToOrganizationID ?? null,
            })),
            provider,
            user,
            options,
        );
    }

    /**
     * Copy the bill-to and ship-to addresses onto the order and its lines (golive #263).
     *
     * `confirm` — the booking save. Every address the order and its lines name is copied, replacing
     * whatever the in-memory record carried.
     *
     * `fill` — any later save of a booked order. A snapshot that is already stored is kept, whatever
     * the caller sent; one that is missing is written from its address. That covers an empty address
     * filled after confirm, and an order confirmed before snapshots existed.
     *
     * A line gets a snapshot only when it names a ship-to address of its own; a line without one
     * ships to the header's.
     *
     * A reference with no Address row behind it (deleted, or hidden from this user by row-level
     * security) refuses the save when the address is being recorded now: on confirm, or when an
     * empty address is filled on this save. `OrderLine.ShipToAddressID` has no foreign key, and a
     * confirmed order with no record of where the sale went is the defect this exists to prevent.
     *
     * An address that was already on a booked order and has since lost its row is left without a
     * snapshot, and the save goes ahead. Refusing it would lock the order: the save fails for a row
     * nobody can bring back, and the ID cannot be replaced or cleared because the order is booked.
     */
    private async stampAddressSnapshots(mode: 'confirm' | 'fill'): Promise<void> {
        type Target = {
            entity: BaseEntity;
            idField: string;
            snapshotField: string;
            what: string;
            addressID: () => string | null;
            write: (snapshot: string | null) => void;
        };
        const targets: Target[] = [
            {
                entity: this,
                idField: 'BillToAddressID',
                snapshotField: 'BillToAddressSnapshot',
                what: 'bill-to',
                addressID: () => this.BillToAddressID,
                write: (v) => { this.BillToAddressSnapshot = v; },
            },
            {
                entity: this,
                idField: 'ShipToAddressID',
                snapshotField: 'ShipToAddressSnapshot',
                what: 'ship-to',
                addressID: () => this.ShipToAddressID,
                write: (v) => { this.ShipToAddressSnapshot = v; },
            },
            ...this.Lines.Items.map((line): Target => ({
                entity: line,
                idField: 'ShipToAddressID',
                snapshotField: 'ShipToAddressSnapshot',
                what: `line ${line.LineNumber ?? ''} ship-to`,
                addressID: () => line.ShipToAddressID,
                write: (v) => { line.ShipToAddressSnapshot = v; },
            })),
        ];
        const stored = (t: Target): string | null => {
            const old = t.entity.GetFieldByName(t.snapshotField)?.OldValue;
            return typeof old === 'string' && old ? old : null;
        };
        const addressID = (t: Target): string | null => t.addressID() ?? null;
        /** The address was set before this save and is still the same one. */
        const unchanged = (t: Target): boolean => {
            const old = t.entity.GetFieldByName(t.idField)?.OldValue;
            return typeof old === 'string' && UUIDsEqual(old, addressID(t));
        };
        /** The origin's snapshot, when this address was taken from the order a reversal reverses. */
        const inherited = (t: Target): string | null => {
            const from = this._inheritedAddresses.get(t.entity)?.get(t.snapshotField);
            return from?.Snapshot && UUIDsEqual(from.AddressID, addressID(t)) ? from.Snapshot : null;
        };
        const needsRead = (t: Target): boolean =>
            !!addressID(t) && (mode === 'confirm' ? !inherited(t) : !stored(t));

        const ids = targets.filter(needsRead).map((t) => addressID(t) as string);
        const byID = new Map<string, AddressLike>();
        if (ids.length) {
            const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
            const result = await rv.RunView<AddressLike>(
                {
                    EntityName: COMMON_ADDRESS_ENTITY,
                    ExtraFilter: `ID IN (${RequireUUIDs([...new Set(ids)], 'AddressID').map((id) => `'${id}'`).join(',')})`,
                    Fields: [...ADDRESS_SNAPSHOT_FIELDS],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                this.ContextCurrentUser as UserInfo,
            );
            if (!result.Success) {
                throw new Error(`Could not read the order's addresses to keep with it: ${result.ErrorMessage}`);
            }
            for (const row of result.Results) byID.set(row.ID.toLowerCase(), row);
        }

        for (const t of targets) {
            let value: string | null;
            if (!needsRead(t)) {
                value = mode === 'confirm' ? inherited(t) : stored(t);
            } else {
                const id = addressID(t) as string;
                const row = byID.get(id.toLowerCase());
                if (row) {
                    value = BuildAddressSnapshot(row);
                } else if (mode === 'fill' && unchanged(t)) {
                    value = null;
                } else {
                    throw new Error(
                        `Order ${this.OrderNumber ?? ''} cannot be saved: its ${t.what} address (${id}) does not exist ` +
                            `or is not visible to you. Choose the address again and save.`,
                    );
                }
            }
            t.write(value);
        }
        this.addressSnapshotsStamped = true;
        this._inheritedAddresses = new Map();
    }

    /** The header's rollup columns as the DATABASE now holds them, after the payment triggers ran. */
    private async readBalanceFromRow(): Promise<ResolvedOrderRollups> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<OrderRollups>(
            {
                EntityName: ORDER_ENTITY,
                ExtraFilter: `ID = '${RequireUUID(this.ID, 'ID')}'`,
                Fields: [...ORDER_ROLLUP_FIELDS],
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        return MergeOrderRollups(result?.Results?.[0], {
            TotalGross: this.TotalGross,
            AmountPaid: this.AmountPaid,
            Balance: this.Balance,
            FulfillmentStatus: this.FulfillmentStatus,
        });
    }

    /**
     * Copy the trigger-maintained rollups back onto THIS object, so the entity a caller is handed
     * agrees with the row that was just written.
     *
     * ## Why this is not optional
     *
     * `TotalGross`, `AmountPaid`, `Balance` and `FulfillmentStatus` are maintained by
     * `spRecalcOrderHeaderTotals`, which the OrderLine and PaymentLine triggers fire. The header is
     * written BEFORE the lines exist (see `super.Save()` above), so at that moment `Balance` is
     * legitimately NULL — and nothing since has told this object otherwise. Two consequences, and
     * the second is the expensive one:
     *
     *  1. `SaveEntityGraphOperation` returns `root.GetAll()`, so a browser adopts that NULL and the
     *     Balance tile renders the "not computed" dash on a freshly-confirmed $895 order.
     *  2. Every SP-parameter field is sent on the NEXT update regardless of dirty state, and a
     *     nullable column carrying NULL emits `@<Col>_Clear=1` — which `spUpdateOrderHeader` honours
     *     by writing NULL over the value the trigger computed. So the stale NULL does not merely
     *     display wrong, it ERASES `TotalGross` and `Balance` on the following save, and a stale
     *     `AmountPaid = 0` overwrites a captured payment. That is the shape the reported casualty
     *     had: Confirmed, one line and a captured payment that agreed with each other, and a header
     *     whose totals had been nulled out from under them.
     *
     * Reading four columns back is cheaper than either failure, so it happens on every path that
     * writes lines or payments — not only on booking.
     *
     * `ResetNeverSetFlag()` first because these are the kind of field that may be marked read-only
     * at the metadata layer; the EntityField setter silently drops a write to a read-only field
     * unless it has never been set. Same reason, and same call, as `BaseEntity.InnerLoad`. The
     * values are applied with `replaceOldValues` so they land as the record's PRISTINE state — a
     * rollup the database owns must never come back looking like a pending user edit.
     */
    private async refreshRolledUpTotals(): Promise<void> {
        const fresh = await this.readBalanceFromRow();
        for (const name of ORDER_ROLLUP_FIELDS) {
            this.GetFieldByName(name)?.ResetNeverSetFlag();
        }
        this.SetMany(fresh, true, true, true);
    }

    /**
     * Each reversing line's origin, keyed by the REVERSING line's id — loaded once per confirm.
     *
     * Every line on THIS order is excluded from "already reversed", so it counts only reversals
     * booked on other orders. Those have already reduced the origin's BilledToDate by their memos;
     * a sibling line on this order has not yet, and counting it would prorate the memo against
     * units whose balance is still in the total.
     */
    private async loadReversalContexts(
        lines: mjBizAppsOrdersOrderLineEntity[],
    ): Promise<Map<string, ReversalContext>> {
        const out = new Map<string, ReversalContext>();
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const ownLineIDs = lines.map((l) => String(l.ID)).filter(Boolean);

        for (const line of lines.filter((l) => l.ReversesOrderLineID)) {
            const context = await LoadReversalContext(line.ReversesOrderLineID, provider, user, ownLineIDs);
            if (!context) {
                // applyReversalOrigin refuses this at line save, so reaching here is a bug, not data.
                throw new Error(`Order line ${line.LineNumber} reverses ${line.ReversesOrderLineID}, which no longer exists.`);
            }
            out.set(uuidKey(line.ID), context);
        }
        return out;
    }

    /**
     * The origin position for each reversing line whose origin is billed by instalment (D92 §6),
     * keyed by the REVERSING line's id. Absence means an ordinary reversal: mirror the booking.
     */
    private creditMemosForReversals(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
    ): Map<string, CreditMemoForLine> {
        const memos = new Map<string, CreditMemoForLine>();
        for (const line of lines) {
            const context = reversals.get(uuidKey(line.ID));
            if (!context?.OriginScheduled) continue;
            memos.set(String(line.ID), {
                OriginLineID: context.Origin.ID,
                BilledToDate: Number(context.Origin.BilledToDate ?? 0),
                RecognizedToDate: Number(context.Origin.RecognizedToDate ?? 0),
                RemainingQuantity: context.Origin.Quantity - context.AlreadyReversed,
                OriginNet: Number(context.Origin.LineTotalNet ?? 0),
                OriginServicePeriodStart: context.Origin.ServicePeriodStart ?? null,
                OriginServicePeriodEnd: context.Origin.ServicePeriodEnd ?? null,
                PriorReversals: context.PriorReversals,
                ScheduleRows: context.ScheduleRows,
                OriginOrderNumber: context.Origin.OrderNumber ?? null,
                OriginLineNumber: context.Origin.LineNumber ?? null,
            });
        }
        return memos;
    }

    /**
     * Record on each reversing line of a scheduled origin the credit memo it booked, zero when it
     * credited nothing (#661). The return order's balance counts the line at this rather than at its
     * own negative value: the customer was credited the memo, and what the returned units had not yet
     * been invoiced for comes off the origin's instalments instead.
     */
    private async stampCreditMemos(
        memos: Map<string, number>,
        /** The lines booking read, as `stampJournalEntryIDs` left them. */
        booked: mjBizAppsOrdersOrderLineEntity[],
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        for (const [lineID, memo] of memos) {
            await this.stampReturnLine(lineID, booked, (line) => (line.CreditMemoAmount = memo), 'the credit memo it booked', provider, options);
        }
    }

    /**
     * Write one returning line of this order, on the copy booking read and stamped its journal entry and
     * subscription link on (`booked`), else a fresh load. MJ's update writes every column, so writing any
     * other copy, including the one in `this.Lines`, would send its stale JournalEntryID and SubscriptionID back.
     */
    private async stampReturnLine(
        lineID: string,
        booked: mjBizAppsOrdersOrderLineEntity[],
        set: (line: mjBizAppsOrdersOrderLineEntity) => void,
        what: string,
        provider: IMetadataProvider,
        options?: EntitySaveOptions,
    ): Promise<void> {
        let current = booked.find((l) => UUIDsEqual(l.ID, lineID));
        if (!current) {
            current = await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, this.ContextCurrentUser as UserInfo);
            if (!(await current.Load(lineID))) throw new Error(`Return line ${lineID} could not be reloaded to record ${what}.`);
        }
        const stampTarget = this.resolveOrderLineForStamp(current);
        MarkAsOrdersOwnWrite(stampTarget);
        set(stampTarget);
        const saveOptions = new EntitySaveOptions();
        if (options) Object.assign(saveOptions, options);
        saveOptions.IsParentEntitySave = true;
        if (!(await stampTarget.Save(saveOptions))) {
            throw new Error(`Failed to record ${what} on return line ${stampTarget.LineNumber}: ${ExtractEntityErrorMessage(stampTarget)}`);
        }
    }

    /**
     * Take what each returning line had not yet been invoiced for off its origin's instalments (#661).
     *
     * A returning line whose origin is billed by instalment records `ScheduleReduction`: the returned
     * units' share of what the origin line's uninvoiced instalments still bill (see
     * `ReversalScheduleReduction`). The credit memo booked the other part, what was invoiced and not
     * yet earned. The origin's balance, its schedule check and each later instalment invoice take the
     * reduction off the origin's lines.
     *
     * A PARTIAL RETURN LOWERS THE INSTALMENTS pro rata, the way an amount change does, so what is
     * still invoiced is what the customer still owes. A return that takes back the whole order leaves
     * the instalments to `cancelOriginInstalments`, which withdraws every uninvoiced one; its
     * reductions are still recorded, so the origin's balance agrees.
     *
     * Every returning line of one origin is measured against ONE reading of it, before anything is
     * lowered, and against the quantity left before this order: two lines returning from the same
     * origin line take shares that add up to what one line returning both would take.
     */
    private async reduceOriginSchedules(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const ctx = { Provider: provider, User: user };

        const byOrigin = new Map<string, Array<{ line: mjBizAppsOrdersOrderLineEntity; context: ReversalContext }>>();
        for (const line of lines) {
            const context = reversals.get(uuidKey(line.ID));
            if (!context?.OriginScheduled) continue;
            const originOrder = uuidKey(context.Origin.OrderHeaderID ?? '');
            if (!originOrder) continue;
            byOrigin.set(originOrder, [...(byOrigin.get(originOrder) ?? []), { line, context }]);
        }

        for (const [originOrder, returning] of byOrigin) {
            const stillToBill = await OrderStillToBill(originOrder, ctx);
            const reductions = returning.map(({ line, context }) => ({
                line,
                originCompanyID: String(context.Origin.CompanyID ?? ''),
                gross: ReturnScheduleReduction(
                    stillToBill.get(String(context.Origin.ID).toLowerCase()) ?? { Net: 0, Tax: 0 },
                    Number(line.Quantity ?? 0),
                    context.Origin.Quantity - context.AlreadyReversed,
                ),
            }));

            if (!(await IsWholeOrderReversed(originOrder, provider, user))) {
                // The spread below goes by instalment amount, not by line (golive #505).
                if (reductions.some((r) => Math.round(r.gross * 100) > 0)) {
                    const refusal = await OpenAllocationRefusal(originOrder, 'return', provider, user);
                    if (refusal) throw new Error(refusal);
                }
                await this.lowerOriginInstalments(originOrder, reductions, ctx, options);
            }

            for (const { line, gross } of reductions) {
                await this.stampReturnLine(line.ID, lines, (l) => (l.ScheduleReduction = gross), "what it took off its origin's instalments", provider, options);
            }
        }
    }

    /**
     * Lower one origin order's uninvoiced instalments by what its returning lines take, spread pro
     * rata over each covering company's instalments as an amount change spreads its reduction.
     * Refuses what only a credit memo could give back: more than the uninvoiced instalments bill, or
     * an instalment lowered below what is already paid on it.
     */
    private async lowerOriginInstalments(
        originOrder: string,
        reductions: Array<{ originCompanyID: string; gross: number }>,
        ctx: { Provider: IMetadataProvider; User: UserInfo },
        options?: EntitySaveOptions,
    ): Promise<void> {
        const [order, rows] = await RunViewsBatch(
            ctx.Provider as unknown as IRunViewProvider,
            [
                { EntityName: ORDER_HEADER_ENTITY, ExtraFilter: `ID = '${RequireUUID(originOrder, 'OrderHeaderID')}'`, Fields: ['OrderNumber', 'CompanyID'], ResultType: 'simple' },
                {
                    EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                    ExtraFilter: `OrderHeaderID = '${RequireUUID(originOrder, 'OrderHeaderID')}'`,
                    Fields: ['ID', 'CompanyID', 'InstallmentNumber', 'DueDate', 'Amount', 'AmountPaid', 'Balance', 'Status', 'DocumentNumber'],
                    OrderBy: 'InstallmentNumber',
                    ResultType: 'simple',
                    BypassCache: true,
                },
            ],
            ctx.User,
        );
        const origin = (order?.Results as Array<{ OrderNumber: string | null; CompanyID: string }> | undefined)?.[0];
        if (!order?.Success || !rows?.Success || !origin) {
            throw new Error(`The order a return takes back from (${originOrder}) could not be read to lower its instalments.`);
        }
        const schedule = (rows.Results as Array<{ ID: string; CompanyID: string; InstallmentNumber: number; DueDate: Date | string; Amount: number; AmountPaid: number | null; Balance: number | null; Status: string; DocumentNumber: string | null }> | undefined) ?? [];
        const coverage = ScheduleCoverage(
            schedule.map((r) => ({ CompanyID: r.CompanyID, Amount: Number(r.Amount), Status: r.Status })),
            reductions.map((r) => r.originCompanyID),
            origin.CompanyID,
        );
        const byCovering = new Map<string, number>();
        for (const r of reductions) {
            const covering = coverage.get(r.originCompanyID.toLowerCase()) ?? origin.CompanyID.toLowerCase();
            byCovering.set(covering, (byCovering.get(covering) ?? 0) + r.gross);
        }

        for (const [covering, gross] of byCovering) {
            if (!(Math.round(gross * 100) > 0)) continue;
            const instalments = schedule.filter((r) => String(r.CompanyID).toLowerCase() === covering);
            const plan = PlanReduction({
                GrossReduction: gross,
                Instalments: instalments.map((i) => ({
                    ID: i.ID,
                    InstallmentNumber: Number(i.InstallmentNumber),
                    DueDate: new Date(i.DueDate).toISOString().slice(0, 10),
                    Amount: Number(i.Amount),
                    Balance: Number(i.Balance ?? i.Amount),
                    Status: i.Status,
                    DocumentNumber: i.DocumentNumber,
                })),
                OrderBalance: 0,
            });
            const label = `order ${origin.OrderNumber ?? originOrder}`;
            if (typeof plan === 'string') throw new Error(`The instalments of ${label} could not be lowered for the return: ${plan}`);
            if (plan.CreditMemo > 0) {
                throw new Error(
                    `The return takes ${gross.toFixed(2)} off the instalments of ${label}, but they bill only ` +
                        `${(gross - plan.CreditMemo).toFixed(2)} not yet invoiced. The rest needs a credit memo this return cannot issue.`,
                );
            }
            for (const change of plan.Instalments) {
                const paid = Number(instalments.find((r) => r.ID === change.ID)?.AmountPaid ?? 0);
                if (change.NewAmount < paid) {
                    throw new Error(
                        `Instalment ${change.InstallmentNumber} of ${label} has ${paid.toFixed(2)} paid on it and the return would ` +
                            `lower it to ${change.NewAmount.toFixed(2)}. Giving back money already paid needs a credit memo this return cannot issue.`,
                    );
                }
            }
            await LowerInstalments(plan.Instalments, 'the return was confirmed', ctx, options);
        }
    }

    /**
     * Withdraw the instalments the reversed order will never bill (D92 §6).
     *
     * A future instalment is a promise to invoice, not money that has moved, so it is simply taken
     * back and nothing posts. What HAS been billed is unwound by the reversing line's own credit
     * memo, and an instalment the customer holds an invoice for is never touched here — see
     * `InstalmentsToCancel`, which tests the frozen document number rather than the status.
     *
     * Reaches the ORIGIN order's schedule, not this one's: the reversal is a separate order and has
     * no schedule of its own. Idempotent, because a row already `Canceled` is not selected, so
     * re-saving a confirmed return is a no-op rather than an error.
     *
     * ONLY ONCE THE WHOLE ORDER IS TAKEN BACK (Andrew, #237). Returning one line of three, or 4 units
     * of 10, leaves goods the schedule still bills for; withdrawing it then would stop billing for
     * what the customer kept. A partial reversal leaves the schedule for a person to re-shape.
     */
    private async cancelOriginInstalments(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        // One origin order may own several reversed lines; its schedule is cancelled once.
        const seen = new Set<string>();
        for (const line of lines) {
            const context = reversals.get(uuidKey(line.ID));
            if (!context?.OriginScheduled) continue;
            const originOrder = uuidKey(context.Origin.OrderHeaderID ?? '');
            if (!originOrder || seen.has(originOrder)) continue;
            seen.add(originOrder);
            if (!(await IsWholeOrderReversed(originOrder, provider, user))) continue;

            const toCancel: OrderHeaderPaymentScheduleEntityServer[] = [];
            for (const scheduleID of InstalmentsToCancel(context.ScheduleRows)) {
                const row = await provider.GetEntityObject<OrderHeaderPaymentScheduleEntityServer>(
                    ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                    user,
                );
                if (!(await row.Load(scheduleID))) {
                    throw new Error(`Instalment ${scheduleID} could not be loaded to cancel it for the reversal.`);
                }
                toCancel.push(row);
            }
            // A deposit paid ahead of an instalment would be stranded by cancelling it (#840).
            const depositRefusal = RefuseCancellingPaidInstalments(
                toCancel.map((r) => ({ InstallmentNumber: Number(r.InstallmentNumber), AmountPaid: Number(r.AmountPaid ?? 0) })),
                `order ${context.Origin.OrderNumber ?? originOrder}`,
            );
            if (depositRefusal) throw new Error(depositRefusal);

            for (const row of toCancel) {
                const scheduleID = row.ID;
                row.Status = 'Canceled';
                if (!(await row.Save(options))) {
                    throw new Error(
                        row.LatestResult?.CompleteMessage ??
                            `Instalment ${scheduleID} could not be cancelled for the reversal of order ${this.OrderNumber ?? this.ID}.`,
                    );
                }
            }
        }
    }

    /**
     * Cancel the term a fully returned line sold, and its subscription when no other term keeps it
     * open, effective this order's date (golive #379). A partial return leaves both alone: the
     * customer still holds some of what the term covers.
     *
     * Not on a subscription cancellation's own reversal: `Orders.CancelSubscription` stamps the term
     * and subscription itself, by its own decision, once that reversal is booked.
     */
    private async cancelReturnedSubscriptions(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
    ): Promise<void> {
        if (this.OrderType === 'Cancellation') return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const effective = new Date(this.OrderDate);

        // Per ORIGIN line: one return may take a line back across several of its own lines, and
        // `AlreadyReversed` was read without any of them.
        const returning = new Map<string, { context: ReversalContext; quantity: number }>();
        for (const line of lines) {
            const context = reversals.get(uuidKey(line.ID));
            if (!context?.Origin.SubscriptionID) continue;
            const key = uuidKey(context.Origin.ID);
            const entry = returning.get(key) ?? { context, quantity: 0 };
            entry.quantity += Math.abs(Number(line.Quantity ?? 0));
            returning.set(key, entry);
        }

        for (const { context, quantity } of returning.values()) {
            const subscriptionID = context.Origin.SubscriptionID as string;
            // Quantities are DECIMAL(18,4); a prorated line read back as a float can miss by less than that.
            if (context.AlreadyReversed + quantity < context.Origin.Quantity - 1e-4) continue;

            const rv = new RunView(provider as unknown as IRunViewProvider);
            const open = await rv.RunView<{ ID: string; OrderLineID: string }>(
                {
                    EntityName: SUBSCRIPTION_TERM_ENTITY,
                    ExtraFilter: `SubscriptionID = '${RequireUUID(subscriptionID, 'SubscriptionID')}' AND Status IN ('Scheduled','Active')`,
                    Fields: ['ID', 'OrderLineID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!open.Success) throw new Error(`The terms of subscription ${subscriptionID} could not be read: ${open.ErrorMessage}`);
            const returned = open.Results.filter((t) => uuidKey(t.OrderLineID) === uuidKey(context.Origin.ID));
            for (const term of returned) {
                await StampTerm(provider, user, term.ID, { TermStatus: 'Canceled', EffectiveDate: effective });
            }
            if (returned.length > 0 && returned.length === open.Results.length) {
                await StampSubscriptionCanceled(provider, user, subscriptionID, { AccessThroughDate: effective });
            }
        }
    }

    /**
     * Apply this reversal's credit to the orders it reverses, each up to what it still owes and up to
     * the credit its own reversed lines carry (golive #379), through `Orders.ApplyAccountCredit` so the
     * payment and its ledger entries are the ones a person applying it by hand would make. A paid
     * origin owes nothing and gets nothing; the credit stays on this order for the refund. A
     * subscription cancellation can reverse terms sold on several orders, so the credit is grouped by
     * the order each line reverses: one order's refund never pays down another's balance.
     *
     * AS THE SYSTEM USER, past the caller's own gate (the RecordProgress precedent). The caller has
     * already saved this order's header and lines under their own permissions; the payment rows are
     * the confirm's bookkeeping, not a payment the caller is taking, and a role that may book a return
     * (Account Director) holds no rights on Payment Headers, Lines or Details. The caller is named in
     * the payment's reason. The finance gate on moving credit is passed the same way
     * (`WithReturnSettlement`, ./ReversalAuthority.ts): this moves only the return's own credit, only
     * to the orders it reverses.
     *
     * NOT ON A MONEY-ONLY REVERSAL: the credit for a gateway refund of a renewal is applied to that
     * renewal by `ApplyGatewayCredit`, under its own locks and with its own notice.
     *
     * Throws when an application is refused, which rolls the whole confirm back rather than booking
     * half a return.
     */
    private async netCreditAgainstOrigin(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
    ): Promise<void> {
        if (!this.ReversesOrderHeaderID && reversals.size === 0) return;
        if (IsMoneyOnlyReversal(this)) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const caller = this.ContextCurrentUser as UserInfo;

        const available = -Number((await this.readBalanceFromRow()).Balance ?? 0);
        const fallbackOrigin = this.ReversesOrderHeaderID ?? null;
        // A line's credit is what the balance counts it at: its credit memo on a scheduled origin, else its gross.
        const credits: ReversalCredit[] = lines.flatMap((line) => {
            const origin = reversals.get(uuidKey(line.ID))?.Origin.OrderHeaderID ?? fallbackOrigin;
            if (!origin) return [];
            const memo = line.CreditMemoAmount;
            const credit = memo != null ? Number(memo) : -Number(line.LineTotalGross ?? 0);
            return [{ OriginOrderID: uuidKey(origin), Credit: credit }];
        });
        if (available <= 0.005 || credits.length === 0) return;

        const owed = await this.readOriginBalances([...new Set(credits.map((c) => c.OriginOrderID))]);
        const plan = PlanReturnNetting(credits, available, owed);
        if (plan.length === 0) return;

        const system = UserCache.Instance.GetSystemUser();
        if (!system) throw new Error(`The credit from ${this.OrderNumber} cannot be applied: the MJ system user is not in the user cache.`);
        for (const step of plan) {
            const result = await WithReturnSettlement(() =>
                new ApplyAccountCreditOperation().ExecuteServer(
                    {
                        SourceOrderHeaderID: this.ID,
                        TargetOrderHeaderID: RequireUUID(step.OriginOrderID, 'OriginOrderID'),
                        Amount: step.Amount,
                        Reason: `Settled by ${this.OrderNumber}, which reverses it (confirmed by ${caller?.Name ?? caller?.ID ?? 'unknown user'})`,
                    },
                    { provider, user: system, emitProgress: () => undefined },
                ),
            );
            if (!result.Success || !result.Output?.Success) {
                throw new Error(
                    `The credit from ${this.OrderNumber} could not be applied to the order it reverses: ` +
                        `${result.Output?.Message ?? result.ErrorMessage ?? 'unknown error'}`,
                );
            }
        }
    }

    /** What each origin order still owes, keyed by lower-cased ID. */
    private async readOriginBalances(ids: string[]): Promise<Map<string, number>> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const list = RequireUUIDs(ids, 'OriginOrderID').map((id) => `'${id}'`).join(',');
        const res = await rv.RunView<{ ID: string; Balance: number | null }>(
            { EntityName: ORDER_ENTITY, ExtraFilter: `ID IN (${list})`, Fields: ['ID', 'Balance'], ResultType: 'simple', BypassCache: true },
            this.ContextCurrentUser as UserInfo,
        );
        if (!res.Success) throw new Error(`The orders this reverses could not be read: ${res.ErrorMessage}`);
        return new Map(res.Results.map((r) => [uuidKey(r.ID), Number(r.Balance ?? 0)]));
    }

    /**
     * Take access away from what was sent back.
     *
     * A full return revokes; a partial return reduces the quantity proportionally. Uncountable grants
     * — a Feature, an AccessLevel — survive a partial return, because the customer still holds some of
     * the thing that conferred them.
     *
     * Runs on the REVERSAL order's lines, unwinding the grants that hang off each ORIGIN line. The
     * origin's quantity is what the proportion is taken against, so it is read from the origin rather
     * than inferred from the reversal.
     */
    /**
     * A returned line takes its access with it (`revokeEntitlementsForReversals`), except on a reversal Orders marked
     * money-only (`SanctionMoneyOnlyReversal`, D20: a gateway refund of a renewal credits money and is not a cancel).
     */
    protected async settleAccessForReversals(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
        options?: EntitySaveOptions,
    ): Promise<void> {
        if (IsMoneyOnlyReversal(this)) return;
        await this.revokeEntitlementsForReversals(lines, reversals, options);
    }

    private async revokeEntitlementsForReversals(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        for (const line of lines) {
            const context = reversals.get(uuidKey(line.ID));
            if (!context) continue;
            const reverses = line.ReversesOrderLineID;

            await RevokeGrantsForReturn(
                reverses,
                context.Origin.Quantity,
                Number(line.Quantity ?? 0),
                `Returned on order ${this.OrderNumber ?? this.ID}`,
                provider,
                user,
                options,
            );
        }
    }

    /**
     * Settle a reversal line from the line it unwinds (D16). Returns true when this line WAS a
     * reversal, so the caller knows to skip ordinary pricing.
     *
     * THREE THINGS ONLY THE ORIGIN KNOWS, and each of them produces a balanced journal entry when
     * it goes wrong — which is why they are refusals here rather than checks somewhere downstream:
     *
     *   - **How much is left.** Returning 5 against a line that sold 2 refunds money never
     *     collected. The entry balances; nothing later in the pipeline can tell.
     *   - **What it cost.** Pricing a return against today's table refunds last year's purchase at
     *     this year's rate. A stated `UnitPrice` still wins — see `applyResolvedPrice` — because a
     *     stated price is a decision somebody made, and a negotiated return settlement is exactly
     *     that.
     *   - **Which product.** An ID copied from the wrong row credits another company's revenue.
     *
     * Runs on any line carrying `ReversesOrderLineID`, including a POSITIVE one: a line that points
     * at an origin is making a claim about that origin, and the claim is checkable either way.
     */
    private async applyReversalOrigin(line: mjBizAppsOrdersOrderLineEntity): Promise<boolean> {
        const reverses = line.ReversesOrderLineID;
        if (!reverses) {
            // A negative line with no origin. `OrderLineEntityServer.ValidateAsync` says this too,
            // and says it well — but it never gets the chance: pricing is skipped for a negative
            // quantity, so `UnitPrice` stays null and the NOT NULL field check fires first with
            // "Unit Price cannot be null", which sends the reader to entirely the wrong field.
            // Refusing here keeps the message that names what would make the line legal.
            if (Number(line.Quantity ?? 0) < 0) {
                throw new Error(
                    `Order line ${line.LineNumber}: a negative quantity is only valid on a reversal line. ` +
                        `Set ReversesOrderLineID to the line being reversed, or use a positive quantity.`,
                );
            }
            return false;
        }

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        // Exclude THIS line from the already-reversed total. On a re-save it is already in the
        // database, and counting it would make the line refuse itself.
        const context = await LoadReversalContext(reverses, provider, user, line.ID ? [line.ID] : []);
        if (!context) {
            throw new Error(
                `Order line ${line.LineNumber} reverses order line ${reverses}, which does not exist. ` +
                    `A reversal pointing at nothing cannot be validated against anything — the quantity ` +
                    `and price it claims to unwind have no source.`,
            );
        }

        // In-memory siblings on THIS order count too. Two reversal lines against one origin, saved
        // together, are each within the original while their sum is not — and neither is in the
        // database yet for `LoadReversalContext` to have seen.
        let siblingReversed = 0;
        // The siblings AHEAD of this line, which the tax refund's cumulative rounding counts as
        // already taken — see `MirroredTaxCharges`.
        let siblingsBefore = 0;
        let ahead = true;
        for (const other of this.Lines.Items) {
            if (other === line) {
                ahead = false;
                continue;
            }
            const otherReverses = other.ReversesOrderLineID;
            if (otherReverses && uuidKey(otherReverses) === uuidKey(reverses)) {
                siblingReversed += Math.abs(Number(other.Quantity ?? 0));
                if (ahead) siblingsBefore += Math.abs(Number(other.Quantity ?? 0));
            }
        }

        const refusal = ValidateReversal(
            { ProductID: line.ProductID, Quantity: Number(line.Quantity ?? 0) },
            context.Origin,
            context.AlreadyReversed + siblingReversed,
        );
        if (refusal) {
            throw new Error(`Order line ${line.LineNumber}: ${refusal}`);
        }

        // A RETURN OF A GATEWAY-BILLED SALE (E2b). Reversing the line that sold a subscription a
        // payment gateway bills would credit the customer and remove access while the gateway keeps
        // charging. The cancel's own reversal is the exception: it stopped the gateway first.
        if (context.Origin.SubscriptionID && !IsCancellationReversal(this)) {
            const billed = await this.gatewayBilledSubscription(context.Origin.SubscriptionID);
            if (billed) {
                throw new Error(
                    `Order line ${line.LineNumber}: the line it returns sold subscription ${billed.SubscriptionNumber}, which the ` +
                        `payment gateway bills (${billed.ProviderSubscriptionID}). A return here would credit the customer and end ` +
                        `access while the gateway keeps charging. Cancel the subscription instead (it also cancels it at the ` +
                        `gateway); refunds of what the gateway charged are made at the gateway.`,
                );
            }
        }

        // Due as of the REVERSAL's date, not today: a return back-dated to November names the
        // instalment that was due in November (Andrew, #237).
        const asOfDay = ToISODate(this.OrderDate) ?? Today();

        // NOT DATED BEFORE A CONFIRMED REVERSAL OF THE SAME LINE (Andrew, #237 third pass). That
        // reversal kept as earned the months up to its own date; one dated earlier would credit them
        // back again. Scheduled origins only — the memo is where it over-credits.
        const earlier = context.OriginScheduled ? RefuseEarlierThanPriorReversal(context.PriorReversals, asOfDay) : null;
        if (earlier) {
            throw new Error(`Order line ${line.LineNumber}: ${earlier}`);
        }

        // EARNED BUT NOT BILLED IS REFUSED, NOT REVERSED AROUND (D92 §6). The origin line's
        // RecognizedToDate running ahead of its BilledToDate is a contract asset sitting in Unbilled
        // Receivable; crediting the customer while it stands would leave that balance with no
        // contract behind it and nothing downstream to notice. Refused here, with the rest of the
        // line's validation, so the reversal never reaches booking rather than unwinding inside it.
        // Zero for every line written before D92, and for advance-billed orders, which is nearly all
        // of them — see ContractBalance.RefuseEarnedNotBilled.
        const stranded = RefuseEarnedNotBilled(
            [
                {
                    OrderLineID: context.Origin.ID,
                    LineNumber: context.Origin.LineNumber ?? null,
                    BilledToDate: Number(context.Origin.BilledToDate ?? 0),
                    RecognizedToDate: Number(context.Origin.RecognizedToDate ?? 0),
                },
            ],
            context.ScheduleRows,
            asOfDay,
        );
        if (stranded) {
            throw new Error(`Order line ${line.LineNumber}: ${stranded}`);
        }

        // Inherit the origin's terms, unless the caller stated their own. Same rule as pricing: a
        // stated value is a decision, and resolution only ever fills a blank.
        const terms = InheritedTerms(context.Origin, Number(line.Quantity ?? 0), context.AlreadyReversed + siblingsBefore);
        const priceField = line.GetFieldByName('UnitPrice');
        if (!(priceField?.Dirty === true || (line.UnitPrice ?? 0) > 0)) {
            line.UnitPrice = terms.UnitPrice;
        }
        // THE ORIGIN'S EXACT AMOUNT, while the line is at the origin's unit price (#651). Without it
        // a Flat 100.00 line at quantity 3 is returned as 3 × 33.33 = 99.99. A unit price the caller
        // set differently is a negotiated settlement and is priced as stated; so is an amount the
        // caller set. Recomputed on every save until booking, so a changed quantity or a return
        // confirmed meanwhile is reflected; never after, when the line's money is frozen.
        const exactField = line.GetFieldByName('ExtendedAmount');
        if (!this.MoneyLocked && exactField?.Dirty !== true && Number(line.UnitPrice) === Number(terms.UnitPrice)) {
            line.ExtendedAmount = terms.ExtendedAmount;
        }
        const discountField = line.GetFieldByName('DiscountPct');
        if (!(discountField?.Dirty === true || (line.DiscountPct ?? 0) > 0)) {
            line.DiscountPct = terms.DiscountPct;
        }
        // THE ALLOCATED DISCOUNT, PROPORTIONALLY. Without this a line that sold 4 x 100 less a 50
        // order-level promotion — 350 actually paid — refunds 400, and the difference is simply given
        // away against a perfectly balanced journal entry. `DiscountPct` was carried through from the
        // start and this was not, which is why RT7 passed while the defect was live.
        //
        // Recomputed on each save until booking, so a draft return whose quantity changes carries
        // the new quantity's share, while a discount the caller set is kept (#668) — see
        // `RefreshedDiscountAmount`.
        const amountField = line.GetFieldByName('DiscountAmount');
        const previousQuantity = line.GetFieldByName('Quantity')?.OldValue;
        const discount = RefreshedDiscountAmount({
            Stored: line.DiscountAmount,
            SetThisSave: amountField?.Dirty === true,
            MoneyLocked: this.MoneyLocked,
            PreviousShare:
                previousQuantity === null || previousQuantity === undefined
                    ? null
                    : InheritedTerms(context.Origin, Number(previousQuantity), context.AlreadyReversed + siblingsBefore).DiscountAmount,
            CurrentShare: terms.DiscountAmount,
        });
        if (discount !== line.DiscountAmount) line.DiscountAmount = discount as number;

        // THE COVERAGE WINDOW, for the same reason as the price: only the origin knows it.
        //
        // A reversal buys no subscription, so `materializeSubscriptions` deliberately skips it and no
        // term is created — which leaves a deferred line with no window at all, and `EvenOverTime`
        // refuses to build a schedule without one. Every Subscription and Membership product defaults
        // to `EvenOverTime`, so before this a subscription order simply could not be returned
        // (golive #235). The window is not derivable from anywhere else: today's product rules would
        // compute the term this purchase WOULD get if bought now, which is not the one being unwound.
        //
        // PER FIELD, so a caller that states only a start gets the origin's end and a coherent window
        // rather than a refusal. A stated date always wins, which is what `CancelSubscriptionOperation`
        // relies on: a mid-term cancellation states the UNEARNED window (effective date → term end)
        // rather than the whole term, and inheriting over it would reverse coverage the customer
        // actually consumed.
        if (!line.ServicePeriodStart && terms.ServicePeriodStart) {
            line.ServicePeriodStart = new Date(terms.ServicePeriodStart);
        }
        if (!line.ServicePeriodEnd && terms.ServicePeriodEnd) {
            line.ServicePeriodEnd = new Date(terms.ServicePeriodEnd);
        }

        // THE TAX IT COLLECTED, in the jurisdictions that collected it. Resolved from the return's
        // own address and date instead, the refund was taxed wherever the customer is now, at
        // today's rate — or not at all, since a return names no address unless someone picks one.
        //
        // NONE for a line billed by instalment. Its tax reaches the ledger one instalment at a time,
        // so the tax on the line is the whole contract's, and a share of it would debit Sales Tax
        // Payable for tax that was never invoiced. The empty entry keeps the line from being
        // resolved from the address instead. `OriginScheduled` is the same fact the credit memo
        // reads, so the tax refund and the memo cannot disagree about a line.
        const byInstalment = context.OriginScheduled;
        const originTax = byInstalment ? [] : await LoadOriginTaxCharges(context.Origin.ID, provider, user);
        this._settledTax.set(
            line,
            byInstalment
                ? []
                : MirroredTaxCharges(context.Origin, originTax, context.AlreadyReversed + siblingsBefore, Number(line.Quantity ?? 0)),
        );

        // THE LINE'S SHIP-TO, when the origin line had its own. Filled only when blank and only
        // before the order is booked — a booked line's address is set once.
        if (!this.MoneyLocked && !line.ShipToAddressID && context.Origin.ShipToAddressID) {
            line.ShipToAddressID = context.Origin.ShipToAddressID;
            this.recordInheritedAddress(line, 'ShipToAddressSnapshot', context.Origin.ShipToAddressID, context.Origin.ShipToAddressSnapshot ?? null);
        }
        return true;
    }

    private recordInheritedAddress(entity: BaseEntity, snapshotField: string, addressID: string, snapshot: string | null): void {
        const fields = this._inheritedAddresses.get(entity) ?? new Map();
        fields.set(snapshotField, { AddressID: addressID, Snapshot: snapshot });
        this._inheritedAddresses.set(entity, fields);
    }

    /**
     * A reversal order takes its bill-to and ship-to addresses from the order it reverses, when it
     * states none of its own. Only before the order is booked: a booked order's addresses are set
     * once, and the snapshot that goes with them is taken at confirm.
     */
    private async inheritReversalAddresses(): Promise<void> {
        const originID = this.ReversesOrderHeaderID;
        if (!originID || this.MoneyLocked) return;
        if (this.BillToAddressID && this.ShipToAddressID) return;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<{
            BillToAddressID: string | null;
            ShipToAddressID: string | null;
            BillToAddressSnapshot: string | null;
            ShipToAddressSnapshot: string | null;
        }>(
            {
                EntityName: ORDER_ENTITY,
                ExtraFilter: `ID = '${RequireUUID(originID, 'ReversesOrderHeaderID')}'`,
                Fields: ['BillToAddressID', 'ShipToAddressID', 'BillToAddressSnapshot', 'ShipToAddressSnapshot'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser as UserInfo,
        );
        if (!result.Success) {
            throw new Error(`Could not read the addresses of the order this one reverses: ${result.ErrorMessage}`);
        }
        const origin = result.Results[0];
        if (!origin) return;

        if (!this.BillToAddressID && origin.BillToAddressID) {
            this.BillToAddressID = origin.BillToAddressID;
            this.recordInheritedAddress(this, 'BillToAddressSnapshot', origin.BillToAddressID, origin.BillToAddressSnapshot);
        }
        if (!this.ShipToAddressID && origin.ShipToAddressID) {
            this.ShipToAddressID = origin.ShipToAddressID;
            this.recordInheritedAddress(this, 'ShipToAddressSnapshot', origin.ShipToAddressID, origin.ShipToAddressSnapshot);
        }
    }





    /**
     * Record WHY a line owes no tax, as a zero-amount price component (D73).
     *
     * A zero tax line looks identical whether the product was untaxable, we had no nexus, or the
     * buyer held a certificate — and those are different facts. An auditor asking "why was no tax
     * charged on this line" needs the reason, not the total, and the component trail is where the
     * rest of the line's reasoning already lives.
     */
    private async saveTaxReasons(persisted: mjBizAppsOrdersOrderLineEntity[]): Promise<void> {
        if (!this._taxReasons.size) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        for (const [index, reason] of this._taxReasons) {
            const line = persisted[index];
            if (!line?.ID) continue;
            const row = await provider.GetEntityObject<mjBizAppsOrdersOrderLinePriceComponentEntity>(
                'MJ_BizApps_Orders: Order Line Price Components',
                user,
            );
            row.NewRecord();
            row.OrderLineID = line.ID;
            row.Sequence = 900;
            row.ComponentType = 'Tax';
            row.Label = `no tax — ${reason}`;
            row.Amount = 0;
            row.RunningTotal = Number(line.LineTotalNet ?? 0);
            if (!(await row.Save())) {
                throw new Error(
                    `Failed to record why line ${line.LineNumber} owes no tax: ` +
                        `${row.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
        }
        this._taxReasons.clear();
    }

    /**
     * Write the price decomposition for lines that were priced by the engine (D69).
     *
     * Runs AFTER the lines are saved, because a component points at a line that must already exist.
     * Pricing disputes are inevitable and "the system computed it" is not an answer to a customer or
     * an auditor, so the reasoning is stored rather than recomputed later against rules that may by
     * then have changed.
     */
    private async savePriceComponents(options?: EntitySaveOptions): Promise<void> {
        if (!this._priceComponents.size) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const md = new Metadata();

        for (const [line, resolved] of this._priceComponents) {
            let seq = 0;
            for (const c of resolved.Components) {
                const row = await provider.GetEntityObject<mjBizAppsOrdersOrderLinePriceComponentEntity>(
                    'MJ_BizApps_Orders: Order Line Price Components',
                    user,
                );
                row.NewRecord();
                row.OrderLineID = line.ID;
                row.Sequence = seq++;
                row.ComponentType = c.ComponentType;
                row.Label = c.Label;
                row.Amount = c.Amount;
                row.RunningTotal = c.RunningTotal;
                if (c.SourceEntityName && c.SourceRecordID) {
                    const ent = md.EntityByName(c.SourceEntityName);
                    if (ent) {
                        row.SourceEntityID = ent.ID;
                        row.SourceRecordID = c.SourceRecordID;
                    }
                }
                if (!(await row.Save(options))) {
                    throw new Error(
                        `Failed to record the price breakdown for line ${line.LineNumber}: ` +
                            `${row.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                    );
                }
            }
        }
        this._priceComponents.clear();
    }

    /**
     * Delete the price breakdown a re-priced line carries from an earlier save, so the one written
     * now replaces it (#794).
     *
     * A saved line priced above zero counts as stated and is not re-priced, which kept this rare;
     * a line the engine prices at zero is re-priced on every save, and each save appended another
     * full set of components. One read covers every line priced in this save; a line inserted by
     * this save has no rows yet and matches nothing.
     */
    private async deleteSupersededPriceComponents(): Promise<void> {
        const ids = RequireUUIDs(
            [...new Set([...this._priceComponents.keys()].map((line) => line.ID).filter(Boolean))],
            'OrderLineID',
        );
        if (!ids.length) return;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<mjBizAppsOrdersOrderLinePriceComponentEntity>(
            {
                EntityName: 'MJ_BizApps_Orders: Order Line Price Components',
                ExtraFilter: `OrderLineID IN (${ids.map((id) => `'${id}'`).join(',')})`,
                ResultType: 'entity_object',
            },
            this.ContextCurrentUser,
        );
        if (!result.Success) {
            throw new Error(`Failed to read the earlier price breakdown: ${result.ErrorMessage}`);
        }
        for (const row of result.Results ?? []) {
            if (!(await row.Delete())) {
                throw new Error(
                    `Failed to replace the price breakdown for an order line: ${ExtractEntityErrorMessage(row)}`,
                );
            }
        }
    }

    /**
     * Derive each draft line's GL dimension tags and write them as `OrderLineDimension` rows.
     *
     * WHY THIS EXISTS. Order lines were never tagged, so every order-originated journal entry
     * reached the ledger carrying no dimensions (golive #236). A line can now state ONE tag by hand,
     * but the chart-of-accounts design needs five axes on a revenue line and needs them with no
     * human in the loop. This is that: the values are DERIVED, from the product's mapping and from
     * what the line itself is.
     *
     * CHILD ROWS, NOT THE COLUMNS. `OrderLine.DimensionID` / `.DimensionValueID` hold one axis, so
     * they cannot carry five. They stay the HUMAN OVERRIDE: somebody who sets a tag by hand overrules
     * what was derived for that one axis and nothing else.
     *
     * THE OVERRIDE IS STORED, NOT ONLY BOOKED. The column used to win only inside the journal entry
     * factory, so the child rows kept the derived value while the ledger carried the hand-set one,
     * and the line's own record of its tags disagreed with what it booked. `reconcileLineDimensions`
     * now applies the column before writing, so the child rows are exactly what the entry will carry.
     * Clearing the column puts the derived value back on the next save.
     *
     * A RULE BEATS THE PRODUCT MAPPING. They normally address different axes — Venture, Product and
     * Event come from the mapping; ARR-Type and Vintage are facts about this line — but where both
     * name one axis the rule wins, because it was computed from this line rather than from a default
     * somebody set on a category.
     *
     * DIFFED, NOT REWRITTEN. The obvious implementation deletes every row and re-inserts, which
     * writes a delete and an insert into the change log on every save of an unchanged order. Rows
     * that still derive the same way are left alone.
     *
     * BOOKED LINES ARE SKIPPED. Their tags are what the journal entry already carries, and trigger
     * 51003 freezes the line once `JournalEntryID` is stamped.
     *
     * NOT A PLACE THAT REFUSES. An unmapped product yields no tags, which books untagged — the state
     * every line was in before this existed. Where a GL account link REQUIRES a dimension, that is
     * the place to refuse, and it is a separate check: `RefuseUntaggedLines`, which the journal
     * entry factory runs on each line's finished entries (#417).
     */
    private async stampLineDimensions(
        persisted: mjBizAppsOrdersOrderLineEntity[],
        decisions?: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const lines = persisted.filter((line) => !line.JournalEntryID);
        if (!lines.length) return;

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const engine = await LoadAccountingEngine(provider, user);

        // NOTHING TO TAG WITH, SO NOTHING TO DO. Dimensions arrive from Business Central through
        // accounting's ERP sync; until that has run there are no axes, and every step below — the
        // product cache, the mapping read, the event dates, the per-line reconcile — would be work
        // that could only ever conclude "no tags". This is the state of an environment before the
        // sync lands, which is most of them, so it is worth leaving early rather than absorbing.
        if (!engine.Dimensions.length) return;

        const resolver = new DimensionDefaultResolver(ResolverEntities(), provider, user);

        await LoadOrdersEngine(provider, user);
        const productByID = new Map(
            OrdersEngine.Instance.Products.map((p) => [uuidKey(p.ID), p]),
        );
        const eventStarts = await this.loadEventStarts(lines.map((l) => l.ProductID));
        // A calendar day (#209): the dimension defaults this resolves are effective-dated against
        // `date` columns, so an instant answers the UTC day and an evening confirm would read
        // tomorrow's tags.
        const asOf = await CalendarDayOrToday(this.OrderDate, provider, user);

        const existing = await this.loadLineDimensionRows(lines.map((l) => l.ID));

        for (const line of lines) {
            const product = productByID.get(uuidKey(line.ProductID));
            const derived = MergeDerivedTags(
                await resolver.Resolve(
                    line.ProductID,
                    product?.ProductCategoryID ?? null,
                    product?.ProductTypeID ?? null,
                    line.CompanyID ?? product?.CompanyID ?? '',
                    asOf,
                ),
                DeriveLineDimensions(
                    {
                        SubscriptionAction: decisions?.get(line)?.Decision.Action ?? null,
                        EventStartsAt: eventStarts.get(uuidKey(line.ProductID)) ?? null,
                    },
                    engine as unknown as DimensionVocabulary,
                ),
            );

            await this.reconcileLineDimensions(line, derived, existing.get(uuidKey(line.ID)) ?? [], options);
        }
    }

    /** Event start dates for the given products, in one read. Non-event products simply have none. */
    private async loadEventStarts(productIDs: string[]): Promise<Map<string, string>> {
        const ids = RequireUUIDs([...new Set(productIDs.filter(Boolean))], 'ProductID');
        const out = new Map<string, string>();
        if (!ids.length) return out;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ID: string; EventStartsAt: string }>(
            {
                EntityName: EVENT_PRODUCT_ENTITY,
                ExtraFilter: `ID IN (${ids.map((id) => `'${id}'`).join(',')})`,
                Fields: ['ID', 'EventStartsAt'],
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        if (!res?.Success) {
            throw new Error(
                `Could not read event dates, so event lines cannot be tagged with a vintage: ` +
                    `${res?.ErrorMessage ?? 'no error message supplied'}`,
            );
        }
        for (const row of res.Results ?? []) {
            if (row.EventStartsAt) out.set(uuidKey(row.ID), row.EventStartsAt);
        }
        return out;
    }

    /** The dimension rows these lines already carry, keyed by line. One read for the whole order. */
    private async loadLineDimensionRows(
        lineIDs: string[],
    ): Promise<Map<string, mjBizAppsOrdersOrderLineDimensionEntity[]>> {
        const ids = RequireUUIDs([...new Set(lineIDs.filter(Boolean))], 'OrderLineID');
        const out = new Map<string, mjBizAppsOrdersOrderLineDimensionEntity[]>();
        if (!ids.length) return out;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<mjBizAppsOrdersOrderLineDimensionEntity>(
            {
                EntityName: ORDER_LINE_DIMENSION_ENTITY,
                ExtraFilter: `OrderLineID IN (${ids.map((id) => `'${id}'`).join(',')})`,
                ResultType: 'entity_object',
            },
            this.ContextCurrentUser,
        );
        if (!res?.Success) {
            throw new Error(
                `Could not read the existing dimension tags, so they cannot be reconciled: ` +
                    `${res?.ErrorMessage ?? 'no error message supplied'}`,
            );
        }
        for (const row of res.Results ?? []) {
            const key = uuidKey(row.OrderLineID);
            const list = out.get(key) ?? [];
            list.push(row);
            out.set(key, list);
        }
        return out;
    }

    /**
     * Bring a line's stored tags in line with what was derived plus the tag set on the line by hand,
     * touching only what differs. The hand-set tag wins on its axis, the same rule the journal entry
     * factory applies, so the stored rows and the booked entry cannot disagree.
     */
    private async reconcileLineDimensions(
        line: mjBizAppsOrdersOrderLineEntity,
        derived: LineDimensionTag[],
        existing: mjBizAppsOrdersOrderLineDimensionEntity[],
        options?: EntitySaveOptions,
    ): Promise<void> {
        const stored = MergeLineDimensions(
            { DimensionID: line.DimensionID, DimensionValueID: line.DimensionValueID },
            derived,
        );
        const wanted = new Map(stored.map((tag) => [uuidKey(tag.DimensionID), tag]));

        for (const row of existing) {
            const key = uuidKey(row.DimensionID);
            const want = wanted.get(key);
            if (!want) {
                if (!(await row.Delete())) {
                    throw new Error(
                        `Failed to remove a stale dimension tag from line ${line.LineNumber}: ` +
                            `${ExtractEntityErrorMessage(row)}`,
                    );
                }
                continue;
            }
            wanted.delete(key);
            if (uuidKey(row.DimensionValueID) !== uuidKey(want.DimensionValueID)) {
                row.DimensionValueID = want.DimensionValueID;
                if (!(await row.Save(options))) {
                    throw new Error(
                        `Failed to update a dimension tag on line ${line.LineNumber}: ` +
                            `${ExtractEntityErrorMessage(row)}`,
                    );
                }
            }
        }

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        for (const tag of wanted.values()) {
            const row = await provider.GetEntityObject<mjBizAppsOrdersOrderLineDimensionEntity>(
                ORDER_LINE_DIMENSION_ENTITY,
                this.ContextCurrentUser as UserInfo,
            );
            row.NewRecord();
            row.OrderLineID = line.ID;
            row.DimensionID = tag.DimensionID;
            row.DimensionValueID = tag.DimensionValueID;
            if (!(await row.Save(options))) {
                throw new Error(
                    `Failed to tag line ${line.LineNumber} with a dimension: ${ExtractEntityErrorMessage(row)}`,
                );
            }
        }
    }




    /**
     * Stamp an event line's service period from the EVENT's own dates (D-EVENT).
     *
     * WHY THIS IS NOT LEFT TO THE CALLER
     * An event product is bought in advance and earned on the day it happens: the money is deferred
     * revenue until then. That behaviour needs `ServicePeriodStart`/`End` — `AllBackEnd` recognizes
     * 100% on the END date, and `RequireServicePeriod` refuses to run without one.
     *
     * Leaving those dates to whoever creates the line means the recognition date for a conference is
     * hand-typed on every ticket sold, and a typo silently books revenue in the wrong period. The
     * event already knows when it is. Reading it from `EventProduct` makes the correct answer the
     * default and the ticket line carry no date at all.
     *
     * An explicitly-set period WINS and is never overwritten: a line covering only part of a
     * multi-day event, or a deliberate override, is a legitimate thing to express. Subscription
     * lines are untouched here and follow the same principle by a different route (D-TERMSTART): a
     * stated `ServicePeriodStart` is an INPUT to the term rather than the final word, so
     * `decideSubscriptions` starts the term on that date and the type's rules compute the end from
     * it. The period this column ends up holding is the settled term (see
     * `materializeSubscriptions`), which for a stated start begins on the very date that was typed.
     *
     * A product with no `EventProduct` row is simply not an event; nothing happens.
     */
    private async applyEventServicePeriod(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        if (!line.ProductID) return;

        // A REVERSAL takes its window from the line it unwinds, never from the event row. This runs
        // before `applyReversalOrigin`, so without this the event's CURRENT dates would be stamped
        // first and inheritance would then find the line already filled and leave it — silently
        // reversing a rescheduled event over the new dates rather than the ones that were sold.
        if (line.ReversesOrderLineID) return;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ EventStartsAt: string; EventEndsAt: string | null }>(
            {
                EntityName: EVENT_PRODUCT_ENTITY,
                ExtraFilter: `ID='${line.ProductID}'`,
                Fields: ['EventStartsAt', 'EventEndsAt'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const event = res?.Results?.[0];
        if (!event) return;

        // NOTE: EventProduct.Capacity is deliberately NOT enforced here — see
        // plans/archive/bizapps-orders-master.md §21b. A correct check cannot be written
        // against these tables alone.

        // Dates only when the line does not state its own — an explicitly-set period WINS.
        if (line.ServicePeriodStart || line.ServicePeriodEnd) return;
        if (!event.EventStartsAt) return;

        const start = new Date(event.EventStartsAt);
        // A single-day event has no end date; the period is that one day, so recognition lands on
        // the event itself rather than being left without an end for AllBackEnd to aim at.
        const end = event.EventEndsAt ? new Date(event.EventEndsAt) : start;
        line.ServicePeriodStart = start;
        line.ServicePeriodEnd = end;
    }

    /**
     * Build one draft per line, submit them as ONE set, then stamp each line with its entry.
     * Every step is inside the caller's transaction.
     */
    private async bookLines(
        lines: mjBizAppsOrdersOrderLineEntity[],
        options?: EntitySaveOptions,
        subs?: SubscriptionMaterialization,
        /** The schedule, already read for the tie check — it decides the Unbilled/AR split (D89). */
        scheduleRows?: ScheduleTimingFacts[],
        reversals: Map<string, ReversalContext> = new Map(),
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        const unbooked = lines.filter((l) => !l.JournalEntryID);
        if (unbooked.length === 0) return;

        const factory = new OrderJournalEntryFactory(
            await this.buildResolver(provider, user),
            this.entityIDFor(ORDER_LINE_ENTITY),
            this.entityIDFor(SUBSCRIPTION_TERM_ENTITY),
            this.entityIDFor(CHARGE_TYPE_ENTITY),
            provider,
            user,
        );

        // WHICH REVERSING LINES UNWIND A SCHEDULED ORIGIN (D92 §6). Read here, not in the factory:
        // the origin sits on a different order, so the factory would have to query for it. Empty
        // for an order that reverses nothing.
        const creditMemoByLine = this.creditMemosForReversals(unbooked, reversals);
        const drafts = await factory.BuildDrafts(
            this, unbooked, subs?.TermsByLine, subs?.RecognitionMonthsByLine, scheduleRows, creditMemoByLine,
        );
        const creditMemos = factory.DrainCreditMemos();
        // An order can legitimately produce NO entries: every line fully comped, so nothing to
        // debit or credit. Accounting refuses an empty draft set, quite correctly, so the call is
        // skipped rather than the order being refused for having no ledger impact. A return that
        // credits nothing still records that it credited nothing.
        if (drafts.length === 0) {
            await this.stampCreditMemos(creditMemos, lines, options);
            return;
        }
        const result = await this.submitDrafts(drafts, provider, user);

        if (!result.Success) {
            const lineFor = (index: number) => {
                const line = unbooked.find((l) => l.ID === drafts[index]?.OrderLineID);
                return line ? { LineNumber: line.LineNumber, Product: line.Product ?? null } : null;
            };
            // The codes go to the log for whoever traces the refusal; the person confirming gets a
            // sentence per refusal naming the line and what to change (bizapps-orders#742).
            LogError(
                `Journal entry booking failed for order ${this.OrderNumber ?? this.ID}: ` +
                    BookingErrorLogText(result.Errors, lineFor),
            );
            throw new Error(`The order could not be booked, and nothing was posted. ${DescribeBookingErrors(result.Errors, lineFor)}`);
        }

        await this.stampJournalEntryIDs(lines, drafts, result, options);
        await this.stampCreditMemos(creditMemos, lines, options);

        // ADVANCE BOTH TOTALS IN THIS TRANSACTION (D92) — the totals are the ledger's summary of
        // itself, and a separate writer is how they drift from the journal lines they summarise.
        //
        // BilledToDate matters here for the ORDINARY order, the one with no schedule: booking IS
        // its invoice, so nothing else will ever advance it. Left at zero, rule 2 would read "no
        // deferred balance" and every monthly subscription release would debit Unbilled Receivable
        // instead of relieving the Deferred that booking created — a contract asset invented on the
        // commonest order in the system, with the entry balancing either way.
        const billedAtBooking = factory.DrainBilled();
        const recognizedAtBooking = factory.DrainRecognized();
        for (const orderLineID of new Set([...billedAtBooking.keys(), ...recognizedAtBooking.keys()])) {
            const billed = billedAtBooking.get(orderLineID) ?? 0;
            const recognized = recognizedAtBooking.get(orderLineID) ?? 0;
            if (billed === 0 && recognized === 0) continue;
            // The copy booking read and the subscription step saved, never `this.Lines`: that copy
            // predates both, and a full-row save of it writes their columns back as they were.
            const line = lines.find((l) => UUIDsEqual(l.ID, orderLineID));
            const target = line ?? (await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(ORDER_LINE_ENTITY, user));
            // Not on this order: a reversal's credit memo un-bills the ORIGIN line (D92 §6).
            if (!line) MarkAsOrdersOwnWrite(target);
            if (!line && !(await target.Load(orderLineID))) {
                throw new Error(`Order line ${orderLineID} could not be loaded to advance its RecognizedToDate.`);
            }
            target.BilledToDate = Number(target.BilledToDate ?? 0) + billed;
            target.RecognizedToDate = Number(target.RecognizedToDate ?? 0) + recognized;
            if (!(await target.Save(options))) {
                throw new Error(
                    target.LatestResult?.CompleteMessage ??
                        `The running totals could not be advanced on order line ${orderLineID}.`,
                );
            }
        }
    }

    /**
     * Invoke accounting's SET operation. Resolved through MJ's class factory by key so this
     * package does not hard-depend on the accounting server package at build time.
     */
    private async submitDrafts(
        drafts: OrderLineDraft[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<CreateJournalEntriesResult> {
        const op = ResolveAccountingOperation<{ Drafts: unknown[] }, CreateJournalEntriesResult>(
            'Accounting.CreateJournalEntries',
            'book journal entries',
        );

        const result = await op.Execute({ Drafts: drafts.map((d) => d.Draft) }, { provider, user });

        // The envelope reports transport/authorization failure; the payload reports the
        // accounting-domain outcome. Both must be checked — a successful call can still carry
        // a failed booking.
        if (!result.Success) {
            throw new Error(
                `Accounting.CreateJournalEntries did not execute: ${result.ErrorMessage ?? result.ResultCode ?? 'unknown error'}`,
            );
        }
        if (!result.Output) {
            throw new Error(`Accounting.CreateJournalEntries returned no payload.`);
        }
        return result.Output;
    }

    /**
     * Stamp each line with its BOOKING entry (NULL→value-once; trigger 51008 enforces the same
     * rule independently). Recognition entries are forward-dated releases — they belong to the
     * schedule, not to the line's booking pointer, so they are skipped here.
     */
    private async stampJournalEntryIDs(
        /** The lines booking read, as `materializeSubscriptions` left them. */
        lines: mjBizAppsOrdersOrderLineEntity[],
        drafts: OrderLineDraft[],
        result: CreateJournalEntriesResult,
        options?: EntitySaveOptions,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const results = result.Results ?? [];

        for (let i = 0; i < drafts.length; i++) {
            if (!drafts[i].IsBooking) continue;
            const jeID = results[i]?.JournalEntryID;
            if (!jeID) {
                throw new Error(
                    `Accounting reported success but returned no journal entry for order line index ${i}.`,
                );
            }

            // THE COPY BOOKING READ, not the one in `this.Lines`. `materializeSubscriptions` set the
            // subscription link and the term's service period on this copy and saved it; the copy in
            // `this.Lines` was loaded before that and carries neither. MJ's update writes every
            // column, so saving that copy here put the link back to NULL on every subscription line.
            // Falls back to loading through the entity's OWN provider to see uncommitted transactions.
            let line = lines.find((l) => UUIDsEqual(l.ID, drafts[i].OrderLineID));
            if (!line) {
                const loadedLine = await provider.GetEntityObject<mjBizAppsOrdersOrderLineEntity>(
                    ORDER_LINE_ENTITY,
                    this.ContextCurrentUser,
                );
                if (await loadedLine.Load(drafts[i].OrderLineID)) {
                    line = loadedLine;
                }
            }
            if (!line) {
                throw new Error(
                    `Order line with ID ${drafts[i].OrderLineID} could not be loaded to stamp JournalEntryID.`,
                );
            }

            // JournalEntryID lives on Order Line. Event/Subscription/etc. IS-A children
            // in this.Lines would otherwise Save() as the leaf, whose clean-leaf
            // finalizeSave used to throw on parent virtuals (OrderHeader).
            const stampTarget = this.resolveOrderLineForStamp(line);
            /**
             * Orders' OWN write, and marked as one rather than left to the graph loops.
             *
             * The three loops set the bypass from `bookingInFlight`, and this runs only while booking,
             * so on the common path the flag is already true. It is not true on either of the other two
             * ways this line can arrive: loaded fresh above when it is not in `this.Lines`, or resolved
             * UP the IS-A chain by `resolveOrderLineForStamp`, which returns the parent Order Line of an
             * Event or Subscription line — an object no loop ever touched.
             *
             * Nothing refuses it today, because the deal server confirms the order BEFORE it writes the
             * Won status, so the freeze is not yet in place while this runs. That is an ordering in
             * another app, and this write does not need to depend on it: stamping the entry the booking
             * just created is Orders' own bookkeeping by any reading.
             */
            MarkAsOrdersOwnWrite(stampTarget);
            stampTarget.JournalEntryID = jeID;

            const saveOptions = new EntitySaveOptions();
            if (options) {
                Object.assign(saveOptions, options);
            }
            saveOptions.IsParentEntitySave = true;

            const saved = await stampTarget.Save(saveOptions);
            if (!saved) {
                throw new Error(
                    `Failed to stamp JournalEntryID on order line ${stampTarget.LineNumber}: ${ExtractEntityErrorMessage(stampTarget)}`,
                );
            }
        }
    }

    /**
     * Bring the in-memory lines up to what booking wrote, without marking them dirty.
     *
     * Booking writes through the copies it read (`loadLinesForBooking`), so the lines in `this.Lines`
     * miss the subscription link, the term's service period, the booking entry and the running
     * totals. The caller keeps this object after the confirm; a line left stale there reads as
     * unbooked, and one left dirty would write the stale values back on the next save.
     */
    private adoptBookedLineState(booked: mjBizAppsOrdersOrderLineEntity[]): void {
        const fields = [
            'SubscriptionID',
            'ServicePeriodStart',
            'ServicePeriodEnd',
            'JournalEntryID',
            'BilledToDate',
            'RecognizedToDate',
            'CreditMemoAmount',
            'ScheduleReduction',
        ] as const;
        for (const line of this.Lines.Items) {
            const persisted = booked.find((b) => UUIDsEqual(b.ID, line.ID));
            if (!persisted) continue;
            for (const name of fields) {
                line.Set(name, persisted.Get(name));
                // `Set` routes an inherited field to the IS-A parent, so both copies take the new baseline.
                for (let e: BaseEntity | null = line; e; e = e.ISAParent) e.GetFieldByName(name)?.ResetOldValue();
            }
        }
    }

    /**
     * Walk up the IS-A chain to the Order Line that owns `JournalEntryID`.
     * Event Order Line / Subscription Order Line instances in `this.Lines` are
     * children of that row; stamping on the parent and saving with
     * `IsParentEntitySave` skips leaf delegation.
     */
    private resolveOrderLineForStamp(
        line: mjBizAppsOrdersOrderLineEntity,
    ): mjBizAppsOrdersOrderLineEntity {
        let current: BaseEntity = line;
        while (current.ISAParent) {
            current = current.ISAParent;
        }
        return current as mjBizAppsOrdersOrderLineEntity;
    }



    // ─── Subscriptions (D45/D46) ───────────────────────────────────────────────

    /**
     * For every subscription line, apply the type's rules and materialize the Subscription (find,
     * extend, reactivate, or create) plus the SubscriptionTerm this purchase bought.
     *
     * Runs BEFORE booking so the recognition entries can anchor to the term and use its
     * anchored/prorated window — a calendar-anchored membership bought in July does NOT recognize
     * over July→July; it recognizes over July→Dec at a prorated amount.
     *
     * All rule evaluation is delegated to `SubscriptionBehavior`, which is pure. This method does
     * the persistence, inside the caller's transaction.
     */
    private async materializeSubscriptions(
        lines: mjBizAppsOrdersOrderLineEntity[],
        decisions: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
        reversals: Map<string, ReversalContext>,
        options?: EntitySaveOptions,
    ): Promise<SubscriptionMaterialization> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser;
        const out: SubscriptionMaterialization = { TermsByLine: new Map(), RecognitionMonthsByLine: new Map() };

        // REVERSALS FIRST, and OUTSIDE the early return below: a return order buys nothing, so it has
        // no decisions at all and every line of the loop that follows is skipped for it — but its
        // schedule still has to mirror the one it unwinds, and that needs a cadence.
        await this.inheritReversalCadence(lines, reversals, out);

        if (decisions.size === 0) return out;

        // The decisions were made against the PENDING line objects; re-key them by ID so they can
        // be matched to the freshly loaded, now-persisted lines.
        //
        // LOWERCASED: a GUID that round-trips through SQL Server comes back uppercased, so keying
        // on the raw value silently misses every lookup — the subscription would be created with no
        // term attached, and the recognition schedule would then fail for want of a coverage window.
        const byLineID = new Map<string, SubscriptionDecisionForLine>();
        for (const [pending, decided] of decisions) {
            if (pending.ID) byLineID.set(uuidKey(pending.ID), decided);
        }

        // Subscriptions created during THIS pass, so a later line extending a sibling's
        // subscription can resolve the placeholder to the id that now exists.
        const createdByDedupeKey = new Map<string, string>();

        for (const line of lines) {
            const decided = byLineID.get(uuidKey(line.ID));
            if (!decided) continue;
            const { Product: product, Rules: rules, Decision: decision } = decided;

            // A line extending a subscription an EARLIER LINE of this order is creating
            // carries a placeholder, because that subscription did not exist when the
            // decision was made. Swap in the real ID now that the sibling has written it.
            if (decision.SubscriptionID === PENDING_SIBLING_ID) {
                const sibling = createdByDedupeKey.get(decided.DedupeKey);
                if (!sibling) {
                    throw new Error(
                        `Order line ${line.LineNumber} (${product.Name}) extends a subscription from an ` +
                            `earlier line of this order, but that line did not create one.`,
                    );
                }
                decision.SubscriptionID = sibling;
            }

            const subscriptionID =
                decision.Action === 'CreateNew'
                    ? await this.createSubscription(line, product, rules, decision, decided.Subscriber, options)
                    : await this.touchExistingSubscription(
                          decision,
                          !!line.RenewsSubscriptionID,
                          options,
                          DisplacedStartEventData(line.ID, decided.Decision, decided.RequestedStart, decided.RequestedEnd),
                          line.RenewsSubscriptionID ? { ProductID: product.ID, SubscriptionTypeID: rules.ID } : undefined,
                          decided.RetireGatewaySubscriptionID,
                          decided.GatewayRenewal,
                      );

            // Remember it so a later line for the same subscription resolves above.
            if (decision.Action === 'CreateNew') createdByDedupeKey.set(decided.DedupeKey, subscriptionID);

            const planned = decision.Terms ?? [decision.Term!];

            // The LINE is the authority on price — `savePendingLines` already inserted it at the
            // prorated quantity. Taking the terms' amounts from it makes booking (line net), the
            // terms, and the recognition schedules reconcile exactly; numbers that must agree or
            // deferred revenue never clears to zero. Several terms split it by their shares, the
            // last taking the rounding, so they still add up to the line (golive #338).
            const lineNet = Number(line.LineTotalNet ?? planned.reduce((a, t) => a + t.Amount, 0));
            let allocated = 0;
            const written: Array<{ ID: string; StartDate: Date; EndDate: Date; Amount: number; Quantity: number }> = [];
            for (const [i, term] of planned.entries()) {
                term.Amount =
                    i === planned.length - 1
                        ? Math.round((lineNet - allocated) * 100) / 100
                        : Math.round(lineNet * term.Share * 100) / 100;
                allocated = Math.round((allocated + term.Amount) * 100) / 100;

                const termEntity = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionTermEntity>(
                    SUBSCRIPTION_TERM_ENTITY,
                    user,
                );
                termEntity.NewRecord();
                termEntity.SubscriptionID = subscriptionID;
                termEntity.TermNumber = term.TermNumber;
                termEntity.OrderLineID = line.ID;
                termEntity.StartDate = term.StartDate;
                termEntity.EndDate = term.EndDate;
                termEntity.Amount = term.Amount;
                termEntity.IsProrated = term.IsProrated;
                termEntity.ProrationFactor = term.ProrationFactor;
                // The seats bought, not `line.Quantity`: by now that is prorated (#589).
                termEntity.Quantity = decided.Seats;
                // Frozen at purchase: later changes to the product's rules must never restate a
                // term that has already been booked.
                termEntity.RevenueRecognitionTypeID = product.RevenueRecognitionTypeID;
                termEntity.Status = 'Active';

                if (!(await termEntity.Save(options))) {
                    throw new Error(
                        `Failed to create subscription term ${term.TermNumber} for order line ${line.LineNumber}: ` +
                            `${termEntity.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                    );
                }
                written.push({
                    ID: termEntity.ID,
                    StartDate: term.StartDate,
                    EndDate: term.EndDate,
                    Amount: term.Amount,
                    Quantity: decided.Seats,
                });
            }

            // The terms are the coverage windows the schedules must follow, and the cadence decides
            // how many slices each window produces.
            out.TermsByLine.set(line.ID, written);
            out.RecognitionMonthsByLine.set(line.ID, decided.Behavior.RecognitionMonths(rules));

            // The line's stored service period is the SETTLED term — the coverage actually sold.
            //
            // Where the line stated a start, the term already begins on that date, so this stamp
            // simply confirms it. Where it stated none, this is how the derived window becomes
            // readable on the line. And where the rules overrode the stated date (an extension
            // continuing existing coverage), the stored period must follow the term rather than the
            // request, or the line would advertise coverage the subscription does not have.
            //
            // The END is the last term's. A stated end is honored (golive #338), so it changes only
            // when an extension moved the start, and then the stated length moves with it.
            line.ServicePeriodStart = planned[0].StartDate;
            line.ServicePeriodEnd = planned[planned.length - 1].EndDate;
            // The forward link, which nothing was writing. Subscription.OrderLineID
            // recorded the reverse, so the subscription knew its line while the line
            // did not know its subscription — and PreviewConfirmOperation reads
            // exactly this field to show what a confirm will create, so the pre-flight
            // could never show subscription detail for a line. Set here because the
            // line is already being saved on the next statement; it costs no extra write.
            line.SubscriptionID = subscriptionID;
            const serverLine = line as unknown as { BypassBookedCheck?: boolean; BypassExternalEditVeto?: boolean };
            serverLine.BypassBookedCheck = true;
            /**
             * ONLY WHILE BOOKING, and the two flags part company here.
             *
             * `BypassBookedCheck` is safe to set unconditionally on this loop: it means "the booked-parent
             * rule already ran at the header", and it did. `BypassExternalEditVeto` means "this write is
             * Orders' own", and THIS LOOP CANNOT CLAIM THAT — it runs on any header save with dirty
             * lines, including one a person started from the deal workspace's Add/Remove buttons.
             *
             * Setting it unconditionally put golive#206 item 1's defect back on a different screen: the
             * deal form's grid refused a line on a locked deal while the workspace, one screen over,
             * saved the whole order and was never asked. Item 1 says "whichever screen or API path it
             * comes from".
             *
             * Booking is the case that genuinely is Orders' own work — the deal close confirms the order,
             * and the freeze is not in place yet when it does. Nothing at the header level runs the
             * external veto, so outside booking this loop has to let the line be asked.
             */
            serverLine.BypassExternalEditVeto = this.bookingInFlight;
            // Checked like the term save above: a refused save here left the line's link and service
            // period unwritten while the confirm reported success.
            if (!(await line.Save(options))) {
                throw new Error(
                    `Failed to link order line ${line.LineNumber} to its subscription: ` +
                        `${line.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }

            // `lines` were loaded for booking, so they are separate objects from `this.Lines`. Booking
            // later saves the `this.Lines` copy (journal entry and running-total stamps), and an update
            // writes every column, so that copy has to carry what was just written or it puts the
            // link and the service period back to their pre-confirm values.
            const inMemory = this.Lines.Items.find((l) => l !== line && UUIDsEqual(l.ID, line.ID));
            if (inMemory) {
                inMemory.SubscriptionID = line.SubscriptionID;
                inMemory.ServicePeriodStart = line.ServicePeriodStart;
                inMemory.ServicePeriodEnd = line.ServicePeriodEnd;
            }
        }

        return out;
    }

    /**
     * The subscription lines of this draft whose terms overlap coverage in their family, and what
     * confirm will do with each (golive #276). Writes nothing.
     *
     * Runs the same decision pass confirm runs, over the SAVED lines. A saved draft already carries
     * its bundle children (every draft save expands bundles), so a band sold inside a bundle is
     * reported on its own child line, and acknowledged there.
     */
    public async PreviewCoverageOverlaps(): Promise<LineCoverageOverlap[]> {
        if (this.IsSaved && !this.Lines.IsLoaded) await this.Lines.Load();
        const out: LineCoverageOverlap[] = [];
        await this.decideSubscriptions(out);
        return out;
    }

    /**
     * Evaluate the subscription rules for every pending line, BEFORE any of them is inserted.
     *
     * Pure with respect to this app's tables — it reads the catalog and any existing subscription,
     * then asks the behaviour what to do. Nothing is written, so a rules rejection aborts the
     * confirm before a single line exists.
     *
     * `preview` turns refusals into answers: a line the rules reject is skipped, and every line
     * whose term overlaps coverage in its family is collected there instead of throwing. That is
     * how `Orders.CheckCoverageOverlap` asks the same question confirm does without confirming.
     */
    private async decideSubscriptions(
        preview?: LineCoverageOverlap[],
    ): Promise<Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>> {
        const out = new Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>();
        const subLines = await this.subscriptionLines([...this.Lines.Items]);
        if (subLines.length === 0) return out;

        // Settings drive whether the organization is inferred at all, so load the cache once here
        // rather than per line.
        await OrdersSettings.Load(this.ProviderToUse as unknown as IMetadataProvider, this.ContextCurrentUser);

        // What an EARLIER line of this same order has already decided to create,
        // keyed the way the type defines a duplicate. Without this the rules only
        // ever see the database, so two lines for one subscription both decide
        // "create" — see PENDING_SIBLING_ID.
        const pendingSiblings = new Map<string, ExistingSubscription>();
        // The same, for other BANDS: terms earlier lines of this order will create, keyed by
        // family and holder, so two bands on one order are checked against each other too.
        const pendingFamily = new Map<string, Array<FamilyCoverageTerm & { ProductID: string }>>();
        const familyNames = await this.loadFamilyNames(subLines.map((s) => s.product.SubscriptionFamilyID));

        // The order's booking day, as a calendar day (#209). `Decide` reduces it with `utcDay` and
        // the settled term reaches `SubscriptionTerm.StartDate`/`EndDate`, both `DATE NOT NULL`, so
        // an instant taken at 9 PM Eastern would start coverage tomorrow.
        //
        // Resolved ONCE for the whole confirm rather than per line: it cannot vary by line, and
        // this method runs inside the transaction `confirm` opens, where the fallback's metadata
        // read is least welcome. That read stays unlikely for the reason the initial-payment site
        // gives — `OrderDate` is defaulted at `NewRecord()` since #168 — and `CalendarDayOrToday`
        // skips it entirely whenever the day is stated, which is the normal case. Hoisting it out
        // of the transaction would mean restructuring `confirm`, which is not this issue's job.
        const purchaseDay = await CalendarDayOrToday(
            this.OrderDate,
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );

        // Seats a concession added at no charge while the order was a draft (#686). The term counts
        // them with the seats bought, so grants and renewals do too.
        const conceded = await this.approvedSeatAdditions(subLines.map((s) => s.line.ID));

        for (const { line, product, rules } of subLines) {
            const behavior = this.behaviorFor(rules);
            // Before anything else reads the quantity: `prepareLines` prorates it after this pass,
            // and the prorated figure prices the short period but no longer counts seats (#589).
            const seats = behavior.SeatCount(rules, Number(line.Quantity ?? 0));
            if ('Error' in seats) {
                if (preview) continue;
                throw new Error(`Order line ${line.LineNumber} (${product.Name}): ${seats.Error}`);
            }
            let subscriber = await this.withInferredOrganization(this.resolveSubscriber(line));
            const identity = behavior.DedupeIdentity(rules, subscriber);
            const match = behavior.DedupeMatch(rules, subscriber);
            const dedupeKey = `${product.ID}|${identity.OrganizationID ?? ''}|${identity.PersonID ?? ''}`;
            // An explicitly named subscription wins; then a sibling line of THIS order;
            // then one already in the database for this subscriber and product (D62).
            const existing = line.RenewsSubscriptionID
                ? await this.loadSubscriptionState(`ID='${line.RenewsSubscriptionID}'`)
                : (pendingSiblings.get(dedupeKey) ??
                   (match.OrNoPerson ? pendingSiblings.get(`${product.ID}|${identity.OrganizationID}|`) : undefined) ??
                   (await this.findExistingSubscription(product.ID, match)));

            // NAMING a subscription IS the statement of who the subscriber is. Requiring the line to
            // restate it would make renewing a seat impossible without repeating the person, and any
            // mismatch between the two would be a silent contradiction. The target wins.
            if (line.RenewsSubscriptionID && existing) {
                subscriber = {
                    OrganizationID: existing.HolderOrganizationID ?? null,
                    PersonID: existing.BeneficiaryPersonID ?? null,
                };
            }

            // WHEN COVERAGE BEGINS, when the line states it (D-TERMSTART) — a different question
            // from `PurchaseDate` below, which stays the booking date.
            //
            // Readable here only because this method runs BEFORE `prepareLines`, which stamps the
            // settled term back onto the same column. Reading it after that point would find the
            // engine's own answer and treat it as the user's.
            //
            // The column therefore does double duty — the user's INPUT before confirm, the settled
            // term after — and that is only sound because an order confirms exactly once and is
            // locked afterward. That lock is load-bearing for this design: were an order ever made
            // re-confirmable, the second pass would read the first pass's term as a stated start.
            const requestedStart = line.ServicePeriodStart ? new Date(line.ServicePeriodStart) : null;
            // The stated END, read under the same rule and for the same reason (golive #338): the
            // coverage runs to it, as one term or one per type term length.
            const requestedEnd = line.ServicePeriodEnd ? new Date(line.ServicePeriodEnd) : null;

            const decision = behavior.Decide({
                Rules: rules,
                PurchaseDate: purchaseDay,
                // The line is not saved yet, so `LineTotalNet` is not computed — derive the same
                // figure OrderLineEntityServer will: quantity × price, less the discount.
                Amount: this.pendingLineNet(line),
                Existing: existing,
                Subscriber: subscriber,
                // A renewal continues the NAMED subscription rather than starting one, so the
                // concurrency rule must not refuse it (D55).
                IsRenewal: !!line.RenewsSubscriptionID,
                RequestedStartDate: requestedStart,
                RequestedEndDate: requestedEnd,
                // The line's answer to "the subscriber already holds this product" (golive #299).
                RequestedAction: line.SubscriptionAction,
                // A renewal the payment gateway already charged for (E4): continue the subscription it names.
                GatewayRenewal: !!line.RenewsSubscriptionID && IsGatewayRenewal(this),
            });

            if (decision.Action === 'Reject') {
                if (preview) continue;
                // A rules violation fails the WHOLE confirm — booking is all-or-none, and a
                // silently-dropped subscription would leave a paid-for line with no coverage.
                throw new Error(
                    `Order line ${line.LineNumber} (${product.Name}) cannot be subscribed: ${decision.RejectReason}`,
                );
            }

            // A subscription a payment gateway bills (E2b): another order must not extend, renew or
            // move it while the gateway keeps charging on its own schedule. A cancelled one may come
            // back as a fresh start: its old gateway id is retired, and the checkout hand-over gives
            // it a new gateway subscription once paid.
            const gatewayVerdict = ProviderBilledPurchaseVerdict(
                decision.Action,
                existing,
                !!line.RenewsSubscriptionID,
                !!line.RenewsSubscriptionID && IsGatewayRenewal(this),
            );
            if (gatewayVerdict.Kind === 'Refuse') {
                if (preview) continue;
                throw new Error(`Order line ${line.LineNumber} (${product.Name}) cannot be confirmed: ${gatewayVerdict.Message}`);
            }

            // ANOTHER BAND of the same offering (golive #276). The lookup above matches on the
            // product, so a holder with coverage under a sibling band found nothing and a second
            // subscription for the same dates was created and billed. A renewal names its target
            // outright, so it continues that subscription and is not checked.
            // The whole coverage the line buys, which spans several terms when it states an end past
            // the first (golive #338).
            const coverageEnd = CoverageEndOf(decision);
            if (decision.Term && coverageEnd && product.SubscriptionFamilyID && !line.RenewsSubscriptionID) {
                const familyKey = `${uuidKey(product.SubscriptionFamilyID)}|${identity.OrganizationID ?? ''}|${identity.PersonID ?? ''}`;
                const noPersonKey = `${uuidKey(product.SubscriptionFamilyID)}|${identity.OrganizationID ?? ''}|`;
                const siblings = [
                    ...(pendingFamily.get(familyKey) ?? []),
                    ...(match.OrNoPerson ? (pendingFamily.get(noPersonKey) ?? []) : []),
                ].filter((s) => !UUIDsEqual(s.ProductID, product.ID));
                const overlaps = OverlappingCoverage(
                    [...siblings, ...(await this.loadFamilyCoverage(product, match, decision.Term.StartDate))],
                    decision.Term.StartDate,
                    coverageEnd,
                );
                const verdict = behavior.DecideCoverageOverlap({
                    Rules: rules,
                    Family: familyNames.get(uuidKey(product.SubscriptionFamilyID)) ?? product.SubscriptionFamilyID,
                    ProductName: product.Name,
                    Overlaps: overlaps,
                    Acknowledged: !!line.AcknowledgesCoverageOverlap,
                });
                if (preview) {
                    if (verdict.Outcome !== 'None') preview.push({ Line: line, Decision: verdict, Overlaps: overlaps });
                } else if (verdict.Outcome === 'Refused' || verdict.Outcome === 'NeedsAck') {
                    throw new Error(`Order line ${line.LineNumber} (${product.Name}) cannot be confirmed: ${verdict.Message}`);
                } else if (verdict.Outcome === 'Acknowledged') {
                    // The acknowledgment is what lets this line through, so it needs the person
                    // confirming to hold the grant and the line to say why (bizapps-orders#511).
                    const refusal = RunAlongsideRefusal(
                        line,
                        this.ContextCurrentUser as UserInfo,
                        this.ProviderToUse as unknown as IMetadataProvider,
                    );
                    if (refusal) {
                        throw new Error(`Order line ${line.LineNumber} (${product.Name}) cannot be confirmed: ${refusal}`);
                    }
                    LogStatus(`Order ${this.OrderNumber ?? this.ID} line ${line.LineNumber}: ${verdict.Message} Reason: ${line.CoverageOverlapReason}`);
                } else if (verdict.Outcome !== 'None') {
                    LogStatus(`Order ${this.OrderNumber ?? this.ID} line ${line.LineNumber}: ${verdict.Message}`);
                }
                pendingFamily.set(familyKey, [
                    ...(pendingFamily.get(familyKey) ?? []),
                    {
                        ProductID: product.ID,
                        SubscriptionID: null,
                        SubscriptionNumber: null,
                        ProductName: product.Name,
                        StartDate: decision.Term.StartDate,
                        EndDate: coverageEnd,
                        ConcurrencyMode: rules.ConcurrencyMode,
                        SubscriptionTypeCode: rules.Code,
                        CancellationMode: rules.CancellationMode,
                        GracePeriodDays: rules.GracePeriodDays,
                        // Another line of this order has no subscription yet, so there is nothing to cancel.
                        Cancelable: false,
                    },
                ]);
            }

            // A stated start that existing coverage displaced. NOT an error: extending a
            // subscription mid-term and stating where the new term begins are both reasonable,
            // and only one of them can win — coverage cannot overlap or gap. Reported rather than
            // swallowed so the date's disappearance is traceable to a rule instead of looking
            // like the field was never saved.
            if (!preview && decision.StartOverrideIgnored && decision.Term && requestedStart) {
                LogStatus(
                    `Order ${this.OrderNumber ?? this.ID} line ${line.LineNumber} (${product.Name}): the term start ` +
                        `${requestedStart.toISOString().slice(0, 10)} stated on the line was not used. This line ` +
                        `extends an existing subscription, so its term begins the day after current coverage ends — ` +
                        `${decision.Term.StartDate.toISOString().slice(0, 10)}.`,
                );
            }
            // Its end moves with it: the stated length is kept from the new start (golive #338).
            if (!preview && decision.EndOverrideIgnored && coverageEnd && requestedEnd) {
                LogStatus(
                    `Order ${this.OrderNumber ?? this.ID} line ${line.LineNumber} (${product.Name}): the coverage end ` +
                        `${requestedEnd.toISOString().slice(0, 10)} stated on the line was not used; coverage ends ` +
                        `${coverageEnd.toISOString().slice(0, 10)}.`,
                );
            }

            // Record what this line will produce, so a LATER line covering the same
            // subscription extends it (or is refused) instead of creating a second.
            // A real renewal target is left alone: it is already in the database, so
            // the ordinary lookup finds it.
            //
            // Not for a line that deliberately starts a SECOND subscription beside one the subscriber
            // already holds (`SubscriptionAction = CreateNew`). Recording it would point a later
            // line at the existing subscription with this line's term end, pairing one
            // subscription's id with another's coverage. A later line instead finds the existing
            // subscription in the database, as it would on a separate order.
            const deliberateSecond = decision.Action === 'CreateNew' && !!existing && line.SubscriptionAction === 'CreateNew';
            if (decision.Term && !line.RenewsSubscriptionID && !deliberateSecond) {
                pendingSiblings.set(dedupeKey, {
                    ID: existing?.ID ?? PENDING_SIBLING_ID,
                    Status: 'Active',
                    HolderOrganizationID: subscriber.OrganizationID,
                    BeneficiaryPersonID: subscriber.PersonID,
                    LatestTermEnd: coverageEnd,
                    LatestTermNumber: decision.Terms ? decision.Terms[decision.Terms.length - 1].TermNumber : decision.Term.TermNumber,
                });
            }

            out.set(line, {
                Product: product,
                Rules: rules,
                Decision: decision,
                Behavior: behavior,
                Subscriber: subscriber,
                DedupeKey: dedupeKey,
                RequestedStart: requestedStart,
                RequestedEnd: requestedEnd,
                RetireGatewaySubscriptionID: gatewayVerdict.Kind === 'FreshStart' ? (existing?.ProviderSubscriptionID ?? undefined) : undefined,
                GatewayRenewal: !!line.RenewsSubscriptionID && IsGatewayRenewal(this),
                Seats: seats.Seats + (conceded.get(String(line.ID ?? '').toLowerCase()) ?? 0),
            });
        }
        return out;
    }

    /** Per line, the seats its approved Seats concessions added. A line not yet saved has none. */
    private async approvedSeatAdditions(lineIDs: Array<string | null | undefined>): Promise<Map<string, number>> {
        const out = new Map<string, number>();
        const ids = lineIDs.filter((id): id is string => !!id);
        if (!ids.length) return out;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ OrderLineID: string; AddedQuantity: number | null }>(
            {
                EntityName: ORDER_CONCESSION_ENTITY,
                ExtraFilter:
                    `OrderLineID IN (${RequireUUIDs(ids, 'OrderLineID').map((id) => `'${id}'`).join(',')}) ` +
                    `AND DeliveryForm = 'Seats' AND Status = 'Approved'`,
                Fields: ['OrderLineID', 'AddedQuantity'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        for (const c of res?.Results ?? []) {
            const key = c.OrderLineID.toLowerCase();
            out.set(key, (out.get(key) ?? 0) + Number(c.AddedQuantity ?? 0));
        }
        return out;
    }

    /**
     * WHO a line is for: the line's ship-to, falling back to the order header (D61).
     *
     * Ship-to on a line means "where this goes" for a physical product and "who this is for" when
     * there is nothing to ship. A subscription line therefore reads its subscriber from the same
     * fields a shipped line reads its destination from — one question, two kinds of answer.
     *
     * The fallback is per-side, not all-or-nothing: a line may name only a person (a seat bought
     * under the order's customer organization) and still inherit that organization from the header.
     */
    private resolveSubscriber(line: mjBizAppsOrdersOrderLineEntity): SubscriberIdentity {
        // The same fallback entitlement grants and gift cards use, so all three name one party (#622).
        return ResolveLineParty(line, this);
    }

    /**
     * Fill in the organization from the person's affiliation, when it was left blank (D64).
     *
     * Only ever ADDS: an organization that was stated — on the line, the order's ship-to, or its
     * customer — is never second-guessed. And it only runs when the setting says so, so a
     * deployment that would rather not infer anything simply turns it off and blank stays blank.
     */
    private async withInferredOrganization(subscriber: SubscriberIdentity): Promise<SubscriberIdentity> {
        if (subscriber.OrganizationID) return subscriber;
        if (!subscriber.PersonID) return subscriber;
        if (!OrdersSettings.AutoPopulateOrganizationFromPerson) return subscriber;

        // The affiliation question is asked AS OF a calendar day, and the `Relationship` rows it
        // reads carry `StartDate`/`EndDate` `date` columns (#209). An instant answers the UTC day,
        // so an evening confirm asked about tomorrow — and a person who changes employer overnight
        // would be filed against the wrong organization on the order.
        const asOf = await CalendarDayOrToday(
            this.OrderDate,
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
        const inferred = await this.organizationAsOf(subscriber.PersonID, asOf);
        return inferred ? { ...subscriber, OrganizationID: inferred, OrganizationInferred: true } : subscriber;
    }

    /**
     * The organization a person belonged to AS OF the order date (D64).
     *
     * `Person` has no organization column — bizapps-common models affiliation as a dated
     * `Relationship` (FromPersonID → ToOrganizationID, with StartDate/EndDate/Status). So this is a
     * point-in-time question, and the answer legitimately changes when someone moves employer. That
     * is exactly why the result is STAMPED onto the order rather than resolved on read: deriving it
     * later would silently rewrite the history of an order that is otherwise immutable once booked.
     *
     * The rule, per Amith:
     *   zero qualifying affiliations → leave blank. That IS a personal order — no flag needed,
     *                                  because "person, no organization" already says it.
     *   exactly one                  → use it.
     *   more than one                → the most recent by StartDate. A person can hold several at
     *                                  once (employee here, board member there), and Relationship
     *                                  has no uniqueness constraint, so this case is normal rather
     *                                  than exceptional and needs a stated rule instead of a guess.
     *
     * Which relationship types qualify is a SETTING, defaulting to `Employee` — being a `Vendor` to
     * an organization must not make it your bill-to.
     */
    private async organizationAsOf(personID: string, asOf: Date): Promise<string | null> {
        const types = OrdersSettings.OrganizationAffiliationRelationshipTypes;
        if (types.length === 0) return null;

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const quoted = types.map((t) => `'${EscapeSQLString(t)}'`).join(',');
        const date = asOf.toISOString().slice(0, 10);

        const result = await rv.RunView<{ ToOrganizationID: string; StartDate: string }>(
            {
                EntityName: RELATIONSHIP_ENTITY,
                ExtraFilter:
                    `FromPersonID='${personID}' AND ToOrganizationID IS NOT NULL ` +
                    `AND Status='Active' ` +
                    `AND (StartDate IS NULL OR StartDate <= '${date}') ` +
                    `AND (EndDate IS NULL OR EndDate >= '${date}') ` +
                    `AND RelationshipTypeID IN (SELECT ID FROM ${COMMON_SCHEMA}.RelationshipType WHERE Name IN (${quoted}))`,
                Fields: ['ToOrganizationID', 'StartDate'],
                // Most recent affiliation first. NULL StartDate sorts last: an undated relationship
                // is weaker evidence than one that says when it began.
                OrderBy: 'StartDate DESC',
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );

        return result?.Results?.[0]?.ToOrganizationID ?? null;
    }



    /** Lines whose product carries a subscription type, joined to their rules. */
    private async subscriptionLines(
        lines: mjBizAppsOrdersOrderLineEntity[],
    ): Promise<Array<{ line: mjBizAppsOrdersOrderLineEntity; product: ProductRow; rules: SubscriptionTypeRules }>> {
        if (!lines.length) return [];

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        await OrdersEngine.Instance.EnsureProducts(lines.map((l) => l.ProductID), user, provider);

        const products = new Map<string, ProductRow>();
        for (const line of lines) {
            if (!line.ProductID) continue;
            const p = OrdersEngine.Instance.ProductByID(line.ProductID);
            // Not skipped: a skipped line was silently treated as no subscription, so it got no term
            // and no service period (golive #301).
            if (!p) {
                throw new Error(
                    `Order line ${line.LineNumber}: product ${line.ProductID} was not found in the product catalog, ` +
                        `even after reloading it from the database.`,
                );
            }
            products.set(uuidKey(p.ID), {
                ID: p.ID,
                Name: p.Name,
                SubscriptionTypeID: p.SubscriptionTypeID,
                ProductTypeID: p.ProductTypeID,
                RevenueRecognitionTypeID: p.RevenueRecognitionTypeID,
                CompanyID: p.CompanyID,
                SubscriptionFamilyID: p.SubscriptionFamilyID,
            });
        }
        if (products.size === 0) return [];

        const out = [];
        for (const line of lines) {
            const product = products.get(uuidKey(line.ProductID));
            if (!product) continue;
            // A REVERSAL line buys nothing — it unwinds a purchase (D16). Materializing here would
            // create a second subscription (and a second term) every time one was cancelled, which
            // is the exact opposite of what the line means.
            if (line.ReversesOrderLineID || (line.Quantity ?? 0) < 0) continue;
            const inherited = OrdersEngine.Instance.ProductTypeByID(product.ProductTypeID)?.DefaultSubscriptionTypeID ?? null;
            const subscriptionTypeID = ResolveSubscriptionTypeID(product.SubscriptionTypeID, inherited);
            if (!subscriptionTypeID) continue;
            product.SubscriptionTypeID = subscriptionTypeID;
            const cached = OrdersEngine.Instance.SubscriptionTypeByID(subscriptionTypeID);
            if (!cached) {
                throw new Error(`Product '${product.Name}' names a subscription type that was not found.`);
            }
            out.push({ line, product, rules: SubscriptionTypeRulesFrom(cached) });
        }
        return out;
    }

    /**
     * The behaviour object: the base class when the type has no driver (the common case — the
     * columns ARE the rules, D45), or a registered subclass when one is named.
     */
    private behaviorFor(rules: SubscriptionTypeRules): SubscriptionBehavior {
        if (!rules.DriverClass) return new SubscriptionBehavior();
        const driver = MJGlobal.Instance.ClassFactory.CreateInstance<SubscriptionBehavior>(
            SubscriptionBehavior,
            rules.DriverClass,
        );
        if (!driver) {
            throw new Error(
                `Subscription type '${rules.Code}' names driver '${rules.DriverClass}', which is not ` +
                    `registered. Register a SubscriptionBehavior subclass under that key.`,
            );
        }
        return driver;
    }

    /**
     * Give each reversal line the recognition CADENCE of the line it unwinds (golive #235).
     *
     * WHY THE WINDOW IS NOT ENOUGH. `applyReversalOrigin` inherits the origin's service period, which
     * says WHICH months the reversal covers. It does not say how those months are cut, and that is a
     * separate input: `EvenOverTime` slices the window by `PeriodMonths`, which reaches the factory
     * through `RecognitionMonthsByLine` and is built only where terms are created — a path a reversal
     * deliberately never takes. So it arrived undefined and fell to the driver's default of ONE MONTH.
     *
     * An annual membership shows what that costs. The sale recognizes in a single 12-month slice:
     * one release of the whole amount, dated at the start. The reversal, cut monthly, produces
     * twelve. The year nets to zero — which is exactly why nothing downstream reports it — while
     * January reads 1,100 short and every other month 100 long. The defect is invisible on Monthly
     * subscriptions, whose cadence is already 1, and shows on Quarterly, Annual and Custom.
     *
     * THE CADENCE COMES FROM THE ORIGIN'S SUBSCRIPTION, not from its product. The product's current
     * `SubscriptionTypeID` answers "what would this purchase get if it were made today", which is the
     * wrong question for an unwind — re-point a product at a different subscription type and every
     * outstanding return starts mirroring a cadence its sale never used. The subscription stamped its
     * type when it was created, so it still holds the one that was actually applied.
     *
     * What this CANNOT freeze is the type's own columns: `SubscriptionType.RecognitionCadence` is read
     * live, so editing it in place still moves the cadence under a booked term. Freezing that properly
     * means a `RecognitionMonths` column on `SubscriptionTerm` alongside the `RevenueRecognitionTypeID`
     * it already freezes — a schema change, and a wider one than this defect.
     *
     * Silent where it cannot answer: a line with no subscription bought no term, and the factory's
     * existing default is correct for it.
     */
    private async inheritReversalCadence(
        lines: mjBizAppsOrdersOrderLineEntity[],
        reversals: Map<string, ReversalContext>,
        out: SubscriptionMaterialization,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        // The contexts the confirm already loaded, one per reversing line.
        const subscriptionIDByLine = new Map<string, string>();
        for (const line of lines) {
            const subscriptionID = reversals.get(uuidKey(line.ID))?.Origin.SubscriptionID;
            if (subscriptionID) subscriptionIDByLine.set(uuidKey(line.ID), subscriptionID);
        }
        if (!subscriptionIDByLine.size) return;

        const rv = new RunView(provider as unknown as IRunViewProvider);
        const ids = [...new Set([...subscriptionIDByLine.values()])]
            .map((id) => `'${RequireUUID(id, 'SubscriptionID')}'`)
            .join(',');
        const subs = await rv.RunView<{ ID: string; SubscriptionTypeID: string }>(
            {
                EntityName: SUBSCRIPTION_ENTITY,
                ExtraFilter: `ID IN (${ids})`,
                ResultType: 'simple',
            },
            user,
        );
        const typeBySubscription = new Map<string, string>();
        for (const row of subs?.Results ?? []) {
            if (row.SubscriptionTypeID) typeBySubscription.set(uuidKey(row.ID), row.SubscriptionTypeID);
        }

        for (const line of lines) {
            const subscriptionID = subscriptionIDByLine.get(uuidKey(line.ID));
            if (!subscriptionID) continue;
            const typeID = typeBySubscription.get(uuidKey(subscriptionID));
            if (!typeID) continue;
            const cached = OrdersEngine.Instance.SubscriptionTypeByID(typeID);
            if (!cached) continue;
            // Through `behaviorFor`, so a type whose driver OVERRIDES `RecognitionMonths` reverses on
            // the cadence it actually sold rather than on the base class's reading of the columns.
            const rules = SubscriptionTypeRulesFrom(cached);
            out.RecognitionMonthsByLine.set(line.ID, this.behaviorFor(rules).RecognitionMonths(rules));
        }
    }

    /**
     * The subscription this purchase attaches to.
     *
     * A RENEWAL names its subscription outright (D55) — resolving by (customer, product) instead
     * would be a guess, and would pick the wrong one whenever a customer holds two subscriptions to
     * the same product under an `AllowMultiple` type.
     */
    private async findExistingSubscription(
        productID: string,
        match: SubscriberMatch,
    ): Promise<ExistingSubscription | null> {
        const holder = this.holderFilter(match);
        if (!holder) return null;
        const person = match.PersonID === 'Any' ? null : match.PersonID;
        return this.loadSubscriptionState(`ProductID='${productID}' AND ${holder}`, person);
    }

    /**
     * The subscription filter for a dedupe match, or null when it names nobody.
     *
     * Match on exactly the axes the BenefitModel says define a duplicate (`DedupeMatch`). An
     * org-held type ignores the stored person entirely (one company membership, however many
     * employees, whoever the order named as its contact); a seat type matches BOTH, so two seats
     * for two people never collide.
     */
    private holderFilter(match: SubscriberMatch): string | null {
        if (!match.OrganizationID && !match.PersonID) return null;
        const org = match.OrganizationID
            ? `HolderOrganizationID='${RequireUUID(match.OrganizationID, 'HolderOrganizationID')}'`
            : `HolderOrganizationID IS NULL`;
        if (match.PersonID === 'Any') return org;
        if (!match.PersonID) return `${org} AND BeneficiaryPersonID IS NULL`;
        const person = `BeneficiaryPersonID='${RequireUUID(match.PersonID, 'BeneficiaryPersonID')}'`;
        return match.OrNoPerson
            ? `${org} AND (${person} OR BeneficiaryPersonID IS NULL)`
            : `${org} AND ${person}`;
    }

    /** Family names by ID, for the overlap message. One read for every family on the order. */
    private async loadFamilyNames(ids: Array<string | null | undefined>): Promise<Map<string, string>> {
        const unique = [...new Set(ids.filter((id): id is string => !!id).map(uuidKey))];
        if (unique.length === 0) return new Map();
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const list = RequireUUIDs(unique, 'SubscriptionFamilyID').map((id) => `'${id}'`).join(',');
        const res = await rv.RunView<{ ID: string; Code: string; Name: string }>(
            {
                EntityName: SUBSCRIPTION_FAMILY_ENTITY,
                ExtraFilter: `ID IN (${list})`,
                Fields: ['ID', 'Code', 'Name'],
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        if (!res?.Success) throw new Error(`Could not read subscription families: ${res?.ErrorMessage}`);
        return new Map(res.Results.map((f) => [uuidKey(f.ID), `${f.Name} (${f.Code})`]));
    }

    /**
     * Terms that cover this holder under OTHER bands of the product's family and end on or after
     * `start` (golive #276). Terms after `end` are included so the caller can say when coverage
     * runs out.
     *
     * Bands are the family's other products in the product's own company. A subscription counts
     * unless it is Migrated, and its terms count unless they are Canceled or Lapsed. A Canceled
     * subscription still counts: cancelling stamps one term and leaves the subscription's access
     * running to `Subscription.EndDate`, so its Canceled term counts through that date, and any
     * term it did not stamp counts in full.
     */
    private async loadFamilyCoverage(
        product: ProductRow,
        match: SubscriberMatch,
        start: Date,
    ): Promise<FamilyCoverageTerm[]> {
        const holder = this.holderFilter(match);
        const familyID = product.SubscriptionFamilyID;
        if (!holder || !familyID) return [];

        // The engine caches every product, active or not — a discontinued band still has holders.
        const bands = new Map(
            OrdersEngine.Instance.Products.filter(
                (p) =>
                    UUIDsEqual(p.SubscriptionFamilyID, familyID) &&
                    UUIDsEqual(p.CompanyID, product.CompanyID) &&
                    !UUIDsEqual(p.ID, product.ID),
            ).map((p) => [uuidKey(p.ID), p.Name]),
        );
        if (bands.size === 0) return [];

        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const bandIDs = RequireUUIDs([...bands.keys()], 'ProductID').map((id) => `'${id}'`).join(',');
        const subs = await rv.RunView<{
            ID: string;
            SubscriptionNumber: string;
            ProductID: string;
            SubscriptionTypeID: string;
            Status: string;
            EndDate: string | null;
        }>(
            {
                EntityName: SUBSCRIPTION_ENTITY,
                ExtraFilter: `ProductID IN (${bandIDs}) AND ${holder} AND Status <> 'Migrated'`,
                Fields: ['ID', 'SubscriptionNumber', 'ProductID', 'SubscriptionTypeID', 'Status', 'EndDate'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        if (!subs?.Success) {
            throw new Error(`Could not read this holder's other subscriptions in the product's family: ${subs?.ErrorMessage}`);
        }
        if (subs.Results.length === 0) return [];

        const byID = new Map(subs.Results.map((s) => [uuidKey(s.ID), s]));
        const subIDs = RequireUUIDs(subs.Results.map((s) => s.ID), 'SubscriptionID').map((id) => `'${id}'`).join(',');
        const day = (d: Date) => d.toISOString().slice(0, 10);
        const terms = await rv.RunView<{ SubscriptionID: string; StartDate: string; EndDate: string; Status: string }>(
            {
                EntityName: SUBSCRIPTION_TERM_ENTITY,
                ExtraFilter: `SubscriptionID IN (${subIDs}) AND Status <> 'Lapsed' AND EndDate >= '${day(start)}'`,
                Fields: ['SubscriptionID', 'StartDate', 'EndDate', 'Status'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        if (!terms?.Success) {
            throw new Error(`Could not read the terms of this holder's other subscriptions in the product's family: ${terms?.ErrorMessage}`);
        }

        const out: FamilyCoverageTerm[] = [];
        for (const t of terms.Results) {
            const sub = byID.get(uuidKey(t.SubscriptionID));
            if (!sub) continue;
            let endDate = new Date(t.EndDate);
            if (t.Status === 'Canceled') {
                // Only a cancelled subscription's own access window keeps a Canceled term alive.
                if (sub.Status !== 'Canceled' || !sub.EndDate) continue;
                const accessEnd = new Date(sub.EndDate);
                if (accessEnd.getTime() < endDate.getTime()) endDate = accessEnd;
            }
            const type = OrdersEngine.Instance.SubscriptionTypeByID(sub.SubscriptionTypeID);
            if (!type) {
                throw new Error(`Subscription ${sub.SubscriptionNumber} names a subscription type that was not found.`);
            }
            const rules = SubscriptionTypeRulesFrom(type);
            out.push({
                SubscriptionID: t.SubscriptionID,
                SubscriptionNumber: sub.SubscriptionNumber ?? null,
                ProductName: bands.get(uuidKey(sub.ProductID)) ?? 'another band',
                StartDate: new Date(t.StartDate),
                EndDate: endDate,
                ConcurrencyMode: rules.ConcurrencyMode,
                SubscriptionTypeCode: rules.Code,
                CancellationMode: rules.CancellationMode,
                GracePeriodDays: rules.GracePeriodDays,
                Cancelable: sub.Status !== 'Canceled',
            });
        }
        return out;
    }

    /**
     * Load a subscription plus the end and number of its latest term, by whatever filter.
     *
     * When the filter matches several, the most live one wins: Active or Trialing, then Paused,
     * then Canceled, then the rest; among equals, one stored for `personID`, then the newest.
     */
    /** The subscription's number and gateway id when a payment gateway bills it, else null (E2b). */
    private async gatewayBilledSubscription(subscriptionID: string): Promise<{ SubscriptionNumber: string; ProviderSubscriptionID: string } | null> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ID: string; SubscriptionNumber: string; ProviderSubscriptionID: string | null }>(
            {
                EntityName: SUBSCRIPTION_ENTITY,
                ExtraFilter: `ID='${RequireUUID(subscriptionID, 'SubscriptionID')}'`,
                Fields: ['ID', 'SubscriptionNumber', 'ProviderSubscriptionID'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        if (!res?.Success) throw new Error(`Could not read subscription ${subscriptionID}: ${res?.ErrorMessage ?? 'unknown error'}`);
        const row = res.Results?.[0];
        return row && row.ProviderSubscriptionID ? { SubscriptionNumber: row.SubscriptionNumber, ProviderSubscriptionID: row.ProviderSubscriptionID } : null;
    }

    private async loadSubscriptionState(filter: string, personID?: string | null): Promise<ExistingSubscription | null> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{
            ID: string;
            Status: string;
            HolderOrganizationID: string | null;
            BeneficiaryPersonID: string | null;
            ProviderSubscriptionID: string | null;
            SubscriptionNumber: string | null;
        }>(
            {
                EntityName: SUBSCRIPTION_ENTITY,
                ExtraFilter: filter,
                Fields: ['ID', 'Status', 'HolderOrganizationID', 'BeneficiaryPersonID', 'ProviderSubscriptionID', 'SubscriptionNumber'],
                OrderBy: '__mj_CreatedAt DESC',
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        // An org-held match ignores the stored person, so an org can match several, and a newer
        // canceled one must not hide one still running or paused. Rows arrive newest first and the
        // sort is stable, so the newest wins among equals.
        const rows = [...(res?.Results ?? [])].sort(
            (a, b) =>
                subscriptionStatusRank(a.Status) - subscriptionStatusRank(b.Status) ||
                Number(!UUIDsEqual(a.BeneficiaryPersonID, personID)) - Number(!UUIDsEqual(b.BeneficiaryPersonID, personID)),
        );
        const sub = rows[0];
        if (!sub) return null;

        const terms = await rv.RunView<{ EndDate: string; TermNumber: number }>(
            {
                EntityName: SUBSCRIPTION_TERM_ENTITY,
                ExtraFilter: `SubscriptionID='${sub.ID}'`,
                Fields: ['EndDate', 'TermNumber'],
                OrderBy: 'TermNumber DESC',
                MaxRows: 1,
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const latest = terms?.Results?.[0];
        return {
            ID: sub.ID,
            Status: sub.Status,
            HolderOrganizationID: sub.HolderOrganizationID,
            BeneficiaryPersonID: sub.BeneficiaryPersonID,
            LatestTermEnd: latest?.EndDate ? new Date(latest.EndDate) : null,
            LatestTermNumber: latest?.TermNumber ?? 0,
            ProviderSubscriptionID: sub.ProviderSubscriptionID,
            SubscriptionNumber: sub.SubscriptionNumber,
        };
    }

    private async createSubscription(
        line: mjBizAppsOrdersOrderLineEntity,
        product: ProductRow,
        rules: SubscriptionTypeRules,
        decision: SubscriptionDecision,
        subscriber: SubscriberIdentity,
        options?: EntitySaveOptions,
    ): Promise<string> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const sub = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionEntity>(
            SUBSCRIPTION_ENTITY,
            this.ContextCurrentUser,
        );
        sub.NewRecord();
        sub.SubscriptionNumber = await this.assignSubscriptionNumber();
        // The LINE's company, not the order's. A subscription is recurring revenue
        // for whoever sells it, and on a mixed order that is not the order's owner:
        // an order carrying a membership from each of two companies produced two
        // subscriptions that BOTH landed in the header's ledger, so one company held
        // the other's subscriber. The journal entries in this same transaction are
        // already per-line and single-company (D10) — this brings subscriptions onto
        // the same footing rather than leaving the two records disagreeing about who
        // sold what. Falls back to the order's company only if a line somehow has
        // none, which savePendingLines does not allow.
        sub.CompanyID = line.CompanyID ?? this.CompanyID;
        // The BIRTH line (D39/D40) — which purchase brought this subscription into existence.
        // Renewals append terms that carry their own OrderLineID; this one never changes.
        sub.OrderLineID = line.ID;
        sub.SubscriptionTypeID = rules.ID;
        sub.ProductID = product.ID;
        // The RESOLVED subscriber, which may differ from the order's customer: the customer pays,
        // the ship-to holds and benefits.
        sub.HolderOrganizationID = subscriber.OrganizationID;
        sub.BeneficiaryPersonID = subscriber.PersonID;
        sub.Status = rules.TrialDays > 0 ? 'Trialing' : 'Active';
        sub.StartDate = decision.Term!.StartDate;
        sub.AutoRenew = rules.AutoRenewDefault;
        // A trial with no end date is not a trial. Without this, `Status='Trialing'` is a label
        // nothing can ever act on — no job can find trials about to expire.
        if (rules.TrialDays > 0) {
            const trialEnd = new Date(decision.Term!.StartDate);
            trialEnd.setUTCDate(trialEnd.getUTCDate() + rules.TrialDays);
            sub.TrialEndDate = trialEnd;
        }

        if (!(await sub.Save(options))) {
            throw new Error(
                `Failed to create the subscription for '${product.Name}': ` +
                    `${sub.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }

        const subscriptionID = sub.ID;
        await this.logSubscriptionEvent(
            subscriptionID,
            rules.TrialDays > 0 ? 'TrialStarted' : 'Created',
            options,
        );
        return subscriptionID;
    }

    /**
     * Append to the subscription's immutable lifecycle log.
     *
     * The log is the answer to "what happened to this membership, and when" — the question support
     * actually gets asked. Writing it at every transition is the only thing that makes the table
     * worth having; a `SubscriptionEvent` table nobody writes to is just schema.
     */
    private async logSubscriptionEvent(
        subscriptionID: string,
        // DERIVED from the entity, never restated: `EventType` is a CHECK-constrained value list, so
        // CodeGen widens this union whenever a migration adds a value. A hand-copied union would
        // silently stop tracking it.
        eventType: mjBizAppsOrdersSubscriptionEventEntity['EventType'],
        options?: EntitySaveOptions,
        data?: Record<string, unknown>,
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const event = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionEventEntity>(
            SUBSCRIPTION_EVENT_ENTITY,
            this.ContextCurrentUser,
        );
        event.NewRecord();
        event.SubscriptionID = subscriptionID;
        event.EventType = eventType;
        event.OccurredAt = new Date();
        event.RelatedOrderHeaderID = this.ID;
        if (data) event.EventData = JSON.stringify(data);

        if (!(await event.Save(options))) {
            // Inside the booking transaction: a lost lifecycle record is a silent hole in the
            // audit trail, so it fails the confirm rather than being swallowed.
            throw new Error(
                `Failed to log the '${eventType}' subscription event: ` +
                    `${event.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
    }

    /**
     * Extension or reactivation — the term is what changes; the subscription just re-activates.
     *
     * `renewedOnto` is the product a renewal line names. When it is not the subscription's product,
     * the subscription moved to a successor at renewal (golive #304), and from this term on it is a
     * subscription to the successor: its product and type follow, so the next renewal, entitlement
     * checks and reports all read the product the customer now holds.
     */
    private async touchExistingSubscription(
        decision: SubscriptionDecision,
        isRenewal: boolean,
        options?: EntitySaveOptions,
        displacedStart?: DisplacedTermStartEventData,
        renewedOnto?: { ProductID: string; SubscriptionTypeID: string },
        retireGatewaySubscriptionID?: string,
        gatewayRenewal?: boolean,
    ): Promise<string> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const sub = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionEntity>(
            SUBSCRIPTION_ENTITY,
            CompositeKey.FromID(decision.SubscriptionID!),
            this.ContextCurrentUser,
        );
        // A cancelled gateway-billed subscription coming back (E2b): its old gateway subscription was
        // stopped when it was cancelled, so the id is retired here — the one write the shared entity
        // lets through for it — and the checkout hand-over creates a new one once this order is paid.
        // Only for exactly the id the decision saw, so a subscription linked again since is refused.
        if (retireGatewaySubscriptionID) {
            if (decision.Action !== 'Reactivate' || sub.ProviderSubscriptionID !== retireGatewaySubscriptionID) {
                throw new Error(
                    `Subscription ${sub.SubscriptionNumber} changed while this order was confirmed (its payment gateway id is ` +
                        `now ${sub.ProviderSubscriptionID ?? 'empty'}, not ${retireGatewaySubscriptionID}); confirm the order again.`,
                );
            }
            SanctionProviderBilledChange(sub);
            sub.ProviderSubscriptionID = null;
            sub.PaymentProviderID = null;
        }
        if (renewedOnto && sub.ProductID.toLowerCase() !== renewedOnto.ProductID.toLowerCase()) {
            sub.ProductID = renewedOnto.ProductID;
            sub.SubscriptionTypeID = renewedOnto.SubscriptionTypeID;
            if (!(await sub.Save(options))) {
                throw new Error(
                    `Failed to move subscription ${sub.SubscriptionNumber} onto its successor product: ` +
                        `${sub.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
        }
        if (decision.Action === 'Reactivate') {
            // A renewal the gateway already charged for (E4, Andrew's rule): the gateway is billing this
            // subscription again, so it comes back with its gateway id. The one write that lets a cancelled
            // gateway-billed subscription become Active without a fresh start.
            if (gatewayRenewal) SanctionProviderBilledChange(sub);
            sub.Status = 'Active';
            sub.CanceledAt = null;
            sub.EndDate = null;
            sub.AutoRenew = true;
            if (!(await sub.Save(options))) {
                throw new Error(
                    `Failed to reactivate subscription: ${sub.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
        }
        // 'Extended' is the CUSTOMER buying more coverage. The system renewing them under standing
        // authority logs 'RenewalOrderSpawned' from SpawnRenewalsOperation instead — same table,
        // opposite answers to "why is this member still here", and retention reporting needs both.
        // A renewal reaches this method too, so it must not also log the customer-side event. The
        // marker is now per-LINE (D61): one order can renew several subscriptions, so "is this a
        // renewal" is a question about the line, not the order.
        if (!isRenewal) {
            await this.logSubscriptionEvent(
                decision.SubscriptionID!,
                decision.Action === 'Reactivate' ? 'Activated' : 'Extended',
                options,
                {
                    TermNumber: decision.Term?.TermNumber,
                    Action: decision.Action,
                    ...displacedStart,
                    // The gateway subscription the cancelled one carried, retired by this fresh start.
                    ...(retireGatewaySubscriptionID ? { RetiredProviderSubscriptionID: retireGatewaySubscriptionID } : {}),
                },
            );
        }
        return decision.SubscriptionID!;
    }

    /**
     * Mint the next `SUB-{seq}` from the SubscriptionSequence singleton.
     *
     * A subscription number is member-facing — it is the "membership number" someone reads over the
     * phone — so it gets its own counter rather than being derived from whichever order created it.
     */
    private async assignSubscriptionNumber(): Promise<string> {
        return `SUB-${String(await this.nextSequence('SubscriptionSequence')).padStart(6, '0')}`;
    }

    // ─── Numbering (D30) ───────────────────────────────────────────────────────

    /**
     * Mint the next `ORD-{seq}` from the OrderSequence singleton.
     *
     * The order IS the invoice (D2), so this is an A/R document number and auditors expect it to
     * be gap-conscious. Taken with UPDLOCK+HOLDLOCK inside the caller's transaction so concurrent
     * confirms serialize on the counter rather than colliding on the UNIQUE index.
     *
     * Currently a GLOBAL sequence per D30. Jeremy's global-vs-per-company call is still open; the
     * change would be a WHERE clause here plus a CompanyID on the sequence table.
     */
    private async assignOrderNumber(): Promise<string> {
        return `ORD-${String(await this.nextSequence('OrderSequence')).padStart(6, '0')}`;
    }

    /**
     * Take the next value from one of the singleton counter tables.
     *
     * Taken with UPDLOCK+HOLDLOCK inside the CALLER'S transaction, so concurrent confirms serialize
     * on the counter row rather than colliding on the UNIQUE index — and a confirm that rolls back
     * releases its number rather than burning it.
     *
     * `OUTPUT ... INTO` (not a bare `OUTPUT`): CodeGen puts an `__mj_UpdatedAt` trigger on every
     * table, and SQL Server forbids a bare OUTPUT clause on a table that has triggers.
     */
    private async nextSequence(table: 'OrderSequence' | 'PaymentSequence' | 'SubscriptionSequence'): Promise<number> {
        const provider = this.ProviderToUse as unknown as { ExecuteSQL: (sql: string, params?: unknown[]) => Promise<unknown> };
        const rows = (await provider.ExecuteSQL(
            `DECLARE @seq TABLE (Seq INT);
             UPDATE __mj_BizAppsOrders.${table} WITH (UPDLOCK, HOLDLOCK)
             SET NextSequenceNumber = NextSequenceNumber + 1
             OUTPUT deleted.NextSequenceNumber INTO @seq(Seq)
             WHERE ID = 1;
             SELECT Seq FROM @seq;`,
        )) as Array<{ Seq: number }>;

        const seq = rows?.[0]?.Seq;
        if (!seq) {
            throw new Error(
                `Could not obtain the next number from ${table} — its singleton row (ID=1) is missing. ` +
                    `It is seeded by the baseline migration.`,
            );
        }
        return seq;
    }

    // ─── Initial payment (D42) ─────────────────────────────────────────────────

    /**
     * Turn the order's captured payment INTENT into a real payment.
     *
     * `InitialPaymentTypeID`/`Amount`/`DetailID` are a convenience capture at order entry; on
     * confirm they become a PaymentHeader plus a PaymentLine applied to this order. The rollup
     * triggers then move AmountPaid/Balance/PaymentStatus on their own (D41) — nothing here
     * touches those fields.
     *
     * The instrument is COPIED, never shared (D39): the order keeps its snapshot of what was
     * intended, the payment gets its own record of what ran, and neither can rewrite the other.
     */
    /**
     * Refuse the confirm when the initial tender needs a reference and none reached us.
     *
     * "None reached us" means no typed `InitialPaymentReference`, no `InitialPaymentDetailID`,
     * or a detail whose `ReferenceNumber` is blank — an instrument row with an empty reference
     * is the same failure wearing a foreign key.
     */
    private async requireReferenceWhenTenderDemandsOne(
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<void> {
        const type = await provider.GetEntityObject<mjBizAppsOrdersPaymentTypeEntity>(PAYMENT_TYPE_ENTITY, user);
        const loaded = await type.Load(this.InitialPaymentTypeID as string);
        if (!loaded || !type.RequiresReference) return;

        let reference: string | null = (this.InitialPaymentReference ?? '').trim() || null;
        if (!reference && this.InitialPaymentDetailID) {
            const detail = await provider.GetEntityObject<mjBizAppsOrdersPaymentDetailEntity>(PAYMENT_DETAIL_ENTITY, user);
            if (await detail.Load(this.InitialPaymentDetailID)) {
                reference = (detail.ReferenceNumber ?? '').trim() || null;
            }
        }
        if (!reference) {
            throw new Error(
                `${type.Name} payments need a reference number — a check number, wire ` +
                    `confirmation or transfer id. Without one the payment cannot be reconciled ` +
                    `against the bank statement. Enter it on the order, or invoice on terms instead.`,
            );
        }
    }

    private async createInitialPayment(options?: EntitySaveOptions): Promise<void> {
        const amount = this.InitialPaymentAmount ?? 0;
        if (!this.InitialPaymentTypeID || amount <= 0) return;

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser;

        // A TENDER THAT REQUIRES A REFERENCE MUST HAVE ONE. Check, Wire and Internal Transfer carry
        // `RequiresReference` because a captured payment with no check number or confirmation id
        // cannot be reconciled against a bank statement — the money is recorded and unfindable.
        //
        // Enforced HERE, in the save path, rather than in the order screen. The screen should ask
        // for it too, but a rule that lives only in the screen is a rule that holds until the next
        // caller — a fixture, an import, the other entry lane — and this codebase has now been
        // caught by that three times.
        await this.requireReferenceWhenTenderDemandsOne(provider, user);

        // The payment owns its own instrument row (D39). If the order already has an
        // InitialPaymentDetail row (from the embedded record), copy it; otherwise mint a
        // fresh PaymentDetail from the typed reference.
        let paymentDetailID: string | null = null;
        if (this.InitialPaymentDetailID) {
            paymentDetailID = await this.copyPaymentDetail(this.InitialPaymentDetailID, options);
        } else if (this.InitialPaymentReference) {
            paymentDetailID = await this.createPaymentDetailFromReference(options);
        }

        // Typed as the SERVER subclass, which is what the class factory returns for this key: the
        // header's `Lines` collection lives there, and asking for the generated class would mean
        // casting it back to reach the very property this code exists to set.
        const payment = await provider.GetEntityObject<PaymentHeaderEntityServer>(PAYMENT_HEADER_ENTITY, user);
        payment.NewRecord();
        payment.PaymentNumber = await this.assignPaymentNumber();
        payment.ReceivingCompanyID = this.CompanyID;
        payment.BillToOrganizationID = this.BillToOrganizationID;
        payment.BillToPersonID = this.BillToPersonID;
        // The day the money arrived when finance gave one (bc-aidp-next-golive#448), else the order's
        // own day, else today's business day (#209). `OrderDate` is defaulted at `NewRecord()` since
        // #168, so the last fallback is very likely unreachable — but a `DATE` column fed `new Date()`
        // is dated tomorrow for the whole American evening, and the next caller to reach this method
        // with no order date should not discover that. Keeping the stated day matters just as much:
        // a backdated order's payment must carry the same date, and so must its cash entry.
        payment.PaymentDate = await CalendarDayOrToday(InitialPaymentDay(this.OrderDate, this.InitialPaymentReceivedDate), provider, user);
        payment.PaymentTypeID = this.InitialPaymentTypeID;
        payment.Amount = amount;
        payment.PaymentDetailID = paymentDetailID;
        payment.Status = 'Captured';
        payment.Description = `Initial payment for order ${this.OrderNumber}`;

        // The allocation rides the payment's Lines collection so both land in ONE save (D68). The
        // payment's Amount must equal the sum of its lines at capture, so writing the header first
        // and the allocation second would fail on a payment that is about to be exactly consistent.
        const line = await provider.GetEntityObject<mjBizAppsOrdersPaymentLineEntity>(PAYMENT_LINE_ENTITY, user);
        line.NewRecord();
        line.OrderHeaderID = this.ID;
        line.Amount = amount;
        line.AllocatedAt = new Date();
        line.AllocatedByUserID = user?.ID ?? null;
        // Attached, not assigned — the collection stamps PaymentHeaderID.
        payment.Lines.Add(line);

        if (!(await payment.Save(options))) {
            throw new Error(
                `Failed to create the initial payment for order ${this.OrderNumber}: ` +
                    `${payment.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
    }

    /** Mint a PaymentDetail from the typed check / wire / transfer number. */
    private async createPaymentDetailFromReference(options?: EntitySaveOptions): Promise<string> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const detail = await provider.GetEntityObject<mjBizAppsOrdersPaymentDetailEntity>(
            PAYMENT_DETAIL_ENTITY,
            this.ContextCurrentUser,
        );
        detail.NewRecord();
        detail.CompanyID = this.CompanyID;
        detail.PaymentTypeID = this.InitialPaymentTypeID as string;
        detail.ReferenceNumber = this.InitialPaymentReference;
        if (!(await detail.Save(options))) {
            throw new Error(
                `Failed to record the payment reference for order ${this.OrderNumber}: ` +
                    `${detail.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
        return detail.ID;
    }

    /** Duplicate a PaymentDetail so each host owns its own immutable snapshot (D39). */
    private async copyPaymentDetail(sourceID: string, options?: EntitySaveOptions): Promise<string> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const source = await provider.GetEntityObject<mjBizAppsOrdersPaymentDetailEntity>(
            PAYMENT_DETAIL_ENTITY,
            CompositeKey.FromID(sourceID),
            this.ContextCurrentUser,
        );

        const copy = await provider.GetEntityObject<mjBizAppsOrdersPaymentDetailEntity>(
            PAYMENT_DETAIL_ENTITY,
            this.ContextCurrentUser,
        );
        copy.NewRecord();
        // `CopyFrom` rather than a field loop: it skips primary keys by default, which is the only
        // exclusion this copy actually needs. The loop it replaced also skipped `__mj_*`, but those
        // are ReadOnly and absent from spCreate's parameter list, so they cannot reach the insert.
        // `SourceCustomerPaymentMethodID` comes across with everything else — the guard that used to
        // "record where the copy came from" only fired when the source value was FALSY and then
        // assigned that same falsy value, so it was dead code stating the opposite of its comment.
        copy.CopyFrom(source);

        if (!(await copy.Save(options))) {
            throw new Error(
                `Failed to copy the payment instrument for order ${this.OrderNumber}: ` +
                    `${copy.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
        return copy.ID;
    }

    private async assignPaymentNumber(): Promise<string> {
        return `PAY-${String(await this.nextSequence('PaymentSequence')).padStart(6, '0')}`;
    }

    // ─── Helpers ───────────────────────────────────────────────────────────────

    /** Resolver + accounting engine come from the shared bridge — see AccountingBridge.ts. */
    private async buildResolver(provider: IMetadataProvider, user: UserInfo): Promise<GLAccountResolver> {
        return BuildGLAccountResolver(provider, user);
    }

    private entityIDFor(entityName: string): string {
        return EntityIDFor(entityName);
    }

    /**
     * Refuse a confirm whose payment schedule does not tie to its lines, naming the shortfall, and
     * hand back the rows that survived the check.
     *
     * Treating an unscheduled remainder as "due on the header date" would silently under-bill —
     * the failure `InvoiceBehavior` already names. The check itself is `ScheduleShortfalls`, shared
     * with `Orders.IssueInstalmentInvoice` so both refuse for the same reason in the same words.
     *
     * The rows are RETURNED because booking needs them too (D89): which instalments are still
     * future-dated is what decides how much of each line's debit is a contract asset rather than a
     * receivable. One read, at the one place that already owns the transaction — the factory is
     * handed the facts rather than querying for them.
     */
    private async verifyScheduleTies(lines: mjBizAppsOrdersOrderLineEntity[]): Promise<ScheduleTimingFacts[]> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const rows = await rv.RunView<ScheduleTimingFacts & { Company?: string }>(
            {
                EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
                ExtraFilter: `OrderHeaderID='${RequireUUID(this.ID, 'ID')}'`,
                Fields: ['ID', 'CompanyID', 'Company', 'Amount', 'Status', 'DueDate', 'InstallmentNumber', 'DocumentNumber'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        if (!rows.Success) {
            throw new Error(`Could not read the payment schedule for order ${this.OrderNumber}: ${rows.ErrorMessage ?? 'unknown error'}`);
        }
        const shortfalls = ScheduleShortfalls(
            rows.Results ?? [],
            lines.map((l) => ({ CompanyID: String(l.CompanyID), LineTotalGross: Number(l.LineTotalGross ?? 0) })),
            String(this.CompanyID ?? ''),
        );
        if (shortfalls.length) {
            const names = new Map((rows.Results ?? []).map((r) => [String(r.CompanyID).toLowerCase(), r.Company ?? r.CompanyID]));
            throw new Error(ExplainShortfalls(this.OrderNumber ?? '', shortfalls, (id) => String(names.get(id) ?? id)));
        }
        // AND WHERE INSTALMENTS ARE ALLOCATED TO LINES, THE ALLOCATIONS MUST HOLD (golive #505): each
        // allocated instalment adds up to its amount and no line is allocated more than it carries. Lines
        // change freely on a draft without touching the schedule, so this is where a stale allocation stops.
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const { Allocations: allocations, Recorded: recorded } = await ReadInstalmentBillingFacts(this.ID, provider, user);
        if (allocations.length) {
            const problems = AllocationProblems({
                Rows: (rows.Results ?? []).map((r) => ({
                    ID: String((r as { ID?: string }).ID),
                    CompanyID: String(r.CompanyID),
                    InstallmentNumber: Number(r.InstallmentNumber),
                    Amount: Number(r.Amount),
                    Status: r.Status,
                    DocumentNumber: (r as { DocumentNumber?: string | null }).DocumentNumber ?? null,
                })),
                Lines: AllocationLinesOf(
                    lines.map((l) => ({ ID: String(l.ID), CompanyID: String(l.CompanyID), LineNumber: l.LineNumber ?? null, LineTotalGross: Number(l.LineTotalGross ?? 0) })),
                    [],
                ),
                Allocations: allocations,
                Recorded: recorded,
                OrderCompanyID: String(this.CompanyID ?? ''),
            });
            if (problems.length) {
                throw new Error(`Order ${this.OrderNumber ?? ''} cannot be confirmed until its instalments' line allocations are corrected. ${problems.join(' ')}`);
            }
        }
        return rows.Results ?? [];
    }

    /**
     * Refuse the confirm while a subscription line for a product its subscriber already holds has
     * not said whether it extends that subscription or starts a new one (golive #467).
     *
     * Without an answer the type's `ConcurrencyMode` decides, and under `ExtendExisting` the line
     * becomes the next term and starts the day after current coverage ends, a year or more after the
     * dates entered. The order screen asks the question; until now confirm let it go unanswered, so
     * the move happened with nothing said. The test is `FindUnansweredHeldLines`, the one the order
     * screen and the deal screen ask with, so the three cannot disagree about which lines need it.
     *
     * Direct orders only. A checkout (`Widget`) or a provider-payment import has no person who could
     * answer, and keeps the type's rule. A reversal returns what was sold, and a renewal names the
     * subscription it continues, so neither is asked.
     */
    private async refuseUnansweredHeldLines(): Promise<void> {
        if (IsSystemOrderOrigin(this.Origin) || this.ReversesOrderHeaderID) return;
        const lines = this.Lines.Items.filter((l) => !l.ReversesOrderLineID && Number(l.Quantity ?? 0) > 0);
        if (lines.length === 0) return;
        const unanswered = await FindUnansweredHeldLines(
            this,
            lines,
            this.ProviderToUse as unknown as IRunViewProvider,
            this.ContextCurrentUser as UserInfo,
        );
        if (unanswered.length === 0) return;
        throw new Error(
            ExplainUnansweredHeldLines(this.OrderNumber ?? null, unanswered, (id) => OrdersEngine.Instance.ProductByID(id)?.Name ?? null),
        );
    }

    /**
     * Refuse the confirm when a line's stated start moved to the next term and the payment schedule
     * still falls due before that term starts (golive #467).
     *
     * The schedule is the order's, so the confirm does not move it: on an order with several lines
     * there is no single shift that is right, and changing money dates unseen is the defect. The test
     * is `FindInstalmentsBeforeMovedTerms`, which the order screen also runs to warn before confirm.
     * An order with no schedule rows, or no moved start, passes untouched, and so does a system-origin
     * order or a reversal.
     */
    private refuseInstalmentsBeforeMovedTerms(
        lines: mjBizAppsOrdersOrderLineEntity[],
        decisions: Map<mjBizAppsOrdersOrderLineEntity, SubscriptionDecisionForLine>,
        scheduleRows: ScheduleTimingFacts[],
    ): void {
        // A checkout or provider-payment order has no person who could choose a new subscription on
        // the line, which is what the refusal asks for; such orders keep the type's rule, as in
        // `refuseUnansweredHeldLines`.
        if (IsSystemOrderOrigin(this.Origin) || this.ReversesOrderHeaderID) return;
        if (!scheduleRows.length || !decisions.size) return;
        const byLineID = new Map<string, SubscriptionDecisionForLine>();
        for (const [pending, decided] of decisions) {
            if (pending.ID) byLineID.set(uuidKey(pending.ID), decided);
        }

        const moved: MovedTermLine[] = [];
        for (const line of lines) {
            const decided = byLineID.get(uuidKey(line.ID));
            const decision = decided?.Decision;
            if (!decided || !decision?.StartOverrideIgnored || !decision.Term || !decided.RequestedStart) continue;
            const statedStart = ToISODate(decided.RequestedStart);
            const settledStart = ToISODate(decision.Term.StartDate);
            if (!statedStart || !settledStart) continue;
            moved.push({
                LineNumber: line.LineNumber ?? null,
                Product: decided.Product.Name ?? null,
                LineTotalGross: Number(line.LineTotalGross ?? 0),
                StatedStart: statedStart,
                StatedEnd: ToISODate(decided.RequestedEnd),
                SettledStart: settledStart,
                SettledEnd: ToISODate(CoverageEndOf(decision)),
            });
        }
        if (moved.length === 0) return;

        const orderGross = lines.reduce((sum, l) => sum + Number(l.LineTotalGross ?? 0), 0);
        const found = FindInstalmentsBeforeMovedTerms(
            scheduleRows.map((r) => ({
                InstallmentNumber: r.InstallmentNumber ?? null,
                DueDate: r.DueDate,
                Amount: Number(r.Amount ?? 0),
                Status: r.Status,
            })),
            moved,
            orderGross,
        );
        if (found.length === 0) return;
        throw new Error(ExplainInstalmentsBeforeMovedTerms(this.OrderNumber ?? null, found));
    }

    /**
     * Bill the instalments this confirm invoices (D92): those already due on the order's effective
     * date, or for a renewal inside its lead window (`instalmentIssueCutoffDate`), and every row of a
     * renewal `Orders.SpawnRenewals` placed confirmed (`IssueRenewalScheduleAtConfirm`).
     *
     * ORDER MATTERS AND IS STABLE: rows are issued in `InstallmentNumber` order, so a company with
     * two instalments due on day one numbers them the way a person would and the slices are taken
     * against the same sibling list in the same sequence every time.
     *
     * A refusal here THROWS. Confirm is all-or-none — the tie check above already refused a
     * schedule that does not add up — so an instalment that cannot be issued must take the whole
     * confirm down rather than leave an order booked with a bill it could not raise.
     */
    private async issueDueInstalments(scheduleRows: ScheduleTimingFacts[]): Promise<void> {
        if (!scheduleRows.length) return;
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const cutoffDate = await this.instalmentIssueCutoffDate(provider, user);

        // Read once and cleared: the instruction belongs to this confirm, not to a later save of the object.
        const issueEveryRow = this.IssueRenewalScheduleAtConfirm;
        this.IssueRenewalScheduleAtConfirm = false;
        const due = InstalmentsToIssueAtConfirm(scheduleRows, cutoffDate, issueEveryRow);
        if (!due.length) return;

        for (const row of due) {
            const outcome = await IssueInstalment(String(row.ID), provider, user, this.InstalmentInvoiceDay);
            if (!outcome.Success) {
                throw new Error(
                    `Order ${this.OrderNumber} could not issue instalment ${row.InstallmentNumber}, which this ` +
                        `confirm invoices (due ${ToISODate(row.DueDate)}, cutoff ${cutoffDate}): ${outcome.Message}`,
                );
            }
        }
    }

    /**
     * Latest `DueDate` (`YYYY-MM-DD`) that confirm issues immediately (#963).
     *
     * For a renewal order, `OrderDate` is the next term's start date — often months in the future —
     * so comparing against `OrderDate` issued instalments long before their due window. Instead, a
     * renewal issues instalments due on or before today (or the renewal pass's as-of day) plus the
     * subscription's renewal lead days (`Subscription.RenewalLeadDays ?? SubscriptionType.RenewalLeadDays ?? 0`).
     * For a non-renewal order, `OrderDate` (capped at today when forward-dated) is the cutoff with 0 lead days.
     */
    private async instalmentIssueCutoffDate(provider: IMetadataProvider, user: UserInfo): Promise<string> {
        const today = await BusinessDay(provider, user);
        const orderDay = ToISODate(await CalendarDayOrToday(this.OrderDate, provider, user)) as string;
        const renewalSubIDs = [
            ...new Set(
                this.Lines.Items.map((l) => l.RenewsSubscriptionID).filter((id): id is string => !!id),
            ),
        ];
        if (renewalSubIDs.length === 0) {
            return orderDay <= today ? orderDay : today;
        }
        const baseDay = this._renewalAsOfDay ?? today;
        const leadDays = await this.renewalLeadDaysFor(renewalSubIDs, provider, user);
        return AddDays(baseDay, leadDays) ?? baseDay;
    }

    private async renewalLeadDaysFor(
        subscriptionIDs: string[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<number> {
        const ids = RequireUUIDs(subscriptionIDs, 'RenewsSubscriptionID');
        if (!ids.length) return 0;
        await LoadOrdersEngine(provider, user);
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ID: string; SubscriptionTypeID: string; RenewalLeadDays: number | null }>(
            {
                EntityName: SUBSCRIPTION_ENTITY,
                ExtraFilter: `ID IN (${ids.map((id) => `'${id}'`).join(',')})`,
                Fields: ['ID', 'SubscriptionTypeID', 'RenewalLeadDays'],
                ResultType: 'simple',
            },
            user,
        );
        if (!res?.Success) return 0;
        let maxLead = 0;
        for (const sub of res.Results ?? []) {
            const typeLead = OrdersEngine.Instance.SubscriptionTypeByID(sub.SubscriptionTypeID)?.RenewalLeadDays ?? 0;
            const effective = Math.max(0, Number(sub.RenewalLeadDays ?? typeLead ?? 0));
            if (effective > maxLead) maxLead = effective;
        }
        return maxLead;
    }

    /** The `OrderConfirmed` outbound event: the order as consumers need it, lines included. */
    private async recordOrderConfirmedEvent(options?: EntitySaveOptions): Promise<void> {
        if (!HasOutboundConsumers('OrderConfirmed')) return;
        const lines = await this.loadLinesForBooking();
        const answers = await this.loadCheckoutAnswers();
        const day = (d: Date | null | undefined): string | null => (d ? new Date(d).toISOString().slice(0, 10) : null);
        await RecordOutboundEvent(
            {
                EventType: 'OrderConfirmed',
                OrderHeaderID: this.ID,
                Payload: {
                    OrderID: this.ID,
                    OrderNumber: this.OrderNumber ?? null,
                    OrderType: this.OrderType ?? null,
                    OrderDate: day(this.OrderDate),
                    CompanyID: this.CompanyID ?? null,
                    Origin: this.Origin ?? null,
                    BillToPersonID: this.BillToPersonID ?? null,
                    BillToOrganizationID: this.BillToOrganizationID ?? null,
                    TotalGross: this.TotalGross ?? null,
                    IsRenewal: lines.some((l) => !!l.RenewsSubscriptionID),
                    Lines: lines.map((l) => ({
                        OrderLineID: l.ID,
                        ProductID: l.ProductID,
                        Quantity: l.Quantity,
                        UnitPrice: l.UnitPrice ?? null,
                        LineTotalGross: l.LineTotalGross ?? null,
                        RenewsSubscriptionID: l.RenewsSubscriptionID ?? null,
                        ReversesOrderLineID: l.ReversesOrderLineID ?? null,
                        ShipToPersonID: l.ShipToPersonID ?? null,
                        ShipToOrganizationID: l.ShipToOrganizationID ?? null,
                    })),
                    CheckoutAnswers: answers.map((a) => ({
                        QuestionKey: a.QuestionKey,
                        QuestionLabel: a.QuestionLabel,
                        Answer: a.Answer,
                        OtherText: a.OtherText ?? null,
                    })),
                },
            },
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
            options,
        );
    }

    private async loadLinesForBooking(): Promise<mjBizAppsOrdersOrderLineEntity[]> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<mjBizAppsOrdersOrderLineEntity>(
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID='${this.ID}'`,
                OrderBy: 'LineNumber',
                ResultType: 'entity_object',
            },
            this.ContextCurrentUser,
        );
        return result?.Results ?? [];
    }

    /**
     * The checkout answers as written (#322), read inside the booking transaction like the lines, so
     * the event carries what committed whether the answers came with this save or an earlier one.
     */
    private async loadCheckoutAnswers(): Promise<mjBizAppsOrdersOrderCheckoutAnswerEntity[]> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<mjBizAppsOrdersOrderCheckoutAnswerEntity>(
            {
                EntityName: ORDER_CHECKOUT_ANSWER_ENTITY,
                ExtraFilter: `OrderHeaderID='${this.ID}'`,
                OrderBy: 'QuestionKey',
                ResultType: 'entity_object',
            },
            this.ContextCurrentUser,
        );
        if (!result?.Success) {
            throw new Error(`Could not read the checkout answers of order ${this.OrderNumber}: ${result?.ErrorMessage ?? 'unknown error'}`);
        }
        return result.Results ?? [];
    }

    /**
     * Write the checkout's answers with the order (#322). The header save skips related collections so
     * the lines can be priced first, and that skip covers this collection too: without this the
     * answers a checkout attached were never written.
     */
    private async saveCheckoutAnswers(options?: EntitySaveOptions): Promise<void> {
        for (const answer of this.CheckoutAnswers.Items) {
            if (answer.IsSaved && !answer.Dirty) continue;
            answer.OrderHeaderID = this.ID;
            if (!(await answer.Save(options))) {
                throw new Error(
                    `Failed to save the answer to checkout question "${answer.QuestionKey}": ${ExtractEntityErrorMessage(answer)}`,
                );
            }
        }
    }

    private async countPersistedLines(): Promise<number> {
        if (!this.IsSaved) return 0;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView(
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID='${this.ID}'`,
                Fields: ['ID'],
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        return result?.Results?.length ?? 0;
    }
}

/**
 * Extract human-readable error messages from an entity, including its leaf/root chain,
 * LatestResult, ResultHistory, and synchronous validation.
 */
function ExtractEntityErrorMessage(entity: BaseEntity | null | undefined): string {
    if (!entity) return 'unknown error (null entity)';
    const candidateEntities = [entity, entity.LeafEntity, entity.RootEntity].filter(Boolean);
    const messages: string[] = [];

    for (const ent of candidateEntities) {
        const latest = ent.LatestResult;
        if (latest) {
            if (latest.Message && latest.Message.trim().length > 0) {
                const trimmed = latest.Message.trim();
                if (!messages.includes(trimmed)) messages.push(trimmed);
            }
            if (latest.Error) {
                const errStr = typeof latest.Error === 'string' ? latest.Error : (latest.Error as Error).message || JSON.stringify(latest.Error);
                if (errStr && !messages.includes(errStr)) messages.push(errStr);
            }
            if (latest.Errors && latest.Errors.length > 0) {
                for (const err of latest.Errors) {
                    const field = (err as ValidationErrorInfo).Source ?? (err as any).FieldName ?? '';
                    const msg = (err as ValidationErrorInfo).Message ?? (err as any).message ?? JSON.stringify(err);
                    const formatted = field ? `${field}: ${msg}` : msg;
                    if (formatted && !messages.includes(formatted)) messages.push(formatted);
                }
            }
        }
        for (const res of ent.ResultHistory ?? []) {
            if (!res.Success) {
                if (res.Message && res.Message.trim().length > 0 && !messages.includes(res.Message.trim())) {
                    messages.push(res.Message.trim());
                }
                if (res.Errors && res.Errors.length > 0) {
                    for (const err of res.Errors) {
                        const field = (err as ValidationErrorInfo).Source ?? (err as any).FieldName ?? '';
                        const msg = (err as ValidationErrorInfo).Message ?? (err as any).message ?? JSON.stringify(err);
                        const formatted = field ? `${field}: ${msg}` : msg;
                        if (formatted && !messages.includes(formatted)) messages.push(formatted);
                    }
                }
            }
        }
    }

    // Also check synchronous validation directly if no messages found
    if (messages.length === 0) {
        const val = entity.Validate();
        if (!val.Success && val.Errors.length > 0) {
            for (const err of val.Errors) {
                const field = err.Source ?? '';
                const msg = err.Message ?? JSON.stringify(err);
                const formatted = field ? `${field}: ${msg}` : msg;
                if (formatted && !messages.includes(formatted)) messages.push(formatted);
            }
        }
    }

    return messages.length > 0 ? messages.join('; ') : (entity.LatestResult?.CompleteMessage ?? 'unknown error');
}

/** Tree-shaking anchor — call from the server bootstrap so @RegisterClass is retained. */
export function LoadOrderEntityServer(): void {
    // intentionally empty
}


