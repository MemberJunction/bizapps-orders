/**
 * Order -> Deferred-Revenue Schedule Bridge (Accounting ASC 606 & FP&A 13-week compatible).
 *
 * Pure, exact `Decimal.js` contract and builder turning Order header + line metadata
 * (and optional installment schedule rows) into:
 *   1. `accountingAsc606Schedule`: period-by-period recognition schedule + penny-balanced
 *      Deferred Revenue release journal-entry drafts where EVERY period satisfies
 *      `SUM(debits) === SUM(credits)` to exact `$0.00`.
 *   2. `fpnaCashFlowForecastLines`: dated cash-inflow forecast lines tied to the exact
 *      installment schedule (or booking date) for `bizapps-fpna` liquidity forecasting.
 *   3. `deferredRevenueRollForward`: per-period roll-forward proving
 *      `openingDeferred + bookingsAdded - revenueRecognized === endingDeferred`
 *      and `endingDeferred === $0.00` at contract end.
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

/** Supported ASC 606 revenue recognition patterns for the bridge. */
export type BridgeRecognitionMethod =
    | 'ratable-daily'
    | 'ratable-monthly'
    | 'point-in-time'
    | 'milestone';

/** Source classification compatible with `bizapps-fpna` cash-flow forecast lines. */
export type FpnaCashFlowSourceType =
    | 'OrderInstallment'
    | 'SubscriptionRenewal'
    | 'UpfrontBooking';

/** Optional GL dimension tag carried onto generated JE draft lines. */
export interface BridgeDimensionTag {
    dimensionId: string;
    dimensionValueId: string;
}

/** Custom milestone tranche for `'milestone'` recognition lines. */
export interface BridgeMilestoneTranche {
    date: CalendarDateInput;
    /** Explicit amount (takes precedence over `weight` when supplied). */
    amount?: DecimalInput;
    /** Relative weight when splitting line net amount across milestones. */
    weight?: DecimalInput;
    label?: string;
}

/** Precomputed exact recognition slice (used by server adapters bridging `RevRecSchedule`). */
export interface PrecomputedRecognitionSlice {
    periodStart: CalendarDateInput;
    periodEnd: CalendarDateInput;
    recognitionDate: CalendarDateInput;
    amount: DecimalInput;
}

/** One order line passed into {@link buildOrderDeferredRevenueBridge}. */
export interface BridgeOrderLineInput {
    orderLineId: string;
    lineNumber?: number;
    description?: string;
    /** Net revenue amount to recognize (after discount, before tax). */
    netAmount: DecimalInput;
    /** Gross invoiceable amount (including tax/charges; defaults to `netAmount`). */
    grossAmount?: DecimalInput;
    servicePeriodStart?: CalendarDateInput | null;
    servicePeriodEnd?: CalendarDateInput | null;
    recognitionMethod: BridgeRecognitionMethod;
    /** Months per recognition slice for `'ratable-monthly'` (default: 1). */
    cadenceMonths?: number;
    /** Explicit milestone recognition date (defaults to `servicePeriodEnd ?? bookingDate`). */
    milestoneDate?: CalendarDateInput;
    /** Multi-milestone definition for `'milestone'` recognition. */
    milestones?: ReadonlyArray<BridgeMilestoneTranche>;
    /** GL account ID for Deferred Revenue (liability). */
    deferredRevenueAccountId: string;
    /** GL account ID for Revenue / Sales. */
    revenueAccountId: string;
    /** Optional Accounts Receivable GL account ID (emitted on `LineRecognitionSchedule` when provided). */
    arAccountId?: string;
    /** Optional GL dimension tags copied to every JE line produced for this order line. */
    dimensions?: ReadonlyArray<BridgeDimensionTag>;
    /** Optional Subscription Term ID for downstream lineage. */
    subscriptionTermId?: string;
    /**
     * Whether revenue parks in Deferred Revenue before release.
     * Defaults to `true` for `'ratable-daily'`, `'ratable-monthly'`, `'milestone'`,
     * and `false` for `'point-in-time'`.
     */
    isDeferred?: boolean;
    /**
     * Optional precomputed recognition slices (e.g., from `RevenueRecognitionDriver.BuildSchedule`).
     * When provided, these exact slices are used directly instead of regenerating periods.
     */
    precomputedSlices?: ReadonlyArray<PrecomputedRecognitionSlice>;
}

/** Optional payment/installment schedule row driving FP&A cash-inflow forecast lines. */
export interface BridgeInstallmentRowInput {
    installmentNumber?: number;
    dueDate: CalendarDateInput;
    amount: DecimalInput;
    probabilityWeight?: DecimalInput;
    sourceType?: FpnaCashFlowSourceType;
}

/** Input contract for {@link buildOrderDeferredRevenueBridge}. */
export interface OrderDeferredRevenueBridgeInput {
    orderId: string;
    companyId: string;
    orderNumber?: string;
    currencyCode?: string;
    bookingDate: CalendarDateInput;
    lines: ReadonlyArray<BridgeOrderLineInput>;
    installmentSchedule?: ReadonlyArray<BridgeInstallmentRowInput>;
    /** Default probability weight applied to cash-flow forecast lines (default: `1`). */
    defaultProbabilityWeight?: DecimalInput;
    /** Default sourceType for generated cash-flow forecast lines. */
    sourceType?: FpnaCashFlowSourceType;
    /** Currency fractional digits (default: `2`). */
    decimalPlaces?: number;
    /** Currency rounding policy (default: `'ROUND_HALF_UP'`). */
    roundingMode?: MoneyRoundingMode;
}

/** One line's exact recognition slice for a single period. */
export interface LineRecognitionSlice {
    orderLineId: string;
    lineNumber?: number;
    subscriptionTermId?: string;
    periodKey: string;
    periodStart: string;
    periodEnd: string;
    recognitionDate: string;
    amount: number;
    amountExact: string;
    isDeferred: boolean;
    deferredRevenueAccountId: string;
    revenueAccountId: string;
    dimensions?: ReadonlyArray<BridgeDimensionTag>;
    memo: string;
}

/** Per-line recognition schedule summary proving exact conservation. */
export interface LineRecognitionSchedule {
    orderLineId: string;
    lineNumber?: number;
    recognitionMethod: BridgeRecognitionMethod;
    isDeferred: boolean;
    deferredRevenueAccountId: string;
    revenueAccountId: string;
    arAccountId?: string;
    netAmount: number;
    scheduledTotal: number;
    variance: number;
    slices: LineRecognitionSlice[];
}

/** One line inside an ASC 606 Deferred Revenue release journal-entry draft. */
export interface Asc606JournalEntryLineDraft {
    glAccountId: string;
    debitAmount: number;
    creditAmount: number;
    memo: string;
    orderLineId: string;
    subscriptionTermId?: string;
    dimensions?: ReadonlyArray<BridgeDimensionTag>;
}

/** One penny-balanced journal-entry draft ready for `bizapps-accounting` ingestion. */
export interface Asc606JournalEntryDraft {
    effectiveDate: string;
    periodKey: string;
    periodStart: string;
    periodEnd: string;
    entryType: 'RevenueRecognition';
    orderId: string;
    companyId: string;
    currencyCode: string;
    memo: string;
    lines: Asc606JournalEntryLineDraft[];
    totalDebits: number;
    totalCredits: number;
    isBalanced: boolean;
}

/** One aggregated period in the Accounting ASC 606 schedule. */
export interface Asc606SchedulePeriod {
    periodKey: string;
    periodStart: string;
    periodEnd: string;
    recognitionDate: string;
    totalRecognizedAmount: number;
    deferredReleasedAmount: number;
    pointInTimeAmount: number;
    slices: LineRecognitionSlice[];
}

/** Complete Accounting ASC 606 bridge output. */
export interface AccountingAsc606Schedule {
    periods: Asc606SchedulePeriod[];
    journalEntryDrafts: Asc606JournalEntryDraft[];
    totalScheduledRecognition: number;
    totalDeferredBooked: number;
    allEntriesBalanced: boolean;
}

/** Dated cash-inflow line compatible with `bizapps-fpna` 13-week & multi-quarter forecasting. */
export interface FpnaCashFlowForecastLine {
    expectedCashDate: string;
    amount: number;
    sourceType: FpnaCashFlowSourceType;
    originOrderId: string;
    companyId: string;
    probabilityWeight: number;
    weightedAmount: number;
    installmentNumber?: number;
}

/** Deferred-revenue roll-forward summary row for one period. */
export interface DeferredRevenueRollForwardRow {
    periodKey: string;
    periodStart: string;
    periodEnd: string;
    openingDeferred: number;
    bookingsAdded: number;
    revenueRecognized: number;
    endingDeferred: number;
}

/** Output contract returned by {@link buildOrderDeferredRevenueBridge}. */
export interface OrderDeferredRevenueBridgeResult {
    orderId: string;
    companyId: string;
    orderNumber?: string;
    currencyCode: string;
    bookingDate: string;
    totalOrderNetAmount: number;
    totalOrderGrossAmount: number;
    lineSchedules: LineRecognitionSchedule[];
    accountingAsc606Schedule: AccountingAsc606Schedule;
    fpnaCashFlowForecastLines: FpnaCashFlowForecastLine[];
    deferredRevenueRollForward: DeferredRevenueRollForwardRow[];
}

function periodKeyOf(isoDate: string): string {
    return isoDate.slice(0, 7);
}

function monthBoundsOf(periodKey: string): { start: string; end: string } {
    const [year, month] = periodKey.split('-').map(Number);
    const start = `${year.toString().padStart(4, '0')}-${month.toString().padStart(2, '0')}-01`;
    const lastDay = new Date(Date.UTC(year, month, 0)).getUTCDate();
    const end = `${year.toString().padStart(4, '0')}-${month.toString().padStart(2, '0')}-${String(lastDay).padStart(2, '0')}`;
    return { start, end };
}

function buildRatableDailyPeriods(
    startIso: string,
    endIso: string,
): Array<{ periodStart: string; periodEnd: string; recognitionDate: string; days: number }> {
    const total = countUtcDaysInclusive(startIso, endIso);
    if (total <= 0) {
        throw new RangeError(`Service period end (${endIso}) must be on or after start (${startIso}).`);
    }

    const buckets: Array<{ periodStart: string; periodEnd: string; recognitionDate: string; days: number }> = [];
    let cursor = startIso;
    while (cursor <= endIso) {
        const key = periodKeyOf(cursor);
        const { end: monthEnd } = monthBoundsOf(key);
        const sliceEnd = monthEnd < endIso ? monthEnd : endIso;
        buckets.push({
            periodStart: cursor,
            periodEnd: sliceEnd,
            recognitionDate: sliceEnd,
            days: countUtcDaysInclusive(cursor, sliceEnd),
        });
        cursor = addUtcDays(sliceEnd, 1);
    }
    return buckets;
}

/**
 * Decimal scale supported by shipped revenue recognition drivers (`EvenOverTimeDriver.AllocateEvenly`).
 */
const SHIPPED_DRIVER_DECIMAL_PLACES = 2;

/**
 * Split `total` evenly across `periodCount` slices, front-loading the entire rounding
 * remainder into the first slice to match `EvenOverTimeDriver.AllocateEvenly` in
 * `packages/CoreEntitiesServer/src/RevenueRecognition.ts`.
 *
 * Always computes on magnitude (`abs(total)`) and negates back for negative lines, matching
 * `OrderJournalEntryFactory.ts` (which runs drivers on `Math.abs(LineTotalNet)` and mirrors
 * reversals).
 *
 * Accepted Decimal-only exception (driver parity at 2 decimals only): under `ROUND_HALF_UP`
 * at `scale === SHIPPED_DRIVER_DECIMAL_PLACES` (2) and within IEEE-754 safe integer range, the
 * per-period base intentionally uses float64
 * `Math.round((absFloat / periodCount + Number.EPSILON) * factor) / factor` to replicate
 * `EvenOverTimeDriver.AllocateEvenly`'s `money(amount / periods)` exactly, including IEEE-754
 * half-cent ties where exact Decimal rounding diverges (e.g., `$1024.86 / 12` -> `85.46` + 11 × `85.40`,
 * `$4.27 / 2` -> `2.14`, `2.13`). Because shipped drivers only run at 2 decimal places, every
 * other scale (and every non-`ROUND_HALF_UP` mode) uses exact `Decimal.js`
 * `roundMoney(absTotal.dividedBy(periodCount), scale, roundingMode)`. The front-loaded first
 * slice and total conservation always remain exact in `Decimal.js`
 * (`first = absTotal - base × (n - 1)`).
 */
function allocateEvenlyFrontLoadedDecimal(
    total: Decimal,
    periodCount: number,
    scale: number,
    roundingMode: MoneyRoundingMode,
): Decimal[] {
    if (periodCount <= 0) return [];
    const roundedTotal = roundMoney(total, scale, roundingMode);
    if (periodCount === 1) return [roundedTotal];

    const isNegative = roundedTotal.isNegative();
    const absTotal = roundedTotal.abs();

    let base: Decimal;
    if (roundingMode === 'ROUND_HALF_UP' && scale === SHIPPED_DRIVER_DECIMAL_PLACES) {
        const factor = 10 ** scale;
        const absFloat = absTotal.toNumber();
        const rawScaled = (absFloat / periodCount + Number.EPSILON) * factor;
        base =
            Number.isFinite(rawScaled) && Math.abs(rawScaled) <= Number.MAX_SAFE_INTEGER
                ? new MoneyDecimal(Math.round(rawScaled)).dividedBy(factor)
                : roundMoney(absTotal.dividedBy(periodCount), scale, roundingMode);
    } else {
        base = roundMoney(absTotal.dividedBy(periodCount), scale, roundingMode);
    }

    const first = roundMoney(absTotal.minus(base.times(periodCount - 1)), scale, roundingMode);
    const out: Decimal[] = new Array<Decimal>(periodCount).fill(base);
    out[0] = first;

    if (!isNegative) {
        return out;
    }
    return out.map((value) => (value.isZero() ? new MoneyDecimal(0) : value.negated()));
}

function buildRatableMonthlyPeriods(
    startIso: string,
    endIso: string,
    cadenceMonths: number,
    orderLineId: string,
): Array<{ periodStart: string; periodEnd: string; recognitionDate: string }> {
    if (!Number.isInteger(cadenceMonths) || cadenceMonths < 1) {
        throw new RangeError(
            `Order line '${orderLineId}': cadenceMonths must be a positive integer; got ${String(cadenceMonths)}.`,
        );
    }
    const step = cadenceMonths;
    const span = countUtcMonthSpan(startIso, endIso);
    const count = Math.max(1, Math.ceil(span / step));
    const periods: Array<{ periodStart: string; periodEnd: string; recognitionDate: string }> = [];
    for (let i = 0; i < count; i++) {
        const periodStart = addUtcMonths(startIso, i * step);
        const nextStart = addUtcMonths(startIso, (i + 1) * step);
        const periodEnd = i === count - 1 ? endIso : addUtcDays(nextStart, -1);
        periods.push({
            periodStart,
            periodEnd: periodEnd < periodStart ? periodStart : periodEnd,
            recognitionDate: periodStart,
        });
    }
    return periods;
}

function buildLineSlices(
    line: BridgeOrderLineInput,
    bookingDateIso: string,
    scale: number,
    roundingMode: MoneyRoundingMode,
    orderLabel: string,
): { isDeferred: boolean; slices: LineRecognitionSlice[] } {
    if (
        line.servicePeriodStart !== null &&
        line.servicePeriodStart !== undefined &&
        line.servicePeriodEnd !== null &&
        line.servicePeriodEnd !== undefined
    ) {
        const serviceStartIso = formatUtcDate(line.servicePeriodStart);
        const serviceEndIso = formatUtcDate(line.servicePeriodEnd);
        if (serviceEndIso < serviceStartIso) {
            throw new RangeError(
                `Order line '${line.orderLineId}': servicePeriodEnd (${serviceEndIso}) precedes servicePeriodStart (${serviceStartIso}).`,
            );
        }
    }
    if (
        line.cadenceMonths !== undefined &&
        (!Number.isInteger(line.cadenceMonths) || line.cadenceMonths < 1)
    ) {
        throw new RangeError(
            `Order line '${line.orderLineId}': cadenceMonths must be a positive integer; got ${String(line.cadenceMonths)}.`,
        );
    }

    const netAmount = roundMoney(line.netAmount, scale, roundingMode);
    const isDeferred =
        line.isDeferred !== undefined
            ? line.isDeferred
            : line.recognitionMethod !== 'point-in-time';
    const label = line.description ?? (line.lineNumber !== undefined ? `Line ${line.lineNumber}` : line.orderLineId);
    const baseMemo = `${orderLabel} — ${label}`;

    if (line.precomputedSlices && line.precomputedSlices.length > 0) {
        const sliceAmounts = line.precomputedSlices.map((s) =>
            roundMoney(s.amount, scale, roundingMode),
        );
        const sliceSum = sumExact(sliceAmounts, scale);
        if (!sliceSum.equals(netAmount)) {
            throw new RangeError(
                `Precomputed slices for line '${line.orderLineId}' sum to ${sliceSum.toFixed(scale)}, expected ${netAmount.toFixed(scale)}.`,
            );
        }
        return {
            isDeferred,
            slices: line.precomputedSlices.map((s, i) => {
                const startIso = formatUtcDate(s.periodStart);
                const endIso = formatUtcDate(s.periodEnd);
                if (endIso < startIso) {
                    throw new RangeError(
                        `Order line '${line.orderLineId}': precomputedSlices[${i}] periodEnd (${endIso}) precedes periodStart (${startIso}).`,
                    );
                }
                const recIso = formatUtcDate(s.recognitionDate);
                const amt = sliceAmounts[i];
                return {
                    orderLineId: line.orderLineId,
                    ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
                    ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
                    periodKey: periodKeyOf(recIso),
                    periodStart: startIso,
                    periodEnd: endIso,
                    recognitionDate: recIso,
                    amount: toMoneyNumber(amt, scale, roundingMode),
                    amountExact: amt.toFixed(scale),
                    isDeferred,
                    deferredRevenueAccountId: line.deferredRevenueAccountId,
                    revenueAccountId: line.revenueAccountId,
                    ...(line.dimensions ? { dimensions: line.dimensions } : {}),
                    memo: baseMemo,
                };
            }),
        };
    }

    if (line.recognitionMethod === 'point-in-time') {
        return {
            isDeferred,
            slices: [
                {
                    orderLineId: line.orderLineId,
                    ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
                    ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
                    periodKey: periodKeyOf(bookingDateIso),
                    periodStart: bookingDateIso,
                    periodEnd: bookingDateIso,
                    recognitionDate: bookingDateIso,
                    amount: toMoneyNumber(netAmount, scale, roundingMode),
                    amountExact: netAmount.toFixed(scale),
                    isDeferred,
                    deferredRevenueAccountId: line.deferredRevenueAccountId,
                    revenueAccountId: line.revenueAccountId,
                    ...(line.dimensions ? { dimensions: line.dimensions } : {}),
                    memo: baseMemo,
                },
            ],
        };
    }

    if (line.recognitionMethod === 'milestone') {
        if (line.milestones && line.milestones.length > 0) {
            const explicitIndices: number[] = [];
            const weightedIndices: number[] = [];
            for (let i = 0; i < line.milestones.length; i++) {
                if (line.milestones[i].amount !== undefined) explicitIndices.push(i);
                else weightedIndices.push(i);
            }

            const amounts: Decimal[] = new Array<Decimal>(line.milestones.length);
            if (weightedIndices.length === 0) {
                // Every milestone has an explicit amount — validate exact sum.
                for (const i of explicitIndices) {
                    amounts[i] = roundMoney(line.milestones[i].amount as DecimalInput, scale, roundingMode);
                }
                const sum = sumExact(amounts, scale);
                if (!sum.equals(netAmount)) {
                    throw new RangeError(
                        `Milestone amounts for line '${line.orderLineId}' sum to ${sum.toFixed(scale)}, expected ${netAmount.toFixed(scale)}.`,
                    );
                }
            } else if (explicitIndices.length === 0) {
                // Pure weighted allocation across all milestones.
                const weights = weightedIndices.map((i) => {
                    const w = line.milestones?.[i].weight;
                    return w !== undefined ? toDecimal(w, `milestones[${i}].weight`) : new MoneyDecimal(1);
                });
                const allocated = allocateExactMoneyDecimal(netAmount, weights, {
                    decimalPlaces: scale,
                    roundingMode,
                });
                weightedIndices.forEach((idx, k) => {
                    amounts[idx] = allocated[k];
                });
            } else {
                // Mixed: honor explicit amounts and allocate only the remainder across weighted milestones.
                let explicitSum = new MoneyDecimal(0);
                for (const i of explicitIndices) {
                    const amt = roundMoney(line.milestones[i].amount as DecimalInput, scale, roundingMode);
                    amounts[i] = amt;
                    explicitSum = sumExact([explicitSum, amt], scale);
                }
                const remainder = subtractExact(netAmount, explicitSum, scale);
                if (
                    (netAmount.greaterThan(0) && remainder.isNegative()) ||
                    (netAmount.isNegative() && remainder.greaterThan(0)) ||
                    (netAmount.isZero() && !remainder.isZero())
                ) {
                    throw new RangeError(
                        `Explicit milestone amounts for line '${line.orderLineId}' (${explicitSum.toFixed(scale)}) leave incompatible remainder (${remainder.toFixed(scale)}) against line netAmount (${netAmount.toFixed(scale)}).`,
                    );
                }
                const weights = weightedIndices.map((i) => {
                    const w = line.milestones?.[i].weight;
                    return w !== undefined ? toDecimal(w, `milestones[${i}].weight`) : new MoneyDecimal(1);
                });
                const allocated = allocateExactMoneyDecimal(remainder, weights, {
                    decimalPlaces: scale,
                    roundingMode,
                });
                weightedIndices.forEach((idx, k) => {
                    amounts[idx] = allocated[k];
                });
            }

            const startIso = line.servicePeriodStart != null ? formatUtcDate(line.servicePeriodStart) : bookingDateIso;
            return {
                isDeferred,
                slices: line.milestones.map((m, i) => {
                    const mDate = formatUtcDate(m.date);
                    const sliceStart = i === 0 && startIso < mDate ? startIso : mDate;
                    const amt = amounts[i];
                    return {
                        orderLineId: line.orderLineId,
                        ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
                        ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
                        periodKey: periodKeyOf(mDate),
                        periodStart: sliceStart,
                        periodEnd: mDate,
                        recognitionDate: mDate,
                        amount: toMoneyNumber(amt, scale, roundingMode),
                        amountExact: amt.toFixed(scale),
                        isDeferred,
                        deferredRevenueAccountId: line.deferredRevenueAccountId,
                        revenueAccountId: line.revenueAccountId,
                        ...(line.dimensions ? { dimensions: line.dimensions } : {}),
                        memo: m.label ? `${baseMemo} (${m.label})` : baseMemo,
                    };
                }),
            };
        }

        const milestoneIso = formatUtcDate(
            line.milestoneDate ?? line.servicePeriodEnd ?? bookingDateIso,
        );
        const startIso = line.servicePeriodStart != null ? formatUtcDate(line.servicePeriodStart) : bookingDateIso;
        const sliceStart = startIso < milestoneIso ? startIso : milestoneIso;
        return {
            isDeferred,
            slices: [
                {
                    orderLineId: line.orderLineId,
                    ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
                    ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
                    periodKey: periodKeyOf(milestoneIso),
                    periodStart: sliceStart,
                    periodEnd: milestoneIso,
                    recognitionDate: milestoneIso,
                    amount: toMoneyNumber(netAmount, scale, roundingMode),
                    amountExact: netAmount.toFixed(scale),
                    isDeferred,
                    deferredRevenueAccountId: line.deferredRevenueAccountId,
                    revenueAccountId: line.revenueAccountId,
                    ...(line.dimensions ? { dimensions: line.dimensions } : {}),
                    memo: baseMemo,
                },
            ],
        };
    }

    // Ratable schedules require servicePeriodStart & servicePeriodEnd.
    if (!line.servicePeriodStart || !line.servicePeriodEnd) {
        throw new RangeError(
            `Order line '${line.orderLineId}' (${line.recognitionMethod}) requires both servicePeriodStart and servicePeriodEnd.`,
        );
    }
    const startIso = formatUtcDate(line.servicePeriodStart);
    const endIso = formatUtcDate(line.servicePeriodEnd);
    if (endIso < startIso) {
        throw new RangeError(
            `Order line '${line.orderLineId}': servicePeriodEnd (${endIso}) precedes servicePeriodStart (${startIso}).`,
        );
    }

    if (line.recognitionMethod === 'ratable-daily') {
        const periods = buildRatableDailyPeriods(startIso, endIso);
        const allocated = allocateExactMoneyDecimal(
            netAmount,
            periods.map((p) => p.days),
            { decimalPlaces: scale, roundingMode },
        );
        return {
            isDeferred,
            slices: periods.map((p, i) => ({
                orderLineId: line.orderLineId,
                ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
                ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
                periodKey: periodKeyOf(p.recognitionDate),
                periodStart: p.periodStart,
                periodEnd: p.periodEnd,
                recognitionDate: p.recognitionDate,
                amount: toMoneyNumber(allocated[i], scale, roundingMode),
                amountExact: allocated[i].toFixed(scale),
                isDeferred,
                deferredRevenueAccountId: line.deferredRevenueAccountId,
                revenueAccountId: line.revenueAccountId,
                ...(line.dimensions ? { dimensions: line.dimensions } : {}),
                memo: baseMemo,
            })),
        };
    }

    // 'ratable-monthly' — mirror EvenOverTimeDriver.AllocateEvenly (front-load remainder into period 0).
    const periods = buildRatableMonthlyPeriods(
        startIso,
        endIso,
        line.cadenceMonths ?? 1,
        line.orderLineId,
    );
    const allocated = allocateEvenlyFrontLoadedDecimal(
        netAmount,
        periods.length,
        scale,
        roundingMode,
    );
    return {
        isDeferred,
        slices: periods.map((p, i) => ({
            orderLineId: line.orderLineId,
            ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
            ...(line.subscriptionTermId !== undefined ? { subscriptionTermId: line.subscriptionTermId } : {}),
            periodKey: periodKeyOf(p.recognitionDate),
            periodStart: p.periodStart,
            periodEnd: p.periodEnd,
            recognitionDate: p.recognitionDate,
            amount: toMoneyNumber(allocated[i], scale, roundingMode),
            amountExact: allocated[i].toFixed(scale),
            isDeferred,
            deferredRevenueAccountId: line.deferredRevenueAccountId,
            revenueAccountId: line.revenueAccountId,
            ...(line.dimensions ? { dimensions: line.dimensions } : {}),
            memo: baseMemo,
        })),
    };
}

/**
 * Build the complete Order -> Deferred-Revenue Schedule Bridge for both
 * Accounting ASC 606 ingestion and FP&A 13-week / multi-quarter cash-flow forecasting.
 */
export function buildOrderDeferredRevenueBridge(
    input: OrderDeferredRevenueBridgeInput,
): OrderDeferredRevenueBridgeResult {
    const scale = input.decimalPlaces ?? 2;
    const roundingMode: MoneyRoundingMode = input.roundingMode ?? 'ROUND_HALF_UP';
    const currencyCode = input.currencyCode ?? 'USD';
    const bookingDateIso = formatUtcDate(input.bookingDate);
    const bookingPeriodKey = periodKeyOf(bookingDateIso);
    const orderLabel = input.orderNumber ? `Order ${input.orderNumber}` : `Order ${input.orderId}`;
    const defaultProbability = toDecimal(input.defaultProbabilityWeight ?? 1, 'defaultProbabilityWeight');

    if (defaultProbability.isNegative() || defaultProbability.greaterThan(1)) {
        throw new RangeError(
            `defaultProbabilityWeight must be between 0 and 1; got ${defaultProbability.toString()}.`,
        );
    }

    const totalOrderNetDec = sumExact(
        input.lines.map((l) => roundMoney(l.netAmount, scale, roundingMode)),
        scale,
    );
    const totalOrderGrossDec = sumExact(
        input.lines.map((l) => roundMoney(l.grossAmount ?? l.netAmount, scale, roundingMode)),
        scale,
    );

    const lineSchedules: LineRecognitionSchedule[] = [];
    const allSlices: LineRecognitionSlice[] = [];
    let totalDeferredBookedDec = new MoneyDecimal(0);

    for (const line of input.lines) {
        const netDec = roundMoney(line.netAmount, scale, roundingMode);
        const { isDeferred, slices } = buildLineSlices(line, bookingDateIso, scale, roundingMode, orderLabel);
        const scheduledTotalDec = sumExact(slices.map((s) => s.amountExact), scale);
        const varianceDec = subtractExact(netDec, scheduledTotalDec, scale);
        if (!varianceDec.isZero()) {
            throw new RangeError(
                `Order line '${line.orderLineId}': recognition slices sum to ${scheduledTotalDec.toFixed(scale)}, expected ${netDec.toFixed(scale)} (variance ${varianceDec.toFixed(scale)}).`,
            );
        }

        if (isDeferred) {
            totalDeferredBookedDec = sumExact([totalDeferredBookedDec, netDec], scale);
        }

        lineSchedules.push({
            orderLineId: line.orderLineId,
            ...(line.lineNumber !== undefined ? { lineNumber: line.lineNumber } : {}),
            recognitionMethod: line.recognitionMethod,
            isDeferred,
            deferredRevenueAccountId: line.deferredRevenueAccountId,
            revenueAccountId: line.revenueAccountId,
            ...(line.arAccountId !== undefined ? { arAccountId: line.arAccountId } : {}),
            netAmount: toMoneyNumber(netDec, scale, roundingMode),
            scheduledTotal: toMoneyNumber(scheduledTotalDec, scale, roundingMode),
            variance: toMoneyNumber(varianceDec, scale, roundingMode),
            slices,
        });
        allSlices.push(...slices);
    }

    // Group schedule period summaries chronologically by monthly periodKey.
    const periodMap = new Map<string, LineRecognitionSlice[]>();
    for (const slice of allSlices) {
        const existing = periodMap.get(slice.periodKey);
        if (existing) existing.push(slice);
        else periodMap.set(slice.periodKey, [slice]);
    }

    const sortedPeriodKeys = [...periodMap.keys()].sort();
    const periods: Asc606SchedulePeriod[] = [];

    for (const pKey of sortedPeriodKeys) {
        const slices = periodMap.get(pKey) as LineRecognitionSlice[];
        const periodStart = slices.map((s) => s.periodStart).sort()[0];
        const periodEnd = slices.map((s) => s.periodEnd).sort().reverse()[0];
        const recognitionDate = slices.map((s) => s.recognitionDate).sort()[0];

        const totalRecognizedDec = sumExact(slices.map((s) => s.amountExact), scale);
        const deferredSlices = slices.filter((s) => s.isDeferred);
        const deferredReleasedDec = sumExact(deferredSlices.map((s) => s.amountExact), scale);
        const pointInTimeDec = subtractExact(totalRecognizedDec, deferredReleasedDec, scale);

        periods.push({
            periodKey: pKey,
            periodStart,
            periodEnd,
            recognitionDate,
            totalRecognizedAmount: toMoneyNumber(totalRecognizedDec, scale, roundingMode),
            deferredReleasedAmount: toMoneyNumber(deferredReleasedDec, scale, roundingMode),
            pointInTimeAmount: toMoneyNumber(pointInTimeDec, scale, roundingMode),
            slices,
        });
    }

    // Emit one penny-balanced Deferred Revenue release JE draft per DISTINCT recognitionDate
    // so every JE line posts on its slice's exact earned date (ASC 606; matches OrderJournalEntryFactory).
    const deferredByDate = new Map<string, LineRecognitionSlice[]>();
    for (const slice of allSlices) {
        if (!slice.isDeferred) continue;
        const existing = deferredByDate.get(slice.recognitionDate);
        if (existing) existing.push(slice);
        else deferredByDate.set(slice.recognitionDate, [slice]);
    }

    const sortedRecDates = [...deferredByDate.keys()].sort();
    const journalEntryDrafts: Asc606JournalEntryDraft[] = [];

    for (const recDate of sortedRecDates) {
        const slices = deferredByDate.get(recDate) as LineRecognitionSlice[];
        const jeLines: Asc606JournalEntryLineDraft[] = [];
        for (const slice of slices) {
            const amt = toDecimal(slice.amountExact);
            if (amt.isZero()) continue;
            const absAmt = toMoneyNumber(amt.abs(), scale, roundingMode);
            const isReversal = amt.isNegative();

            // Normal recognition: Dr Deferred Revenue / Cr Revenue. Reversal mirrors sides.
            jeLines.push({
                glAccountId: slice.deferredRevenueAccountId,
                debitAmount: isReversal ? 0 : absAmt,
                creditAmount: isReversal ? absAmt : 0,
                memo: `${isReversal ? 'Restore' : 'Release'} deferred — ${slice.memo}`,
                orderLineId: slice.orderLineId,
                ...(slice.subscriptionTermId !== undefined ? { subscriptionTermId: slice.subscriptionTermId } : {}),
                ...(slice.dimensions ? { dimensions: slice.dimensions } : {}),
            });
            jeLines.push({
                glAccountId: slice.revenueAccountId,
                debitAmount: isReversal ? absAmt : 0,
                creditAmount: isReversal ? 0 : absAmt,
                memo: `${isReversal ? 'Unrecognize' : 'Recognize'} revenue — ${slice.memo}`,
                orderLineId: slice.orderLineId,
                ...(slice.subscriptionTermId !== undefined ? { subscriptionTermId: slice.subscriptionTermId } : {}),
                ...(slice.dimensions ? { dimensions: slice.dimensions } : {}),
            });
        }

        if (jeLines.length > 0) {
            const periodStart = slices.map((s) => s.periodStart).sort()[0];
            const periodEnd = slices.map((s) => s.periodEnd).sort().reverse()[0];
            const totalDebitsDec = sumExact(jeLines.map((l) => l.debitAmount), scale);
            const totalCreditsDec = sumExact(jeLines.map((l) => l.creditAmount), scale);
            journalEntryDrafts.push({
                effectiveDate: recDate,
                periodKey: periodKeyOf(recDate),
                periodStart,
                periodEnd,
                entryType: 'RevenueRecognition',
                orderId: input.orderId,
                companyId: input.companyId,
                currencyCode,
                memo: `${orderLabel} ASC 606 deferred revenue release (${recDate})`,
                lines: jeLines,
                totalDebits: toMoneyNumber(totalDebitsDec, scale, roundingMode),
                totalCredits: toMoneyNumber(totalCreditsDec, scale, roundingMode),
                isBalanced: totalDebitsDec.equals(totalCreditsDec),
            });
        }
    }

    const totalScheduledRecognitionDec = sumExact(
        periods.map((p) => p.totalRecognizedAmount),
        scale,
    );

    // Build deferred-revenue roll-forward across booking + all deferred recognition periods.
    // Pre-booking releases (when service starts before bookingDate) are presented as catch-up
    // recognition inside the booking period so the deferred liability balance never goes negative
    // prior to booking on positive orders. Exact slice recognition dates remain untouched on
    // `accountingAsc606Schedule.periods` and `journalEntryDrafts`.
    const rollForwardKeys = new Set<string>();
    const deferredByPeriod = new Map<string, Decimal>();
    if (!totalDeferredBookedDec.isZero()) {
        rollForwardKeys.add(bookingPeriodKey);
    }
    for (const slice of allSlices) {
        if (!slice.isDeferred) continue;
        const bucketKey = slice.periodKey < bookingPeriodKey ? bookingPeriodKey : slice.periodKey;
        rollForwardKeys.add(bucketKey);
        const prev = deferredByPeriod.get(bucketKey) ?? new MoneyDecimal(0);
        deferredByPeriod.set(bucketKey, sumExact([prev, slice.amountExact], scale));
    }
    const sortedRollKeys = [...rollForwardKeys].sort();

    const deferredRevenueRollForward: DeferredRevenueRollForwardRow[] = [];
    let runningDeferred = new MoneyDecimal(0);
    for (const pKey of sortedRollKeys) {
        const bounds = monthBoundsOf(pKey);
        const opening = runningDeferred;
        const added = pKey === bookingPeriodKey ? totalDeferredBookedDec : new MoneyDecimal(0);
        const recognized = deferredByPeriod.get(pKey) ?? new MoneyDecimal(0);
        const ending = roundMoney(opening.plus(added).minus(recognized), scale, roundingMode);
        deferredRevenueRollForward.push({
            periodKey: pKey,
            periodStart: bounds.start,
            periodEnd: bounds.end,
            openingDeferred: toMoneyNumber(opening, scale, roundingMode),
            bookingsAdded: toMoneyNumber(added, scale, roundingMode),
            revenueRecognized: toMoneyNumber(recognized, scale, roundingMode),
            endingDeferred: toMoneyNumber(ending, scale, roundingMode),
        });
        runningDeferred = ending;
    }

    // Validate supplied installment schedule ties exactly to totalOrderGross.
    if (input.installmentSchedule && input.installmentSchedule.length > 0) {
        const installmentTotalDec = sumExact(
            input.installmentSchedule.map((row) => roundMoney(row.amount, scale, roundingMode)),
            scale,
        );
        if (!installmentTotalDec.equals(totalOrderGrossDec)) {
            throw new RangeError(
                `Supplied installmentSchedule sums to ${installmentTotalDec.toFixed(scale)}, expected totalOrderGross ${totalOrderGrossDec.toFixed(scale)}.`,
            );
        }
    }

    // Build FP&A cash-flow forecast lines keyed from installment schedule (or single booking row).
    const fpnaCashFlowForecastLines: FpnaCashFlowForecastLine[] =
        input.installmentSchedule && input.installmentSchedule.length > 0
            ? input.installmentSchedule.map((row, idx) => {
                  const amountDec = roundMoney(row.amount, scale, roundingMode);
                  const probDec =
                      row.probabilityWeight !== undefined
                          ? toDecimal(row.probabilityWeight, `installmentSchedule[${idx}].probabilityWeight`)
                          : defaultProbability;
                  if (probDec.isNegative() || probDec.greaterThan(1)) {
                      throw new RangeError(
                          `probabilityWeight must be between 0 and 1; got ${probDec.toString()}.`,
                      );
                  }
                  const weightedDec = roundMoney(amountDec.times(probDec), scale, roundingMode);
                  return {
                      expectedCashDate: formatUtcDate(row.dueDate),
                      amount: toMoneyNumber(amountDec, scale, roundingMode),
                      sourceType: row.sourceType ?? input.sourceType ?? 'OrderInstallment',
                      originOrderId: input.orderId,
                      companyId: input.companyId,
                      probabilityWeight: probDec.toNumber(),
                      weightedAmount: toMoneyNumber(weightedDec, scale, roundingMode),
                      ...(row.installmentNumber !== undefined
                          ? { installmentNumber: row.installmentNumber }
                          : {}),
                  };
              })
            : [
                  {
                      expectedCashDate: bookingDateIso,
                      amount: toMoneyNumber(totalOrderGrossDec, scale, roundingMode),
                      sourceType: input.sourceType ?? 'UpfrontBooking',
                      originOrderId: input.orderId,
                      companyId: input.companyId,
                      probabilityWeight: defaultProbability.toNumber(),
                      weightedAmount: toMoneyNumber(
                          roundMoney(totalOrderGrossDec.times(defaultProbability), scale, roundingMode),
                          scale,
                          roundingMode,
                      ),
                  },
              ];

    return {
        orderId: input.orderId,
        companyId: input.companyId,
        ...(input.orderNumber !== undefined ? { orderNumber: input.orderNumber } : {}),
        currencyCode,
        bookingDate: bookingDateIso,
        totalOrderNetAmount: toMoneyNumber(totalOrderNetDec, scale, roundingMode),
        totalOrderGrossAmount: toMoneyNumber(totalOrderGrossDec, scale, roundingMode),
        lineSchedules,
        accountingAsc606Schedule: {
            periods,
            journalEntryDrafts,
            totalScheduledRecognition: toMoneyNumber(totalScheduledRecognitionDec, scale, roundingMode),
            totalDeferredBooked: toMoneyNumber(totalDeferredBookedDec, scale, roundingMode),
            allEntriesBalanced: journalEntryDrafts.every((d) => d.isBalanced),
        },
        fpnaCashFlowForecastLines,
        deferredRevenueRollForward,
    };
}
