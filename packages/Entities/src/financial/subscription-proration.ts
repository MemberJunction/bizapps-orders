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
 * `'daily-365'`, and `'monthly-equal'` proration conventions.
 *
 * Browser- and server-safe: zero database, provider, or Node-only imports.
 *
 * @module @mj-biz-apps/orders-entities
 */
import Decimal from 'decimal.js';
import {
    MoneyDecimal,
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
    /** Exact allocated share of `netAmountDue` (signed). */
    netAmount: number;
    /** Exact allocated share of `unusedOldCredit` (>= 0). */
    unusedOldCredit: number;
    /** Exact allocated share of `proratedNewCharge` (>= 0). */
    proratedNewCharge: number;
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

function clampZeroToOne(value: Decimal): Decimal {
    if (value.isNegative()) return new MoneyDecimal(0);
    if (value.greaterThan(1)) return new MoneyDecimal(1);
    return value;
}

function resolvePrices(input: SubscriptionProrationInput): {
    oldPrice: Decimal;
    newPrice: Decimal;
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

        const oldUnit =
            input.oldUnitPrice !== undefined
                ? toDecimal(input.oldUnitPrice, 'oldUnitPrice')
                : oldQty.isZero()
                  ? new MoneyDecimal(0)
                  : toDecimal(input.oldTermPrice as DecimalInput, 'oldTermPrice').dividedBy(oldQty);

        const newUnit =
            input.newUnitPrice !== undefined ? toDecimal(input.newUnitPrice, 'newUnitPrice') : oldUnit;

        if (oldUnit.isNegative() || newUnit.isNegative()) {
            throw new RangeError('seat-change unit prices must be non-negative.');
        }

        const oldPrice =
            input.oldTermPrice !== undefined
                ? toDecimal(input.oldTermPrice, 'oldTermPrice')
                : oldQty.times(oldUnit);
        const newPrice =
            input.newTermPrice !== undefined
                ? toDecimal(input.newTermPrice, 'newTermPrice')
                : newQty.times(newUnit);

        return {
            oldPrice,
            newPrice,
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
        return { oldPrice, newPrice: new MoneyDecimal(0), quantityDelta: null };
    }

    if (input.newTermPrice === undefined) {
        throw new RangeError(`${input.changeType} proration requires newTermPrice.`);
    }
    const newPrice = toDecimal(input.newTermPrice, 'newTermPrice');
    if (newPrice.isNegative()) {
        throw new RangeError('newTermPrice must be non-negative.');
    }
    return { oldPrice, newPrice, quantityDelta: null };
}

function computeMonthlyEqualFactor(
    termStartIso: string,
    termEndIso: string,
    effectiveIso: string,
    termBounds: TermBoundsMode,
): { denominator: number; factor: Decimal } {
    const inclusiveEndIso =
        termBounds === 'half-open'
            ? (() => {
                  const diff = countUtcDaysHalfOpen(termStartIso, termEndIso);
                  if (diff <= 0) {
                      throw new RangeError('termEnd must be after termStart for half-open terms.');
                  }
                  const d = new Date(Date.parse(`${termEndIso}T00:00:00.000Z`) - 86_400_000);
                  return formatUtcDate(d);
              })()
            : termEndIso;

    const totalMonths = countUtcMonthSpan(termStartIso, inclusiveEndIso);
    const totalDays = countUtcDaysInclusive(termStartIso, inclusiveEndIso);
    const remainingDays = countUtcDaysInclusive(effectiveIso, inclusiveEndIso);

    if (remainingDays <= 0) {
        return { denominator: totalMonths, factor: new MoneyDecimal(0) };
    }
    if (effectiveIso === termStartIso) {
        return { denominator: totalMonths, factor: new MoneyDecimal(1) };
    }

    // Whole remaining calendar months if effectiveDate lands on a month boundary matching termStart,
    // otherwise exact fractional remaining months proportional to calendar days inside the term.
    const startDate = new Date(`${termStartIso}T00:00:00.000Z`);
    const effDate = new Date(`${effectiveIso}T00:00:00.000Z`);
    const isAnniversaryDay = effDate.getUTCDate() === startDate.getUTCDate();
    if (isAnniversaryDay) {
        const remainingMonths = countUtcMonthSpan(effectiveIso, inclusiveEndIso);
        return {
            denominator: totalMonths,
            factor: clampZeroToOne(new MoneyDecimal(remainingMonths).dividedBy(totalMonths)),
        };
    }

    const factor = new MoneyDecimal(remainingDays).dividedBy(totalDays);
    return { denominator: totalMonths, factor: clampZeroToOne(factor) };
}

function allocateBundleLines(
    bundleLines: ReadonlyArray<ProrationBundleComponentLine>,
    netAmountDue: Decimal,
    unusedOldCredit: Decimal,
    proratedNewCharge: Decimal,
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

    const oldWeights = bundleLines.map((line, i) => {
        if (line.oldLineAmount !== undefined) {
            return toDecimal(line.oldLineAmount, `bundleLines[${line.lineId}].oldLineAmount`);
        }
        return explicitWeights[i] ?? new MoneyDecimal(1);
    });

    const newWeights = bundleLines.map((line, i) => {
        if (line.newLineAmount !== undefined) {
            return toDecimal(line.newLineAmount, `bundleLines[${line.lineId}].newLineAmount`);
        }
        return explicitWeights[i] ?? new MoneyDecimal(1);
    });

    const hasPerLineDeltaAmounts = bundleLines.some(
        (line) => line.oldLineAmount !== undefined || line.newLineAmount !== undefined,
    );

    const netWeights = hasPerLineDeltaAmounts
        ? bundleLines.map((line, i) => {
              const oldAmt =
                  line.oldLineAmount !== undefined
                      ? toDecimal(line.oldLineAmount, `bundleLines[${line.lineId}].oldLineAmount`)
                      : new MoneyDecimal(0);
              const newAmt =
                  line.newLineAmount !== undefined
                      ? toDecimal(line.newLineAmount, `bundleLines[${line.lineId}].newLineAmount`)
                      : new MoneyDecimal(0);
              return newAmt.minus(oldAmt).abs();
          })
        : bundleLines.map((_, i) => explicitWeights[i] ?? new MoneyDecimal(1));

    const allocatedNet = allocateExactMoneyDecimal(netAmountDue, netWeights, {
        decimalPlaces: scale,
        roundingMode,
    });
    const allocatedCredit = allocateExactMoneyDecimal(unusedOldCredit, oldWeights, {
        decimalPlaces: scale,
        roundingMode,
    });
    const allocatedCharge = allocateExactMoneyDecimal(proratedNewCharge, newWeights, {
        decimalPlaces: scale,
        roundingMode,
    });

    return bundleLines.map((line, i) => ({
        lineId: line.lineId,
        ...(line.description !== undefined ? { description: line.description } : {}),
        netAmount: toMoneyNumber(allocatedNet[i], scale, roundingMode),
        unusedOldCredit: toMoneyNumber(allocatedCredit[i], scale, roundingMode),
        proratedNewCharge: toMoneyNumber(allocatedCharge[i], scale, roundingMode),
        netAmountExact: allocatedNet[i].toFixed(scale),
    }));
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

    const { oldPrice, newPrice, quantityDelta } = resolvePrices(input);

    let prorationDenominator: number;
    let rawFactor: Decimal;

    if (convention === 'daily-actual') {
        prorationDenominator = totalDays;
        rawFactor = new MoneyDecimal(remainingDays).dividedBy(totalDays);
    } else if (convention === 'daily-365') {
        prorationDenominator = 365;
        // Clamp to [0, 1] so a leap-year full-term cancellation (366/365) never refunds > 100%.
        rawFactor = clampZeroToOne(new MoneyDecimal(remainingDays).dividedBy(365));
    } else {
        const monthly = computeMonthlyEqualFactor(termStartIso, termEndIso, effectiveIso, termBounds);
        prorationDenominator = monthly.denominator;
        rawFactor = monthly.factor;
    }

    let effectiveFactor = rawFactor;
    let minimumRetainedApplied = false;
    let minimumRetainedAmount = new MoneyDecimal(0);

    if (input.changeType === 'cancellation' && input.minimumRetainedDays !== undefined) {
        if (!Number.isInteger(input.minimumRetainedDays) || input.minimumRetainedDays < 0) {
            throw new RangeError('minimumRetainedDays must be a non-negative integer.');
        }
        const effectiveElapsed = Math.max(elapsedDays, input.minimumRetainedDays);
        const cappedRemaining = Math.max(0, totalDays - effectiveElapsed);
        if (effectiveElapsed > elapsedDays) {
            minimumRetainedApplied = true;
            effectiveFactor =
                convention === 'daily-365'
                    ? clampZeroToOne(new MoneyDecimal(cappedRemaining).dividedBy(365))
                    : new MoneyDecimal(cappedRemaining).dividedBy(totalDays);
        }
    }

    let unusedOldCredit = roundMoney(oldPrice.times(effectiveFactor), scale, roundingMode);
    const proratedNewCharge = roundMoney(newPrice.times(rawFactor), scale, roundingMode);

    if (input.changeType === 'cancellation' && input.minimumRetainedAmount !== undefined) {
        const minRetain = roundMoney(input.minimumRetainedAmount, scale, roundingMode);
        if (minRetain.isNegative()) {
            throw new RangeError('minimumRetainedAmount must be non-negative.');
        }
        const maxRefundable = Decimal.max(new MoneyDecimal(0), subtractExact(oldPrice, minRetain, scale));
        if (unusedOldCredit.greaterThan(maxRefundable)) {
            unusedOldCredit = roundMoney(maxRefundable, scale, roundingMode);
            minimumRetainedApplied = true;
            minimumRetainedAmount = minRetain;
        }
    } else if (minimumRetainedApplied && input.changeType === 'cancellation') {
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
              netAmountDue,
              unusedOldCredit,
              proratedNewCharge,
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
        prorationFactor: effectiveFactor.toNumber(),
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
            prorationFactor: effectiveFactor.toSignificantDigits(18).toString(),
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
