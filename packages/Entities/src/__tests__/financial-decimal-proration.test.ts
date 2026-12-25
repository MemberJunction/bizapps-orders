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

    it('annualizes daily-365 denominator to match 1-month, 6-month, 24-month, and leap-year annual terms', () => {
        // Leap-year annual term: day 0 refunds 100%; 1 day elapsed consumes 1/365 (not 100% refund!).
        const leapDay0 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-01',
            oldTermPrice: '1000.00',
        });
        expect(leapDay0.prorationDenominator).toBe(365);
        expect(leapDay0.unusedOldCredit).toBe(1000);
        expect(leapDay0.netAmountDue).toBe(-1000);

        const leapDay1 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-02', // 1 day elapsed
            oldTermPrice: '1000.00',
        });
        expect(leapDay1.prorationDenominator).toBe(365);
        expect(leapDay1.unusedOldCredit).toBe(997.26); // round(1000 * 364/365, 2)
        expect(leapDay1.creditMemoAmount).toBe(997.26);
        expect(leapDay1.netAmountDue).toBe(-997.26);

        const leapLastDay = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-12-31', // 365 days elapsed
            oldTermPrice: '1000.00',
        });
        expect(leapLastDay.unusedOldCredit).toBe(0);

        // 24-month term ($2000) cancelled after exactly 1 year -> $1000 credit (denominator = 730).
        const twoYearHalf = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2026-12-31',
            effectiveDate: '2026-01-01', // 365 days elapsed
            oldTermPrice: '2000.00',
        });
        expect(twoYearHalf.prorationDenominator).toBe(730);
        expect(twoYearHalf.unusedOldCredit).toBe(1000);
        expect(twoYearHalf.creditMemoAmount).toBe(1000);
        expect(twoYearHalf.netAmountDue).toBe(-1000);

        // 1-month term ($100): day 0 refunds $100; mid-term (15 days elapsed) refunds 1 - 15/(365/12) = 185/365.
        const oneMonthDay0 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-01-31',
            effectiveDate: '2025-01-01',
            oldTermPrice: '100.00',
        });
        expect(oneMonthDay0.unusedOldCredit).toBe(100);
        expect(oneMonthDay0.netAmountDue).toBe(-100);

        const oneMonthMid = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-01-31',
            effectiveDate: '2025-01-16', // 15 days elapsed
            oldTermPrice: '100.00',
        });
        expect(oneMonthMid.prorationDenominator).toBeCloseTo(365 / 12, 10);
        expect(oneMonthMid.unusedOldCredit).toBe(50.68); // round(100 * (1 - 180/365), 2)
        expect(oneMonthMid.creditMemoAmount).toBe(50.68);

        const oneMonthEnded = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-01-31',
            effectiveDate: '2025-02-01', // half-open end -> remainingDays = 0
            oldTermPrice: '100.00',
        });
        expect(oneMonthEnded.unusedOldCredit).toBe(0);

        // 6-month upgrade ($600 -> $1200): day 0 net = $600; mid-term (90 days elapsed) uses denominator 182.5.
        const sixMonthDay0 = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-06-30',
            effectiveDate: '2025-01-01',
            oldTermPrice: '600.00',
            newTermPrice: '1200.00',
        });
        expect(sixMonthDay0.prorationDenominator).toBe(182.5);
        expect(sixMonthDay0.unusedOldCredit).toBe(600);
        expect(sixMonthDay0.proratedNewCharge).toBe(1200);
        expect(sixMonthDay0.netAmountDue).toBe(600);

        const sixMonthMid = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-06-30',
            effectiveDate: '2025-04-01', // 90 days elapsed
            oldTermPrice: '600.00',
            newTermPrice: '1200.00',
        });
        expect(sixMonthMid.prorationDenominator).toBe(182.5);
        expect(sixMonthMid.unusedOldCredit).toBe(304.11); // round(600 * 92.5/182.5, 2)
        expect(sixMonthMid.proratedNewCharge).toBe(608.22); // round(1200 * 92.5/182.5, 2)
        expect(sixMonthMid.netAmountDue).toBe(304.11);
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
        expect(withMinAmount.minimumRetainedAmount).toBe(400);

        // Regression guard for F-10(b): when both minimums are given and only days binds,
        // minimumRetainedAmount must still report the actual retained amount (not 0).
        const bothDaysBinds = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-01-11', // 10 elapsed
            oldTermPrice: '3650.00',
            minimumRetainedDays: 30, // retains 300
            minimumRetainedAmount: '100.00', // non-binding
        });
        expect(bothDaysBinds.minimumRetainedApplied).toBe(true);
        expect(bothDaysBinds.unusedOldCredit).toBe(3350);
        expect(bothDaysBinds.minimumRetainedAmount).toBe(300);
    });

    it('supports monthly-equal convention monotonically across every day of a term', () => {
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

        // Regression guard for F-2: Feb 28 > Mar 01 > Mar 02 (no jump upward across anniversary).
        const feb28 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-02-28',
            oldTermPrice: '1200.00',
        });
        const mar01 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-03-01',
            oldTermPrice: '1200.00',
        });
        const mar02 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-03-02',
            oldTermPrice: '1200.00',
        });
        expect(feb28.unusedOldCredit).toBeGreaterThan(mar01.unusedOldCredit);
        expect(mar01.unusedOldCredit).toBe(1000);
        expect(mar01.unusedOldCredit).toBeGreaterThan(mar02.unusedOldCredit);

        // Full-term daily monotonicity check across all 365 days of 2025.
        let prevCredit = Number.POSITIVE_INFINITY;
        let prevFactor = Number.POSITIVE_INFINITY;
        for (let d = 0; d < 365; d++) {
            const eff = addUtcDays('2025-01-01', d);
            const r = calculateSubscriptionProration({
                changeType: 'cancellation',
                convention: 'monthly-equal',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: eff,
                oldTermPrice: '1200.00',
            });
            expect(r.prorationFactor).toBeLessThanOrEqual(prevFactor);
            expect(r.unusedOldCredit).toBeLessThanOrEqual(prevCredit);
            prevFactor = r.prorationFactor;
            prevCredit = r.unusedOldCredit;
        }

        // Month-end clamping monotonicity check (Jan 31 anchor across leap year 2024).
        prevFactor = Number.POSITIVE_INFINITY;
        for (let d = 0; d < 366; d++) {
            const eff = addUtcDays('2024-01-31', d);
            const r = calculateSubscriptionProration({
                changeType: 'cancellation',
                convention: 'monthly-equal',
                termStart: '2024-01-31',
                termEnd: '2025-01-30',
                effectiveDate: eff,
                oldTermPrice: '1200.00',
            });
            expect(r.prorationFactor).toBeLessThanOrEqual(prevFactor);
            prevFactor = r.prorationFactor;
        }

        // minimumRetainedDays must NEVER increase the refund under monthly-equal.
        const mar01Min60 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-03-01',
            oldTermPrice: '1200.00',
            minimumRetainedDays: 60,
        });
        expect(mar01Min60.minimumRetainedApplied).toBe(true);
        expect(mar01Min60.unusedOldCredit).toBeLessThanOrEqual(mar01.unusedOldCredit);
        expect(mar01Min60.minimumRetainedAmount).toBe(
            subtractExact(1200, mar01Min60.unusedOldCredit, 2).toNumber(),
        );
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

        // Regression guard for F-1: mixed-direction bundle lines preserve exact per-line sign & magnitude.
        const mixed = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-01-01',
            oldTermPrice: '1000.00',
            newTermPrice: '1400.00',
            bundleLines: [
                { lineId: 'base', oldLineAmount: '1000.00', newLineAmount: '900.00' },
                { lineId: 'addon', oldLineAmount: '0.00', newLineAmount: '500.00' },
            ],
        });
        expect(mixed.allocatedLines[0]).toMatchObject({
            lineId: 'base',
            unusedOldCredit: 1000,
            proratedNewCharge: 900,
            cancellationFee: 0,
            netAmount: -100,
        });
        expect(mixed.allocatedLines[1]).toMatchObject({
            lineId: 'addon',
            unusedOldCredit: 0,
            proratedNewCharge: 500,
            cancellationFee: 0,
            netAmount: 500,
        });

        // Swap test: 100->200 and 200->100 gives +100 and -100 (NOT 0/0).
        const swapped = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-01-01',
            oldTermPrice: '300.00',
            newTermPrice: '300.00',
            bundleLines: [
                { lineId: 'grow', oldLineAmount: '100.00', newLineAmount: '200.00' },
                { lineId: 'shrink', oldLineAmount: '200.00', newLineAmount: '100.00' },
            ],
        });
        expect(swapped.allocatedLines[0].netAmount).toBe(100);
        expect(swapped.allocatedLines[1].netAmount).toBe(-100);

        // Cancellation with fee: netAmount_i === charge_i - credit_i + fee_i on every line.
        const cancelWithFee = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-07-02',
            oldTermPrice: '1000.00',
            cancellationFee: '100.00',
            bundleLines: [
                { lineId: 'a', oldLineAmount: '600.00' },
                { lineId: 'b', oldLineAmount: '400.00' },
            ],
        });
        for (const line of cancelWithFee.allocatedLines) {
            expect(line.netAmount).toBe(
                sumExact([line.proratedNewCharge, -line.unusedOldCredit, line.cancellationFee], 2).toNumber(),
            );
        }
        assertExactSum(
            cancelWithFee.allocatedLines.map((l) => l.netAmount),
            cancelWithFee.netAmountDue,
        );
        assertExactSum(
            cancelWithFee.allocatedLines.map((l) => l.cancellationFee),
            cancelWithFee.cancellationFee,
        );
    });

    it('rejects invalid seat-change inputs when unit price cannot be derived or term prices are negative', () => {
        // F-10(a): oldQuantity 0 with only oldTermPrice must throw instead of silently pricing new seats at 0.
        expect(() =>
            calculateSubscriptionProration({
                changeType: 'seat-change',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: '2025-07-01',
                oldQuantity: 0,
                newQuantity: 5,
                oldTermPrice: '0.00',
            }),
        ).toThrow(RangeError);

        expect(() =>
            calculateSubscriptionProration({
                changeType: 'seat-change',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: '2025-07-01',
                oldQuantity: 5,
                newQuantity: 10,
                oldTermPrice: '-500.00',
            }),
        ).toThrow(RangeError);

        expect(() =>
            calculateSubscriptionProration({
                changeType: 'seat-change',
                termStart: '2025-01-01',
                termEnd: '2025-12-31',
                effectiveDate: '2025-07-01',
                oldQuantity: 5,
                newQuantity: 10,
                oldUnitPrice: '100.00',
                newTermPrice: '-100.00',
            }),
        ).toThrow(RangeError);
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
