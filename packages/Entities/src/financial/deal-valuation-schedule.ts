/**
 * Multi-year deal / sponsorship NPV, effective discount yield, and exact payment-plan calculator.
 *
 * Uses `Decimal.js` for all monetary allocations, balances, and cash-flow discounting so:
 * - `SUM(installments) === totalDealGross` to exact `$0.00` (zero penny shortfall).
 * - `XNPV` and `XIRR` match Excel's ACT/365F convention to `<= 1e-8` (solver targets `1e-12`).
 * - Upfront-vs-installment comparisons compute exact break-even upfront discount %,
 *   implied financing APR, and effective discount yield.
 *
 * Browser- and server-safe: zero database, provider, or Node-only imports.
 *
 * @module @mj-biz-apps/orders-entities
 */
import Decimal from 'decimal.js';
import {
    MoneyDecimal,
    addUtcMonths,
    allocateExactMoneyDecimal,
    countUtcDaysHalfOpen,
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

/** Classification code for Excel-compatible formula errors. */
export type ExcelFormulaErrorCode = '#NUM!' | '#VALUE!';

/**
 * Typed error carrying Microsoft Excel formula error codes (`#NUM!`, `#VALUE!`).
 * Extends `RangeError` so callers catching either `ExcelFormulaError` or `RangeError` match.
 */
export class ExcelFormulaError extends RangeError {
    public readonly code: ExcelFormulaErrorCode;

    constructor(code: ExcelFormulaErrorCode, message: string) {
        super(`${code}: ${message}`);
        this.name = 'ExcelFormulaError';
        this.code = code;
    }
}

/** Payment schedule cadence including custom date schedules. */
export type ExtendedScheduleCadence = 'Monthly' | 'Quarterly' | 'SemiAnnual' | 'Annual' | 'Custom';

const MONTHS_BY_CADENCE: Record<Exclude<ExtendedScheduleCadence, 'Custom'>, number> = {
    Monthly: 1,
    Quarterly: 3,
    SemiAnnual: 6,
    Annual: 12,
};

/** Input for {@link buildExactInstallmentSchedule}. */
export interface ExactInstallmentScheduleInput {
    /** Total deal gross value to schedule (must be > 0). */
    totalDealGross: DecimalInput;
    /** Interval between scheduled installments (`'Custom'` uses `customDueDates`). */
    cadence: ExtendedScheduleCadence;
    /** First installment due date (UTC calendar day). */
    firstDueDate: CalendarDateInput;
    /** Number of scheduled installments (defaults to `weights.length` or `customDueDates.length`). */
    count?: number;
    /** Relative weights across the scheduled installments (excluding `upfrontDeposit`). */
    weights?: ReadonlyArray<DecimalInput>;
    /** Explicit due dates for each scheduled installment (required when `cadence === 'Custom'` and `count > 1`). */
    customDueDates?: ReadonlyArray<CalendarDateInput>;
    /** Optional upfront deposit billed before/at schedule start; subtracted from `totalDealGross` before splitting. */
    upfrontDeposit?: DecimalInput;
    /** Optional due date for the upfront deposit (defaults to `firstDueDate`). */
    depositDueDate?: CalendarDateInput;
    /** Currency fractional digits (default: 2). */
    decimalPlaces?: number;
    /** Rounding policy (default: `'ROUND_HALF_UP'`). */
    roundingMode?: MoneyRoundingMode;
}

/** One exact installment row carrying cumulative paid and remaining balance. */
export interface ExactInstallmentRow {
    installmentNumber: number;
    /** `YYYY-MM-DD` UTC calendar day. */
    dueDate: string;
    amount: number;
    cumulativeAmount: number;
    remainingBalance: number;
    isDeposit: boolean;
}

/** Compatible shape matching `PaymentScheduleBehavior.ts` `ScheduleRowDraft`. */
export interface CompatibleScheduleRowDraft {
    InstallmentNumber: number;
    DueDate: string;
    Amount: number;
}

/** A single dated cash flow for `XNPV` and `XIRR` valuation. */
export interface DatedCashFlow {
    date: CalendarDateInput;
    amount: DecimalInput;
}

/** Input for {@link compareUpfrontVsInstallments}. */
export interface UpfrontVsInstallmentsInput {
    /** Full undiscounted deal/sponsorship gross value. */
    totalDealGross: DecimalInput;
    /** Annual discount / hurdle / cost-of-capital rate as a decimal fraction (e.g., `0.08` for 8%). */
    discountRate: DecimalInput;
    /** Date on which the upfront payment would be received. */
    upfrontDate: CalendarDateInput;
    /** Optional discount fraction offered for paying upfront (e.g., `0.05` for 5% off; default `0`). */
    upfrontDiscountPct?: DecimalInput;
    /** Either an existing exact schedule or parameters to build one. */
    installmentSchedule:
        | ReadonlyArray<ExactInstallmentRow>
        | Omit<ExactInstallmentScheduleInput, 'totalDealGross'>;
    /** Currency fractional digits (default: 2). */
    decimalPlaces?: number;
    /** Rounding policy (default: `'ROUND_HALF_UP'`). */
    roundingMode?: MoneyRoundingMode;
}

/** Result of {@link compareUpfrontVsInstallments}. */
export interface UpfrontVsInstallmentsResult {
    discountRate: number;
    upfrontDiscountPct: number;
    valuationDate: string;
    upfrontDate: string;
    upfrontAmount: number;
    installmentTotal: number;
    upfrontDiscountAmount: number;
    upfrontNpv: number;
    installmentNpv: number;
    /** `upfrontNpv - installmentNpv`. Positive means upfront is better for the payee. */
    npvAdvantageUpfront: number;
    /** Annualized `XIRR` of paying upfront vs. paying on the installment schedule (`null` if no financing delta). */
    impliedFinancingApr: number | null;
    /**
     * Annualized effective discount yield earned on the upfront cash outlay over the
     * weighted-average installment life (ACT/365F years from `upfrontDate`):
     * `(upfrontDiscountAmount / upfrontAmount) / weightedAverageLifeYears`.
     * Distinct from `impliedFinancingApr` (which is the exact compound `XIRR` of the delta cash flows).
     * Returns `null` when weighted-average life is `<= 0` or `upfrontAmount <= 0`.
     */
    effectiveDiscountYield: number | null;
    /**
     * Exact upfront discount fraction where `upfrontNpv === installmentNpv`.
     * Unconstrained in general: may be negative when upfront payment requires a surcharge to match
     * installment NPV (e.g., negative `discountRate` or `upfrontDate` after installments), or
     * `>= 1` in degenerate cases. Caller input `upfrontDiscountPct` accepts only `[0, 1)`.
     */
    breakEvenUpfrontDiscountPct: number;
    /** Exact upfront cash amount where `upfrontNpv === installmentNpv`. */
    breakEvenUpfrontAmount: number;
    upfrontSchedule: DatedCashFlow[];
    installmentSchedule: ExactInstallmentRow[];
    /** Net cash-flow difference from buyer perspective (negative upfront, positive avoided installments). */
    deltaSchedule: Array<{ date: string; amount: number }>;
}

/**
 * Convert an {@link ExactInstallmentRow} to the PascalCase `ScheduleRowDraft` shape
 * used by `PaymentScheduleBehavior.ts`.
 */
export function toScheduleRowDraft(row: ExactInstallmentRow): CompatibleScheduleRowDraft {
    return {
        InstallmentNumber: row.installmentNumber,
        DueDate: row.dueDate,
        Amount: row.amount,
    };
}

/**
 * Generate an exact `Decimal.js` installment schedule guaranteeing
 * `SUM(installments) === totalDealGross` to the exact minor unit (`$0.00` shortfall).
 */
export function buildExactInstallmentSchedule(
    input: ExactInstallmentScheduleInput,
): ExactInstallmentRow[] {
    const scale = input.decimalPlaces ?? 2;
    const roundingMode: MoneyRoundingMode = input.roundingMode ?? 'ROUND_HALF_UP';
    const total = roundMoney(input.totalDealGross, scale, roundingMode);

    if (!total.greaterThan(0)) {
        throw new RangeError(`totalDealGross must be positive; got ${total.toString()}.`);
    }

    const deposit =
        input.upfrontDeposit !== undefined
            ? roundMoney(input.upfrontDeposit, scale, roundingMode)
            : new MoneyDecimal(0);

    if (deposit.isNegative()) {
        throw new RangeError(`upfrontDeposit must be non-negative; got ${deposit.toString()}.`);
    }
    if (deposit.greaterThan(total)) {
        throw new RangeError(
            `upfrontDeposit (${deposit.toFixed(scale)}) cannot exceed totalDealGross (${total.toFixed(scale)}).`,
        );
    }

    const remainingToSchedule = subtractExact(total, deposit, scale);
    const depositDateIso = formatUtcDate(input.depositDueDate ?? input.firstDueDate);
    const firstDueIso = formatUtcDate(input.firstDueDate);

    const rows: ExactInstallmentRow[] = [];
    let cumulative = new MoneyDecimal(0);

    if (deposit.greaterThan(0)) {
        cumulative = cumulative.plus(deposit);
        const remaining = subtractExact(total, cumulative, scale);
        rows.push({
            installmentNumber: 1,
            dueDate: depositDateIso,
            amount: toMoneyNumber(deposit, scale, roundingMode),
            cumulativeAmount: toMoneyNumber(cumulative, scale, roundingMode),
            remainingBalance: toMoneyNumber(remaining, scale, roundingMode),
            isDeposit: true,
        });
    }

    if (remainingToSchedule.isZero()) {
        return rows;
    }

    const count =
        input.count ?? input.weights?.length ?? input.customDueDates?.length ?? 1;
    if (!Number.isInteger(count) || count < 1) {
        throw new RangeError(`Installment count must be a positive integer; got ${count}.`);
    }

    const weights: ReadonlyArray<DecimalInput> =
        input.weights ?? Array.from({ length: count }, () => new MoneyDecimal(1));
    if (weights.length !== count) {
        throw new RangeError(
            `Expected ${count} weights for ${count} installments; got ${weights.length}.`,
        );
    }

    let dueDates: string[];
    if (input.customDueDates && input.customDueDates.length > 0) {
        if (input.customDueDates.length !== count) {
            throw new RangeError(
                `Expected ${count} customDueDates for ${count} installments; got ${input.customDueDates.length}.`,
            );
        }
        dueDates = input.customDueDates.map((d) => formatUtcDate(d));
    } else if (input.cadence === 'Custom') {
        if (count > 1) {
            throw new RangeError(
                `cadence 'Custom' requires customDueDates when count > 1 (count=${count}).`,
            );
        }
        dueDates = [firstDueIso];
    } else {
        const stepMonths = MONTHS_BY_CADENCE[input.cadence];
        dueDates = Array.from({ length: count }, (_, i) => addUtcMonths(firstDueIso, i * stepMonths));
    }

    const allocated = allocateExactMoneyDecimal(remainingToSchedule, weights, {
        decimalPlaces: scale,
        roundingMode,
    });

    const startNumber = rows.length + 1;
    for (let i = 0; i < count; i++) {
        const amt = allocated[i];
        cumulative = sumExact([cumulative, amt], scale);
        const remaining = subtractExact(total, cumulative, scale);
        rows.push({
            installmentNumber: startNumber + i,
            dueDate: dueDates[i],
            amount: toMoneyNumber(amt, scale, roundingMode),
            cumulativeAmount: toMoneyNumber(cumulative, scale, roundingMode),
            remainingBalance: toMoneyNumber(remaining, scale, roundingMode),
            isDeposit: false,
        });
    }

    return rows;
}

interface NormalizedFlow {
    dayOffset: Decimal;
    amount: Decimal;
}

function normalizeCashFlows(
    cashFlows: ReadonlyArray<DatedCashFlow>,
    rejectEarlierThanFirst = false,
): {
    anchorDate: string;
    flows: NormalizedFlow[];
} {
    if (cashFlows.length === 0) {
        throw new ExcelFormulaError('#VALUE!', 'cashFlows must contain at least one entry.');
    }
    let anchorDate: string;
    try {
        anchorDate = formatUtcDate(cashFlows[0].date);
    } catch (err) {
        throw new ExcelFormulaError(
            '#VALUE!',
            err instanceof Error ? err.message : 'Invalid date at cashFlows[0].',
        );
    }
    const flows: NormalizedFlow[] = cashFlows.map((cf, i) => {
        let cfDate: string;
        let amount: Decimal;
        try {
            cfDate = formatUtcDate(cf.date);
            amount = toDecimal(cf.amount, `cashFlows[${i}].amount`);
        } catch (err) {
            throw new ExcelFormulaError(
                '#VALUE!',
                err instanceof Error ? err.message : `Invalid cash flow at index ${i}.`,
            );
        }
        const dayDiff = countUtcDaysHalfOpen(anchorDate, cfDate);
        if (rejectEarlierThanFirst && dayDiff < 0) {
            throw new ExcelFormulaError(
                '#NUM!',
                `Cash flow date '${cfDate}' at index ${i} precedes the first cash flow date '${anchorDate}'.`,
            );
        }
        return {
            dayOffset: new MoneyDecimal(dayDiff),
            amount,
        };
    });
    return { anchorDate, flows };
}

function evaluateXnpvDecimal(rate: Decimal, flows: ReadonlyArray<NormalizedFlow>): Decimal {
    const base = new MoneyDecimal(1).plus(rate);
    const year = new MoneyDecimal(365);
    let total = new MoneyDecimal(0);
    for (const cf of flows) {
        const exponent = cf.dayOffset.dividedBy(year);
        if (exponent.isZero()) {
            total = total.plus(cf.amount);
        } else {
            total = total.plus(cf.amount.dividedBy(base.pow(exponent)));
        }
    }
    return total;
}

/**
 * Evaluate `XNPV` and its derivative in log-rate space `u = ln(1 + r)` so
 * `f(u) = sum(CF_i * exp(-u * (d_i - d_0) / 365))`.
 * Eliminates catastrophic cancellation near `r = -100%` and handles very high returns.
 */
function evaluateXnpvLogSpace(
    u: Decimal,
    flows: ReadonlyArray<NormalizedFlow>,
): { value: Decimal; derivative: Decimal } | null {
    const year = new MoneyDecimal(365);
    let value = new MoneyDecimal(0);
    let derivative = new MoneyDecimal(0);

    for (const cf of flows) {
        const t = cf.dayOffset.dividedBy(year);
        if (t.isZero()) {
            value = value.plus(cf.amount);
            continue;
        }
        const arg = u.negated().times(t);
        // Guard against Decimal overflow for extreme exponents.
        if (arg.greaterThan(10_000) || arg.lessThan(-10_000)) {
            return null;
        }
        const factor = arg.exp();
        const pv = cf.amount.times(factor);
        value = value.plus(pv);
        derivative = derivative.minus(pv.times(t));
    }
    return { value, derivative };
}

function logRateToRate(u: Decimal): number | null {
    if (u.greaterThan(700)) {
        return null;
    }
    const base = u.exp();
    const rate = base.minus(1);
    const num = rate.toNumber();
    if (!Number.isFinite(num) || num <= -1) {
        return null;
    }
    return Object.is(num, -0) ? 0 : num;
}

/**
 * Exact Excel-compatible `XNPV` using ACT/365F day counting and `Decimal.js` arithmetic.
 *
 * `XNPV(r, flows) = sum(CF_i / (1 + r)^((d_i - d_0) / 365))`
 *
 * Throws {@link ExcelFormulaError} with code `'#NUM!'` if `annualDiscountRate <= -1` or
 * any cash flow date precedes the first cash flow date, and `'#VALUE!'` for invalid inputs.
 */
export function calculateDealXnpv(
    annualDiscountRate: DecimalInput,
    cashFlows: ReadonlyArray<DatedCashFlow>,
): number {
    let rate: Decimal;
    try {
        rate = toDecimal(annualDiscountRate, 'annualDiscountRate');
    } catch (err) {
        throw new ExcelFormulaError(
            '#VALUE!',
            err instanceof Error ? err.message : 'Invalid annualDiscountRate.',
        );
    }
    if (rate.lessThanOrEqualTo(-1)) {
        throw new ExcelFormulaError('#NUM!', `annualDiscountRate must be > -1; got ${rate.toString()}.`);
    }
    const { flows } = normalizeCashFlows(cashFlows, true);
    const npv = evaluateXnpvDecimal(rate, flows);
    const num = npv.toNumber();
    return Object.is(num, -0) ? 0 : num;
}

interface LogBracket {
    low: Decimal;
    high: Decimal;
    fLow: Decimal;
    fHigh: Decimal;
    distanceToGuess: Decimal;
}

function findXirrBracketsLogSpace(
    flows: ReadonlyArray<NormalizedFlow>,
    uGuess: Decimal,
): LogBracket[] {
    // Wide log-space grid: u = ln(1 + r) spans from r ~ -1 + 1e-35 up to r ~ 1e43.
    const gridValues: number[] = [
        -80, -60, -45, -35, -30, -25, -20, -15, -12, -10, -8, -6, -5, -4, -3, -2.5, -2, -1.5,
        -1.2, -1, -0.8, -0.6, -0.4, -0.25, -0.1, -0.05, 0, 0.05, 0.1, 0.2, 0.3, 0.4, 0.5, 0.75,
        1, 1.5, 2, 3, 4, 6, 8, 10, 15, 20, 25, 30, 40, 50, 60, 80, 100,
    ];
    const candidates: Decimal[] = [...gridValues.map((v) => new MoneyDecimal(v)), uGuess].sort(
        (a, b) => a.comparedTo(b),
    );

    // Deduplicate sorted points.
    const unique: Decimal[] = [];
    for (const c of candidates) {
        if (unique.length === 0 || !c.equals(unique[unique.length - 1])) {
            unique.push(c);
        }
    }

    const brackets: LogBracket[] = [];
    let prevU: Decimal | null = null;
    let prevF: Decimal | null = null;

    for (const curU of unique) {
        const evaluated = evaluateXnpvLogSpace(curU, flows);
        if (!evaluated) continue;
        const curF = evaluated.value;
        if (!curF.isFinite()) continue;

        if (curF.isZero()) {
            brackets.push({
                low: curU,
                high: curU,
                fLow: curF,
                fHigh: curF,
                distanceToGuess: curU.minus(uGuess).abs(),
            });
        } else if (prevU !== null && prevF !== null && !prevF.isZero()) {
            if (prevF.isNegative() !== curF.isNegative()) {
                const midpoint = prevU.plus(curU).dividedBy(2);
                brackets.push({
                    low: prevU,
                    high: curU,
                    fLow: prevF,
                    fHigh: curF,
                    distanceToGuess: midpoint.minus(uGuess).abs(),
                });
            }
        }
        prevU = curU;
        prevF = curF;
    }

    // Prefer the bracket closest to the caller's guess (Excel semantics for multiple roots).
    brackets.sort((a, b) => a.distanceToGuess.comparedTo(b.distanceToGuess));
    return brackets;
}

function solveBrentLogSpace(
    flows: ReadonlyArray<NormalizedFlow>,
    bracket: LogBracket,
    tol: Decimal,
): Decimal | null {
    if (bracket.low.equals(bracket.high)) {
        return bracket.low;
    }

    let a = bracket.low;
    let b = bracket.high;
    let fa = bracket.fLow;
    let fb = bracket.fHigh;

    if (fa.abs().lessThan(fb.abs())) {
        [a, b] = [b, a];
        [fa, fb] = [fb, fa];
    }

    let c = a;
    let fc = fa;
    let d = b.minus(a);
    let e = d;
    const maxIter = 200;

    for (let iter = 0; iter < maxIter; iter++) {
        if ((fb.greaterThan(0) && fc.greaterThan(0)) || (fb.lessThan(0) && fc.lessThan(0))) {
            c = a;
            fc = fa;
            d = b.minus(a);
            e = d;
        }
        if (fc.abs().lessThan(fb.abs())) {
            a = b;
            b = c;
            c = a;
            fa = fb;
            fb = fc;
            fc = fa;
        }

        const tol1 = new MoneyDecimal(2).times('1e-15').times(b.abs()).plus(tol.dividedBy(2));
        const xm = c.minus(b).dividedBy(2);
        if (xm.abs().lessThanOrEqualTo(tol1) || fb.abs().lessThanOrEqualTo(tol)) {
            return b;
        }

        if (e.abs().greaterThanOrEqualTo(tol1) && fa.abs().greaterThan(fb.abs())) {
            const s = fb.dividedBy(fa);
            let p: Decimal;
            let q: Decimal;
            if (a.equals(c)) {
                p = new MoneyDecimal(2).times(xm).times(s);
                q = new MoneyDecimal(1).minus(s);
            } else {
                q = fa.dividedBy(fc);
                const r = fb.dividedBy(fc);
                p = s.times(
                    new MoneyDecimal(2)
                        .times(xm)
                        .times(q)
                        .times(q.minus(r))
                        .minus(b.minus(a).times(r.minus(1))),
                );
                q = q.minus(1).times(r.minus(1)).times(s.minus(1));
            }
            if (p.greaterThan(0)) {
                q = q.negated();
            }
            p = p.abs();
            const minTerm = Decimal.min(
                new MoneyDecimal(3).times(xm).times(q).minus(tol1.times(q).abs()),
                e.times(q).abs(),
            );
            if (new MoneyDecimal(2).times(p).lessThan(minTerm)) {
                e = d;
                d = p.dividedBy(q);
            } else {
                d = xm;
                e = d;
            }
        } else {
            d = xm;
            e = d;
        }

        a = b;
        fa = fb;
        if (d.abs().greaterThan(tol1)) {
            b = b.plus(d);
        } else {
            b = b.plus(xm.greaterThanOrEqualTo(0) ? tol1 : tol1.negated());
        }
        const evaluated = evaluateXnpvLogSpace(b, flows);
        if (!evaluated) {
            return null;
        }
        fb = evaluated.value;
    }

    return null;
}

/**
 * Exact Excel-compatible `XIRR` solver using safeguarded Newton-Raphson from `guess`
 * (honoring Excel's root-near-guess behavior on multiple-root cash flows) with log-space
 * (`u = ln(1 + r)`) Brent fallback across the bracket nearest `guess`.
 *
 * Evaluated in `Decimal.js` to tolerance `<= 1e-12` (exceeding the `<= 1e-8` target).
 *
 * Supported return range: IEEE-754 representable rates `(-1 + Number.EPSILON, ~1e300]`.
 * Throws {@link ExcelFormulaError} (`'#NUM!'` or `'#VALUE!'`) when no representable root exists,
 * cash flows lack sign changes, or inputs are invalid.
 */
export function calculateDealXirr(
    cashFlows: ReadonlyArray<DatedCashFlow>,
    guess = 0.1,
): number {
    if (cashFlows.length < 2) {
        throw new ExcelFormulaError('#NUM!', 'XIRR requires at least two cash flows.');
    }
    let guessDec: Decimal;
    try {
        guessDec = toDecimal(guess, 'guess');
    } catch (err) {
        throw new ExcelFormulaError(
            '#VALUE!',
            err instanceof Error ? err.message : 'Invalid XIRR guess.',
        );
    }
    if (guessDec.lessThanOrEqualTo(-1)) {
        throw new ExcelFormulaError('#NUM!', `XIRR guess must be > -1; got ${guessDec.toString()}.`);
    }

    // Anchor at earliest date for optimal numerical conditioning.
    const sorted = [...cashFlows].sort((a, b) => {
        try {
            return formatUtcDate(a.date).localeCompare(formatUtcDate(b.date));
        } catch (err) {
            throw new ExcelFormulaError(
                '#VALUE!',
                err instanceof Error ? err.message : 'Invalid cash flow date.',
            );
        }
    });
    const { flows } = normalizeCashFlows(sorted, false);

    const hasPos = flows.some((f) => f.amount.greaterThan(0));
    const hasNeg = flows.some((f) => f.amount.lessThan(0));
    if (!hasPos || !hasNeg) {
        throw new ExcelFormulaError(
            '#NUM!',
            'XIRR requires at least one positive and one negative cash flow.',
        );
    }

    // Collapse duplicate dates so degenerate zero-net cases fail cleanly.
    const byDate = new Map<string, Decimal>();
    for (const f of flows) {
        const key = f.dayOffset.toString();
        byDate.set(key, (byDate.get(key) ?? new MoneyDecimal(0)).plus(f.amount));
    }
    const collapsedFlows: NormalizedFlow[] = [...byDate.entries()]
        .filter(([, amt]) => !amt.isZero())
        .map(([offset, amount]) => ({ dayOffset: new MoneyDecimal(offset), amount }))
        .sort((a, b) => a.dayOffset.comparedTo(b.dayOffset));

    if (collapsedFlows.length < 2) {
        throw new ExcelFormulaError(
            '#NUM!',
            'XIRR requires non-zero cash flows on at least two distinct dates.',
        );
    }

    // Re-anchor offsets to the earliest non-zero net date so leading zero-net dates
    // never leave every remaining flow with dayOffset > 0 (where f(u) -> 0 as u -> +inf).
    const minOffset = collapsedFlows[0].dayOffset;
    const anchoredFlows: NormalizedFlow[] = minOffset.isZero()
        ? collapsedFlows
        : collapsedFlows.map((f) => ({
              dayOffset: f.dayOffset.minus(minOffset),
              amount: f.amount,
          }));

    const hasAnchoredPos = anchoredFlows.some((f) => f.amount.greaterThan(0));
    const hasAnchoredNeg = anchoredFlows.some((f) => f.amount.lessThan(0));
    if (!hasAnchoredPos || !hasAnchoredNeg) {
        throw new ExcelFormulaError(
            '#NUM!',
            'XIRR requires at least one positive and one negative net cash flow.',
        );
    }

    const scaleMag = anchoredFlows.reduce(
        (acc, f) => acc.plus(f.amount.abs()),
        new MoneyDecimal(0),
    );
    const fTol = Decimal.max(new MoneyDecimal('1e-12'), scaleMag.times('1e-13'));
    const stepTol = new MoneyDecimal('1e-12');
    const uGuess = new MoneyDecimal(1).plus(guessDec).ln();

    // 1. Try damped Newton-Raphson directly from `uGuess` first so multiple-root streams
    //    converge to the root nearest the caller's guess (matching Excel XIRR semantics).
    let uNewton = uGuess;
    for (let i = 0; i < 60; i++) {
        const evaluated = evaluateXnpvLogSpace(uNewton, anchoredFlows);
        if (!evaluated) break;
        const { value, derivative } = evaluated;
        if (value.abs().lessThanOrEqualTo(fTol)) {
            const rate = logRateToRate(uNewton);
            if (rate === null) {
                throw new ExcelFormulaError(
                    '#NUM!',
                    'XIRR root falls outside representable IEEE-754 number precision (-1, ~1e300].',
                );
            }
            return rate;
        }
        if (derivative.abs().lessThan('1e-30')) break;

        let step = value.dividedBy(derivative);
        // Cap single step size in log space to keep Newton local to the caller's guess.
        const maxStep = new MoneyDecimal(2);
        if (step.abs().greaterThan(maxStep)) {
            step = step.isNegative() ? maxStep.negated() : maxStep;
        }

        const candidateU = uNewton.minus(step);
        const candidateEval = evaluateXnpvLogSpace(candidateU, anchoredFlows);
        if (!candidateEval || !candidateEval.value.isFinite()) break;

        uNewton = candidateU;
        if (step.abs().lessThanOrEqualTo(stepTol) && candidateEval.value.abs().lessThanOrEqualTo(fTol.times(1000))) {
            const rate = logRateToRate(uNewton);
            if (rate === null) {
                throw new ExcelFormulaError(
                    '#NUM!',
                    'XIRR root falls outside representable IEEE-754 number precision (-1, ~1e300].',
                );
            }
            return rate;
        }
    }

    // 2. Fallback: find all sign-change brackets across wide log space and solve the one nearest `uGuess`.
    const brackets = findXirrBracketsLogSpace(anchoredFlows, uGuess);
    if (brackets.length === 0) {
        throw new ExcelFormulaError(
            '#NUM!',
            'XIRR failed to bracket a real root in log-rate space [-80, 100].',
        );
    }

    for (const bracket of brackets) {
        const solvedU = solveBrentLogSpace(anchoredFlows, bracket, stepTol);
        if (solvedU === null) continue;
        const rate = logRateToRate(solvedU);
        if (rate === null) {
            throw new ExcelFormulaError(
                '#NUM!',
                'XIRR root falls outside representable IEEE-754 number precision (-1, ~1e300].',
            );
        }
        return rate;
    }

    throw new ExcelFormulaError('#NUM!', 'XIRR failed to converge within 200 iterations.');
}

/**
 * Compare a multi-year deal/sponsorship paid upfront (with optional upfront discount %)
 * against an installment payment schedule at the organization's annual discount rate.
 */
export function compareUpfrontVsInstallments(
    input: UpfrontVsInstallmentsInput,
): UpfrontVsInstallmentsResult {
    const scale = input.decimalPlaces ?? 2;
    const roundingMode: MoneyRoundingMode = input.roundingMode ?? 'ROUND_HALF_UP';
    const totalGross = roundMoney(input.totalDealGross, scale, roundingMode);
    if (!totalGross.greaterThan(0)) {
        throw new RangeError(`totalDealGross must be positive; got ${totalGross.toString()}.`);
    }

    const discountRate = toDecimal(input.discountRate, 'discountRate');
    if (discountRate.lessThanOrEqualTo(-1)) {
        throw new RangeError(`discountRate must be > -1; got ${discountRate.toString()}.`);
    }

    const upfrontDiscountPct = toDecimal(input.upfrontDiscountPct ?? 0, 'upfrontDiscountPct');
    if (upfrontDiscountPct.isNegative() || upfrontDiscountPct.greaterThanOrEqualTo(1)) {
        throw new RangeError(
            `upfrontDiscountPct must be a fraction in [0, 1); got ${upfrontDiscountPct.toString()}.`,
        );
    }

    const upfrontDateIso = formatUtcDate(input.upfrontDate);
    const installmentSchedule: ExactInstallmentRow[] = Array.isArray(input.installmentSchedule)
        ? [...input.installmentSchedule]
        : buildExactInstallmentSchedule({
              ...(input.installmentSchedule as Omit<ExactInstallmentScheduleInput, 'totalDealGross'>),
              totalDealGross: totalGross,
              decimalPlaces: scale,
              roundingMode,
          });

    if (installmentSchedule.length === 0) {
        throw new RangeError('installmentSchedule must contain at least one installment.');
    }

    const installmentTotal = sumExact(
        installmentSchedule.map((r) => roundMoney(r.amount, scale, roundingMode)),
        scale,
    );
    if (Array.isArray(input.installmentSchedule) && !installmentTotal.equals(totalGross)) {
        throw new RangeError(
            `Supplied installmentSchedule sums to ${installmentTotal.toFixed(scale)}, expected totalDealGross ${totalGross.toFixed(scale)}.`,
        );
    }

    const upfrontAmountExact = totalGross.times(new MoneyDecimal(1).minus(upfrontDiscountPct));
    const upfrontAmount = roundMoney(upfrontAmountExact, scale, roundingMode);
    const upfrontDiscountAmount = subtractExact(totalGross, upfrontAmount, scale);

    const earliestInstallmentDate = installmentSchedule
        .map((r) => formatUtcDate(r.dueDate))
        .sort()[0];
    const valuationDate =
        upfrontDateIso <= earliestInstallmentDate ? upfrontDateIso : earliestInstallmentDate;

    const upfrontFlows: NormalizedFlow[] = [
        {
            dayOffset: new MoneyDecimal(countUtcDaysHalfOpen(valuationDate, upfrontDateIso)),
            amount: upfrontAmountExact,
        },
    ];
    const installmentFlows: NormalizedFlow[] = installmentSchedule.map((r) => ({
        dayOffset: new MoneyDecimal(countUtcDaysHalfOpen(valuationDate, formatUtcDate(r.dueDate))),
        amount: toDecimal(r.amount),
    }));

    const upfrontNpvDec = evaluateXnpvDecimal(discountRate, upfrontFlows);
    const installmentNpvDec = evaluateXnpvDecimal(discountRate, installmentFlows);
    const npvAdvantageDec = upfrontNpvDec.minus(installmentNpvDec);

    // Exact break-even discount fraction (before cent rounding) so that:
    // upfrontAmount(breakEvenDiscount) * (1 + r)^(-(upfrontDate - valuationDate)/365) === installmentNpv.
    const upfrontDayOffset = new MoneyDecimal(countUtcDaysHalfOpen(valuationDate, upfrontDateIso));
    const growthFactor = new MoneyDecimal(1)
        .plus(discountRate)
        .pow(upfrontDayOffset.dividedBy(365));
    const breakEvenUpfrontAmountDec = installmentNpvDec.times(growthFactor);
    const breakEvenDiscountPctDec = new MoneyDecimal(1).minus(
        breakEvenUpfrontAmountDec.dividedBy(totalGross),
    );

    // Buyer perspective delta schedule: pay upfront today (-upfrontAmount), avoid future installments (+installment).
    const deltaByDate = new Map<string, Decimal>();
    deltaByDate.set(
        upfrontDateIso,
        (deltaByDate.get(upfrontDateIso) ?? new MoneyDecimal(0)).minus(upfrontAmount),
    );
    for (const row of installmentSchedule) {
        const d = formatUtcDate(row.dueDate);
        deltaByDate.set(d, (deltaByDate.get(d) ?? new MoneyDecimal(0)).plus(toDecimal(row.amount)));
    }
    const deltaSchedule = [...deltaByDate.entries()]
        .sort(([a], [b]) => a.localeCompare(b))
        .filter(([, amt]) => !amt.isZero())
        .map(([date, amt]) => ({ date, amount: toMoneyNumber(amt, scale, roundingMode) }));

    let impliedFinancingApr: number | null = null;
    if (
        deltaSchedule.length >= 2 &&
        deltaSchedule.some((cf) => cf.amount > 0) &&
        deltaSchedule.some((cf) => cf.amount < 0)
    ) {
        try {
            impliedFinancingApr = calculateDealXirr(deltaSchedule);
        } catch {
            impliedFinancingApr = null;
        }
    }

    // Annualized effective discount yield on upfront cash outlay over weighted-average installment life:
    // (upfrontDiscountAmount / upfrontAmount) / weightedAverageLifeYears.
    let weightedDayNumerator = new MoneyDecimal(0);
    for (const row of installmentSchedule) {
        const daysFromUpfront = new MoneyDecimal(
            countUtcDaysHalfOpen(upfrontDateIso, formatUtcDate(row.dueDate)),
        );
        weightedDayNumerator = weightedDayNumerator.plus(toDecimal(row.amount).times(daysFromUpfront));
    }
    const weightedAvgLifeYears = installmentTotal.isZero()
        ? new MoneyDecimal(0)
        : weightedDayNumerator.dividedBy(installmentTotal).dividedBy(365);
    const effectiveDiscountYield =
        upfrontAmount.greaterThan(0) && weightedAvgLifeYears.greaterThan(0)
            ? upfrontDiscountAmount.dividedBy(upfrontAmount).dividedBy(weightedAvgLifeYears).toNumber()
            : null;

    return {
        discountRate: discountRate.toNumber(),
        upfrontDiscountPct: upfrontDiscountPct.toNumber(),
        valuationDate,
        upfrontDate: upfrontDateIso,
        upfrontAmount: toMoneyNumber(upfrontAmount, scale, roundingMode),
        installmentTotal: toMoneyNumber(installmentTotal, scale, roundingMode),
        upfrontDiscountAmount: toMoneyNumber(upfrontDiscountAmount, scale, roundingMode),
        upfrontNpv: upfrontNpvDec.toNumber(),
        installmentNpv: installmentNpvDec.toNumber(),
        npvAdvantageUpfront: npvAdvantageDec.toNumber(),
        impliedFinancingApr,
        effectiveDiscountYield:
            effectiveDiscountYield !== null && Object.is(effectiveDiscountYield, -0)
                ? 0
                : effectiveDiscountYield,
        breakEvenUpfrontDiscountPct: breakEvenDiscountPctDec.toNumber(),
        breakEvenUpfrontAmount: breakEvenUpfrontAmountDec.toNumber(),
        upfrontSchedule: [{ date: upfrontDateIso, amount: toMoneyNumber(upfrontAmount, scale, roundingMode) }],
        installmentSchedule,
        deltaSchedule,
    };
}
