/**
 * @fileoverview `OrderPricingService` — what an order comes to, decided once, callable without
 * saving anything.
 *
 * WHY THIS EXISTS
 *
 * The pricing walk — resolve each line's price, then promotions, then charges, then tax — lived as
 * private methods on `OrderEntityServer`, reading its fields directly. That had two consequences:
 *
 *   · The UI could not ask "what would this order cost?" without saving. An earlier
 *     `Orders.PreviewPrice` called `ResolvePrice` directly for one SKU; that second entry point
 *     could disagree with booking (PC14). Every caller now goes through this service — save,
 *     `Orders.PriceOrder`, and `Orders.PreviewPrice` (a one-line order, same walk).
 *   · An earlier attempt at a full answer ran an entire REAL booking inside a transaction that
 *     always rolled back, purely to read the totals off the entities before they vanished. It fired
 *     on every keystroke and was removed for the cost.
 *
 * Extracting the walk gives one implementation. Callers price and either persist (save) or do not
 * (`PriceOrder` / `PreviewPrice`). Nobody reimplements the walk, which is the property that keeps
 * the screen's number and the ledger's number the same.
 *
 * WHAT IT IS NOT
 *
 * Not pure, and not client-side. Pricing reads price lists, promotion definitions, tax rates,
 * taxability chains and company policy — so it takes a provider and a user, and the browser reaches
 * it through the remote operation rather than running it locally.
 *
 * It also does not persist. It mutates the line ENTITIES it is handed (UnitPrice, DiscountAmount,
 * LineTax, ChargeAmount) because that is what the save path needs, and returns the decisions the
 * caller has to write as rows — promotion applications, charge rows, price components, tax reasons.
 * Whether any of that reaches the database is the caller's business.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import type { mjBizAppsOrdersOrderLineEntity } from '../generated/entity_subclasses';
import type { ComputeChargesResult } from './ChargeBehavior.js';
import type { RequestedCharge } from './ChargeEngine.js';
import type { PriceResolutionContext, ResolvedPrice } from './PriceResolver.js';
import type { ManualDiscountRequest, PromotionRunResult } from './PromotionEngine.js';
import { RunView, type IRunViewProvider } from '@memberjunction/core';
import { AsDateValue, TodayAsDateValue } from '../date-cell';
import { RunCharges, SplitChargesByLine, StatesTaxCharge } from './ChargeEngine.js';
import { PriceResolutionError, ResolvePrice, RevenueBandRequiredError } from './PriceResolver.js';
import { LoadOrdersEngine, OrdersEngine, OrdersEngineReady } from './OrdersEngine.js';
import { loadApplicabilityContext, type FilterEvalContext } from './applicability.js';
import { IsMarkedPriceStated, IsProductReplacedWithoutPriceEdit } from './linePricePick.js';
import { AllocateProRata, DropStaleExtendedAmount, LineGross, Money, NetAfterDiscount } from './PricingBehavior.js';
import type { StackingMode } from './PromotionBehavior.js';
import {
    AuthorizeManualDiscount,
    ManualDiscountAmount,
    RunPromotions,
    WriteAdjustments,
    type PromotableLine,
} from './PromotionEngine.js';
import {
    ResolveTax,
    ResolveTaxability,
    type ResolvedTaxability,
    type TaxAddress,
    type TaxabilityCategoryLevel,
} from './TaxResolver.js';

/** Entity names the walk reads. Kept here so the service does not import the entity it was lifted from. */
const ORDER_COMPANY_POLICY_ENTITY = 'MJ_BizApps_Orders: Order Company Policies';
const COMMON_ADDRESS_ENTITY = 'MJ_BizApps_Common: Addresses';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
const PRODUCT_CATEGORY_ENTITY = 'MJ_BizApps_Orders: Product Categories';


/**
 * Everything the walk needs to price an order, stated explicitly rather than read off an entity.
 *
 * The header fields are the ones that actually steer pricing: the company owns the price lists and
 * the policy, the payer decides promotion eligibility and tax exemption, the date decides which
 * price and which rate were in force, and the ship-to address decides jurisdiction.
 */
export interface OrderPricingContext {
    /** Null for an order that does not exist yet — pricing never needs it to be saved. */
    OrderHeaderID: string | null;
    CompanyID: string;
    BillToPersonID: string | null;
    BillToOrganizationID: string | null;
    ShipToPersonID?: string | null;
    ShipToOrganizationID?: string | null;
    BillToAddressID?: string | null;
    /** The date the price and tax rate are read AS OF. Null means today. */
    OrderDate: Date | string | null;
    ShipToAddressID: string | null;
    /**
     * The ship-to location for an order whose Address row does not exist yet — a checkout draft is
     * priced before anything is saved. Read only when `ShipToAddressID` is null.
     */
    ShipToAddress?: TaxAddress | null;
    /**
     * The lines, as entities. They are MUTATED in place with the resolved money — that is what the
     * save path needs, and what lets the same call serve both callers.
     */
    Lines: mjBizAppsOrdersOrderLineEntity[];
    PromotionCodes: string[];
    ManualDiscounts: ManualDiscountRequest[];
    /**
     * True when this walk prices an order that books on the same save. A manual discount above the
     * user's authority is held for approval (golive #328), and the confirm gate that would hold it
     * has already run, so on a booking walk it is refused instead: save the order first, then confirm
     * once a concession covering it is approved.
     */
    Booking?: boolean;
    Charges: RequestedCharge[];
    /**
     * Tax already settled for a line, which is used instead of resolving it from the ship-to address.
     *
     * A reversal line refunds the tax its origin collected, in the jurisdictions that collected it
     * (D16). Every reversal line has an entry, an empty one when the origin was charged no tax. The
     * charges are targeted at their line by the walk.
     */
    SettledTax?: ReadonlyMap<mjBizAppsOrdersOrderLineEntity, ReadonlyArray<Omit<RequestedCharge, 'TargetLineID'>>>;
    /**
     * For a saved order whose promotions this walk RE-DECIDES: each saved line's discount that is not
     * a promotion's (manual discounts, a stated amount), read from the database.
     *
     * A line named here takes this walk's promotion figure plus this, replacing what it stored, and
     * the saver replaces the earlier promotion rows to match. A line not named keeps its stored
     * discount as before. Absent on every path that does not re-decide a saved order's promotions.
     */
    StandingDiscounts?: ReadonlyMap<mjBizAppsOrdersOrderLineEntity, number>;
    /**
     * Force this list, ignoring customer assignment — PreviewPrice "what if" and tests.
     * `undefined` means resolve from the bill-to; explicit `null` means base price only.
     */
    PriceListID?: string | null;
    /** PreviewPrice fee-type filter; omitted means the resolver default (Standard). */
    FeeType?: string;
    /**
     * Skip the check that each product may be sold (Status Active, inside its availability window).
     * PreviewPrice sets it for the product form's Activate check, which asks whether a Draft product
     * has a price. Off for every walk that books or quotes an order.
     */
    IgnoreSellability?: boolean;
    /**
     * Also resolve what the rules WOULD say for a line whose price the caller stated.
     *
     * A stated price pins the line and the walk normally stops there — the engine fills a blank and
     * never argues. But the screen that lets a user move a line off its default has to know what the
     * default IS while the line is pinned, or it cannot say whether the badge, the reason field and
     * the picker's Default row describe a real deviation. With this set the walk resolves the rule
     * anyway, stamps nothing, and reports the answer in `EngineDefaults`. A line the rules cannot
     * price reports null rather than refusing: a stated price on an unpriceable product is legal.
     *
     * Off for the save path, where the extra resolution would buy nothing.
     */
    IncludeDefaultsForStatedLines?: boolean;
    /**
     * Leave a line whose revenue band the rep has not picked yet unpriced, with the reason in
     * `LineErrors`, instead of refusing the whole order (golive #470).
     *
     * The order screen prices every line in one pass. An unpicked band on one line used to fail that
     * pass, so every other line lost its price on screen too, a band already picked included, until
     * the unpicked line was removed. The screen's passes set this; the save walk does not, and still
     * refuses an order with a band left to pick.
     */
    LeaveUndecidedBandsUnpriced?: boolean;
    /**
     * Record a sellability failure (e.g. a Discontinued product on a draft/quote line) in
     * `LineErrors` instead of throwing and aborting the whole pricing pass (golive #524).
     * Preview paths set this so the line still shows its stated price alongside the warning and
     * other lines on the order still price; save/confirm leaves it off and still refuses.
     */
    RecordSellabilityAsLineError?: boolean;
    /**
     * True when the parent order is a free / complimentary order (`OrderHeader.IsFreeOrder = true`).
     * Each line STILL resolves and preserves its normal catalog `UnitPrice` (and `ExtendedAmount` /
     * `ProductPriceID`) for giveaway value reporting, while discounts, promotions, charges, and tax
     * are skipped so every line is charged at $0 with no discount.
     */
    IsFreeOrder?: boolean;
}

/**
 * The decisions the walk made. The line entities carry the money; this carries everything that
 * becomes a ROW, and the reasons a caller may want to show.
 */
export interface OrderPricingResult {
    /**
     * Codes that resolved to nothing usable, and why. Silence is the wrong answer: a customer who
     * typed a code needs to be told it did nothing, and told what would make it work.
     */
    UnusableCodes: Array<{ Code: string; Reason: string }>;
    /** Why a line owes no tax, by line index — written as a zero-amount component (D73). */
    TaxReasons: Map<number, string>;
    /** Per-line price decomposition, written once the lines have IDs (D69). */
    PriceComponents: Map<mjBizAppsOrdersOrderLineEntity, ResolvedPrice>;
    /**
     * What the rules say for each line INDEPENDENT of any stated price — the engine's default.
     *
     * For a line the engine priced this is the same answer as `PriceComponents`. For a stated line
     * it is present only when `IncludeDefaultsForStatedLines` asked for it, and null when no rule
     * prices the product. Absent from the map means the question was not asked.
     */
    EngineDefaults: Map<mjBizAppsOrdersOrderLineEntity, ResolvedPrice | null>;
    /**
     * Lines left unpriced with the reason, when `LeaveUndecidedBandsUnpriced` let the walk go on past
     * them. Empty on every walk that refuses instead.
     */
    LineErrors: Map<mjBizAppsOrdersOrderLineEntity, string>;
    /** Promotion applications to record, or null when no code or manual discount applied. */
    Promotions: PromotionRunResult | null;
    /** Charge and tax rows to record, or null when the order attracts neither. */
    Charges: ComputeChargesResult | null;
}

/** Everything the walk needs from its host, so it can run without an entity. */
export interface OrderPricingHost {
    Provider: IMetadataProvider;
    User: UserInfo;
}

/**
 * Runs the pricing walk against an explicit context, and persists nothing.
 *
 * One instance per call — it holds the context and the accumulating result as fields so the walk's
 * steps can read them the way they used to read the entity, which is what makes this a MOVE of the
 * original code rather than a rewrite of it. The order of the walk is load-bearing and unchanged:
 *
 *   1. price each line — after any proration has settled its quantity, because quantity bands are a
 *      function of the quantity actually being bought
 *   2. promotions — they see PRICED lines and stamp DiscountAmount while the lines are in memory
 *   3. charges — their basis is the DISCOUNTED line
 *   4. tax — computed inside the charge step, on what the customer actually owes rather than list
 *
 * Reordering any of those changes what the customer pays.
 */
export class OrderPricingService {
    private ctx!: OrderPricingContext;
    private out!: OrderPricingResult;
    private partyContext: FilterEvalContext | null = null;
    /** One catalog refresh per walk, ever — the bound on the stale-cache retry. */
    private catalogRefreshed = false;

    constructor(private readonly host: OrderPricingHost) {}

    /**
     * Price the order. MUTATES the line entities in `ctx.Lines` with the resolved money, and returns
     * the decisions that would become rows.
     *
     * `skipPricingFor` names lines the caller has already settled by other means — a reversal takes
     * its money from the line it reverses (D16), and running it through the pricing engine would
     * fail on a negative quantity with a message about volume bands rather than about the return.
     */
    public async Price(
        ctx: OrderPricingContext,
        skipPricingFor?: ReadonlySet<mjBizAppsOrdersOrderLineEntity>,
    ): Promise<OrderPricingResult> {
        this.ctx = ctx;
        this.partyContext = null;
        this.out = {
            UnusableCodes: [],
            TaxReasons: new Map<number, string>(),
            PriceComponents: new Map<mjBizAppsOrdersOrderLineEntity, ResolvedPrice>(),
            EngineDefaults: new Map<mjBizAppsOrdersOrderLineEntity, ResolvedPrice | null>(),
            LineErrors: new Map<mjBizAppsOrdersOrderLineEntity, string>(),
            Promotions: null,
            Charges: null,
        };

        for (const line of ctx.Lines) {
            // Before anything reads a line's stored extended amount — the charge and promotion bases
            // below read it for lines this walk does not re-price — drop one the line has been edited
            // past. A line re-priced here gets a fresh figure from `applyResolvedPrice`.
            DropStaleExtendedAmount(line);
            if (skipPricingFor?.has(line)) continue;
            // Not for negative quantities: a negative line with no origin is refused by the line's
            // own validation, which names ReversesOrderLineID and says what would make it legal.
            if (Number(line.Quantity ?? 0) >= 0) {
                await this.applyResolvedPrice(line);
            }
        }

        if (ctx.IsFreeOrder) {
            for (const line of ctx.Lines) {
                // Keep engine catalog UnitPrice and apply a 100% discount (DiscountPct = 1) so
                // the GL shows gross value AND the giveaway discount cleanly (Dr Sales Discounts /
                // Cr Sales, $0 AR, $0 billed) rather than raw $0 lines hiding giveaway value.
                line.DiscountPct = 1;
                line.DiscountAmount = 0;
                line.LineTax = 0;
                line.ChargeAmount = 0;
            }
            this.out.Promotions = null;
            this.out.Charges = null;
            return this.out;
        }

        this.out.Promotions = await this.decidePromotions();
        this.out.Charges = await this.decideCharges();
        return this.out;
    }

    /**
     * Decide promotions and manual discounts while the lines are still IN MEMORY (D70).
     *
     * Returns what should be recorded once the lines have IDs, and stamps each line's
     * `DiscountAmount` on the way. The split exists because a Confirmed line is frozen by trigger
     * 51003 and the CRUD procs run under INSERT-EXEC, where a trigger rollback surfaces as
     * 'Cannot use the ROLLBACK statement within an INSERT-EXEC statement' — an error that names
     * neither the line nor the rule. Deciding first and writing second sidesteps that entirely, and
     * matches how subscriptions already work (decide, then materialize).
     *
     * `DiscountAmount` is the field that makes everything downstream work unchanged: `LineTotalNet`
     * subtracts it, the journal entry mirrors the same arithmetic, and tax will compute on the
     * discounted base — none of them needing to know that promotions exist.
     */
    private async decidePromotions(): Promise<PromotionRunResult | null> {
        if (!this.ctx.PromotionCodes.length && !this.ctx.ManualDiscounts.length) return null;
        if (!this.ctx.Lines.length) return null;

        const provider = this.host.Provider;
        const user = this.host.User;

        // Line nets from memory, mirroring OrderLineEntityServer's own arithmetic — the rows do not
        // exist yet, so LineTotalNet has not been computed.
        const lines: PromotableLine[] = [];
        for (let i = 0; i < this.ctx.Lines.length; i++) {
            const line = this.ctx.Lines[i];
            const product = await this.loadProductForPricing(line.ProductID);
            const gross = LineGross(Number(line.Quantity ?? 0), Number(line.UnitPrice ?? 0), this.resolvedExtendedFor(line));
            const net = Math.round(gross * (1 - Number(line.DiscountPct ?? 0)) * 100) / 100;
            lines.push({
                // Positional key: the real ID does not exist yet, and the writer maps it back by index.
                ID: String(i),
                ProductID: line.ProductID,
                ProductCategoryID: product?.ProductCategoryID ?? null,
                Quantity: Number(line.Quantity ?? 0),
                Net: net,
                Entity: line,
            });
        }

        const policy = await this.loadCompanyPolicy();
        const run = await RunPromotions(
            {
                OrderHeaderID: this.ctx.OrderHeaderID,
                CompanyID: this.ctx.CompanyID,
                OrganizationID: this.ctx.BillToOrganizationID ?? null,
                PersonID: this.ctx.BillToPersonID ?? null,
                AsOf: AsDateValue(this.ctx.OrderDate) ?? TodayAsDateValue(),
                Codes: this.ctx.PromotionCodes,
                Lines: lines,
                StackingMode: policy.StackingMode,
                AllowStacking: policy.AllowPromotionStacking,
            },
            provider,
            user,
        );
        this.out.UnusableCodes = run.Unusable;

        // A LINE THAT ALREADY CARRIES A DISCOUNT KEEPS IT.
        //
        // The stamp at the bottom of this method ASSIGNS `DiscountAmount`, which is right for a run
        // that decided every discount on the line — a promotion pass does exactly that. A manual
        // discount added to an order that already has one does not: this run knows only about the
        // new request, so assigning would erase the stored figure while the earlier adjustment rows
        // survive describing money the line no longer shows. Seeding the running total with what the
        // line already carries makes the new request ACCUMULATE, and leaves the promotion case
        // untouched because a line a promotion re-decided already has an entry here.
        //
        // Keyed off the VALUE rather than off `IsSaved`, so the preview walks agree with the booking
        // walk: they price copies that were never saved, and hand them the stored discount to start
        // from. A genuinely new line carries zero and is unaffected either way.
        //
        // A SAVED LINE WHOSE PROMOTIONS ARE RE-DECIDED starts from what it holds that is not a
        // promotion's, so the promotion is replaced rather than added and a manual discount granted on
        // the draft is not dropped. Its total is assigned even when it comes to zero: a code that no
        // longer applies takes its discount with it, and the saver removes its rows.
        const standing = this.ctx.StandingDiscounts;
        for (const l of lines) {
            const kept = standing?.get(l.Entity);
            if (kept !== undefined) {
                run.PerLine.set(l.ID, Money((run.PerLine.get(l.ID) ?? 0) + kept));
                continue;
            }
            if (run.PerLine.has(l.ID)) continue;
            const stored = Money(Number(l.Entity.DiscountAmount ?? 0));
            if (stored > 0) run.PerLine.set(l.ID, stored);
        }

        // Manual discounts are authorized individually — the cap is per user, not per order.
        for (const md of this.ctx.ManualDiscounts) {
            const target = md.OrderLineID ? this.manualDiscountTarget(md.OrderLineID, lines) : null;
            // WHAT IS LEFT TO GIVE AWAY, not what the line started at. A second concession on a line
            // that already carries one is judged against the remainder, so concessions cannot be
            // stacked past the cap one authorized slice at a time — and cannot take the line below
            // zero, where the net silently floors and the discount stops being visible anywhere.
            // `PerLine` holds both what is already stored and what this loop has granted so far, so
            // the first discount on a fresh line sees exactly the base it always saw.
            // The order-level base is the same remainder summed over the lines (#824): judging "10%
            // off the order" against nets that ignore the lines' own discounts resolved to more money
            // and checked the authority cap against an inflated base.
            const remainders = lines.map((l) => Math.max(0, Money(l.Net - (run.PerLine.get(l.ID) ?? 0))));
            const base = target
                ? Money(target.Net - (run.PerLine.get(target.ID) ?? 0))
                : Money(remainders.reduce((sum, r) => sum + r, 0));
            // A rate becomes money against the SAME base the authorization judges it on, so "20%"
            // and "$240 off a $1,200 line" are one request expressed two ways rather than two paths.
            const amount = ManualDiscountAmount(md, base);
            const auth = await AuthorizeManualDiscount(md, base, user?.ID ?? null, provider, user);
            if (auth.Refusal) throw new Error(`Manual discount refused: ${auth.Refusal}`);
            if (auth.Held && this.ctx.Booking) {
                throw new Error(
                    `Manual discount refused: ${auth.Held} Save the order without confirming it, record a ` +
                        `concession for the line, and confirm once it is approved.`,
                );
            }

            if (target) {
                run.Applications.push({
                    PromotionID: null,
                    PromotionCodeID: null,
                    OrderLineID: target.ID,
                    Amount: amount,
                    Label: 'manual discount',
                    Reason: md.Reason,
                    AuthorizedBySalesAuthorityID: auth.AuthorityID,
                    ApprovedByUserID: auth.ApprovedByUserID ?? null,
                });
                run.PerLine.set(target.ID, Math.round(((run.PerLine.get(target.ID) ?? 0) + amount) * 100) / 100);
            } else {
                // An order-level manual discount allocates exactly like an order-level promotion —
                // it must reach the lines or tax and GL see the wrong base.
                // Pro rata on what each line has left, so no line's share exceeds its remainder.
                const parts = AllocateProRata(amount, remainders);
                lines.forEach((l, i) => {
                    if (parts[i] <= 0) return;
                    run.Applications.push({
                        PromotionID: null,
                        PromotionCodeID: null,
                        OrderLineID: l.ID,
                        Amount: parts[i],
                        Label: 'manual discount (order-level share)',
                        Reason: md.Reason,
                        AuthorizedBySalesAuthorityID: auth.AuthorityID,
                        ApprovedByUserID: auth.ApprovedByUserID ?? null,
                    });
                    run.PerLine.set(l.ID, Math.round(((run.PerLine.get(l.ID) ?? 0) + parts[i]) * 100) / 100);
                });
            }
        }

        // Stamp the lines while they are still unsaved.
        for (const l of lines) {
            const total = run.PerLine.get(l.ID);
            if (total || standing?.has(l.Entity)) l.Entity.DiscountAmount = total ?? 0;
        }
        return run;
    }

    /**
     * The line a manual discount names, whether it named it by REAL KEY or by position.
     *
     * The walk keys lines positionally, because an unsaved line has no id yet and the writer maps
     * the keys back by index after the inserts. A caller composing an order on screen has the
     * opposite problem: the line it is discounting is one the user can point at, so it names the
     * real `OrderLine.ID`. Matching only the positional key meant such a request found no target and
     * fell through to the ORDER-LEVEL branch, where it was allocated pro-rata across every line on
     * the order — a different discount from the one that was asked for, applied silently, and with
     * the adjustment row losing its line as well. Both spellings resolve here.
     *
     * A named line that is not on this order is REFUSED rather than widened into an order-level
     * discount. Silently discounting lines the caller did not name is the failure this replaces.
     *
     * A BOOKED LINE IS REFUSED TOO. Trigger 51003 freezes a Confirmed line's financial fields, and
     * the journal entry its discount would change has already been written; without this the save
     * fails from inside the CRUD proc with a message naming neither the line nor the discount.
     */
    private manualDiscountTarget(orderLineID: string, lines: PromotableLine[]): PromotableLine {
        // The real key matches whether or not the line has been saved: `NewRecord()` generates the
        // uniqueidentifier the INSERT will carry, so a line composed on screen already has the id
        // the caller is naming. Positional keys are digits and can never collide with a UUID.
        const target =
            lines.find((l) => l.ID === orderLineID) ??
            lines.find((l) => !!l.Entity.ID && UUIDsEqual(l.Entity.ID, orderLineID));
        if (!target) {
            throw new Error(
                `A manual discount names order line ${orderLineID}, which is not a line on this order. ` +
                    `Discount a line the order actually has, or leave the line unset for an order-level discount.`,
            );
        }
        if (target.Entity.JournalEntryID) {
            throw new Error(
                `Order line ${orderLineID} has been booked, so its money is frozen and a discount can no ` +
                    `longer be applied to it. Reverse the line and re-sell it at the discounted price.`,
            );
        }
        return target;
    }

    /**
     * Write the adjustment and allocation rows once the lines have real IDs.
     *
     * These only ADD rows — the frozen line is never touched again, which is what keeps this clear
     * of the immutability trigger.
     */

    /**
     * Compute charges over the in-memory lines and stamp each line's share (D71).
     *
     * Tax lands on `LineTax` and everything else on `ChargeAmount`. Both feed `LineTotalGross`
     * identically; they are stored apart because tax is reported and remitted separately everywhere,
     * and merging them would mean unpicking the two again exactly when it matters most.
     */
    private async decideCharges(): Promise<ComputeChargesResult | null> {
        // NOT gated on _charges being non-empty. Tax is RESOLVED from the ship-to address rather
        // than stated by the caller, so the commonest real order — goods, an address, no
        // hand-entered charges — has an empty _charges and still owes tax. Returning early here
        // silently skipped tax on every such order, and the zeros looked correct.
        if (!this.ctx.Lines.length) return null;

        const provider = this.host.Provider;
        const user = this.host.User;

        // Nets AFTER promotions — decidePromotions has already stamped DiscountAmount.
        // Shared with `OrderLineEntityServer.computeTotals` — the same rule, computed once. When
        // these were two independent expressions they clamped a reversal line to zero in both
        // places, so a return owed no tax refund and the ledger and the line disagreed.
        const chargeable = this.ctx.Lines.map((line, i) => ({
            ID: String(i),
            Net: NetAfterDiscount(
                // Same LineGross the line itself uses — a Flat line's base must be the
                // flat amount, or tax is computed on a number the line does not have.
                LineGross(Number(line.Quantity ?? 0), Number(line.UnitPrice ?? 0), this.resolvedExtendedFor(line)),
                // 4dp, matching `DiscountPct DECIMAL(7,4)`. The charge and tax base must agree with
                // the line total to the penny, and the line rounds — so this has to round the same
                // way or tax is computed on a base the line does not have.
                Math.round(Number(line.DiscountPct ?? 0) * 1e4) / 1e4,
                Number(line.DiscountAmount ?? 0),
            ),
        }));

        // Tax charges the caller did not state are RESOLVED from the ship-to address (D73): which
        // jurisdictions reach it, whether this company has nexus in them, whether the product is
        // taxable, and whether the buyer is exempt. A caller-supplied rate still wins — the same
        // rule as a stated UnitPrice.
        const resolvedTax = await this.resolveTaxCharges(chargeable, provider, user);
        const result =
            this.ctx.Charges.length || resolvedTax.length
                ? await RunCharges([...this.ctx.Charges, ...resolvedTax], chargeable, provider, user)
                : null;
        const split = result ? SplitChargesByLine(result) : new Map<string, { Tax: number; Other: number }>();
        for (let i = 0; i < this.ctx.Lines.length; i++) {
            const share = split.get(String(i));
            // TAX IS ASSIGNED, ZERO INCLUDED. It is re-resolved on every walk and the saver replaces
            // the tax rows to match, so a saved draft re-priced to no tax (an exempt address, say)
            // must lose its old figure too — or the line shows tax that no row backs and the booking
            // entry debits it with no credit. Other charges are requested once and never restated,
            // so a walk that did not see them leaves `ChargeAmount` alone.
            this.ctx.Lines[i].LineTax = share?.Tax ?? 0;
            if (share?.Other) {
                this.ctx.Lines[i].ChargeAmount = share.Other;
            }
        }
        return result;
    }

    /**
     * Turn the ship-to address into tax charges, one per jurisdiction layer (D73).
     *
     * Returns NOTHING — correctly and for four different reasons, which is the point:
     *   - the caller already stated a tax charge, so resolution would double it
     *   - no ship-to address, so there is nowhere to resolve to
     *   - the product is not taxable (the walk: product → category → type)
     *   - this company has no nexus, or the buyer is exempt
     *
     * The last three are recorded on the order's notes rather than swallowed. A zero tax line is
     * the same number in all four cases and an auditor asking "why was no tax charged" needs the
     * right answer, not the right total.
     *
     * A line with SETTLED tax (a reversal) takes that instead and is never resolved: the return's
     * address and date say where the customer is now, not where the sale was taxed.
     */
    private async resolveTaxCharges(
        chargeable: Array<{ ID: string; Net: number }>,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<RequestedCharge[]> {
        // A stated tax charge wins, exactly as a stated UnitPrice does. A tax is a charge type in the
        // 'Tax' category, whatever its code: `VAT` is one too.
        if (await StatesTaxCharge(this.ctx.Charges.map((c) => c.Code), provider, user)) return [];

        const out: RequestedCharge[] = [];
        const settled = this.ctx.SettledTax;
        const addressID = this.ctx.ShipToAddressID;
        const address = addressID ? await this.loadAddress(addressID) : (this.ctx.ShipToAddress ?? null);

        for (let i = 0; i < this.ctx.Lines.length; i++) {
            const line = this.ctx.Lines[i];
            const settledCharges = settled?.get(line);
            if (settledCharges) {
                for (const c of settledCharges) out.push({ ...c, TargetLineID: String(i) });
                continue;
            }
            if (!address) continue;
            // A line worth NOTHING is not taxed — but a NEGATIVE line is a reversal (D16), and it
            // owes a tax refund of exactly the same shape. `<= 0` collapsed those two: a return
            // came back with the goods refunded and the tax kept, which overcharges the customer
            // by the tax and leaves a ledger that balances perfectly while doing it.
            if ((chargeable[i]?.Net ?? 0) === 0) continue;

            const taxability = await this.resolveLineTaxability(line.ProductID);
            const resolved = await ResolveTax(
                {
                    Address: address,
                    IsTaxable: taxability.IsTaxable,
                    ProductTaxCategory: taxability.TaxCategory,
                    CompanyID: this.ctx.CompanyID,
                    OrganizationID: this.ctx.BillToOrganizationID ?? null,
                    PersonID: this.ctx.BillToPersonID ?? null,
                    AsOf: AsDateValue(this.ctx.OrderDate) ?? TodayAsDateValue(),
                },
                provider,
                user,
            );

            if (resolved.ExemptReason) {
                // Recorded as a ZERO-AMOUNT price component rather than on Notes. Notes cannot work
                // here — the header is already saved by the time charges are decided, so an
                // in-memory assignment never reaches the database. And the component trail is the
                // right home anyway: it is already the per-line 'how did we get here' record, and a
                // zero with a label is exactly 'no tax, because X'.
                this.out.TaxReasons.set(i, resolved.ExemptReason);
                continue;
            }
            for (const layer of resolved.Layers) {
                out.push({
                    Code: 'SalesTax',
                    // Targeted at THIS line: taxability, nexus and exemption are all per line, so a
                    // two-line order can legitimately tax one and not the other.
                    TargetLineID: String(i),
                    Rate: layer.Rate,
                    TaxJurisdictionID: layer.TaxJurisdictionID,
                    TaxRateID: layer.TaxRateID,
                });
            }
        }

        return out;
    }

    /**
     * Fill `UnitPrice` from the pricing engine when the caller did not state one (D69).
     *
     * DIRECT ENTRY STILL WINS, and that is deliberate rather than transitional (D21): a stated price
     * is a decision somebody made, and an engine that overrode it would make the order say something
     * other than what was agreed. Resolution fills a blank; it never argues.
     *
     * `ProductPriceID` records WHICH rule produced the number, so a disputed invoice can be traced
     * back to the rule rather than to "the system". Without it the stamp is an assertion with no
     * evidence behind it.
     *
     * Refusal is governed by `OrderCompanyPolicy.RefuseUnpricedLines` (default ON, per D12's
     * precedent): a line nobody can price is refused rather than booked at zero, because an invoice
     * for nothing looks exactly like a deliberate freebie.
     */
    private async applyResolvedPrice(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        // Whether the product may be sold at all comes first, ahead of the stated-price branch: a
        // typed price settles WHAT the line costs, not WHETHER it may be sold. It also covers lines
        // saved earlier, which reload with a UnitPrice and so read as stated on every later save — a
        // draft whose product was retired since. Refusing here aborts the confirm before any line is
        // written.
        const product = await this.loadProductForPricing(line.ProductID);
        if (product && !this.ctx.IgnoreSellability) {
            try {
                this.assertProductSellable(line, product);
            } catch (err) {
                if (!this.ctx.RecordSellabilityAsLineError) throw err;
                this.out.LineErrors.set(line, err instanceof Error ? err.message : String(err));
            }
        }

        // A stated price ends it on normal orders. `UnitPrice` is NOT NULL with no sentinel, so "not
        // stated" has to be read from the field's dirty state rather than from its value — 0 is a
        // legitimate price for a free line and must not be mistaken for silence. Changing a saved
        // line's product without typing a new price clears the old product's stored price so the new
        // product is priced.
        //
        // On a FREE ORDER (`ctx.IsFreeOrder = true`), always resolve the catalog price rather than
        // keeping a hand-typed price so giveaway value reporting reflects the true catalog price and
        // cannot be zeroed out or inflated by manual entry.
        const isFreeOrder = Boolean(this.ctx?.IsFreeOrder);
        const field = line.GetFieldByName('UnitPrice');
        const productReplaced = IsProductReplacedWithoutPriceEdit(line);
        const stated =
            !isFreeOrder &&
            !productReplaced &&
            (field?.Dirty === true || (line.UnitPrice ?? 0) > 0 || IsMarkedPriceStated(line));
        if (stated) {
            if (this.ctx?.IncludeDefaultsForStatedLines) await this.recordDefaultForStatedLine(line);
            return;
        }
        if (productReplaced || isFreeOrder) {
            line.ProductPriceID = null;
            line.ExtendedAmount = null;
        }

        let resolved: ResolvedPrice | null;
        try {
            resolved = await this.resolveRetryingStaleCatalog(await this.resolutionContextFor(line, product));
        } catch (err) {
            if (err instanceof RevenueBandRequiredError && isFreeOrder) {
                // Free order with an undecided revenue band: record $0 catalog value rather than
                // blocking a complimentary giveaway on missing customer revenue metadata.
                line.UnitPrice = 0;
                return;
            }
            if (!(err instanceof RevenueBandRequiredError) || !this.ctx?.LeaveUndecidedBandsUnpriced) throw err;
            // The rep has a band to pick on this line. The rest of the order still prices.
            this.out.LineErrors.set(line, err.message);
            this.out.EngineDefaults.set(line, null);
            return;
        }

        if (!resolved) {
            if (isFreeOrder) {
                // Free order with no catalog price rule (e.g., negotiated-price item): store $0
                // without refusing the order.
                line.UnitPrice = 0;
                return;
            }
            if (await this.refusesUnpricedLines()) {
                throw new Error(
                    `Order line ${line.LineNumber} (${product?.Name ?? line.ProductID}) cannot be priced: no price ` +
                        `rule was found for this product, and no UnitPrice was supplied. Add a price for the product ` +
                        `or state one on the line.`,
                );
            }
            return;
        }

        line.UnitPrice = resolved.UnitPrice;
        line.ProductPriceID = resolved.ProductPriceID;
        // STORED, not just used. The line computes its own totals in a hook outside this class, and
        // the invoice, the journal entry and any later save read the line back from the database;
        // each of them would otherwise re-derive quantity × a rounded unit rate and disagree with
        // the base computed here by a penny (#579).
        line.ExtendedAmount = resolved.ExtendedAmount;
        this.out.PriceComponents.set(line, resolved);
        this.out.EngineDefaults.set(line, resolved);
    }

    /**
     * Resolve the rules' answer for a STATED line and record it, stamping nothing.
     *
     * The line keeps the price somebody decided on; this only answers "and what would it have been".
     * Failure to price is an answer here (null), not a refusal — the stated price is what books, and
     * the caller asked for the default to compare against, not to enforce.
     */
    private async recordDefaultForStatedLine(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        try {
            const product = await this.loadProductForPricing(line.ProductID);
            const resolved = await this.resolveRetryingStaleCatalog(await this.resolutionContextFor(line, product));
            this.out.EngineDefaults.set(line, resolved);
        } catch {
            this.out.EngineDefaults.set(line, null);
        }
    }

    private async resolutionContextFor(
        line: mjBizAppsOrdersOrderLineEntity,
        product: Awaited<ReturnType<OrderPricingService['loadProductForPricing']>>,
    ): Promise<PriceResolutionContext> {
        return {
            ProductID: line.ProductID,
            ProductCategoryID: product?.ProductCategoryID ?? null,
            CompanyID: product?.CompanyID ?? this.ctx.CompanyID,
            Quantity: Number(line.Quantity ?? 0),
            AsOf: AsDateValue(this.ctx.OrderDate) ?? TodayAsDateValue(),
            OrganizationID: this.ctx.BillToOrganizationID ?? null,
            PersonID: this.ctx.BillToPersonID ?? null,
            ApplicabilityContext: await this.applicabilityBag(line.ProductID),
            ...(this.ctx.PriceListID !== undefined ? { PriceListID: this.ctx.PriceListID } : {}),
            ...(this.ctx.FeeType ? { FeeType: this.ctx.FeeType } : {}),
        };
    }

    /**
     * `ResolvePrice`, with ONE catalog refresh when a CACHED answer refuses.
     *
     * The preview path and the save path read the same rules through the same resolver, but the
     * resolver serves them from `OrdersEngine`'s cache whenever the engine is loaded — and that
     * cache goes stale on any write that bypasses the entity layer (a raw UPDATE, another service,
     * an admin tool). The visible symptom is the two paths contradicting each other: preview
     * resolves the price a fresh read can see, then Save refuses on rule state the database no
     * longer holds, until someone restarts the server.
     *
     * So before letting a refusal stand, refresh the cache once and ask again. Bounded explicitly:
     * `catalogRefreshed` caps it at one refresh per walk, however many lines refuse. Only a CACHED
     * refusal triggers it — when the engine is not loaded the resolver already read fresh, and the
     * refusal is the database's own answer. A WRONG price from a stale cache (rather than a refusal)
     * is not detectable here; that is the cache's documented raw-UPDATE limitation.
     */
    private async resolveRetryingStaleCatalog(
        resolutionCtx: Parameters<typeof ResolvePrice>[0],
    ): Promise<ResolvedPrice | null> {
        const provider = this.host.Provider;
        const user = this.host.User;
        let refusal: PriceResolutionError | null = null;
        try {
            const hit = await ResolvePrice(resolutionCtx, provider, user);
            if (hit) return hit;
        } catch (err) {
            if (!(err instanceof PriceResolutionError)) throw err;
            refusal = err;
        }
        // A refusal or a miss, possibly from a stale cache. Retry only when the cache answered.
        if (this.catalogRefreshed || !(await OrdersEngineReady(provider, user))) {
            if (refusal) throw refusal;
            return null;
        }
        this.catalogRefreshed = true;
        await OrdersEngine.Instance.Config(true, user, provider);
        return ResolvePrice(resolutionCtx, provider, user);
    }

    /**
     * Parties once per walk; Product swapped per line so a When on Product.Type sees the SKU.
     */
    private async applicabilityBag(productID: string): Promise<FilterEvalContext> {
        if (!this.partyContext) {
            this.partyContext = await loadApplicabilityContext(
                {
                    OrderHeaderID: this.ctx.OrderHeaderID,
                    BillToPersonID: this.ctx.BillToPersonID,
                    BillToOrganizationID: this.ctx.BillToOrganizationID,
                    ShipToPersonID: this.ctx.ShipToPersonID ?? null,
                    ShipToOrganizationID: this.ctx.ShipToOrganizationID ?? null,
                    BillToAddressID: this.ctx.BillToAddressID ?? null,
                    ShipToAddressID: this.ctx.ShipToAddressID,
                    OrderFallback: {
                        ID: this.ctx.OrderHeaderID,
                        CompanyID: this.ctx.CompanyID,
                        BillToPersonID: this.ctx.BillToPersonID,
                        BillToOrganizationID: this.ctx.BillToOrganizationID,
                        ShipToPersonID: this.ctx.ShipToPersonID ?? null,
                        ShipToOrganizationID: this.ctx.ShipToOrganizationID ?? null,
                        BillToAddressID: this.ctx.BillToAddressID ?? null,
                        ShipToAddressID: this.ctx.ShipToAddressID,
                        OrderDate: this.ctx.OrderDate,
                    },
                },
                this.host.Provider,
                this.host.User,
            );
        }
        const product = await loadApplicabilityContext(
            { ProductID: productID },
            this.host.Provider,
            this.host.User,
        );
        return { ...this.partyContext, Product: product.Product };
    }

    /** Product facts pricing needs: its category (for the walk), its company, and whether it may be sold at all. */
    private async loadProductForPricing(
        productID: string,
    ): Promise<{
        ProductCategoryID: string | null;
        CompanyID: string;
        Name: string;
        Status: string;
        AvailableFrom: Date | null;
        AvailableTo: Date | null;
    } | null> {
        await LoadOrdersEngine(this.host.Provider, this.host.User);
        const p = OrdersEngine.Instance.ProductByID(productID);
        if (!p) return null;
        return {
            ProductCategoryID: p.ProductCategoryID ?? null,
            CompanyID: p.CompanyID,
            Name: p.Name,
            Status: p.Status,
            AvailableFrom: p.AvailableFrom ?? null,
            AvailableTo: p.AvailableTo ?? null,
        };
    }

    /**
     * Refuse a product that is not on sale — by STATUS or by its availability WINDOW.
     *
     * Neither was checked anywhere on the server. The product picker filters
     * `Status = 'Active'`, which made the status look enforced while being purely
     * presentational: anything reaching the API another way — a saved draft whose
     * product was later retired, an import, a remote operation, a second UI — booked
     * without complaint. `AvailableFrom` / `AvailableTo` were not consulted at all, so
     * a product available from 2030 and one whose window closed in 2021 both sold
     * today. The field that reads as the deliberate control worked; the dates beside
     * it were decoration.
     *
     * Checked here because pricing already loads the product per line, so this costs
     * no extra query, and because refusing during pricing aborts the confirm BEFORE
     * any line is written — the same all-or-none point the subscription rules use.
     * It runs for a line with a stated price as well as one the engine prices; only
     * a reversal, settled from the line it reverses, skips it, so a retired product
     * can still be returned.
     *
     * The order's own date is the test, not today: back-dating an order to when the
     * product WAS on sale is legitimate, and re-pricing an old order must not start
     * failing because the catalogue moved on.
     */
    private assertProductSellable(
        line: mjBizAppsOrdersOrderLineEntity,
        product: { Name: string; Status: string; AvailableFrom: Date | null; AvailableTo: Date | null },
    ): void {
        // A calendar day, not an instant (#209): applicability is judged against
        // `EffectiveFrom`/`EffectiveTo`, both `date` columns, so an evening order priced against
        // the UTC day would take tomorrow's rules.
        const asOf = AsDateValue(this.ctx.OrderDate) ?? TodayAsDateValue();
        const day = (d: Date) => d.toISOString().slice(0, 10);

        if (product.Status !== 'Active') {
            throw new Error(
                `Order line ${line.LineNumber} (${product.Name}) cannot be sold: the product's status is ` +
                    `'${product.Status}', not 'Active'.`,
            );
        }
        if (product.AvailableFrom && asOf < new Date(product.AvailableFrom)) {
            throw new Error(
                `Order line ${line.LineNumber} (${product.Name}) cannot be sold: it is not available until ` +
                    `${day(new Date(product.AvailableFrom))}, and this order is dated ${day(asOf)}.`,
            );
        }
        if (product.AvailableTo && asOf > new Date(product.AvailableTo)) {
            throw new Error(
                `Order line ${line.LineNumber} (${product.Name}) cannot be sold: it was available until ` +
                    `${day(new Date(product.AvailableTo))}, and this order is dated ${day(asOf)}.`,
            );
        }
    }

    /** Company policy, defaulting to REFUSE when no policy row exists. */
    private async refusesUnpricedLines(): Promise<boolean> {
        if (await OrdersEngineReady(this.host.Provider, this.host.User)) {
            const row = OrdersEngine.Instance.OrderCompanyPolicyByCompanyID(this.ctx.CompanyID);
            return row ? row.RefuseUnpricedLines !== false : true;
        }
        const rv = new RunView((this.host.Provider as unknown as IRunViewProvider));
        const res = await rv.RunView<{ RefuseUnpricedLines: boolean }>(
            {
                EntityName: ORDER_COMPANY_POLICY_ENTITY,
                ExtraFilter: `ID = '${this.ctx.CompanyID}'`,
                Fields: ['RefuseUnpricedLines'],
                ResultType: 'simple',
            },
            this.host.User,
        );
        const row = res?.Results?.[0];
        // No row means defaults, and the default is to refuse.
        return row ? row.RefuseUnpricedLines !== false : true;
    }

    /**
     * The taxability walk for a product: product → its category → that category's ANCESTORS → type.
     *
     * The ancestor climb is the same one `GLAccountResolver` does, and for the same reason: a
     * deployment that organises products into a tree expects a setting on the root to reach every
     * leaf beneath it. Reading only the immediate category would make an ancestor's setting
     * unreachable, which defeats having a tree at all.
     */
    private async resolveLineTaxability(productID: string): Promise<ResolvedTaxability> {
        await LoadOrdersEngine(this.host.Provider, this.host.User);
        const product = OrdersEngine.Instance.ProductByID(productID);
        if (!product) return { IsTaxable: true, TaxCategory: null, DecidedAt: 'Default' };

        const chain = await this.categoryTaxChain(product.ProductCategoryID);
        const typeRow = OrdersEngine.Instance.ProductTypeByID(product.ProductTypeID);
        const type = typeRow
            ? {
                  DefaultIsTaxable: typeRow.DefaultIsTaxable,
                  DefaultTaxCategory: typeRow.DefaultTaxCategory ?? null,
              }
            : null;

        return ResolveTaxability(
            {
                IsTaxable: product.IsTaxable,
                TaxCategory: product.TaxCategory ?? null,
            },
            chain,
            type,
        );
    }

    /**
     * The category and every ancestor, nearest first.
     *
     * One read of the tree, then pointer-chasing — the same shape `GLAccountResolver` uses. The
     * cycle guard is not paranoia: the DB CHECK blocks self-parenting but not a longer loop, and an
     * unguarded climb would hang the confirm rather than fail it.
     */
    private async categoryTaxChain(startCategoryID: string | null): Promise<TaxabilityCategoryLevel[]> {
        if (!startCategoryID) return [];
        await LoadOrdersEngine(this.host.Provider, this.host.User);
        const chain: TaxabilityCategoryLevel[] = [];
        for (const id of OrdersEngine.Instance.CategoryChain(startCategoryID)) {
            const row = OrdersEngine.Instance.ProductCategoryByID(id);
            if (!row) break;
            chain.push({
                ID: row.ID,
                DefaultIsTaxable: row.DefaultIsTaxable,
                DefaultTaxCategory: row.DefaultTaxCategory,
            });
        }
        return chain;
    }

    /** The ship-to address, in the shape jurisdiction matching wants. */
    private async loadAddress(addressID: string): Promise<TaxAddress | null> {
        const rv = new RunView((this.host.Provider as unknown as IRunViewProvider));
        const res = await rv.RunView<TaxAddress>(
            {
                EntityName: COMMON_ADDRESS_ENTITY,
                ExtraFilter: `ID = '${addressID}'`,
                Fields: ['Country', 'StateProvince', 'City', 'PostalCode'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.host.User,
        );
        return res?.Results?.[0] ?? null;
    }

    /** Stacking policy for this company, defaulting to no stacking and sequential maths. */
    private async loadCompanyPolicy(): Promise<{ AllowPromotionStacking: boolean; StackingMode: StackingMode }> {
        if (await OrdersEngineReady(this.host.Provider, this.host.User)) {
            const row = OrdersEngine.Instance.OrderCompanyPolicyByCompanyID(this.ctx.CompanyID);
            return {
                AllowPromotionStacking: row ? row.AllowPromotionStacking === true : false,
                StackingMode: (row?.StackingMode as StackingMode) ?? 'Sequential',
            };
        }
        const rv = new RunView((this.host.Provider as unknown as IRunViewProvider));
        const res = await rv.RunView<{ AllowPromotionStacking: boolean; StackingMode: string }>(
            {
                EntityName: ORDER_COMPANY_POLICY_ENTITY,
                ExtraFilter: `ID = '${this.ctx.CompanyID}'`,
                ResultType: 'simple',
            },
            this.host.User,
        );
        const row = res?.Results?.[0];
        return {
            AllowPromotionStacking: row ? row.AllowPromotionStacking === true : false,
            StackingMode: (row?.StackingMode as StackingMode) ?? 'Sequential',
        };
    }

    /** Net for a line that has not been saved yet — mirrors OrderLineEntityServer's own formula. */

    /**
     * The exact extended amount a price rule computed for this line, if one did.
     *
     * `PriceComponents` is populated by the pricing pass in this same walk, so it is the
     * authority for a line priced now. A line priced on an earlier save carries the figure
     * it was priced with in `ExtendedAmount`, already cleared by `DropStaleExtendedAmount` if
     * the line has since been edited past it. When promotions are decided
     * outside a full walk there are no price components, and only the stored figure is there.
     */
    private resolvedExtendedFor(line: mjBizAppsOrdersOrderLineEntity): number | null {
        return this.out?.PriceComponents?.get(line)?.ExtendedAmount ?? line.ExtendedAmount ?? null;
    }
}
