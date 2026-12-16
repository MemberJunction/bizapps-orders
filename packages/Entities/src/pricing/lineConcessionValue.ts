/**
 * What a line gives away, valued once for every caller — pure, with no database.
 *
 * The confirm gate (`ConcessionGate`), the recording of a concession (`OrderConcessionEntityServer`),
 * the check that withdraws a concession an edit to its line has put out of date (`LineConcessionWithdrawal`) and the
 * order form's preview (`PreviewLineConcession`) all value a line here, so what the form shows a rep is
 * what the server records (golive #511).
 *
 * @module @mj-biz-apps/orders-entities
 */
import { ConcessionValue, type ConcessionValuation } from './ConcessionBehavior.js';
import type { LinePriceStanding } from './linePriceContext.js';
import { LineGross, Money, NetAfterDiscount } from './PricingBehavior.js';

/** Pennies of tolerance when comparing an approved value with the value now on the line. */
export const CONCESSION_MONEY_TOLERANCE = 0.005;

/** A line's money as its concession is valued from it. */
export interface LineConcessionValueFacts {
    Quantity: number | null;
    UnitPrice: number | null;
    /** A fraction (0.1 is 10%), as `OrderLine.DiscountPct` stores it. */
    DiscountPct?: number | null;
    /** Set on a line that renews a subscription, whose `DiscountPct` is the renewed line's. */
    RenewsSubscriptionID?: string | null;
    /** False for an unsaved line whose price the engine has yet to fill; it is charged the engine price. */
    PriceStated?: boolean;
    /** Manual discounts on the line held for approval: above the rep's authority, with no approver (golive #328). */
    HeldDiscount?: number | null;
}

/** What a line's price and discount give away, when they give anything away. */
export interface LinePriceConcession {
    Form: 'Price' | 'Scope';
    /** Null when nothing resolves an engine price; only the `DiscountPct` is then counted (#905). */
    EngineUnitPrice: number | null;
    Valuation: ConcessionValuation;
    /** The part given away by a stated price below the engine's. */
    PriceValue: number;
    /** The part given away by `DiscountPct`. */
    DiscountValue: number;
    /** The `DiscountPct` counted, as a fraction; 0 when none is. */
    DiscountPct: number;
    /** The part given away by manual discounts held for approval. */
    HeldDiscount: number;
}

/** A line's price as concessions are measured against it. */
export interface LinePricing {
    /** Null when nothing resolves an engine price for the line. */
    engine: number | null;
    quantity: number;
    /** The unit price the line is charged before its discount. */
    charged: number;
    /** True when the charged price is below the engine's and the engine's is the one the line should carry. */
    priceConcession: boolean;
    /**
     * What the line would have cost before anything was given away: the engine price when the
     * stated price is the concession, the stated price otherwise. Both before any discount.
     */
    base: number;
    /** The engine's own price or a named list pick: a configured price, neither a concession nor a premium. */
    configuredPrice: boolean;
}

/** A line's concession, if it carries one, and what it charges above its engine price. */
export interface LinePriceFigures {
    Concession: LinePriceConcession | null;
    /**
     * What the line charges above its engine price once its own `DiscountPct` and held manual discounts
     * are taken off; 0 when it charges no more, or when its engine price is missing or 0.
     */
    Premium: number;
}

/** A line's price against where it stands (`ResolveLinePriceStanding`). */
export function PriceLineForConcession(line: LineConcessionValueFacts, standing: LinePriceStanding | null): LinePricing {
    const engine = standing?.EngineUnitPrice ?? null;
    const quantity = Math.abs(Number(line.Quantity ?? 0));
    const charged = line.PriceStated === false && engine != null ? engine : Number(line.UnitPrice ?? 0);
    const priceConcession = engine != null && !standing!.IsEnginePrice && !standing!.IsNamedListPick && charged < engine;
    const base = (priceConcession ? engine! : Math.max(0, charged)) * quantity;
    return { engine, quantity, charged, priceConcession, base, configuredPrice: !!standing?.IsEnginePrice || !!standing?.IsNamedListPick };
}

/**
 * The concession a line carries: a stated price below the engine's, plus what its `DiscountPct` and its
 * held manual discounts take off the price it is charged. See `LinePriceConcessionFor` for the rules.
 */
export function ValueLinePrice(line: LineConcessionValueFacts, standing: LinePriceStanding | null): LinePriceFigures {
    const held = Money(Math.max(0, Number(line.HeldDiscount ?? 0)));
    const { engine, quantity, charged, priceConcession, base, configuredPrice } = PriceLineForConcession(line, standing);
    const priceValue = priceConcession
        ? ConcessionValue({ Form: 'Price', ReferenceUnitPrice: engine!, ChargedUnitPrice: charged, Quantity: quantity }).Value
        : 0;

    // With no engine price the discount is counted against the stated price (#905); a line with no
    // stated price either has nothing a discount can be valued against.
    const discountPct =
        line.RenewsSubscriptionID || (engine == null && line.PriceStated === false)
            ? 0
            : Math.min(1, Math.max(0, Number(line.DiscountPct ?? 0)));
    const discountValue = Money(Math.max(0, charged) * quantity * discountPct);

    // What the line charges above its engine price, after its own discounts. A named list pick is a
    // configured price, not a premium; a line the engine has yet to price charges the engine price. A
    // product sold at a negotiated price sits in the catalog at 0 on purpose: its price is the sale, not
    // a premium above anything, so only a line with a positive engine price can make up for another.
    const premium =
        engine != null && engine > 0 && !configuredPrice && line.PriceStated !== false
            ? Money(Math.max(0, charged * quantity * (1 - discountPct) - held - engine * quantity))
            : 0;

    const value = Money(priceValue + discountValue + held);
    if (!(value > 0)) return { Concession: null, Premium: premium };
    const chargedNothing = (priceConcession && charged <= 0) || (base > 0 && value + CONCESSION_MONEY_TOLERANCE >= base);
    return {
        Concession: {
            Form: chargedNothing ? 'Scope' : 'Price',
            EngineUnitPrice: engine,
            Valuation: { Value: value, Percent: base > 0 ? value / base : null },
            PriceValue: priceValue,
            DiscountValue: discountValue,
            DiscountPct: discountPct,
            HeldDiscount: held,
        },
        Premium: premium,
    };
}

/**
 * What an approval of the sale itself is worth: the line's net amount, for tier routing (#714). Used on a
 * line whose product always needs approval and that gives nothing away against an engine price.
 */
export function SaleApprovalValuation(line: {
    Quantity: number | null;
    UnitPrice: number | null;
    ExtendedAmount?: number | null;
    DiscountPct?: number | null;
    DiscountAmount?: number | null;
}): ConcessionValuation {
    const gross = LineGross(Number(line.Quantity ?? 0), Number(line.UnitPrice ?? 0), line.ExtendedAmount);
    const net = NetAfterDiscount(gross, Number(line.DiscountPct ?? 0), Number(line.DiscountAmount ?? 0));
    return { Value: Money(Math.max(0, net)), Percent: null };
}
