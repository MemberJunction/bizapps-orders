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

    it('rejects non-ISO date strings instead of falling back to local-time Date parsing (F-1)', () => {
        const rejected = [
            '2026/01/15',
            '2026-01-15 00:00:00',
            '2025/02/29',
            '2025-2-29',
            '1',
            '2026',
            'not-a-date',
            '',
        ];
        for (const value of rejected) {
            expect(() => parseUtcDate(value)).toThrow(RangeError);
        }
        // Valid ISO dates and ISO timestamps continue to parse strictly in UTC.
        expect(parseUtcDate('2026-01-15').toISOString()).toBe('2026-01-15T00:00:00.000Z');
        expect(parseUtcDate('2026-01-15T23:59:59Z').toISOString()).toBe('2026-01-15T00:00:00.000Z');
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

        // 6-month H1 2025 term (181 actual days < 182.5 annualized): capped at 181 so no phantom days inflate late-term proration.
        const sixMonthDay0 = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-06-30',
            effectiveDate: '2025-01-01',
            oldTermPrice: '600.00',
            newTermPrice: '1200.00',
        });
        expect(sixMonthDay0.prorationDenominator).toBe(181);
        expect(sixMonthDay0.unusedOldCredit).toBe(600);
        expect(sixMonthDay0.proratedNewCharge).toBe(1200);
        expect(sixMonthDay0.netAmountDue).toBe(600);

        const sixMonthMid = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-06-30',
            effectiveDate: '2025-04-01', // 90 days elapsed, 91 remaining
            oldTermPrice: '600.00',
            newTermPrice: '1200.00',
        });
        expect(sixMonthMid.prorationDenominator).toBe(181);
        expect(sixMonthMid.unusedOldCredit).toBe(301.66); // round(600 * 91/181, 2)
        expect(sixMonthMid.proratedNewCharge).toBe(603.31); // round(1200 * 91/181, 2)
        expect(sixMonthMid.netAmountDue).toBe(301.65);

        // 6-month H2 2025 term (184 actual days > 182.5 annualized): keeps 182.5 denominator.
        const sixMonthH2 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-07-01',
            termEnd: '2025-12-31',
            effectiveDate: '2025-07-01',
            oldTermPrice: '600.00',
        });
        expect(sixMonthH2.prorationDenominator).toBe(182.5);
    });

    it('caps daily-365 denominator at totalDays for stub, co-termed, and February-only terms', () => {
        // 45-day stub term cancelled on last covered day: 1/45 = $22.22 (NOT $276.71).
        const stub45Cancel = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-14',
            oldTermPrice: '1000.00',
        });
        expect(stub45Cancel.totalDays).toBe(45);
        expect(stub45Cancel.prorationDenominator).toBe(45);
        expect(stub45Cancel.unusedOldCredit).toBe(22.22);
        expect(stub45Cancel.creditMemoAmount).toBe(22.22);

        const stub45DailyActual = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-14',
            oldTermPrice: '1000.00',
        });
        expect(stub45Cancel.unusedOldCredit).toBe(stub45DailyActual.unusedOldCredit);

        // 76-day co-termed term cancelled on last covered day: 1/76 = $13.16 (NOT $178.08).
        const coterm76Cancel = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-01-15',
            termEnd: '2026-03-31',
            effectiveDate: '2026-03-31',
            oldTermPrice: '1000.00',
        });
        expect(coterm76Cancel.totalDays).toBe(76);
        expect(coterm76Cancel.prorationDenominator).toBe(76);
        expect(coterm76Cancel.unusedOldCredit).toBe(13.16);
        expect(coterm76Cancel.creditMemoAmount).toBe(13.16);

        // Late-term upgrade on the same 76-day co-term matches daily-actual.
        const coterm76Upgrade = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2026-01-15',
            termEnd: '2026-03-31',
            effectiveDate: '2026-03-31',
            oldTermPrice: '1000.00',
            newTermPrice: '2000.00',
        });
        expect(coterm76Upgrade.prorationDenominator).toBe(76);
        expect(coterm76Upgrade.unusedOldCredit).toBe(13.16);
        expect(coterm76Upgrade.proratedNewCharge).toBe(26.32);
        expect(coterm76Upgrade.netAmountDue).toBe(13.16);

        // Non-leap February-only term cancelled on Feb 28 (1 of 28 days left): $3.57 (NOT $11.23).
        const febOnlyCancel = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-02-01',
            termEnd: '2026-02-28',
            effectiveDate: '2026-02-28',
            oldTermPrice: '100.00',
        });
        expect(febOnlyCancel.totalDays).toBe(28);
        expect(febOnlyCancel.prorationDenominator).toBe(28);
        expect(febOnlyCancel.unusedOldCredit).toBe(3.57);
        expect(febOnlyCancel.creditMemoAmount).toBe(3.57);

        // Leap February-only term upgraded on Feb 29 (1 of 29 days left): denom = 29.
        const febLeapUpgrade = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-365',
            termStart: '2024-02-01',
            termEnd: '2024-02-29',
            effectiveDate: '2024-02-29',
            oldTermPrice: '100.00',
            newTermPrice: '200.00',
        });
        expect(febLeapUpgrade.totalDays).toBe(29);
        expect(febLeapUpgrade.prorationDenominator).toBe(29);
        expect(febLeapUpgrade.unusedOldCredit).toBe(3.45);
        expect(febLeapUpgrade.proratedNewCharge).toBe(6.9);
        expect(febLeapUpgrade.netAmountDue).toBe(3.45);

        // Factor drops cleanly to 0 the day after the last covered day.
        const afterFebOnly = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-02-01',
            termEnd: '2026-02-28',
            effectiveDate: '2026-03-01',
            oldTermPrice: '100.00',
        });
        expect(afterFebOnly.unusedOldCredit).toBe(0);
    });

    it('pins documented daily-365 zero-refund and reduced final-day policy where denominator < totalDays (F-2)', () => {
        // 2026-07-01..2026-08-31 (62 actual days > 365*2/12 = 60.833...): cancelled on Aug 31 refunds $0.
        const julAug365 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-07-01',
            termEnd: '2026-08-31',
            effectiveDate: '2026-08-31',
            oldTermPrice: '1000.00',
        });
        const julAugActual = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2026-07-01',
            termEnd: '2026-08-31',
            effectiveDate: '2026-08-31',
            oldTermPrice: '1000.00',
        });
        expect(julAug365.remainingDays).toBe(1);
        expect(julAug365.unusedOldCredit).toBe(0);
        expect(julAugActual.unusedOldCredit).toBe(16.13);

        // Leap year 2024 (366 actual days > 365): cancelled on Dec 31 refunds $0 vs daily-actual $2.73.
        const leap365 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-12-31',
            oldTermPrice: '1000.00',
        });
        const leapActual = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-12-31',
            oldTermPrice: '1000.00',
        });
        expect(leap365.remainingDays).toBe(1);
        expect(leap365.unusedOldCredit).toBe(0);
        expect(leapActual.unusedOldCredit).toBe(2.73);

        // January monthly term (31 actual days > 365/12 = 30.416...): Jan 31 refunds $13.70 vs daily-actual $32.26.
        const jan365 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2025-01-31',
            effectiveDate: '2025-01-31',
            oldTermPrice: '1000.00',
        });
        const janActual = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2025-01-01',
            termEnd: '2025-01-31',
            effectiveDate: '2025-01-31',
            oldTermPrice: '1000.00',
        });
        expect(jan365.remainingDays).toBe(1);
        expect(jan365.unusedOldCredit).toBe(13.7);
        expect(janActual.unusedOldCredit).toBe(32.26);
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

    it('weights trailing partial months by full-month share under monthly-equal (no phantom stub weight)', () => {
        // 32-day term (2026-01-01..2026-02-01): 1 whole month + 1/28 stub = 29/28.
        const term32LastDay = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-01',
            effectiveDate: '2026-02-01',
            oldTermPrice: '1000.00',
        });
        expect(term32LastDay.prorationDenominator).toBeCloseTo(29 / 28, 12);
        expect(term32LastDay.unusedOldCredit).toBe(34.48); // 1000 * 1/29
        expect(term32LastDay.creditMemoAmount).toBe(34.48);

        // Same 32-day term expressed as half-open matches inclusive identically.
        const term32HalfOpen = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-02',
            termBounds: 'half-open',
            effectiveDate: '2026-02-01',
            oldTermPrice: '1000.00',
        });
        expect(term32HalfOpen.prorationDenominator).toBe(term32LastDay.prorationDenominator);
        expect(term32HalfOpen.unusedOldCredit).toBe(34.48);

        // Same 32-day term effective 2026-01-31 (last day of whole period 0): remaining = 1/31 + 1/28.
        const term32Jan31 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-01',
            effectiveDate: '2026-01-31',
            oldTermPrice: '1000.00',
        });
        expect(term32Jan31.prorationDenominator).toBeCloseTo(29 / 28, 12);
        expect(term32Jan31.unusedOldCredit).toBe(65.63); // 1000 * 59/899

        // Upgrade $1,000 -> $3,200 on the last day of the 32-day term (NOT $1,100!).
        const term32Upgrade = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-01',
            effectiveDate: '2026-02-01',
            oldTermPrice: '1000.00',
            newTermPrice: '3200.00',
        });
        expect(term32Upgrade.unusedOldCredit).toBe(34.48);
        expect(term32Upgrade.proratedNewCharge).toBe(110.34); // 3200 / 29
        expect(term32Upgrade.netAmountDue).toBe(75.86);

        // 45-day stub term (2026-01-01..2026-02-14): 1 whole month + 14/28 stub = 1.5.
        const stub45AtFeb01 = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-01',
            oldTermPrice: '1000.00',
        });
        expect(stub45AtFeb01.prorationDenominator).toBe(1.5);
        expect(stub45AtFeb01.unusedOldCredit).toBe(333.33); // 1000 * 1/3

        const stub45LastDay = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-14',
            oldTermPrice: '1000.00',
        });
        expect(stub45LastDay.prorationDenominator).toBe(1.5);
        expect(stub45LastDay.unusedOldCredit).toBe(23.81); // 1000 * 1/42

        const stub45UpgradeLastDay = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-14',
            oldTermPrice: '1000.00',
            newTermPrice: '2000.00',
        });
        expect(stub45UpgradeLastDay.unusedOldCredit).toBe(23.81);
        expect(stub45UpgradeLastDay.proratedNewCharge).toBe(47.62); // 2000 / 42
        expect(stub45UpgradeLastDay.netAmountDue).toBe(23.81);

        // 2026-01-15..2026-03-31 (76-day co-termed): 2 whole months + 17/31 stub = 79/31.
        const cotermLastDay = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-15',
            termEnd: '2026-03-31',
            effectiveDate: '2026-03-31',
            oldTermPrice: '1000.00',
        });
        expect(cotermLastDay.prorationDenominator).toBeCloseTo(79 / 31, 12);
        expect(cotermLastDay.unusedOldCredit).toBe(12.66); // 1000 / 79

        const cotermUpgradeLastDay = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'monthly-equal',
            termStart: '2026-01-15',
            termEnd: '2026-03-31',
            effectiveDate: '2026-03-31',
            oldTermPrice: '1000.00',
            newTermPrice: '2000.00',
        });
        expect(cotermUpgradeLastDay.unusedOldCredit).toBe(12.66);
        expect(cotermUpgradeLastDay.proratedNewCharge).toBe(25.32); // 2000 / 79
        expect(cotermUpgradeLastDay.netAmountDue).toBe(12.66);

        // Anniversary-inclusive term (2026-01-15..2027-01-15): 12 whole months + 1/31 stub = 373/31.
        const anniversaryLastDay = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-15',
            termEnd: '2027-01-15',
            effectiveDate: '2027-01-15',
            oldTermPrice: '1000.00',
        });
        expect(anniversaryLastDay.prorationDenominator).toBeCloseTo(373 / 31, 12);
        expect(anniversaryLastDay.unusedOldCredit).toBe(2.68); // 1000 / 373

        const anniversaryUpgradeLastDay = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'monthly-equal',
            termStart: '2026-01-15',
            termEnd: '2027-01-15',
            effectiveDate: '2027-01-15',
            oldTermPrice: '1000.00',
            newTermPrice: '3200.00',
        });
        expect(anniversaryUpgradeLastDay.unusedOldCredit).toBe(2.68);
        expect(anniversaryUpgradeLastDay.proratedNewCharge).toBe(8.58); // 3200 / 373
        expect(anniversaryUpgradeLastDay.netAmountDue).toBe(5.9);

        // 2026-02-28..2026-05-30 effective 2026-05-28: 3 whole months + 3/31 stub = 96/31 -> factor = 1/32.
        const feb28Stub = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-02-28',
            termEnd: '2026-05-30',
            effectiveDate: '2026-05-28',
            oldTermPrice: '1000.00',
        });
        expect(feb28Stub.prorationDenominator).toBeCloseTo(96 / 31, 12);
        expect(feb28Stub.unusedOldCredit).toBe(31.25); // 1000 / 32

        // Sub-month term (n = 0): 2026-01-01..2026-01-10 -> totalWeight = 10/31.
        const subMonthMid = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-01-10',
            effectiveDate: '2026-01-06', // 5 remaining of 10
            oldTermPrice: '100.00',
        });
        expect(subMonthMid.prorationDenominator).toBeCloseTo(10 / 31, 12);
        expect(subMonthMid.unusedOldCredit).toBe(50);

        // Daily monotonicity across the 45-day stub term (whole period -> stub -> end).
        let prevFactor = Number.POSITIVE_INFINITY;
        for (let d = 0; d <= 45; d++) {
            const eff = addUtcDays('2026-01-01', d);
            const r = calculateSubscriptionProration({
                changeType: 'cancellation',
                convention: 'monthly-equal',
                termStart: '2026-01-01',
                termEnd: '2026-02-14',
                effectiveDate: eff,
                oldTermPrice: '1000.00',
            });
            expect(r.prorationFactor).toBeLessThanOrEqual(prevFactor);
            prevFactor = r.prorationFactor;
        }
        expect(prevFactor).toBe(0);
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

    it('preserves exact half-cent ties without premature factor rounding (F-1)', () => {
        // Exact reproduction case: 1220.61 * 249 / 366 = 830.415 -> ROUND_HALF_UP = 830.42.
        const repro = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-04-27',
            oldTermPrice: '1220.61',
        });
        expect(repro.totalDays).toBe(366);
        expect(repro.remainingDays).toBe(249);
        expect(repro.unusedOldCredit).toBe(830.42);
        expect(repro.creditMemoAmount).toBe(830.42);
        expect(repro.exact.unusedOldCredit).toBe('830.42');

        // Upgrade and bundle allocation inherit the exact 830.42 credit (and exact new charge).
        const upgradeTie = calculateSubscriptionProration({
            changeType: 'upgrade',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-04-27',
            oldTermPrice: '1220.61',
            newTermPrice: '2441.22',
            bundleLines: [
                { lineId: 'base', oldLineAmount: '1220.61', newLineAmount: '2441.22' },
            ],
        });
        expect(upgradeTie.unusedOldCredit).toBe(830.42);
        expect(upgradeTie.proratedNewCharge).toBe(1660.83); // 2441.22 * 249/366 = 1660.83 exactly
        expect(upgradeTie.netAmountDue).toBe(830.41);
        expect(upgradeTie.allocatedLines[0].netAmount).toBe(830.41);

        // Constructed half-cent ties across daily-actual (non-terminating factors) using exact BigInt arithmetic.
        const roundHalfUpCents = (num: bigint, den: bigint): string => {
            const cents = (num * 2n + den) / (2n * den);
            const whole = cents / 100n;
            const frac = (cents % 100n).toString().padStart(2, '0');
            return `${whole.toString()}.${frac}`;
        };
        const gcd = (a: bigint, b: bigint): bigint => {
            let x = a < 0n ? -a : a;
            let y = b < 0n ? -b : b;
            while (y !== 0n) {
                const t = x % y;
                x = y;
                y = t;
            }
            return x;
        };

        const terms: Array<{ start: string; end: string; totalDays: number }> = [
            { start: '2024-01-01', end: '2024-12-31', totalDays: 366 },
            { start: '2025-01-01', end: '2025-12-31', totalDays: 365 },
            { start: '2025-01-01', end: '2025-03-31', totalDays: 90 },
            { start: '2025-01-01', end: '2025-06-30', totalDays: 181 },
        ];
        let checked = 0;
        for (const term of terms) {
            const D = BigInt(term.totalDays);
            for (let rem = 1; rem < term.totalDays; rem++) {
                const R = BigInt(rem);
                const g = gcd(R, D);
                const rRed = R / g;
                const dRed = D / g;
                // Exact half-cent tie exists when dRed is even and (priceCents * rRed) / dRed = k + 0.5
                // i.e. priceCents = (dRed / 2) * (2m + 1) / rRed. Test small odd multiples where exact integer cents exist.
                if (dRed % 2n !== 0n) continue;
                const halfD = dRed / 2n;
                if (rRed > 100n) continue;
                for (let k = 0n; k < rRed; k++) {
                    const oddMult = 2n * k + 1n;
                    if ((halfD * oddMult) % rRed !== 0n) continue;
                    const baseCents = (halfD * oddMult) / rRed;
                    // Shift up into realistic dollar range while preserving exact half-cent remainder.
                    const priceCents = baseCents + dRed * 5n;
                    const effDate = addUtcDays(term.start, term.totalDays - rem);
                    const priceStr = `${(priceCents / 100n).toString()}.${(priceCents % 100n).toString().padStart(2, '0')}`;
                    const res = calculateSubscriptionProration({
                        changeType: 'cancellation',
                        convention: 'daily-actual',
                        termStart: term.start,
                        termEnd: term.end,
                        effectiveDate: effDate,
                        oldTermPrice: priceStr,
                    });
                    expect(res.exact.unusedOldCredit).toBe(roundHalfUpCents(priceCents * R, D));
                    checked += 1;
                    break;
                }
            }
        }
        expect(checked).toBeGreaterThan(50);

        // daily-365 exact half-cent tie on 1-month Jan term: denom12 = 365, elapsed = 15 -> factor = 185/365 = 37/73.
        // price = 0.73 * 5 + 73 * 0.01? Pick priceCents = 73 -> 73 * 185/365 = 37.00; pick priceCents = 36.5?
        // For exact half-cent tie with factor 37/73 (odd denom), use even denom term:
        // H2 2025: 184 actual days, 6 months -> denom12 = 2190, elapsed = 90 -> num = 2190 - 1080 = 1110.
        // 1110 / 2190 = 37 / 73. Use elapsed = 91 -> 2190 - 1092 = 1098; 1098 / 2190 = 183 / 365.
        // Use elapsed = 1 -> 2189 / 2190 -> factor = 182.5 - 1 / 182.5: 2178/2190 = 363/365.
        // Use elapsed = 15 -> 2190 - 180 = 2010 / 2190 = 67/73. Use elapsed = 30 -> 1830/2190 = 61/73.
        // On Jan 2025 with elapsed = 1 (353/365), denom is odd. On 24-month term (denom = 730, even!):
        // elapsed = 1 -> 729/730. Exact tie: priceCents = 365 -> 365 * 729/730 = 364.5 -> 3.65!
        const daily365Tie = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2025-01-01',
            termEnd: '2026-12-31',
            effectiveDate: '2025-01-02', // elapsed = 1, factor = 729/730
            oldTermPrice: '3.65',
        });
        expect(daily365Tie.exact.unusedOldCredit).toBe('3.65');

        // daily-365 on 6-month H1 2025 (capped denom = 181, elapsed = 90 -> 91/181) and 76-day co-term (denom = 76).
        // 76-day co-term elapsed = 1 -> 75/76, price = 0.38 -> 38 * 75/76 = 37.5 -> 0.38;
        // non-terminating factor with odd factor of 3: elapsed = 2 -> 74/76, elapsed = 4 -> 72/76, elapsed = 7 -> 69/76.
        // 19-day stub? Use 2026-01-01..2026-03-01 (60 days): elapsed = 1 -> 59/60, priceCents = 30 -> 29.5 -> 0.30.
        const daily365CotermTie = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'daily-365',
            termStart: '2026-01-01',
            termEnd: '2026-03-01', // 60 days, denom12 = 720, elapsed = 1 -> 708/720 = 59/60
            effectiveDate: '2026-01-02',
            oldTermPrice: '0.30',
        });
        expect(daily365CotermTie.exact.unusedOldCredit).toBe('0.30');

        // monthly-equal whole-period exact half-cent tie:
        // 2024-01-01..2024-12-31 (12 whole months, no stub), k = 0 (Jan, pd = 31), eff 2024-01-02 (pr = 30).
        // Factor = (11*31 + 30) / (12*31) = 371 / 372. Exact tie: priceCents = 186 -> 186 * 371/372 = 185.5 -> 1.86!
        const monthlyWholeTie = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-02',
            oldTermPrice: '1.86',
        });
        expect(monthlyWholeTie.exact.unusedOldCredit).toBe('1.86');

        // monthly-equal whole-period with larger non-terminating denominator:
        // 2024-01-01..2024-12-31, eff 2024-01-02, price = 186 * 3 * 0.01? 559.86 -> 558.36:
        // 186 * 371/372 = 185.5; with 186 + 372*3 = 1302 cents ($13.02): 1302 * 371/372 = 1298.5 -> $12.99.
        const monthlyWholeTieLarger = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-02',
            oldTermPrice: '13.02',
        });
        expect(monthlyWholeTieLarger.exact.unusedOldCredit).toBe('12.99');

        // monthly-equal stub exact half-cent tie:
        // 2026-01-01..2026-02-14 (n = 1, sd = 14, sf = 28, n*sf + sd = 42), eff 2026-02-14 -> factor = 1/42.
        // Price = $21.21 -> 2121 * 1/42 = 50.5 -> $0.51.
        const monthlyStubTie = calculateSubscriptionProration({
            changeType: 'cancellation',
            convention: 'monthly-equal',
            termStart: '2026-01-01',
            termEnd: '2026-02-14',
            effectiveDate: '2026-02-14',
            oldTermPrice: '21.21',
        });
        expect(monthlyStubTie.exact.unusedOldCredit).toBe('0.51');

        // seat-change derived price exact half-cent tie (oldTermPrice * newQty / oldQty * factor):
        // oldQty = 3, newQty = 1, oldTermPrice = 100.00 -> newPrice = 100/3 (non-terminating!).
        // Combined with factor 249/366: 100.00 * 1/3 * 249/366 = 100 * 83/366.
        // Use oldQty = 366, newQty = 249, oldTermPrice = 1220.61, effectiveDate = termStart (factor = 1):
        // 1220.61 * 249 / 366 = 830.415 -> 830.42!
        const seatDerivedTie = calculateSubscriptionProration({
            changeType: 'seat-change',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-01-01',
            oldQuantity: 366,
            newQuantity: 249,
            oldTermPrice: '1220.61',
        });
        expect(seatDerivedTie.exact.newTermPrice).toBe('830.42');
        expect(seatDerivedTie.exact.proratedNewCharge).toBe('830.42');
        expect(seatDerivedTie.exact.unusedOldCredit).toBe('1220.61');
        expect(seatDerivedTie.exact.netAmountDue).toBe('-390.19');

        // seat-change where oldTermPrice / oldQty is non-terminating AND combined with non-terminating proration factor:
        // oldTermPrice = 1220.61, oldQty = 3, newQty = 3 (newTermPrice === oldTermPrice = 1220.61),
        // effectiveDate = 2024-04-27 (249/366): 1220.61 * 3 / 3 * 249 / 366 = 830.415 -> 830.42!
        const seatBothNonTerm = calculateSubscriptionProration({
            changeType: 'seat-change',
            convention: 'daily-actual',
            termStart: '2024-01-01',
            termEnd: '2024-12-31',
            effectiveDate: '2024-04-27',
            oldQuantity: 3,
            newQuantity: 3,
            oldTermPrice: '1220.61',
        });
        expect(seatBothNonTerm.exact.unusedOldCredit).toBe('830.42');
        expect(seatBothNonTerm.exact.proratedNewCharge).toBe('830.42');
        expect(seatBothNonTerm.exact.netAmountDue).toBe('0.00');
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
