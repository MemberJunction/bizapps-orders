/**
 * Exact fixed-precision monetary arithmetic and UTC calendar-day helpers.
 *
 * All calculations use `Decimal.js` (configured at 40 significant digits) so
 * IEEE-754 binary64 rounding drift (such as `0.1 + 0.2 !== 0.3` or
 * `13260.0325 - 9049.065 === 4210.967499999999`) can never enter proration,
 * installment schedules, deal valuation, or deferred-revenue schedules.
 *
 * Browser- and server-safe: zero database, provider, or Node-only imports.
 *
 * @module @mj-biz-apps/orders-entities
 */
import Decimal from 'decimal.js';

/** High-precision Decimal constructor used across all financial math modules. */
export const MoneyDecimal = Decimal.clone({
    precision: 40,
    rounding: Decimal.ROUND_HALF_UP,
    toExpNeg: -18,
    toExpPos: 30,
});

/** Accepted exact numeric input for financial helpers. */
export type DecimalInput = Decimal | string | number;

/** Accepted calendar date input (ISO `YYYY-MM-DD`, ISO timestamp string, or `Date`). */
export type CalendarDateInput = Date | string;

/** Rounding policies supported by monetary rounding helpers. */
export type MoneyRoundingMode = 'ROUND_HALF_UP' | 'ROUND_HALF_EVEN';

/** Options controlling penny-conserving allocation. */
export interface AllocateExactMoneyOptions {
    /** Number of fractional currency digits (default: 2 for cents). */
    decimalPlaces?: number;
    /** Rounding mode used when normalizing `total` to currency scale (default: ROUND_HALF_UP). */
    roundingMode?: MoneyRoundingMode;
}

const MS_PER_UTC_DAY = 86_400_000;
const ISO_DATE_PREFIX = /^(\d{4})-(\d{2})-(\d{2})(?:$|T)/;

function resolveRounding(mode: MoneyRoundingMode = 'ROUND_HALF_UP'): Decimal.Rounding {
    return mode === 'ROUND_HALF_EVEN' ? Decimal.ROUND_HALF_EVEN : Decimal.ROUND_HALF_UP;
}

function validateDecimalPlaces(decimalPlaces: number): number {
    if (!Number.isInteger(decimalPlaces) || decimalPlaces < 0 || decimalPlaces > 10) {
        throw new RangeError(`decimalPlaces must be an integer between 0 and 10; got ${decimalPlaces}.`);
    }
    return decimalPlaces;
}

/**
 * Convert a `Decimal`, numeric string, or finite `number` into a high-precision `MoneyDecimal`.
 * Rejects `NaN`, `Infinity`, empty strings, and malformed numeric text.
 */
export function toDecimal(value: DecimalInput, label = 'value'): Decimal {
    if (value instanceof Decimal) {
        if (!value.isFinite()) {
            throw new RangeError(`${label} must be finite; got ${value.toString()}.`);
        }
        return new MoneyDecimal(value.toString());
    }
    if (typeof value === 'number') {
        if (!Number.isFinite(value)) {
            throw new RangeError(`${label} must be a finite number; got ${String(value)}.`);
        }
        return new MoneyDecimal(value);
    }
    if (typeof value === 'string') {
        const trimmed = value.trim();
        if (trimmed.length === 0) {
            throw new RangeError(`${label} must not be empty.`);
        }
        let parsed: Decimal;
        try {
            parsed = new MoneyDecimal(trimmed);
        } catch {
            throw new RangeError(`${label} is not a valid decimal string: '${value}'.`);
        }
        if (!parsed.isFinite()) {
            throw new RangeError(`${label} must be finite; got '${value}'.`);
        }
        return parsed;
    }
    throw new TypeError(`${label} must be a Decimal, string, or number.`);
}

/**
 * Round a value to exact currency scale using `Decimal.js` (default: 2 decimal places, HALF_UP).
 */
export function roundMoney(
    value: DecimalInput,
    decimalPlaces = 2,
    roundingMode: MoneyRoundingMode = 'ROUND_HALF_UP',
): Decimal {
    const scale = validateDecimalPlaces(decimalPlaces);
    const rounded = toDecimal(value, 'amount').toDecimalPlaces(scale, resolveRounding(roundingMode));
    return rounded.isZero() ? new MoneyDecimal(0) : rounded;
}

/**
 * Convert a `DecimalInput` to a rounded JavaScript `number` free of `-0`.
 */
export function toMoneyNumber(
    value: DecimalInput,
    decimalPlaces = 2,
    roundingMode: MoneyRoundingMode = 'ROUND_HALF_UP',
): number {
    const rounded = roundMoney(value, decimalPlaces, roundingMode);
    const num = rounded.toNumber();
    return Object.is(num, -0) ? 0 : num;
}

/**
 * Sum a list of values exactly using `Decimal.js`, optionally rounding at the end.
 */
export function sumExact(values: ReadonlyArray<DecimalInput>, decimalPlaces?: number): Decimal {
    let total = new MoneyDecimal(0);
    for (let i = 0; i < values.length; i++) {
        total = total.plus(toDecimal(values[i], `values[${i}]`));
    }
    if (decimalPlaces !== undefined) {
        return roundMoney(total, decimalPlaces);
    }
    return total;
}

/**
 * Subtract two values exactly using `Decimal.js`, optionally rounding to `decimalPlaces`.
 */
export function subtractExact(
    left: DecimalInput,
    right: DecimalInput,
    decimalPlaces?: number,
): Decimal {
    const diff = toDecimal(left, 'left').minus(toDecimal(right, 'right'));
    return decimalPlaces !== undefined ? roundMoney(diff, decimalPlaces) : diff;
}

/**
 * Allocate `total` across `weights` using the exact largest-remainder method in `Decimal.js`.
 *
 * Guarantees `SUM(parts) === roundMoney(total, decimalPlaces)` down to the exact minor unit
 * (`$0.01` when `decimalPlaces = 2`).
 *
 * - Negative totals are allocated symmetrically on magnitude and negated back so refunds,
 *   downgrades, and credit memos conserve every penny identically to charges.
 * - All-zero weights fall back to an equal split across all slots.
 * - Ties break deterministically toward the earlier index.
 */
export function allocateExactMoneyDecimal(
    total: DecimalInput,
    weights: ReadonlyArray<DecimalInput>,
    options: AllocateExactMoneyOptions = {},
): Decimal[] {
    const scale = validateDecimalPlaces(options.decimalPlaces ?? 2);
    const roundingMode = options.roundingMode ?? 'ROUND_HALF_UP';
    const roundedTotal = roundMoney(total, scale, roundingMode);
    const n = weights.length;

    if (n === 0) {
        if (roundedTotal.isZero()) {
            return [];
        }
        throw new RangeError(
            `Cannot allocate non-zero total ${roundedTotal.toFixed(scale)} across zero weights.`,
        );
    }

    const factor = new MoneyDecimal(10).pow(scale);
    const isNegative = roundedTotal.isNegative();
    const totalMinor = roundedTotal.abs().times(factor).toDecimalPlaces(0, Decimal.ROUND_HALF_UP);

    if (totalMinor.isZero()) {
        return weights.map(() => new MoneyDecimal(0));
    }

    const decWeights: Decimal[] = [];
    let weightSum = new MoneyDecimal(0);
    for (let i = 0; i < n; i++) {
        const w = toDecimal(weights[i], `weights[${i}]`);
        if (w.isNegative()) {
            throw new RangeError(`Allocation weight at index ${i} must be non-negative; got ${w.toString()}.`);
        }
        decWeights.push(w);
        weightSum = weightSum.plus(w);
    }

    const effectiveWeights = weightSum.isZero() ? decWeights.map(() => new MoneyDecimal(1)) : decWeights;
    const effectiveSum = weightSum.isZero() ? new MoneyDecimal(n) : weightSum;

    const floors: Decimal[] = [];
    const remainders: Array<{ index: number; remainder: Decimal }> = [];
    let floorSum = new MoneyDecimal(0);

    for (let i = 0; i < n; i++) {
        const exactMinor = totalMinor.times(effectiveWeights[i]).dividedBy(effectiveSum);
        const floored = exactMinor.floor();
        const remainder = exactMinor.minus(floored);
        floors.push(floored);
        floorSum = floorSum.plus(floored);
        remainders.push({ index: i, remainder });
    }

    let remainingUnits = totalMinor.minus(floorSum).toNumber();
    remainders.sort((a, b) => {
        const cmp = b.remainder.comparedTo(a.remainder);
        return cmp !== 0 ? cmp : a.index - b.index;
    });

    const allocatedMinor = floors.map((v) => new MoneyDecimal(v));
    for (let k = 0; k < remainders.length && remainingUnits > 0; k++) {
        const idx = remainders[k].index;
        allocatedMinor[idx] = allocatedMinor[idx].plus(1);
        remainingUnits -= 1;
    }

    return allocatedMinor.map((minor) => {
        const signed = isNegative && !minor.isZero() ? minor.negated() : minor;
        const result = signed.dividedBy(factor);
        return result.isZero() ? new MoneyDecimal(0) : result;
    });
}

/**
 * Convenience wrapper around {@link allocateExactMoneyDecimal} returning exact rounded `number[]`.
 */
export function allocateExactMoney(
    total: DecimalInput,
    weights: ReadonlyArray<DecimalInput>,
    options: AllocateExactMoneyOptions = {},
): number[] {
    return allocateExactMoneyDecimal(total, weights, options).map((d) => {
        const num = d.toNumber();
        return Object.is(num, -0) ? 0 : num;
    });
}

/**
 * Parse a calendar date input to a UTC midnight `Date`.
 *
 * Accepts `YYYY-MM-DD`, ISO timestamps (`YYYY-MM-DDT...`), or `Date` instances.
 * Throws on invalid calendar dates such as `'2025-02-29'` or `'not-a-date'`.
 */
export function parseUtcDate(input: CalendarDateInput, label = 'date'): Date {
    if (input instanceof Date) {
        if (Number.isNaN(input.getTime())) {
            throw new RangeError(`${label} is an invalid Date.`);
        }
        return new Date(Date.UTC(input.getUTCFullYear(), input.getUTCMonth(), input.getUTCDate()));
    }

    if (typeof input === 'string') {
        const trimmed = input.trim();
        const match = ISO_DATE_PREFIX.exec(trimmed);
        if (match) {
            const year = Number(match[1]);
            const month = Number(match[2]);
            const day = Number(match[3]);
            const candidate = new Date(Date.UTC(year, month - 1, day));
            if (
                candidate.getUTCFullYear() !== year ||
                candidate.getUTCMonth() !== month - 1 ||
                candidate.getUTCDate() !== day
            ) {
                throw new RangeError(`${label} is not a real calendar date: '${input}'.`);
            }
            return candidate;
        }
        const parsed = new Date(trimmed);
        if (Number.isNaN(parsed.getTime())) {
            throw new RangeError(`${label} cannot be parsed as a date: '${input}'.`);
        }
        return new Date(Date.UTC(parsed.getUTCFullYear(), parsed.getUTCMonth(), parsed.getUTCDate()));
    }

    throw new TypeError(`${label} must be a Date or ISO date string.`);
}

/** Format a UTC date as `YYYY-MM-DD`. */
export function formatUtcDate(date: CalendarDateInput): string {
    const utc = parseUtcDate(date);
    const y = String(utc.getUTCFullYear()).padStart(4, '0');
    const m = String(utc.getUTCMonth() + 1).padStart(2, '0');
    const d = String(utc.getUTCDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
}

/** True when `year` is a Gregorian leap year (has Feb 29). */
export function isLeapYearUtc(year: number): boolean {
    if (!Number.isInteger(year)) {
        throw new RangeError(`year must be an integer; got ${year}.`);
    }
    return (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
}

/** Add an integer number of UTC calendar days and return `YYYY-MM-DD`. */
export function addUtcDays(date: CalendarDateInput, days: number): string {
    if (!Number.isInteger(days)) {
        throw new RangeError(`days must be an integer; got ${days}.`);
    }
    const utc = parseUtcDate(date);
    const shifted = new Date(utc.getTime() + days * MS_PER_UTC_DAY);
    return formatUtcDate(shifted);
}

/**
 * Add an integer number of UTC calendar months, clamping to the target month's last day
 * (e.g., `2024-01-31` + 1 month -> `2024-02-29`; `2025-01-31` + 1 month -> `2025-02-28`).
 */
export function addUtcMonths(date: CalendarDateInput, months: number): string {
    if (!Number.isInteger(months)) {
        throw new RangeError(`months must be an integer; got ${months}.`);
    }
    const utc = parseUtcDate(date);
    const day = utc.getUTCDate();
    const targetFirst = new Date(Date.UTC(utc.getUTCFullYear(), utc.getUTCMonth() + months, 1));
    const lastDay = new Date(Date.UTC(targetFirst.getUTCFullYear(), targetFirst.getUTCMonth() + 1, 0)).getUTCDate();
    targetFirst.setUTCDate(Math.min(day, lastDay));
    return formatUtcDate(targetFirst);
}

/**
 * Count exact UTC calendar days in the half-open interval `[start, end)`.
 *
 * - Leap-year aware (e.g., `2024-01-01` to `2025-01-01` = 366; `2025-01-01` to `2026-01-01` = 365).
 * - Returns `0` when `start === end`.
 * - Returns a negative integer when `end < start`.
 */
export function countUtcDaysHalfOpen(start: CalendarDateInput, end: CalendarDateInput): number {
    const startUtc = parseUtcDate(start, 'start');
    const endUtc = parseUtcDate(end, 'end');
    return Math.round((endUtc.getTime() - startUtc.getTime()) / MS_PER_UTC_DAY);
}

/**
 * Count exact UTC calendar days in the inclusive interval `[start, end]`.
 *
 * - Leap-year aware (e.g., `2024-01-01` to `2024-12-31` = 366; `2025-01-01` to `2025-12-31` = 365).
 * - Returns `1` when `start === end`.
 * - Returns `0` when `end < start`.
 */
export function countUtcDaysInclusive(start: CalendarDateInput, end: CalendarDateInput): number {
    const diff = countUtcDaysHalfOpen(start, end);
    return diff < 0 ? 0 : diff + 1;
}

/**
 * Count whole calendar months spanned by `[start, end]` in UTC, minimum 1.
 * Matches `EvenOverTimeDriver.MonthSpan` in `RevenueRecognition.ts`.
 */
export function countUtcMonthSpan(start: CalendarDateInput, end: CalendarDateInput): number {
    const startUtc = parseUtcDate(start, 'start');
    const endUtc = parseUtcDate(end, 'end');
    const months =
        (endUtc.getUTCFullYear() - startUtc.getUTCFullYear()) * 12 +
        (endUtc.getUTCMonth() - startUtc.getUTCMonth());
    return Math.max(1, months + (endUtc.getUTCDate() >= startUtc.getUTCDate() ? 1 : 0));
}
