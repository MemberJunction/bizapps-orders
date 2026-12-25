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
    /** Annualized effective discount yield earned by paying upfront (`null` if degenerate). */
    effectiveDiscountYield: number | null;
    /** Exact upfront discount fraction (`0..1`) where `upfrontNpv === installmentNpv`. */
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

    const inferredCount =
        input.count ?? input.weights?.length ?? input.customDueDates?.length ?? 1;
    const count = Math.floor(inferredCount);
    if (!Number.isInteger(count) || count < 1) {
        throw new RangeError(`Installment count must be at least 1; got ${inferredCount}.`);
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

function normalizeCashFlows(cashFlows: ReadonlyArray<DatedCashFlow>): {
    anchorDate: string;
    flows: NormalizedFlow[];
} {
    if (cashFlows.length === 0) {
        throw new RangeError('cashFlows must contain at least one entry.');
    }
    const anchorDate = formatUtcDate(cashFlows[0].date);
    const flows: NormalizedFlow[] = cashFlows.map((cf, i) => ({
        dayOffset: new MoneyDecimal(countUtcDaysHalfOpen(anchorDate, formatUtcDate(cf.date))),
        amount: toDecimal(cf.amount, `cashFlows[${i}].amount`),
    }));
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

function evaluateXnpvAndDerivativeDecimal(
    rate: Decimal,
    flows: ReadonlyArray<NormalizedFlow>,
): { value: Decimal; derivative: Decimal } {
    const base = new MoneyDecimal(1).plus(rate);
    const year = new MoneyDecimal(365);
    let value = new MoneyDecimal(0);
    let derivative = new MoneyDecimal(0);

    for (const cf of flows) {
        const exponent = cf.dayOffset.dividedBy(year);
        if (exponent.isZero()) {
            value = value.plus(cf.amount);
        } else {
            const discount = base.pow(exponent);
            const pv = cf.amount.dividedBy(discount);
            value = value.plus(pv);
            derivative = derivative.minus(pv.times(exponent).dividedBy(base));
        }
    }
    return { value, derivative };
}

/**
 * Exact Excel-compatible `XNPV` using ACT/365F day counting and `Decimal.js` arithmetic.
 *
 * `XNPV(r, flows) = sum(CF_i / (1 + r)^((d_i - d_0) / 365))`
 */
export function calculateDealXnpv(
    annualDiscountRate: DecimalInput,
    cashFlows: ReadonlyArray<DatedCashFlow>,
): number {
    const rate = toDecimal(annualDiscountRate, 'annualDiscountRate');
    if (rate.lessThanOrEqualTo(-1)) {
        throw new RangeError(`annualDiscountRate must be > -1; got ${rate.toString()}.`);
    }
    const { flows } = normalizeCashFlows(cashFlows);
    const npv = evaluateXnpvDecimal(rate, flows);
    const num = npv.toNumber();
    return Object.is(num, -0) ? 0 : num;
}

function findXirrBracket(
    flows: ReadonlyArray<NormalizedFlow>,
    initialGuess: Decimal,
): { low: Decimal; high: Decimal; fLow: Decimal; fHigh: Decimal } | null {
    const candidates: Decimal[] = [
        new MoneyDecimal(-0.9999),
        new MoneyDecimal(-0.99),
        new MoneyDecimal(-0.9),
        new MoneyDecimal(-0.75),
        new MoneyDecimal(-0.5),
        new MoneyDecimal(-0.25),
        new MoneyDecimal(-0.1),
        new MoneyDecimal(0),
        initialGuess,
        new MoneyDecimal(0.05),
        new MoneyDecimal(0.1),
        new MoneyDecimal(0.25),
        new MoneyDecimal(0.5),
        new MoneyDecimal(1),
        new MoneyDecimal(2),
        new MoneyDecimal(5),
        new MoneyDecimal(10),
        new MoneyDecimal(25),
        new MoneyDecimal(50),
        new MoneyDecimal(100),
        new MoneyDecimal(500),
        new MoneyDecimal(1000),
    ]
        .filter((r) => r.greaterThan(-1))
        .sort((a, b) => a.comparedTo(b));

    let prevR = candidates[0];
    let prevF = evaluateXnpvDecimal(prevR, flows);
    if (prevF.isZero()) {
        return { low: prevR, high: prevR, fLow: prevF, fHigh: prevF };
    }

    for (let i = 1; i < candidates.length; i++) {
        const curR = candidates[i];
        if (curR.equals(prevR)) continue;
        const curF = evaluateXnpvDecimal(curR, flows);
        if (curF.isZero()) {
            return { low: curR, high: curR, fLow: curF, fHigh: curF };
        }
        if (prevF.isNegative() !== curF.isNegative()) {
            return { low: prevR, high: curR, fLow: prevF, fHigh: curF };
        }
        prevR = curR;
        prevF = curF;
    }

    return null;
}

/**
 * Exact Excel-compatible `XIRR` solver using hybrid safeguarded Newton-Raphson + Brent's method
 * evaluated in `Decimal.js` to tolerance `<= 1e-12` (exceeding the `<= 1e-8` target).
 *
 * Requires at least one positive and one negative cash flow.
 */
export function calculateDealXirr(
    cashFlows: ReadonlyArray<DatedCashFlow>,
    guess = 0.1,
): number {
    if (cashFlows.length < 2) {
        throw new RangeError('XIRR requires at least two cash flows.');
    }
    const guessDec = toDecimal(guess, 'guess');
    if (guessDec.lessThanOrEqualTo(-1)) {
        throw new RangeError(`XIRR guess must be > -1; got ${guessDec.toString()}.`);
    }

    // Anchor at earliest date for optimal numerical conditioning.
    const sorted = [...cashFlows].sort((a, b) =>
        formatUtcDate(a.date).localeCompare(formatUtcDate(b.date)),
    );
    const { flows } = normalizeCashFlows(sorted);

    const hasPos = flows.some((f) => f.amount.greaterThan(0));
    const hasNeg = flows.some((f) => f.amount.lessThan(0));
    if (!hasPos || !hasNeg) {
        throw new RangeError('XIRR requires at least one positive and one negative cash flow.');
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
        throw new RangeError('XIRR requires non-zero cash flows on at least two distinct dates.');
    }

    const tol = new MoneyDecimal('1e-12');
    const bracket = findXirrBracket(collapsedFlows, guessDec);
    if (!bracket) {
        throw new Error('XIRR failed to bracket a real root in (-0.9999, 1000].');
    }
    if (bracket.low.equals(bracket.high)) {
        const num = bracket.low.toNumber();
        return Object.is(num, -0) ? 0 : num;
    }

    // Brent's method with exact Decimal evaluations.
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

    // Try a quick safeguarded Newton pass from midpoint/guess if inside bracket to converge fast.
    let newtonRate = guessDec.greaterThan(Decimal.min(a, b)) && guessDec.lessThan(Decimal.max(a, b))
        ? guessDec
        : a.plus(b).dividedBy(2);
    for (let i = 0; i < 20; i++) {
        const { value, derivative } = evaluateXnpvAndDerivativeDecimal(newtonRate, collapsedFlows);
        if (value.abs().lessThanOrEqualTo(tol)) {
            const num = newtonRate.toNumber();
            return Object.is(num, -0) ? 0 : num;
        }
        if (derivative.abs().lessThan('1e-24')) break;
        const next = newtonRate.minus(value.dividedBy(derivative));
        const minB = Decimal.min(a, b);
        const maxB = Decimal.max(a, b);
        if (next.lessThanOrEqualTo(minB) || next.greaterThanOrEqualTo(maxB)) break;
        const step = next.minus(newtonRate).abs();
        newtonRate = next;
        if (step.lessThanOrEqualTo(tol)) {
            const check = evaluateXnpvDecimal(newtonRate, collapsedFlows);
            if (check.abs().lessThanOrEqualTo(new MoneyDecimal('1e-9'))) {
                const num = newtonRate.toNumber();
                return Object.is(num, -0) ? 0 : num;
            }
        }
    }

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
            const num = b.toNumber();
            return Object.is(num, -0) ? 0 : num;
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
        fb = evaluateXnpvDecimal(b, collapsedFlows);
    }

    throw new Error(`XIRR failed to converge within ${maxIter} iterations.`);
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
        installmentSchedule.map((r) => r.amount),
        scale,
    );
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
        effectiveDiscountYield: impliedFinancingApr,
        breakEvenUpfrontDiscountPct: breakEvenDiscountPctDec.toNumber(),
        breakEvenUpfrontAmount: breakEvenUpfrontAmountDec.toNumber(),
        upfrontSchedule: [{ date: upfrontDateIso, amount: toMoneyNumber(upfrontAmount, scale, roundingMode) }],
        installmentSchedule,
        deltaSchedule,
    };
}
