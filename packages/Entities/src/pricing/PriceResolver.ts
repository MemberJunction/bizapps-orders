/**
 * PriceResolver — turns (product, customer, quantity, moment) into a price, and says why.
 *
 * THE WALK IS DELIBERATELY THE SAME AS `GLAccountResolver`'s (plan D69):
 *
 *     Product  →  its ProductCategory  →  that category's ancestors  →  the line's Company  →  default
 *
 * Most specific wins; the first resolver that returns a price ends the walk. Mirroring GL resolution
 * is not decoration — anyone who understands one understands the other, the category-tree walk is
 * shared rather than reimplemented, and the two cannot drift into disagreeing about what "the
 * product's category tree" means.
 *
 * NAMED PRICES inherit on that same chain. A ProductPrice hangs on Product XOR Product Category.
 * `DefaultPriceResolver` loads both, then `collapseInheritedPrices` keeps the most specific row
 * per Name. Applicability JSON is CompositeFilterDescriptor, evaluated in memory.
 *
 * TWO LAYERS, DO NOT CONFUSE THEM
 *   - `BasePriceResolver` subclasses are PLUGINS, registered by ClassFactory key. A company with
 *     genuinely bespoke pricing registers one for its ID and owns the whole decision.
 *   - Which plugin applies is named in METADATA first: `PricingDriverClass` on the product, its
 *     category chain, its type, or the company's OrderCompanyPolicy (most specific wins). That is
 *     `ResolvePricingDriver`'s walk — the same one the browser runs to decide whether it may price
 *     locally — so both tiers agree on the plugin. A named key with no registered resolver is
 *     refused (D5's tripwire), never priced by the default. After the named key, the ID-key
 *     convention (`Product:<id>`, `Category:<id>`, `Company:<id>`) still applies, so plugins
 *     registered before the column existed keep working.
 *   - `DefaultPriceResolver` is the data-driven one everybody else gets: resolve the customer's
 *     price list, find the applicable `ProductPrice` rules, pick by priority, compute.
 *
 * WHAT THIS DOES NOT DO
 *   Adjustments (promotions) and charges are later pipeline stages. This answers exactly one
 *   question — what does the product cost — and returns the components explaining it.
 *
 * CONNECTS TO:
 *   PURE:   ./PricingBehavior.ts (applicability, tie detection, the arithmetic)
 *   CALLER: OrderEntityServer (stamps UnitPrice before lines are written)
 *   SERVICE: OrderPricingService.applyResolvedPrice — the only production caller.
 *            PreviewPrice / PriceOrder / Save all go through that service.
 *   DOC:    plans/archive/pricing-charges-and-promotions.md
 */
import { IMetadataProvider, IRunViewProvider, RunView, UserInfo } from '@memberjunction/core';
import { EscapeSQLString, MJGlobal, RegisterClassEx } from '@memberjunction/global';
import {
    ComputeAmount,
    DescribeInapplicableReason,
    IsRuleApplicable,
    Money,
    PickPriceRule,
    type InapplicableReason,
    type PriceRule,
    type PriceTierRule,
    type PricingModel,
} from './PricingBehavior.js';
import { priceApplies, type FilterEvalContext } from './applicability.js';
import { RequireUUID, RequireUUIDs } from '../sql-guards.js';
import { collapseInheritedPrices } from './inheritPrices.js';
import { OrdersEngine, OrdersEngineReady } from './OrdersEngine.js';
import { ResolvePricingDriver } from '../PricingDriverResolver.js';
import {
    FormatRevenue,
    IsRevenueBandApplicability,
    ORGANIZATION_REVENUE_SOURCE,
    type OrganizationRevenue,
} from './organizationRevenue.js';
import { ParseRevenueBand } from './revenueBands.js';
import { OPTION_SOURCE, OptionCodesInApplicability } from '../product-options.js';

const PRICE_LIST_ENTITY = 'MJ_BizApps_Orders: Price Lists';
const PRICE_LIST_ASSIGNMENT_ENTITY = 'MJ_BizApps_Orders: Price List Assignments';
const PRODUCT_PRICE_ENTITY = 'MJ_BizApps_Orders: Product Prices';
const PRICE_TIER_ENTITY = 'MJ_BizApps_Orders: Price Tiers';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
const PRODUCT_CATEGORY_ENTITY = 'MJ_BizApps_Orders: Product Categories';

/** Raised when a line cannot be priced. Refusal, never a silent zero (D12's precedent). */
export class PriceResolutionError extends Error {
    constructor(
        public readonly ProductID: string,
        message: string,
    ) {
        super(message);
        this.name = 'PriceResolutionError';
    }
}

/** True when `text` is a message about a line that needs a revenue band (the resolver's, or one naming the line). */
export function IsRevenueBandMessage(text: string | null | undefined): boolean {
    return /\bneeds? a revenue band\b/i.test(text ?? '');
}

/**
 * Which of an order's lines need a revenue band: `Line 4 (Care Plus) needs a revenue band.` Only the
 * lines of the product that are not on a price rule are named, so a line whose band is already picked
 * is left out. A line with a hand-typed price still needs one: the band gives the list price a typed
 * price is compared against.
 */
export function RevenueBandMessage(
    lines: ReadonlyArray<{ ProductID: string | null; LineNumber: number | null; ProductPriceID?: string | null; Product?: string | null }>,
    productID: string,
): string {
    const ofProduct = lines.filter((l) => (l.ProductID ?? '').toLowerCase() === productID.toLowerCase());
    const undecided = ofProduct.filter((l) => !l.ProductPriceID);
    const hits = undecided.length ? undecided : ofProduct;
    if (!hits.length) return 'A line on this order needs a revenue band.';
    const names = hits.map((l) => `Line ${l.LineNumber ?? '?'}${l.Product ? ` (${l.Product})` : ''}`);
    const subject = names.length === 1 ? `${names[0]} needs` : `${names.slice(0, -1).join(', ')} and ${names[names.length - 1]} need`;
    return `${subject} a revenue band.`;
}

/**
 * The product is priced by revenue band and the buyer's revenue is unknown, so the band cannot be
 * chosen automatically. Not a catalog fault: the rep picks one of `BandNames`, and that pick needs
 * no override grant (`ListApplicablePrices` offers the bands; the override gate accepts them).
 */
export class RevenueBandRequiredError extends PriceResolutionError {
    constructor(
        ProductID: string,
        public readonly BandNames: string[],
    ) {
        super(
            ProductID,
            `Needs a revenue band: the product is priced by the buyer's annual revenue, and the bill-to organization has none on record. Bands: ${BandNames.join(', ')}.`,
        );
        this.name = 'RevenueBandRequiredError';
    }
}

/**
 * The product is priced by options picked on the line (Tier, Size) and the line is missing a pick a
 * price rule tests. Not a catalog fault: the rep or buyer picks the option. Raised instead of
 * pricing a guess.
 */
export class OptionRequiredError extends PriceResolutionError {
    constructor(
        ProductID: string,
        public readonly OptionNames: string[],
    ) {
        super(
            ProductID,
            `This product is priced by the options picked on the line, and ${OptionNames.join(', ')} ` +
                `${OptionNames.length === 1 ? 'has' : 'have'} no pick. Pick ${OptionNames.length === 1 ? 'it' : 'them'} on the line.`,
        );
        this.name = 'OptionRequiredError';
    }
}

/** The reasons that put a rule outside its Effective From–To window on the day priced. */
const OUT_OF_FORCE_REASONS: ReadonlySet<InapplicableReason> = new Set(['NotYetEffective', 'Expired']);

/**
 * Price rules exist for the product, but none applies to this quantity on this day. `Reasons` holds
 * why each considered rule did not, in the order considered.
 */
export class NoApplicablePriceRuleError extends PriceResolutionError {
    constructor(
        ProductID: string,
        message: string,
        /** Null where a rule's reason is unknown (the pick and the test disagree). */
        public readonly Reasons: (InapplicableReason | null)[],
    ) {
        super(ProductID, message);
        this.name = 'NoApplicablePriceRuleError';
    }

    /**
     * Every rule failed only on its Effective From–To window: on the day priced, the product has no
     * list price. A caller measuring a stated price treats this as no engine price
     * (bc-aidp-next-golive#437); a caller that must find a price still refuses.
     */
    public get NoneInForce(): boolean {
        return this.Reasons.length > 0 && this.Reasons.every((r) => r != null && OUT_OF_FORCE_REASONS.has(r));
    }
}

/** One line of the "how we got here" decomposition, before it becomes a row. */
export interface PriceComponentDraft {
    ComponentType: 'Base' | 'Rule' | 'Adjustment' | 'Charge' | 'Tax';
    Label: string;
    Amount: number;
    RunningTotal: number;
    SourceEntityName?: string;
    SourceRecordID?: string;
}

/** Everything a resolver is told. */
export interface PriceResolutionContext {
    ProductID: string;
    ProductCategoryID: string | null;
    /** The company that owns the product — the line's company (D6). */
    CompanyID: string;
    Quantity: number;
    /** Already in the owning company's local terms. */
    AsOf: Date;
    /** Who is buying — drives price-list assignment. Either may be null. */
    OrganizationID: string | null;
    PersonID: string | null;
    /** Explicit list, overriding the customer's assignment. */
    PriceListID?: string | null;
    FeeType?: string;
    /**
     * Bag for ProductPrice.Applicability (`Source.Field`). Missing parties are null —
     * a When on ship-to is then false unless the operator is empty.
     */
    ApplicabilityContext?: FilterEvalContext;
}

export interface ResolvedPrice {
    /** Per-unit, for stamping `OrderLine.UnitPrice`. */
    UnitPrice: number;
    /** The whole line — what Quantity actually costs, which is NOT always UnitPrice × Quantity. */
    ExtendedAmount: number;
    ProductPriceID: string | null;
    PriceListID: string | null;
    /** ClassFactory key of the resolver that answered, for the audit trail. */
    ResolvedBy: string;
    Components: PriceComponentDraft[];
    /** Staff-facing name of the winning ProductPrice (`Member`, `Non-member`, …). */
    PriceName?: string | null;
    /** Whether the winner hung on the product or was inherited from a category. */
    InheritedFrom?: 'product' | 'category';
    InheritedFromCategoryID?: string | null;
}

/**
 * Base class for pricing plugins. Register a subclass under any key and name that key in
 * `PricingDriverClass` on the product, category, type or company policy it should price:
 *
 *     @RegisterClass(BasePriceResolver, 'EventTicketPricing')
 *     export class EventTicketResolver extends BasePriceResolver { ... }
 *
 * The older ID-key convention (`Product:<id>`, `Category:<id>`, `Company:<id>`) still resolves,
 * but the browser cannot see it — set `PricingDriverClass` to that key too so clients escalate.
 *
 * Return `null` to decline and let the walk continue to the next level.
 */
export abstract class BasePriceResolver {
    public abstract Resolve(
        ctx: PriceResolutionContext,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<ResolvedPrice | null>;
}

interface ProductPriceRow {
    ID: string;
    ProductID: string | null;
    ProductCategoryID: string | null;
    Name: string | null;
    PriceListID: string | null;
    PricingModel: string;
    FeeType: string;
    Amount: number;
    PackageQuantity: number | null;
    MinQuantity: number | null;
    MaxQuantity: number | null;
    EffectiveFrom: Date;
    EffectiveTo: Date | null;
    RecurrenceMonths: string | null;
    RecurrenceDaysOfWeek: string | null;
    RecurrenceDayOfMonthMin: number | null;
    RecurrenceDayOfMonthMax: number | null;
    TimeOfDayStart: string | null;
    TimeOfDayEnd: string | null;
    Priority: number;
    Status: string;
    Description: string | null;
    Applicability: string | null;
}

interface TierRow {
    ProductPriceID: string;
    MinQuantity: number;
    MaxQuantity: number | null;
    Amount: number;
    SortOrder: number;
}

const uuidKey = (id: string | null | undefined): string => (id ?? '').trim().toLowerCase();

/** The buyer's revenue from the applicability bag, or null when the host has no figure. */
function revenueOf(ctx: PriceResolutionContext): OrganizationRevenue | null {
    const rec = ctx.ApplicabilityContext?.[ORGANIZATION_REVENUE_SOURCE];
    if (!rec || rec['AnnualRevenue'] == null) return null;
    return rec as unknown as OrganizationRevenue;
}

function priceLabel(row: Pick<ProductPriceRow, 'Name' | 'Description' | 'ID' | 'PricingModel' | 'PriceListID'>): string {
    const named = row.Name?.trim();
    if (named) return named;
    const described = row.Description?.trim();
    if (described) return described;
    return `${row.PricingModel} price${row.PriceListID ? ' (list)' : ' (base)'}`;
}

/**
 * The data-driven resolver everyone gets unless a plugin overrides them.
 *
 * Registered with NO key, which makes it the fallback the walk ends at.
 * `skipNullKeyWarning` is required — a null key is the designed default, not a missing plugin.
 */
@RegisterClassEx(BasePriceResolver, { skipNullKeyWarning: true })
export class DefaultPriceResolver extends BasePriceResolver {
    public async Resolve(
        ctx: PriceResolutionContext,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<ResolvedPrice | null> {
        const priceListIDs = ctx.PriceListID !== undefined
            ? (ctx.PriceListID ? [ctx.PriceListID] : [])
            : await ResolvePriceListsForCustomer(ctx, provider, user);

        const chain = await categoryChain(ctx.ProductCategoryID, provider, user);
        const loaded = await this.loadRules(ctx, priceListIDs, chain, provider, user);
        const candidates = collapseInheritedPrices(loaded, ctx.ProductID, chain);
        const rows = this.filterApplicable(candidates, ctx);
        if (!rows.length) {
            this.refuseUndecidedBand(candidates, ctx);
            this.refuseMissingOption(candidates, ctx);
            return null;
        }

        const tiers = await this.loadTiers(rows.map((r) => r.ID), provider, user);
        const rules: PriceRule[] = rows.map((r) => ({
            ID: r.ID,
            PricingModel: r.PricingModel as PricingModel,
            Amount: Number(r.Amount),
            PackageQuantity: r.PackageQuantity == null ? null : Number(r.PackageQuantity),
            MinQuantity: r.MinQuantity == null ? null : Number(r.MinQuantity),
            MaxQuantity: r.MaxQuantity == null ? null : Number(r.MaxQuantity),
            EffectiveFrom: new Date(r.EffectiveFrom),
            EffectiveTo: r.EffectiveTo == null ? null : new Date(r.EffectiveTo),
            RecurrenceMonths: r.RecurrenceMonths,
            RecurrenceDaysOfWeek: r.RecurrenceDaysOfWeek,
            RecurrenceDayOfMonthMin: r.RecurrenceDayOfMonthMin,
            RecurrenceDayOfMonthMax: r.RecurrenceDayOfMonthMax,
            TimeOfDayStart: r.TimeOfDayStart,
            TimeOfDayEnd: r.TimeOfDayEnd,
            Priority: r.Priority,
            Status: r.Status,
            Tiers: tiers.get(uuidKey(r.ID)) ?? [],
        }));

        const pick = PickPriceRule(rules, { Quantity: ctx.Quantity, AsOf: ctx.AsOf });

        if (pick.AmbiguousWith) {
            // REFUSE rather than choose. Two equally-applicable rules would otherwise resolve by
            // whatever order the database returned — arbitrary, and invisible because a wrong price
            // still looks like a price.
            const names = pick.AmbiguousWith.map((i) => `${priceLabel(rows[i])} (${rows[i].ID})`);
            throw new PriceResolutionError(
                ctx.ProductID,
                `Pricing is ambiguous: ${pick.AmbiguousWith.length} rules apply to quantity ${ctx.Quantity} ` +
                    `on ${ctx.AsOf.toISOString().slice(0, 10)} and share priority ${rules[pick.Index].Priority} — ` +
                    `${names.join(', ')}. Give one of them a higher priority; resolving this automatically ` +
                    `would pick whichever the database happened to return first.`,
            );
        }

        if (pick.Index === -1) {
            // Nothing applied, but rules EXIST — say why the nearest one did not, in words that
            // carry the fix: "Base: not in force until 2026-09-05 — change that date or date the
            // order later" beats both "no price found" and the bare reason code it replaced.
            const reasons = rules.map((r) => IsRuleApplicable(r, { Quantity: ctx.Quantity, AsOf: ctx.AsOf }));
            const why = rules
                .map((r, i) => {
                    const reason = reasons[i];
                    return `'${priceLabel(rows[i])}' did not apply: ${reason ? DescribeInapplicableReason(r, reason) : 'unknown'}`;
                })
                .slice(0, 4);
            throw new NoApplicablePriceRuleError(
                ctx.ProductID,
                `No price rule applies to quantity ${ctx.Quantity} on ${ctx.AsOf.toISOString().slice(0, 10)}. ` +
                    `${rules.length} rule(s) were considered. ${why.join('; ')}.`,
                reasons,
            );
        }

        const winner = rules[pick.Index];
        const row = rows[pick.Index];
        const extended = ComputeAmount(winner, ctx.Quantity);
        const unit = ctx.Quantity > 0 ? Money(extended / ctx.Quantity) : Money(extended);

        const revenue = revenueOf(ctx);
        const label =
            revenue && IsRevenueBandApplicability(row.Applicability)
                ? `${priceLabel(row)} · revenue ${FormatRevenue(revenue.AnnualRevenue)} (${revenue.Source})`
                : priceLabel(row);

        return {
            UnitPrice: unit,
            ExtendedAmount: extended,
            ProductPriceID: row.ID,
            PriceListID: row.PriceListID,
            ResolvedBy: 'default',
            PriceName: row.Name,
            InheritedFrom: row.ProductID ? 'product' : 'category',
            InheritedFromCategoryID: row.ProductID ? null : row.ProductCategoryID,
            Components: [
                {
                    ComponentType: 'Base',
                    Label: label,
                    Amount: extended,
                    RunningTotal: extended,
                    SourceEntityName: PRODUCT_PRICE_ENTITY,
                    SourceRecordID: row.ID,
                },
            ],
        };
    }

    /**
     * Active rules for this product AND its category ancestors, on the resolved list plus base.
     *
     * A list need not price every SKU: wholesale may set ten products and leave the rest at base.
     * Category rows fill in named prices (Member / Non-member) the product has not overridden.
     */
    private async loadRules(
        ctx: PriceResolutionContext,
        priceListIDs: string[],
        categoryChainNearestFirst: string[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<ProductPriceRow[]> {
        if (!(await OrdersEngineReady(provider, user))) {
            const rv = new RunView(provider as unknown as IRunViewProvider);
            const listClause = priceListIDs.length
                ? `(PriceListID IN (${RequireUUIDs(priceListIDs, 'PriceListID').map((id) => `'${id}'`).join(',')}) OR PriceListID IS NULL)`
                : `PriceListID IS NULL`;
            const feeClause = `FeeType = '${EscapeSQLString(ctx.FeeType ?? 'Standard')}'`;
            const catClause = categoryChainNearestFirst.length
                ? ` OR ProductCategoryID IN (${RequireUUIDs(categoryChainNearestFirst, 'ProductCategoryID').map((id) => `'${id}'`).join(',')})`
                : '';
            const scopeClause = `(ProductID = '${RequireUUID(ctx.ProductID, 'ProductID')}'${catClause})`;
            const res = await rv.RunView<ProductPriceRow>(
                {
                    EntityName: PRODUCT_PRICE_ENTITY,
                    ExtraFilter: `${scopeClause} AND Status = 'Active' AND ${listClause} AND ${feeClause}`,
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!res?.Success) {
                throw new PriceResolutionError(ctx.ProductID, `Could not read price rules: ${res?.ErrorMessage ?? 'unknown error'}`);
            }
            const queried = res.Results ?? [];
            if (priceListIDs.length) {
                for (const r of queried) {
                    if (r.PriceListID) r.Priority = r.Priority + 1;
                }
            }
            return queried;
        }
        const lists = new Set(priceListIDs.map(uuidKey));
        const fee = (ctx.FeeType ?? 'Standard').trim().toLowerCase();
        const rows: ProductPriceRow[] = [];
        for (const p of OrdersEngine.Instance.ProductPricesFor(ctx.ProductID, categoryChainNearestFirst)) {
            if (p.Status && p.Status !== 'Active') continue;
            if ((p.FeeType ?? 'Standard').trim().toLowerCase() !== fee) continue;
            const listID = p.PriceListID ? uuidKey(p.PriceListID) : '';
            if (lists.size) {
                if (listID && !lists.has(listID)) continue;
            } else if (listID) {
                continue;
            }
            rows.push(productPriceRowFrom(p as never));
        }

        // A LIST rule beats a BASE rule of equal priority — otherwise assigning a customer to a list
        // would leave them on base pricing half the time, decided by row order. Nudging the list
        // rule's effective priority keeps that intent in the data rather than in a sort comparator.
        // Copy already happened in productPriceRowFrom — do not mutate the engine's live entities.
        if (priceListIDs.length) {
            for (const r of rows) {
                if (r.PriceListID) r.Priority = r.Priority + 1;
            }
        }
        return rows;
    }

    /**
     * Nothing applied: when that is because the product is priced by revenue band, say which part
     * is missing. Revenue unknown → the rep picks a band. Revenue known but outside every band →
     * the catalog has a gap, named with the figure so it can be fixed.
     */
    private refuseUndecidedBand(candidates: ProductPriceRow[], ctx: PriceResolutionContext): void {
        const bands = candidates.filter((r) => IsRevenueBandApplicability(r.Applicability));
        if (!bands.length) return;
        const revenue = revenueOf(ctx);
        if (!revenue) throw new RevenueBandRequiredError(ctx.ProductID, bands.map(priceLabel));
        throw new PriceResolutionError(
            ctx.ProductID,
            `The bill-to organization's revenue, ${FormatRevenue(revenue.AnnualRevenue)} (${revenue.Source}), ` +
                `falls in none of this product's revenue bands: ${bands.map(priceLabel).join(', ')}. ` +
                `Add a band covering it, or pick a price on the line.`,
        );
    }

    /**
     * Nothing applied: when a rule tests an option the line has no pick for, name the option rather
     * than reporting "no price". A line with every tested option picked falls through to the usual
     * no-price refusal, which names the rules considered.
     */
    private refuseMissingOption(candidates: ProductPriceRow[], ctx: PriceResolutionContext): void {
        const tested = new Map<string, string>();
        for (const row of candidates) {
            for (const code of OptionCodesInApplicability(row.Applicability)) tested.set(code.toLowerCase(), code);
        }
        if (!tested.size) return;
        const picked = new Set(Object.keys(ctx.ApplicabilityContext?.[OPTION_SOURCE] ?? {}).map((k) => k.toLowerCase()));
        const missing = [...tested.entries()].filter(([key]) => !picked.has(key)).map(([, code]) => code);
        if (missing.length) throw new OptionRequiredError(ctx.ProductID, missing.map(OptionNameForCode));
    }

    private filterApplicable(rows: ProductPriceRow[], ctx: PriceResolutionContext): ProductPriceRow[] {
        const bag = ctx.ApplicabilityContext ?? {};
        const kept: ProductPriceRow[] = [];
        for (const row of rows) {
            try {
                if (priceApplies(row.Applicability, bag)) kept.push(row);
            } catch (err) {
                throw new PriceResolutionError(
                    ctx.ProductID,
                    `Price '${priceLabel(row)}' has invalid Applicability JSON: ${err instanceof Error ? err.message : String(err)}`,
                );
            }
        }
        return kept;
    }

    public async loadTiers(
        priceIDs: string[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<Map<string, PriceTierRule[]>> {
        const out = new Map<string, PriceTierRule[]>();
        if (!priceIDs.length) return out;
        if (await OrdersEngineReady(provider, user)) {
            for (const priceId of priceIDs) {
                const key = uuidKey(priceId);
                if (!key || out.has(key)) continue;
                const tiers = OrdersEngine.Instance.PriceTiersForPrice(priceId);
                if (tiers.length) {
                    out.set(
                        key,
                        tiers.map((t) => ({
                            MinQuantity: Number(t.MinQuantity),
                            MaxQuantity: t.MaxQuantity == null ? null : Number(t.MaxQuantity),
                            Amount: Number(t.Amount),
                            SortOrder: t.SortOrder,
                        })),
                    );
                }
            }
            return out;
        }
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const quoted = priceIDs.map((id) => `'${id}'`).join(',');
        const res = await rv.RunView<TierRow>(
            {
                EntityName: PRICE_TIER_ENTITY,
                ExtraFilter: `ProductPriceID IN (${quoted})`,
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        );
        for (const t of res?.Results ?? []) {
            const key = uuidKey(t.ProductPriceID);
            const list = out.get(key) ?? [];
            list.push({
                MinQuantity: Number(t.MinQuantity),
                MaxQuantity: t.MaxQuantity == null ? null : Number(t.MaxQuantity),
                Amount: Number(t.Amount),
                SortOrder: t.SortOrder,
            });
            out.set(key, list);
        }
        return out;
    }

    /**
     * Active, inherited, When-matching rows — the OverrideList set, before a winner is picked.
     *
     * When the buyer's revenue is unknown, every revenue-band row is included too: none of them can
     * be ruled out, and choosing among them is the rep's job (`RevenueBandRequiredError`).
     */
    public async CollectApplicable(
        ctx: PriceResolutionContext,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<ProductPriceRow[]> {
        const priceListIDs = ctx.PriceListID !== undefined
            ? (ctx.PriceListID ? [ctx.PriceListID] : [])
            : await ResolvePriceListsForCustomer(ctx, provider, user);
        const chain = await categoryChain(ctx.ProductCategoryID, provider, user);
        const loaded = await this.loadRules(ctx, priceListIDs, chain, provider, user);
        const candidates = collapseInheritedPrices(loaded, ctx.ProductID, chain);
        const applicable = this.filterApplicable(candidates, ctx);
        if (revenueOf(ctx)) return applicable;
        const kept = new Set(applicable.map((r) => uuidKey(r.ID)));
        const undecided = candidates.filter(
            (r) => !kept.has(uuidKey(r.ID)) && IsRevenueBandApplicability(r.Applicability),
        );
        return [...applicable, ...undecided];
    }
}

/**
 * Every in-force price list assigned to this customer, highest priority first.
 *
 * Picking a SINGLE list (and ignoring the others) made member-list prices lose to catalog
 * `BCP-STD` when both assignments were Priority 0 — RunView order decided who paid list vs base
 * (IT PC3/PC14/VL11). Load every assigned list; list rules still beat base of equal priority.
 *
 * Person assignments sort ahead of org-only at the same Priority. Expired lists are dropped.
 * Empty means unassigned: the product's base price is correct.
 */
export async function ResolvePriceListsForCustomer(
    ctx: PriceResolutionContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string[]> {
    if (!ctx.OrganizationID && !ctx.PersonID) return [];

    const clauses: string[] = [];
    if (ctx.OrganizationID) clauses.push(`OrganizationID = '${ctx.OrganizationID}'`);
    if (ctx.PersonID) clauses.push(`PersonID = '${ctx.PersonID}'`);

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const res = await rv.RunView<{
        PriceListID: string;
        PersonID: string | null;
        Priority: number;
        StartedAt: Date | null;
        EndedAt: Date | null;
    }>(
        {
            EntityName: PRICE_LIST_ASSIGNMENT_ENTITY,
            ExtraFilter: `Status = 'Active' AND (${clauses.join(' OR ')})`,
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!res?.Success) return [];

    const now = ctx.AsOf.getTime();
    const live = (res.Results ?? []).filter((a) => {
        const from = a.StartedAt ? new Date(a.StartedAt).getTime() : null;
        const to = a.EndedAt ? new Date(a.EndedAt).getTime() : null;
        if (from !== null && now < from) return false;
        if (to !== null && now > to) return false;
        return true;
    });
    if (!live.length) return [];

    live.sort((a, b) => {
        if (b.Priority !== a.Priority) return b.Priority - a.Priority;
        // Equal priority: the assignment naming a PERSON is the more specific statement.
        return (b.PersonID ? 1 : 0) - (a.PersonID ? 1 : 0);
    });

    let usable: Map<string, { ID: string; EffectiveFrom: Date | null; EffectiveTo: Date | null; Status: string }>;
    if (await OrdersEngineReady(provider, user)) {
        usable = new Map();
        for (const a of live) {
            const list = OrdersEngine.Instance.PriceListByID(a.PriceListID);
            if (list) {
                usable.set(uuidKey(list.ID), {
                    ID: list.ID,
                    EffectiveFrom: list.EffectiveFrom,
                    EffectiveTo: list.EffectiveTo,
                    Status: list.Status,
                });
            }
        }
    } else {
        const listRes = await rv.RunView<{ ID: string; EffectiveFrom: Date | null; EffectiveTo: Date | null; Status: string }>(
            {
                EntityName: PRICE_LIST_ENTITY,
                ExtraFilter: `ID IN (${live.map((a) => `'${a.PriceListID}'`).join(',')})`,
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        );
        usable = new Map((listRes?.Results ?? []).map((l) => [uuidKey(l.ID), l]));
    }
    const ids: string[] = [];
    const seen = new Set<string>();
    for (const a of live) {
        const key = uuidKey(a.PriceListID);
        if (seen.has(key)) continue;
        const list = usable.get(key);
        if (!list || list.Status !== 'Active') continue;
        const from = list.EffectiveFrom ? new Date(list.EffectiveFrom).getTime() : null;
        const to = list.EffectiveTo ? new Date(list.EffectiveTo).getTime() : null;
        if (from !== null && now < from) continue;
        if (to !== null && now > to) continue;
        seen.add(key);
        ids.push(a.PriceListID);
    }
    return ids;
}

/** Highest-priority in-force list, or null when the customer is unassigned. */
export async function ResolvePriceListForCustomer(
    ctx: PriceResolutionContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    const ids = await ResolvePriceListsForCustomer(ctx, provider, user);
    return ids[0] ?? null;
}

/**
 * Run the resolver walk: the metadata-named driver (`PricingDriverClass`), then the ID keys
 * product → category → ancestors → company, then the default.
 *
 * The first resolver returning a price ends it; a plugin returning null declines and the walk
 * continues. Nothing resolving is the caller's decision to refuse or to accept a directly-entered
 * price — this function reports, it does not decide.
 *
 * @throws PriceResolutionError when `PricingDriverClass` names a key with no registered resolver,
 *   or when the driver lookup itself could not be read.
 */
export async function ResolvePrice(
    ctx: PriceResolutionContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ResolvedPrice | null> {
    const keys: string[] = [];
    const named = await namedDriverKey(ctx, provider, user);
    if (named) keys.push(named);
    keys.push(`Product:${ctx.ProductID}`);
    for (const cat of await categoryChain(ctx.ProductCategoryID, provider, user)) {
        keys.push(`Category:${cat}`);
    }
    keys.push(`Company:${ctx.CompanyID}`);

    const tried = new Set<string>();
    for (const key of keys) {
        // A named driver may BE an ID key (`Company:<id>` is the documented convention) — ask once.
        if (tried.has(key.toLowerCase())) continue;
        tried.add(key.toLowerCase());
        // Probe first. CreateInstance falls back to the no-key default and warns when the
        // Product/Category/Company key has no plugin — which is the common case.
        if (!isRegistered(key)) continue;
        const plugin = MJGlobal.Instance.ClassFactory.CreateInstance<BasePriceResolver>(BasePriceResolver, key);
        if (!plugin) continue;
        const hit = await plugin.Resolve(ctx, provider, user);
        if (hit) return { ...hit, ResolvedBy: key };
    }

    const fallback = defaultResolver();
    if (!fallback) return null;
    return fallback.Resolve(ctx, provider, user);
}

/**
 * The no-key registration — `DefaultPriceResolver` unless a host overrides it.
 *
 * Not `CreateInstance(BasePriceResolver)`: with no key, ClassFactory matches EVERY registration and
 * returns the highest priority, which on equal priorities is the last registered. Any keyed plugin
 * loaded after this module would then become the "default" for products it was never named for.
 */
function defaultResolver(): BasePriceResolver | null {
    const unkeyed = (MJGlobal.Instance.ClassFactory.GetAllRegistrations(BasePriceResolver) ?? []).filter(
        (r) => !r.Key?.trim(),
    );
    if (!unkeyed.length) return null;
    const top = Math.max(...unkeyed.map((r) => r.Priority));
    const reg = unkeyed.filter((r) => r.Priority === top).pop();
    return reg ? (new reg.SubClass() as BasePriceResolver) : null;
}

/**
 * The resolver key `PricingDriverClass` names for this line, or null when no level names one.
 *
 * Uses `ResolvePricingDriver`, the walk the browser runs before pricing locally, so the server
 * invokes exactly the plugin whose presence made the browser escalate. A name with no registration
 * is refused rather than skipped: it is misconfiguration, and the default resolver's answer would
 * be a confident wrong price (the GL walk's tripwire, D5). A failed lookup is refused for the same
 * reason — it cannot be told apart from "no driver".
 */
async function namedDriverKey(
    ctx: PriceResolutionContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string | null> {
    const verdict = await ResolvePricingDriver(
        ctx.ProductID,
        ctx.CompanyID,
        provider as unknown as IRunViewProvider,
        user,
    );
    if (verdict.Unresolved) {
        throw new PriceResolutionError(ctx.ProductID, `Could not determine the pricing driver: ${verdict.Unresolved}`);
    }
    const key = verdict.DriverClass?.trim();
    if (!key) return null;
    if (!isRegistered(key)) {
        throw new PriceResolutionError(
            ctx.ProductID,
            `PricingDriverClass '${key}' (set on the ${verdict.Level}) names no registered BasePriceResolver. ` +
                `Register a resolver under that key on the server, or clear the column.`,
        );
    }
    return key;
}

/** Whether a ClassFactory registration exists for this exact key. */
function isRegistered(key: string): boolean {
    const reg = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BasePriceResolver) ?? [];
    return reg.some((r) => (r.Key ?? '').toLowerCase() === key.toLowerCase());
}

/** The category and its ancestors, nearest first — the same chain GLAccountResolver walks. */
async function categoryChain(
    startCategoryID: string | null,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<string[]> {
    if (await OrdersEngineReady(provider, user)) {
        return OrdersEngine.Instance.CategoryChain(startCategoryID);
    }
    if (!startCategoryID) return [];
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const res = await rv.RunView<{ ID: string; ParentProductCategoryID: string | null }>(
        {
            EntityName: PRODUCT_CATEGORY_ENTITY,
            Fields: ['ID', 'ParentProductCategoryID'],
            ResultType: 'simple',
        },
        user,
    );
    const parent = new Map((res?.Results ?? []).map((c) => [uuidKey(c.ID), c.ParentProductCategoryID]));
    const chain: string[] = [];
    const seen = new Set<string>();
    let current: string | null = startCategoryID;
    while (current && !seen.has(uuidKey(current))) {
        seen.add(uuidKey(current));
        chain.push(current);
        current = parent.get(uuidKey(current)) ?? null;
    }
    return chain;
}

function productPriceRowFrom(p: {
    ID: string;
    ProductID?: string | null;
    ProductCategoryID?: string | null;
    Name?: string | null;
    PriceListID?: string | null;
    PricingModel: string;
    FeeType: string;
    Amount: number;
    PackageQuantity?: number | null;
    MinQuantity?: number | null;
    MaxQuantity?: number | null;
    EffectiveFrom: Date;
    EffectiveTo?: Date | null;
    RecurrenceMonths?: string | null;
    RecurrenceDaysOfWeek?: string | null;
    RecurrenceDayOfMonthMin?: number | null;
    RecurrenceDayOfMonthMax?: number | null;
    TimeOfDayStart?: string | null;
    TimeOfDayEnd?: string | null;
    Priority: number;
    Status: string;
    Description?: string | null;
    Applicability?: string | null;
    Get?: (name: string) => unknown;
}): ProductPriceRow {
    const get = (name: string, fallback: unknown) =>
        p.Get ? (p.Get(name) ?? fallback) : ((p as Record<string, unknown>)[name] ?? fallback);
    return {
        ID: p.ID,
        ProductID: (get('ProductID', p.ProductID) as string | null) ?? null,
        ProductCategoryID: (get('ProductCategoryID', p.ProductCategoryID) as string | null) ?? null,
        Name: (get('Name', p.Name) as string | null) ?? null,
        PriceListID: (get('PriceListID', p.PriceListID) as string | null) ?? null,
        PricingModel: String(get('PricingModel', p.PricingModel) ?? 'PerUnit'),
        FeeType: String(get('FeeType', p.FeeType) ?? 'Standard'),
        Amount: Number(get('Amount', p.Amount) ?? 0),
        PackageQuantity: (get('PackageQuantity', p.PackageQuantity) as number | null) ?? null,
        MinQuantity: (get('MinQuantity', p.MinQuantity) as number | null) ?? null,
        MaxQuantity: (get('MaxQuantity', p.MaxQuantity) as number | null) ?? null,
        EffectiveFrom: new Date(get('EffectiveFrom', p.EffectiveFrom) as Date),
        EffectiveTo: get('EffectiveTo', p.EffectiveTo) ? new Date(get('EffectiveTo', p.EffectiveTo) as Date) : null,
        RecurrenceMonths: (get('RecurrenceMonths', p.RecurrenceMonths) as string | null) ?? null,
        RecurrenceDaysOfWeek: (get('RecurrenceDaysOfWeek', p.RecurrenceDaysOfWeek) as string | null) ?? null,
        RecurrenceDayOfMonthMin: (get('RecurrenceDayOfMonthMin', p.RecurrenceDayOfMonthMin) as number | null) ?? null,
        RecurrenceDayOfMonthMax: (get('RecurrenceDayOfMonthMax', p.RecurrenceDayOfMonthMax) as number | null) ?? null,
        TimeOfDayStart: (get('TimeOfDayStart', p.TimeOfDayStart) as string | null) ?? null,
        TimeOfDayEnd: (get('TimeOfDayEnd', p.TimeOfDayEnd) as string | null) ?? null,
        Priority: Number(get('Priority', p.Priority) ?? 0),
        Status: String(get('Status', p.Status) ?? 'Active'),
        Description: (get('Description', p.Description) as string | null) ?? null,
        Applicability: (get('Applicability', p.Applicability) as string | null) ?? null,
    };
}

/**
 * Whether the product (or a category it inherits from) is priced by revenue band. Reads the loaded
 * `OrdersEngine`, so a screen can ask cheaply before loading a line's applicable prices; false when
 * the engine is not loaded.
 */
export function ProductHasRevenueBands(productID: string | null | undefined): boolean {
    if (!productID || !OrdersEngine.Instance.Loaded) return false;
    const product = OrdersEngine.Instance.ProductByID(productID);
    const chain = OrdersEngine.Instance.CategoryChain(product?.ProductCategoryID ?? null);
    return OrdersEngine.Instance.ProductPricesFor(productID, chain).some(
        (p) => (p.Status ?? 'Active') === 'Active' && IsRevenueBandApplicability(p.Applicability),
    );
}

/** Named prices that apply to this context, before PickPriceRule chooses a winner. OverrideList uses this set. */
export interface ApplicablePrice {
    ID: string;
    Name: string;
    UnitPrice: number;
    ExtendedAmount: number;
    PriceListID: string | null;
    InheritedFrom: 'product' | 'category';
    InheritedFromCategoryID: string | null;
    /** The price is a revenue band (its Applicability tests the buyer's revenue). */
    IsRevenueBand?: boolean;
    /**
     * A revenue band offered because the buyer's revenue is unknown, so the rules could not choose
     * it. Picking one is the rep's call and needs no override grant.
     */
    BandUndecided?: boolean;
    /** A band's lower revenue edge in USD (inclusive); null for an open bottom edge or a price that is not a band. */
    RevenueBandMin?: number | null;
}

export async function ListApplicablePrices(
    ctx: PriceResolutionContext,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ApplicablePrice[]> {
    const resolver = new DefaultPriceResolver();
    const rows = await resolver.CollectApplicable(ctx, provider, user);
    const tiers = await resolver.loadTiers(rows.map((r) => r.ID), provider, user);
    const revenueUnknown = revenueOf(ctx) == null;
    const prices = rows.map((r) => {
        const isBand = IsRevenueBandApplicability(r.Applicability);
        const rule: PriceRule = {
            ID: r.ID,
            PricingModel: r.PricingModel as PricingModel,
            Amount: Number(r.Amount),
            PackageQuantity: r.PackageQuantity == null ? null : Number(r.PackageQuantity),
            MinQuantity: r.MinQuantity == null ? null : Number(r.MinQuantity),
            MaxQuantity: r.MaxQuantity == null ? null : Number(r.MaxQuantity),
            EffectiveFrom: new Date(r.EffectiveFrom),
            EffectiveTo: r.EffectiveTo == null ? null : new Date(r.EffectiveTo),
            RecurrenceMonths: r.RecurrenceMonths,
            RecurrenceDaysOfWeek: r.RecurrenceDaysOfWeek,
            RecurrenceDayOfMonthMin: r.RecurrenceDayOfMonthMin,
            RecurrenceDayOfMonthMax: r.RecurrenceDayOfMonthMax,
            TimeOfDayStart: r.TimeOfDayStart,
            TimeOfDayEnd: r.TimeOfDayEnd,
            Priority: r.Priority,
            Status: r.Status,
            Tiers: tiers.get(uuidKey(r.ID)) ?? [],
        };
        const extended = ComputeAmount(rule, ctx.Quantity);
        const unit = ctx.Quantity > 0 ? Money(extended / ctx.Quantity) : Money(extended);
        return {
            ID: r.ID,
            Name: priceLabel(r),
            UnitPrice: unit,
            ExtendedAmount: extended,
            PriceListID: r.PriceListID,
            InheritedFrom: r.ProductID ? 'product' as const : 'category' as const,
            InheritedFromCategoryID: r.ProductID ? null : r.ProductCategoryID,
            IsRevenueBand: isBand,
            BandUndecided: isBand && revenueUnknown,
            RevenueBandMin: isBand ? (ParseRevenueBand(r.Applicability)?.Min ?? null) : null,
        };
    });
    return SortApplicablePrices(prices);
}

/**
 * Other named prices first, in the order the catalog gave them, then the revenue bands from the
 * lowest lower edge up (golive #470), so a band picker reads as a ladder rather than in row order.
 * An open bottom edge sorts first.
 */
export function SortApplicablePrices<T extends Pick<ApplicablePrice, 'IsRevenueBand' | 'RevenueBandMin'>>(prices: readonly T[]): T[] {
    const others = prices.filter((p) => !p.IsRevenueBand);
    const bands = prices
        .map((p, i) => ({ p, i }))
        .filter(({ p }) => p.IsRevenueBand)
        .sort((a, b) => (a.p.RevenueBandMin ?? -Infinity) - (b.p.RevenueBandMin ?? -Infinity) || a.i - b.i)
        .map(({ p }) => p);
    return [...others, ...bands];
}

/** Tree-shaking anchor so the default resolver's registration survives bundling. */
export function LoadDefaultPriceResolver(): void {
    // intentionally empty
}

export { PRODUCT_ENTITY, PRODUCT_PRICE_ENTITY };

/** An option's name for a refusal message, from the engine's catalog when loaded; the code otherwise. */
function OptionNameForCode(code: string): string {
    const key = code.trim().toLowerCase();
    const option = OrdersEngine.Instance.ProductOptions?.find((o) => (o.Code ?? '').trim().toLowerCase() === key);
    return option?.Name ?? code;
}
