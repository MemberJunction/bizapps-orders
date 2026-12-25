/**
 * Exact `Decimal.js` subscription & membership mid-term proration engine.
 *
 * Handles:
 * - Mid-term upgrades (unused old credit vs. prorated new charge -> net amount due > 0)
 * - Mid-term downgrades (unused old credit > prorated new charge -> credit memo amount > 0)
 * - Mid-term cancellations (with optional minimum-retained days/amount and cancellation fee)
 * - Mid-term seat / quantity adjustments
 * - Multi-line bundle allocation via `allocateExactMoney` guaranteeing
 *   `SUM(allocatedLines) === netAmountDue` down to exact `$0.01`
 *
 * Supports `'daily-actual'` (exact UTC calendar days including Feb 29 leap years),
 * `'daily-365'` (denominator `min(365 * termMonths / 12, totalDays)` with `1 - elapsedDays / denominator`,
 * which intentionally clamps to `0` on the final day(s) when `denominator < totalDays` — e.g.,
 * leap-year annual Dec 31 or Jul–Aug Aug 31 — so callers needing strictly positive refunds on
 * every covered day should use `'daily-actual'`),
 * and `'monthly-equal'` proration conventions.
 *
 * Browser- and server-safe: zero database, provider, or Node-only imports.
 *
 * @module @mj-biz-apps/orders-entities
 */
import Decimal from 'decimal.js';
import {
    MoneyDecimal,
    addUtcDays,
    addUtcMonths,
    allocateExactMoneyDecimal,
    countUtcDaysHalfOpen,
    countUtcDaysInclusive,
    countUtcMonthSpan,
    formatUtcDate,
    roundMoney,
    subtractExact,
    sumExact,
    toDecimal,
    toMoneyNumber,
    type CalendarDateInput,
    type DecimalInput,
    type MoneyRoundingMode,
} from './decimal-money.js';

/** Day-count / period convention for mid-term proration. */
export type ProrationConvention = 'daily-actual' | 'daily-365' | 'monthly-equal';

/** Type of mid-term subscription or membership change. */
export type ProrationChangeType = 'upgrade' | 'downgrade' | 'cancellation' | 'seat-change';

/** How `termEnd` relates to coverage. Default `'inclusive'` (e.g., Jan 1 .. Dec 31 = 365/366 days). */
export type TermBoundsMode = 'inclusive' | 'half-open';

/** Component line metadata for multi-line bundle proration allocation. */
export interface ProrationBundleComponentLine {
    /** Stable order-line or component identifier. */
    lineId: string;
    /** Optional human-readable label. */
    description?: string;
    /** Explicit relative allocation weight (takes precedence when provided). */
    weight?: DecimalInput;
    /** Standalone selling price (used as fallback weight when `weight` is omitted). */
    standalonePrice?: DecimalInput;
    /** Component's full-term price under the old plan (optional; used for per-line credit breakdown). */
    oldLineAmount?: DecimalInput;
    /** Component's full-term price under the new plan (optional; used for per-line charge breakdown). */
    newLineAmount?: DecimalInput;
}

/** Input contract for {@link calculateSubscriptionProration}. */
export interface SubscriptionProrationInput {
    /** Kind of mid-term change being calculated. */
    changeType: ProrationChangeType;
    /** Proration convention (default: `'daily-actual'`). */
    convention?: ProrationConvention;
    /** Term start date (first covered UTC calendar day). */
    termStart: CalendarDateInput;
    /** Term end date (last covered day when `termBounds = 'inclusive'`, exclusive end when `'half-open'`). */
    termEnd: CalendarDateInput;
    /** Whether `termEnd` is inclusive or half-open (default: `'inclusive'`). */
    termBounds?: TermBoundsMode;
    /** First UTC calendar day on which the change takes effect. */
    effectiveDate: CalendarDateInput;
    /** Full-term price of the current/old plan (optional for `'seat-change'` when quantity * unit price supplied). */
    oldTermPrice?: DecimalInput;
    /** Full-term price of the target/new plan (ignored for `'cancellation'`; optional for `'seat-change'`). */
    newTermPrice?: DecimalInput;
    /** Existing seat/unit count (used for `'seat-change'`). */
    oldQuantity?: DecimalInput;
    /** Target seat/unit count (used for `'seat-change'`). */
    newQuantity?: DecimalInput;
    /** Full-term per-seat price before the change (used for `'seat-change'`). */
    oldUnitPrice?: DecimalInput;
    /** Full-term per-seat price after the change (defaults to `oldUnitPrice` for `'seat-change'`). */
    newUnitPrice?: DecimalInput;
    /** Minimum number of elapsed days retained on cancellation (unused credit cannot exceed post-minimum remainder). */
    minimumRetainedDays?: number;
    /** Minimum currency amount retained by seller on cancellation. */
    minimumRetainedAmount?: DecimalInput;
    /** Optional flat cancellation fee added to `netAmountDue` (reduces refund/credit memo). */
    cancellationFee?: DecimalInput;
    /** Component lines when allocating the prorated net charge/credit across a bundle. */
    bundleLines?: ReadonlyArray<ProrationBundleComponentLine>;
    /** ISO currency code echoed on the result (default: `'USD'`). */
    currencyCode?: string;
    /** Currency decimal precision (default: 2). */
    decimalPlaces?: number;
    /** Currency rounding policy (default: `'ROUND_HALF_UP'`). */
    roundingMode?: MoneyRoundingMode;
}

/** One component line's exact allocated share of a prorated mid-term change. */
export interface AllocatedProrationLine {
    lineId: string;
    description?: string;
    /** Exact allocated share of `netAmountDue` (`proratedNewCharge - unusedOldCredit + cancellationFee`, signed). */
    netAmount: number;
    /** Exact allocated share of `unusedOldCredit` (>= 0). */
    unusedOldCredit: number;
    /** Exact allocated share of `proratedNewCharge` (>= 0). */
    proratedNewCharge: number;
    /** Exact allocated share of `cancellationFee` (>= 0). */
    cancellationFee: number;
    /** Exact string representation of `netAmount` at currency scale. */
    netAmountExact: string;
}

/** Exact string representations for audit trails and downstream Decimal consumers. */
export interface ExactProrationStrings {
    prorationFactor: string;
    oldTermPrice: string;
    newTermPrice: string;
    unusedOldCredit: string;
    proratedNewCharge: string;
    cancellationFee: string;
    netAmountDue: string;
    creditMemoAmount: string;
}

/** Output contract returned by {@link calculateSubscriptionProration}. */
export interface SubscriptionProrationResult {
    changeType: ProrationChangeType;
    convention: ProrationConvention;
    termBounds: TermBoundsMode;
    currencyCode: string;
    decimalPlaces: number;
    termStart: string;
    termEnd: string;
    effectiveDate: string;
    totalDays: number;
    elapsedDays: number;
    remainingDays: number;
    prorationDenominator: number;
    prorationFactor: number;
    oldTermPrice: number;
    newTermPrice: number;
    quantityDelta: number | null;
    unusedOldCredit: number;
    proratedNewCharge: number;
    cancellationFee: number;
    minimumRetainedApplied: boolean;
    minimumRetainedAmount: number;
    /** Signed net amount: `> 0` customer owes; `< 0` credit memo owed to customer. */
    netAmountDue: number;
    /** Positive amount to invoice/collect (`max(0, netAmountDue)`). */
    amountToCollect: number;
    /** Positive credit memo/refund amount (`max(0, -netAmountDue)`). */
    creditMemoAmount: number;
    /** Bundle line allocations guaranteeing `SUM(netAmount) === netAmountDue`. */
    allocatedLines: AllocatedProrationLine[];
    /** Exact Decimal string values. */
    exact: ExactProrationStrings;
}

interface ExactRational {
    numerator: Decimal;
    denominator: Decimal;
}

interface RationalFactor extends ExactRational {
    /** Display/reporting denominator (e.g., 366, 365, 182.5, 12, or total month weight). */
    displayDenominator: number;
    /** Decimal approximation of `numerator / denominator` for reporting only. */
    factor: Decimal;
}

const ONE_DENOM = new MoneyDecimal(1);
const ZERO_RATIONAL: ExactRational = { numerator: new MoneyDecimal(0), denominator: ONE_DENOM };
const ONE_RATIONAL: ExactRational = { numerator: ONE_DENOM, denominator: ONE_DENOM };

function makeRationalFactor(
    numerator: Decimal,
    denominator: Decimal,
    displayDenominator: number,
): RationalFactor {
    if (numerator.lte(0)) {
        return {
            numerator: new MoneyDecimal(0),
            denominator: ONE_DENOM,
            displayDenominator,
            factor: new MoneyDecimal(0),
        };
    }
    if (numerator.gte(denominator)) {
        return {
            numerator: ONE_DENOM,
            denominator: ONE_DENOM,
            displayDenominator,
            factor: new MoneyDecimal(1),
        };
    }
    return {
        numerator,
        denominator,
        displayDenominator,
        factor: numerator.dividedBy(denominator),
    };
}

function multiplyRational(price: ExactRational, factor: ExactRational): Decimal {
    const combinedNumerator = price.numerator.times(factor.numerator);
    const combinedDenominator = price.denominator.times(factor.denominator);
    return combinedNumerator.dividedBy(combinedDenominator);
}

function isRationalLessThan(left: ExactRational, right: ExactRational): boolean {
    return left.numerator.times(right.denominator).lt(right.numerator.times(left.denominator));
}

function resolvePrices(input: SubscriptionProrationInput): {
    oldPriceRational: ExactRational;
    newPriceRational: ExactRational;
    quantityDelta: number | null;
} {
    if (input.changeType === 'seat-change') {
        if (input.oldQuantity === undefined || input.newQuantity === undefined) {
            throw new RangeError('seat-change proration requires both oldQuantity and newQuantity.');
        }
        const oldQty = toDecimal(input.oldQuantity, 'oldQuantity');
        const newQty = toDecimal(input.newQuantity, 'newQuantity');
        if (oldQty.isNegative() || newQty.isNegative()) {
            throw new RangeError('seat-change quantities must be non-negative.');
        }
        if (input.oldUnitPrice === undefined && input.oldTermPrice === undefined) {
            throw new RangeError('seat-change proration requires oldUnitPrice or oldTermPrice.');
        }

        const explicitOldTermPrice =
            input.oldTermPrice !== undefined
                ? toDecimal(input.oldTermPrice, 'oldTermPrice')
                : undefined;
        const explicitNewTermPrice =
            input.newTermPrice !== undefined
                ? toDecimal(input.newTermPrice, 'newTermPrice')
                : undefined;

        if (explicitOldTermPrice !== undefined && explicitOldTermPrice.isNegative()) {
            throw new RangeError('oldTermPrice must be non-negative.');
        }
        if (explicitNewTermPrice !== undefined && explicitNewTermPrice.isNegative()) {
            throw new RangeError('newTermPrice must be non-negative.');
        }

        if (input.oldUnitPrice === undefined && oldQty.isZero()) {
            if (input.newUnitPrice === undefined && explicitNewTermPrice === undefined) {
                throw new RangeError(
                    'seat-change proration from oldQuantity 0 requires oldUnitPrice, newUnitPrice, or newTermPrice.',
                );
            }
        }

        const explicitOldUnit =
            input.oldUnitPrice !== undefined
                ? toDecimal(input.oldUnitPrice, 'oldUnitPrice')
                : undefined;
        const explicitNewUnit =
            input.newUnitPrice !== undefined
                ? toDecimal(input.newUnitPrice, 'newUnitPrice')
                : undefined;

        if (explicitOldUnit !== undefined && explicitOldUnit.isNegative()) {
            throw new RangeError('seat-change unit prices must be non-negative.');
        }
        if (explicitNewUnit !== undefined && explicitNewUnit.isNegative()) {
            throw new RangeError('seat-change unit prices must be non-negative.');
        }

        const oldPriceRational: ExactRational =
            explicitOldTermPrice !== undefined
                ? { numerator: explicitOldTermPrice, denominator: ONE_DENOM }
                : { numerator: oldQty.times(explicitOldUnit as Decimal), denominator: ONE_DENOM };

        let newPriceRational: ExactRational;
        if (explicitNewTermPrice !== undefined) {
            newPriceRational = { numerator: explicitNewTermPrice, denominator: ONE_DENOM };
        } else if (explicitNewUnit !== undefined) {
            newPriceRational = { numerator: newQty.times(explicitNewUnit), denominator: ONE_DENOM };
        } else if (explicitOldUnit !== undefined) {
            newPriceRational = { numerator: newQty.times(explicitOldUnit), denominator: ONE_DENOM };
        } else {
            // Keep oldTermPrice * newQty / oldQty as an exact rational so multiplication precedes
            // the single final division alongside the proration factor.
            newPriceRational = {
                numerator: (explicitOldTermPrice as Decimal).times(newQty),
                denominator: oldQty,
            };
        }

        return {
            oldPriceRational,
            newPriceRational,
            quantityDelta: newQty.minus(oldQty).toNumber(),
        };
    }

    if (input.oldTermPrice === undefined) {
        throw new RangeError(`${input.changeType} proration requires oldTermPrice.`);
    }
    const oldPrice = toDecimal(input.oldTermPrice, 'oldTermPrice');
    if (oldPrice.isNegative()) {
        throw new RangeError('oldTermPrice must be non-negative.');
    }

    if (input.changeType === 'cancellation') {
        return {
            oldPriceRational: { numerator: oldPrice, denominator: ONE_DENOM },
            newPriceRational: ZERO_RATIONAL,
            quantityDelta: null,
        };
    }

    if (input.newTermPrice === undefined) {
        throw new RangeError(`${input.changeType} proration requires newTermPrice.`);
    }
    const newPrice = toDecimal(input.newTermPrice, 'newTermPrice');
    if (newPrice.isNegative()) {
        throw new RangeError('newTermPrice must be non-negative.');
    }
    return {
        oldPriceRational: { numerator: oldPrice, denominator: ONE_DENOM },
        newPriceRational: { numerator: newPrice, denominator: ONE_DENOM },
        quantityDelta: null,
    };
}

/**
 * Compute remaining factor under `'monthly-equal'` anchored on `termStart` with
 * month-end clamping via `addUtcMonths`, weighting any trailing partial month
 * by its share of a full month rather than a full `1/totalMonths`:
 *
 * 1. Let `n` be the largest integer `>= 0` with `addUtcMonths(termStart, n) <= exclusiveEnd`.
 * 2. Let `stubWeight = days(stubStart, exclusiveEnd) / days(stubStart, addUtcMonths(termStart, n + 1))`.
 * 3. Let `totalWeight = n + stubWeight` (reported as `prorationDenominator`).
 * 4. In whole period `k < n`: `remaining = (n - 1 - k) + periodRemainingDays / periodDays + stubWeight`.
 * 5. In the stub: `remaining = stubRemainingDays / days(full stub month)`.
 * 6. `factor = remaining / totalWeight`.
 *
 * Identical to whole-month counting on exact month/annual terms, prevents phantom
 * weight on stub/co-termed/anniversary-inclusive terms, and is strictly monotonically
 * non-increasing for every calendar day in the term.
 */
function computeMonthlyEqualFactor(
    termStartIso: string,
    termEndIso: string,
    effectiveIso: string,
    termBounds: TermBoundsMode,
): RationalFactor {
    const inclusiveEndIso =
        termBounds === 'half-open'
            ? (() => {
                  const diff = countUtcDaysHalfOpen(termStartIso, termEndIso);
                  if (diff <= 0) {
                      throw new RangeError('termEnd must be after termStart for half-open terms.');
                  }
                  return addUtcDays(termEndIso, -1);
              })()
            : termEndIso;
    const exclusiveEndIso = addUtcDays(inclusiveEndIso, 1);

    let n = 0;
    while (addUtcMonths(termStartIso, n + 1) <= exclusiveEndIso) {
        n += 1;
    }

    const stubStartIso = addUtcMonths(termStartIso, n);
    const sd = countUtcDaysHalfOpen(stubStartIso, exclusiveEndIso);
    const stubFullEndIso = addUtcMonths(termStartIso, n + 1);
    const sf = countUtcDaysHalfOpen(stubStartIso, stubFullEndIso);
    const totalWeightNum = new MoneyDecimal(n).times(sf).plus(sd);
    const displayDenominator = totalWeightNum.dividedBy(sf).toNumber();

    if (effectiveIso >= exclusiveEndIso) {
        return makeRationalFactor(new MoneyDecimal(0), ONE_DENOM, displayDenominator);
    }
    if (effectiveIso <= termStartIso) {
        return makeRationalFactor(ONE_DENOM, ONE_DENOM, displayDenominator);
    }

    if (effectiveIso >= stubStartIso) {
        const stubRemainingDays = countUtcDaysHalfOpen(effectiveIso, exclusiveEndIso);
        return makeRationalFactor(
            new MoneyDecimal(stubRemainingDays),
            totalWeightNum,
            displayDenominator,
        );
    }

    // Locate whole month period k in [0, n - 1] such that boundary(k) <= effectiveIso < boundary(k + 1).
    let k = 0;
    while (k + 1 < n && addUtcMonths(termStartIso, k + 1) <= effectiveIso) {
        k += 1;
    }

    const periodStartIso = addUtcMonths(termStartIso, k);
    const periodEndExclusiveIso = addUtcMonths(termStartIso, k + 1);
    const pd = countUtcDaysHalfOpen(periodStartIso, periodEndExclusiveIso);
    const pr = countUtcDaysHalfOpen(effectiveIso, periodEndExclusiveIso);

    if (pd <= 0) {
        const num = new MoneyDecimal(n - 1 - k).times(sf).plus(sd);
        return makeRationalFactor(num, totalWeightNum, displayDenominator);
    }

    // Exact rational: ((n - 1 - k) * pd * sf + pr * sf + sd * pd) / (pd * (n * sf + sd)).
    const pdDec = new MoneyDecimal(pd);
    const prDec = new MoneyDecimal(pr);
    const sfDec = new MoneyDecimal(sf);
    const sdDec = new MoneyDecimal(sd);
    const numerator = new MoneyDecimal(n - 1 - k)
        .times(pdDec)
        .times(sfDec)
        .plus(prDec.times(sfDec))
        .plus(sdDec.times(pdDec));
    const denominator = pdDec.times(totalWeightNum);

    return makeRationalFactor(numerator, denominator, displayDenominator);
}

function allocateBundleLines(
    bundleLines: ReadonlyArray<ProrationBundleComponentLine>,
    unusedOldCredit: Decimal,
    proratedNewCharge: Decimal,
    cancellationFee: Decimal,
    scale: number,
    roundingMode: MoneyRoundingMode,
): AllocatedProrationLine[] {
    if (bundleLines.length === 0) return [];

    const explicitWeights = bundleLines.map((line) => {
        if (line.weight !== undefined) return toDecimal(line.weight, `bundleLines[${line.lineId}].weight`);
        if (line.standalonePrice !== undefined) {
            return toDecimal(line.standalonePrice, `bundleLines[${line.lineId}].standalonePrice`);
        }
        return null;
    });

    const hasAnyOldLineAmount = bundleLines.some((line) => line.oldLineAmount !== undefined);
    const hasAnyNewLineAmount = bundleLines.some((line) => line.newLineAmount !== undefined);

    const oldWeights = bundleLines.map((line, i) => {
        if (line.oldLineAmount !== undefined) {
            return toDecimal(line.oldLineAmount, `bundleLines[${line.lineId}].oldLineAmount`);
        }
        if (hasAnyOldLineAmount) {
            return new MoneyDecimal(0);
        }
        return explicitWeights[i] ?? new MoneyDecimal(1);
    });

    const newWeights = bundleLines.map((line, i) => {
        if (line.newLineAmount !== undefined) {
            return toDecimal(line.newLineAmount, `bundleLines[${line.lineId}].newLineAmount`);
        }
        if (hasAnyNewLineAmount) {
            return new MoneyDecimal(0);
        }
        return explicitWeights[i] ?? new MoneyDecimal(1);
    });

    const feeWeights = bundleLines.map((_, i) =>
        explicitWeights[i] ?? (hasAnyOldLineAmount ? oldWeights[i] : new MoneyDecimal(1)),
    );

    const allocatedCredit = allocateExactMoneyDecimal(unusedOldCredit, oldWeights, {
        decimalPlaces: scale,
        roundingMode,
    });
    const allocatedCharge = allocateExactMoneyDecimal(proratedNewCharge, newWeights, {
        decimalPlaces: scale,
        roundingMode,
    });
    const allocatedFee = allocateExactMoneyDecimal(cancellationFee, feeWeights, {
        decimalPlaces: scale,
        roundingMode,
    });

    // Derive each line's signed net amount directly from its own allocated components so
    // line signs and amounts are exact AND SUM(netAmount_i) === proratedNewCharge - unusedOldCredit + cancellationFee.
    return bundleLines.map((line, i) => {
        const net = sumExact(
            [allocatedCharge[i], allocatedCredit[i].negated(), allocatedFee[i]],
            scale,
        );
        return {
            lineId: line.lineId,
            ...(line.description !== undefined ? { description: line.description } : {}),
            netAmount: toMoneyNumber(net, scale, roundingMode),
            unusedOldCredit: toMoneyNumber(allocatedCredit[i], scale, roundingMode),
            proratedNewCharge: toMoneyNumber(allocatedCharge[i], scale, roundingMode),
            cancellationFee: toMoneyNumber(allocatedFee[i], scale, roundingMode),
            netAmountExact: net.toFixed(scale),
        };
    });
}

/**
 * Calculate an exact `Decimal.js` mid-term subscription or membership proration.
 *
 * Guarantees:
 * - `elapsedDays + remainingDays === totalDays` for both `'inclusive'` and `'half-open'` terms.
 * - `netAmountDue === round(proratedNewCharge - unusedOldCredit + cancellationFee)` to exact minor units.
 * - When `bundleLines` are provided, `SUM(allocatedLines.netAmount) === netAmountDue` to exact minor units.
 */
export function calculateSubscriptionProration(
    input: SubscriptionProrationInput,
): SubscriptionProrationResult {
    const convention: ProrationConvention = input.convention ?? 'daily-actual';
    const termBounds: TermBoundsMode = input.termBounds ?? 'inclusive';
    const currencyCode = input.currencyCode ?? 'USD';
    const scale = input.decimalPlaces ?? 2;
    const roundingMode: MoneyRoundingMode = input.roundingMode ?? 'ROUND_HALF_UP';

    const termStartIso = formatUtcDate(input.termStart);
    const termEndIso = formatUtcDate(input.termEnd);
    const effectiveIso = formatUtcDate(input.effectiveDate);

    const totalDays =
        termBounds === 'half-open'
            ? countUtcDaysHalfOpen(termStartIso, termEndIso)
            : countUtcDaysInclusive(termStartIso, termEndIso);

    if (totalDays <= 0) {
        throw new RangeError(
            `Invalid term window [${termStartIso}, ${termEndIso}] (${termBounds}): totalDays must be > 0.`,
        );
    }

    const elapsedDays = countUtcDaysHalfOpen(termStartIso, effectiveIso);
    if (elapsedDays < 0) {
        throw new RangeError(
            `effectiveDate (${effectiveIso}) cannot precede termStart (${termStartIso}).`,
        );
    }
    if (elapsedDays > totalDays) {
        throw new RangeError(
            `effectiveDate (${effectiveIso}) exceeds termEnd (${termEndIso}) for ${termBounds} term.`,
        );
    }

    const remainingDays = totalDays - elapsedDays;
    const inclusiveEndIso =
        termBounds === 'half-open' ? addUtcDays(termEndIso, -1) : termEndIso;

    const { oldPriceRational, newPriceRational, quantityDelta } = resolvePrices(input);
    const oldPrice = oldPriceRational.numerator.dividedBy(oldPriceRational.denominator);
    const newPrice = newPriceRational.numerator.dividedBy(newPriceRational.denominator);

    const factorForDate = (targetEffectiveIso: string): RationalFactor => {
        const elapsed = countUtcDaysHalfOpen(termStartIso, targetEffectiveIso);
        const remDays = totalDays - elapsed;
        if (convention === 'daily-actual') {
            return makeRationalFactor(
                new MoneyDecimal(remDays),
                new MoneyDecimal(totalDays),
                totalDays,
            );
        }
        if (convention === 'daily-365') {
            // Match denominator to the term being prorated, capped at actual totalDays so
            // stub, co-termed, and short-month terms never inflate refunds/charges with phantom
            // days from countUtcMonthSpan rounding a partial month up to a full month.
            // Keep denom12 = min(365 * termMonths, 12 * totalDays) as an exact integer so
            // factor = (denom12 - 12 * elapsed) / denom12 multiplies before dividing.
            // Intentional policy: when denominator < totalDays (e.g., 365 vs 366 in a leap year,
            // or 60.83 vs 62 in Jul–Aug), the factor clamps to 0 on the last day(s) of the term
            // even while covered days remain; use 'daily-actual' if every covered day must retain value.
            const termMonths = countUtcMonthSpan(termStartIso, inclusiveEndIso);
            const denom12 = Math.min(365 * termMonths, 12 * totalDays);
            const denom12Dec = new MoneyDecimal(denom12);
            const displayDenominator = denom12Dec.dividedBy(12).toNumber();
            if (remDays <= 0) {
                return makeRationalFactor(new MoneyDecimal(0), ONE_DENOM, displayDenominator);
            }
            if (elapsed <= 0) {
                return makeRationalFactor(ONE_DENOM, ONE_DENOM, displayDenominator);
            }
            return makeRationalFactor(
                denom12Dec.minus(12 * elapsed),
                denom12Dec,
                displayDenominator,
            );
        }
        return computeMonthlyEqualFactor(termStartIso, termEndIso, targetEffectiveIso, termBounds);
    };

    const rawFactor = factorForDate(effectiveIso);
    const prorationDenominator = rawFactor.displayDenominator;

    let effectiveFactor: RationalFactor = rawFactor;
    let minimumRetainedApplied = false;
    let minimumRetainedAmount = new MoneyDecimal(0);

    if (input.changeType === 'cancellation' && input.minimumRetainedDays !== undefined) {
        if (!Number.isInteger(input.minimumRetainedDays) || input.minimumRetainedDays < 0) {
            throw new RangeError('minimumRetainedDays must be a non-negative integer.');
        }
        const effectiveElapsed = Math.max(elapsedDays, input.minimumRetainedDays);
        if (effectiveElapsed > elapsedDays) {
            const retainedFactor: RationalFactor =
                effectiveElapsed >= totalDays
                    ? { ...ZERO_RATIONAL, displayDenominator: prorationDenominator, factor: new MoneyDecimal(0) }
                    : factorForDate(addUtcDays(termStartIso, effectiveElapsed));
            // Apply minimum retention as min(rawFactor, retainedFactor) using the SAME convention
            // so a retention minimum can never increase the customer's refund.
            if (isRationalLessThan(retainedFactor, rawFactor)) {
                effectiveFactor = retainedFactor;
                minimumRetainedApplied = true;
            }
        }
    }

    let unusedOldCredit = roundMoney(
        multiplyRational(oldPriceRational, effectiveFactor),
        scale,
        roundingMode,
    );
    const proratedNewCharge = roundMoney(
        multiplyRational(newPriceRational, rawFactor),
        scale,
        roundingMode,
    );

    if (input.changeType === 'cancellation' && input.minimumRetainedAmount !== undefined) {
        const minRetain = roundMoney(input.minimumRetainedAmount, scale, roundingMode);
        if (minRetain.isNegative()) {
            throw new RangeError('minimumRetainedAmount must be non-negative.');
        }
        const maxRefundable = Decimal.max(new MoneyDecimal(0), subtractExact(oldPrice, minRetain, scale));
        if (unusedOldCredit.greaterThan(maxRefundable)) {
            unusedOldCredit = roundMoney(maxRefundable, scale, roundingMode);
            minimumRetainedApplied = true;
        }
    }

    if (input.changeType === 'cancellation' && minimumRetainedApplied) {
        const retained = subtractExact(oldPrice, unusedOldCredit, scale);
        minimumRetainedAmount = Decimal.max(new MoneyDecimal(0), retained);
    }

    const cancellationFee =
        input.changeType === 'cancellation' && input.cancellationFee !== undefined
            ? roundMoney(input.cancellationFee, scale, roundingMode)
            : new MoneyDecimal(0);
    if (cancellationFee.isNegative()) {
        throw new RangeError('cancellationFee must be non-negative.');
    }

    const netAmountDue = roundMoney(
        sumExact([proratedNewCharge, unusedOldCredit.negated(), cancellationFee]),
        scale,
        roundingMode,
    );

    const amountToCollect = netAmountDue.greaterThan(0) ? netAmountDue : new MoneyDecimal(0);
    const creditMemoAmount = netAmountDue.isNegative() ? netAmountDue.abs() : new MoneyDecimal(0);

    const allocatedLines = input.bundleLines
        ? allocateBundleLines(
              input.bundleLines,
              unusedOldCredit,
              proratedNewCharge,
              cancellationFee,
              scale,
              roundingMode,
          )
        : [];

    return {
        changeType: input.changeType,
        convention,
        termBounds,
        currencyCode,
        decimalPlaces: scale,
        termStart: termStartIso,
        termEnd: termEndIso,
        effectiveDate: effectiveIso,
        totalDays,
        elapsedDays,
        remainingDays,
        prorationDenominator,
        prorationFactor: effectiveFactor.factor.toNumber(),
        oldTermPrice: toMoneyNumber(oldPrice, scale, roundingMode),
        newTermPrice: toMoneyNumber(newPrice, scale, roundingMode),
        quantityDelta,
        unusedOldCredit: toMoneyNumber(unusedOldCredit, scale, roundingMode),
        proratedNewCharge: toMoneyNumber(proratedNewCharge, scale, roundingMode),
        cancellationFee: toMoneyNumber(cancellationFee, scale, roundingMode),
        minimumRetainedApplied,
        minimumRetainedAmount: toMoneyNumber(minimumRetainedAmount, scale, roundingMode),
        netAmountDue: toMoneyNumber(netAmountDue, scale, roundingMode),
        amountToCollect: toMoneyNumber(amountToCollect, scale, roundingMode),
        creditMemoAmount: toMoneyNumber(creditMemoAmount, scale, roundingMode),
        allocatedLines,
        exact: {
            prorationFactor: effectiveFactor.factor.toSignificantDigits(18).toString(),
            oldTermPrice: roundMoney(oldPrice, scale, roundingMode).toFixed(scale),
            newTermPrice: roundMoney(newPrice, scale, roundingMode).toFixed(scale),
            unusedOldCredit: unusedOldCredit.toFixed(scale),
            proratedNewCharge: proratedNewCharge.toFixed(scale),
            cancellationFee: cancellationFee.toFixed(scale),
            netAmountDue: netAmountDue.toFixed(scale),
            creditMemoAmount: creditMemoAmount.toFixed(scale),
        },
    };
}
