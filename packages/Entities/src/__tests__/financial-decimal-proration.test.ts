import { describe, expect, it } from 'vitest';
import {
    MoneyDecimal,
    addUtcDays,
    addUtcMonths,
    allocateExactMoney,
    allocateExactMoneyDecimal,
    calculateSubscriptionProration,
    countUtcDaysHalfOpen,
    countUtcDaysInclusive,
    isLeapYearUtc,
    parseUtcDate,
    roundMoney,
    subtractExact,
    sumExact,
    toMoneyNumber,
} from '../index.js';

function assertExactSum(parts: number[], expected: number, decimals = 2): void {
    const actual = sumExact(parts, decimals);
    const exp = roundMoney(expected, decimals);
    expect(actual.equals(exp)).toBe(true);
}

describe('decimal-money', () => {
    it('eliminates IEEE-754 drift on classic fractional edge cases', () => {
        expect(sumExact([0.1, 0.2], 2).toNumber()).toBe(0.3);
        // Issue #77 from tf-quant-finance evaluation report:
        // binary64 gives 4210.967499999999, Decimal.js gives exact 4210.9675.
        expect(subtractExact('13260.0325', '9049.065', 4).toFixed(4)).toBe('4210.9675');
        expect(roundMoney(subtractExact(13260.0325, 9049.065), 2).toFixed(2)).toBe('4210.97');
        expect(toMoneyNumber('-0.0001', 2)).toBe(0);
    });

    it('allocates $100.00 / 3 with exact penny conservation', () => {
        const parts = allocateExactMoney('100.00', [1, 1, 1]);
        expect(parts).toEqual([33.34, 33.33, 33.33]);
        assertExactSum(parts, 100);
    });

    it('allocates $999.99 / 7 with exact penny conservation', () => {
        const parts = allocateExactMoney('999.99', [1, 1, 1, 1, 1, 1, 1]);
        expect(parts).toHaveLength(7);
        assertExactSum(parts, 999.99);
        expect(parts).toEqual([142.86, 142.86, 142.86, 142.86, 142.85, 142.85, 142.85]);
    });

    it('allocates $100,000.00 across [30, 70/3, 70/3, 70/3] with exact penny conservation', () => {
        const thirdOfSeventy = new MoneyDecimal(70).dividedBy(3);
        const exactParts = allocateExactMoney('100000.00', [30, thirdOfSeventy, thirdOfSeventy, thirdOfSeventy]);
        assertExactSum(exactParts, 100_000);
        expect(exactParts).toEqual([30000, 23333.34, 23333.33, 23333.33]);

        // Also works with raw JS float 70 / 3 weights.
        const floatWeightParts = allocateExactMoney(100_000, [30, 70 / 3, 70 / 3, 70 / 3]);
        assertExactSum(floatWeightParts, 100_000);
    });

    it('allocates negative totals symmetrically for credits and refunds', () => {
        const parts = allocateExactMoney('-100.00', [1, 1, 1]);
        expect(parts).toEqual([-33.34, -33.33, -33.33]);
        assertExactSum(parts, -100);

        const decimalParts = allocateExactMoneyDecimal('-999.99', [1, 1, 1, 1, 1, 1, 1]);
        expect(sumExact(decimalParts, 2).toFixed(2)).toBe('-999.99');
    });

    it('allocates cleanly with all-zero weights and sub-cent remainders', () => {
        expect(allocateExactMoney('10.01', [0, 0, 0])).toEqual([3.34, 3.34, 3.33]);
        expect(allocateExactMoney('0.01', [1, 1, 1])).toEqual([0.01, 0, 0]);
        expect(allocateExactMoney('0.00', [1, 2, 3])).toEqual([0, 0, 0]);
        expect(allocateExactMoney('0.00', [])).toEqual([]);
    });

    it('rejects invalid allocation inputs', () => {
        expect(() => allocateExactMoney('10.00', [])).toThrow(RangeError);
        expect(() => allocateExactMoney('10.00', [1, -1])).toThrow(RangeError);
        expect(() => roundMoney(Number.NaN)).toThrow(RangeError);
        expect(() => parseUtcDate('2025-02-29')).toThrow(RangeError);
    });

    it('counts UTC calendar days accurately across leap and non-leap years', () => {
        expect(isLeapYearUtc(2024)).toBe(true);
        expect(isLeapYearUtc(2025)).toBe(false);
        expect(isLeapYearUtc(2000)).toBe(true);
        expect(isLeapYearUtc(1900)).toBe(false);

        expect(countUtcDaysInclusive('2024-01-01', '2024-12-31')).toBe(366);
        expect(countUtcDaysHalfOpen('2024-01-01', '2025-01-01')).toBe(366);
        expect(countUtcDaysInclusive('2025-01-01', '2025-12-31')).toBe(365);
        expect(countUtcDaysHalfOpen('2025-01-01', '2026-01-01')).toBe(365);

        expect(addUtcMonths('2024-01-31', 1)).toBe('2024-02-29');
        expect(addUtcMonths('2025-01-31', 1)).toBe('2025-02-28');
        expect(addUtcDays('2024-02-28', 1)).toBe('2024-02-29');
        expect(addUtcDays('2024-02-29', 1)).toBe('2024-03-01');
    });
});

describe('calculateSubscriptionProration', () => {
    it('computes leap-year Feb 29 mid-term upgrade using exact 366-day denominator', () => {
        const result = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-02-29',
            oldTermPrice: '1200.00',
            newTermPrice: '3600.00',
        });

        expect(result.totalDays).toBe(366);
        expect(result.elapsedDays).toBe(59); // 31 Jan + 28 Feb
        expect(result.remainingDays).toBe(307); // Feb 29 .. Dec 31
        expect(result.prorationDenominator).toBe(366);

        const expectedCredit = roundMoney(new MoneyDecimal(1200).times(307).dividedBy(366), 2);
        const expectedCharge = roundMoney(new MoneyDecimal(3600).times(307).dividedBy(366), 2);
        const expectedNet = expectedCharge.minus(expectedCredit);

        expect(result.unusedOldCredit).toBe(expectedCredit.toNumber());
        expect(result.proratedNewCharge).toBe(expectedCharge.toNumber());
        expect(result.netAmountDue).toBe(expectedNet.toNumber());
        expect(result.amountToCollect).toBe(expectedNet.toNumber());
        expect(result.creditMemoAmount).toBe(0);
    });

    it('handles half-open leap-year term identically to inclusive term', () => {
        const inclusive = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            termBounds: 'inclusive',
            effectiveDate: '2024-03-01',
            oldTermPrice: 999.99,
            newTermPrice: 2499.99,
        });
        const halfOpen = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2025-01-01',
            termBounds: 'half-open',
            effectiveDate: '2024-03-01',
            oldTermPrice: 999.99,
            newTermPrice: 2499.99,
        });

        expect(inclusive.elapsedDays).toBe(60); // Includes Feb 29
        expect(inclusive.remainingDays).toBe(306);
        expect(halfOpen.totalDays).toBe(inclusive.totalDays);
        expect(halfOpen.elapsedDays).toBe(inclusive.elapsedDays);
        expect(halfOpen.remainingDays).toBe(inclusive.remainingDays);
        expect(halfOpen.netAmountDue).toBe(inclusive.netAmountDue);
    });

    it('clamps daily-365 factor to 1.0 on full-term leap-year cancellation', () => {
        const result = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-01',
            oldTermPrice: '1000.00',
        });

        expect(result.prorationDenominator).toBe(365);
        expect(result.unusedOldCredit).toBe(1000);
        expect(result.creditMemoAmount).toBe(1000);
        expect(result.netAmountDue).toBe(-1000);
    });

    it('computes mid-term downgrade credit memo accurately', () => {
        const result = calculateSubscriptionProration({
            changeType: 'downgrade',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-07-02',
            oldTermPrice: '4800.00',
            newTermPrice: '1200.00',
        });

        expect(result.totalDays).toBe(365);
        expect(result.elapsedDays).toBe(182);
        expect(result.remainingDays).toBe(183);
        expect(result.netAmountDue).toBeLessThan(0);
        expect(result.creditMemoAmount).toBe(Math.abs(result.netAmountDue));
        expect(result.amountToCollect).toBe(0);
    });

    it('applies minimumRetainedDays, minimumRetainedAmount, and cancellationFee on cancellation', () => {
        const withMinDays = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-01-11', // 10 days elapsed
            oldTermPrice: '3650.00',
            minimumRetainedDays: 30,
            cancellationFee: '100.00',
        });

        expect(withMinDays.minimumRetainedApplied).toBe(true);
        expect(withMinDays.unusedOldCredit).toBe(3350); // 335/365 * 3650
        expect(withMinDays.cancellationFee).toBe(100);
        expect(withMinDays.netAmountDue).toBe(-3250);
        expect(withMinDays.creditMemoAmount).toBe(3250);

        const withMinAmount = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-01-11',
            oldTermPrice: '1000.00',
            minimumRetainedAmount: '400.00',
        });

        expect(withMinAmount.minimumRetainedApplied).toBe(true);
        expect(withMinAmount.unusedOldCredit).toBe(600);
        expect(withMinAmount.creditMemoAmount).toBe(600);
    });

    it('supports monthly-equal convention on anniversary and mid-month dates', () => {
        const anniversary = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-05-01',
            oldTermPrice: '1200.00',
            newTermPrice: '2400.00',
        });

        expect(anniversary.prorationDenominator).toBe(12);
        expect(anniversary.unusedOldCredit).toBe(800);
        expect(anniversary.proratedNewCharge).toBe(1600);
        expect(anniversary.netAmountDue).toBe(800);

        const midMonth = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-07-02',
            oldTermPrice: '1200.00',
        });
        expect(midMonth.prorationDenominator).toBe(12);
        expect(midMonth.unusedOldCredit).toBeGreaterThan(0);
    });

    it('handles mid-term seat additions and removals', () => {
        const addSeats = calculateSubscriptionProration({
            changeType: 'seat-change',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-07-01',
            oldQuantity: 10,
            newQuantity: 15,
            oldUnitPrice: '120.00',
        });

        expect(addSeats.quantityDelta).toBe(5);
        expect(addSeats.oldTermPrice).toBe(1200);
        expect(addSeats.newTermPrice).toBe(1800);
        expect(addSeats.remainingDays).toBe(184); // Jul..Dec in leap year
        expect(addSeats.netAmountDue).toBe(
            subtractExact(addSeats.proratedNewCharge, addSeats.unusedOldCredit, 2).toNumber(),
        );
        expect(addSeats.amountToCollect).toBeGreaterThan(0);

        const removeSeats = calculateSubscriptionProration({
            changeType: 'seat-change',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-07-01',
            oldQuantity: 20,
            newQuantity: 12,
            oldUnitPrice: '100.00',
        });

        expect(removeSeats.quantityDelta).toBe(-8);
        expect(removeSeats.netAmountDue).toBeLessThan(0);
        expect(removeSeats.creditMemoAmount).toBe(Math.abs(removeSeats.netAmountDue));
    });

    it('allocates multi-line bundle proration summing to exact netAmountDue down to $0.01', () => {
        const upgradeBundle = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-02-29',
            oldTermPrice: '9049.07',
            newTermPrice: '13260.03',
            bundleLines: [
                { lineId: 'base', description: 'Base Membership', standalonePrice: 600 },
                { lineId: 'chapters', description: 'Add-on Chapters', standalonePrice: 200 },
                { lineId: 'journal', description: 'Journal Access', standalonePrice: 200 },
            ],
        });

        expect(upgradeBundle.allocatedLines).toHaveLength(3);
        assertExactSum(
            upgradeBundle.allocatedLines.map((l) => l.netAmount),
            upgradeBundle.netAmountDue,
        );
        assertExactSum(
            upgradeBundle.allocatedLines.map((l) => l.unusedOldCredit),
            upgradeBundle.unusedOldCredit,
        );
        assertExactSum(
            upgradeBundle.allocatedLines.map((l) => l.proratedNewCharge),
            upgradeBundle.proratedNewCharge,
        );

        const downgradeBundle = calculateSubscriptionProration({
            changeType: 'downgrade',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-04-01',
            oldTermPrice: '999.99',
            newTermPrice: '100.00',
            bundleLines: [
                { lineId: 'l1', weight: 1 },
                { lineId: 'l2', weight: 1 },
                { lineId: 'l3', weight: 1 },
            ],
        });

        assertExactSum(
            downgradeBundle.allocatedLines.map((l) => l.netAmount),
            downgradeBundle.netAmountDue,
        );
        expect(downgradeBundle.netAmountDue).toBeLessThan(0);
    });

    it('rejects effective dates outside the term window', () => {
        expect(() =>
            calculateSubscriptionProration({
                changeType: 'cancellation',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: '2024-12-31',
                oldTermPrice: 100,
            }),
        ).toThrow(RangeError);
        expect(() =>
            calculateSubscriptionProration({
                changeType: 'cancellation',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: '2026-01-02',
                oldTermPrice: 100,
            }),
        ).toThrow(RangeError);
    });
});
