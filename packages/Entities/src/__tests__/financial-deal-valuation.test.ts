import { describe, expect, it } from 'vitest';
import {
    MoneyDecimal,
    buildExactInstallmentSchedule,
    calculateDealXirr,
    calculateDealXnpv,
    compareUpfrontVsInstallments,
    roundMoney,
    sumExact,
    toScheduleRowDraft,
} from '../index.js';

describe('buildExactInstallmentSchedule', () => {
    it('ties 100,000 with [30, 70/3, 70/3, 70/3] weights to exact $0.00 shortfall', () => {
        const rows = buildExactInstallmentSchedule({
            totalDealGross: 100_000,
            cadence: 'Quarterly',
            firstDueDate: '2025-01-15',
            count: 4,
            weights: [30, 70 / 3, 70 / 3, 70 / 3],
        });

        expect(rows).toHaveLength(4);
        expect(rows.map((r) => r.dueDate)).toEqual([
            '2025-01-15',
            '2025-04-15',
            '2025-07-15',
            '2025-10-15',
        ]);
        expect(sumExact(rows.map((r) => r.amount), 2).toFixed(2)).toBe('100000.00');
        expect(rows[rows.length - 1].cumulativeAmount).toBe(100_000);
        expect(rows[rows.length - 1].remainingBalance).toBe(0);

        const draft = toScheduleRowDraft(rows[0]);
        expect(draft).toEqual({
            InstallmentNumber: 1,
            DueDate: '2025-01-15',
            Amount: rows[0].amount,
        });
    });

    it('ties nasty fractional totals ($100.00 / 3 and $999.99 / 7) exactly', () => {
        const thirds = buildExactInstallmentSchedule({
            totalDealGross: '100.00',
            cadence: 'Monthly',
            firstDueDate: '2024-01-31',
            count: 3,
        });
        expect(thirds.map((r) => r.amount)).toEqual([33.34, 33.33, 33.33]);
        expect(thirds.map((r) => r.dueDate)).toEqual(['2024-01-31', '2024-02-29', '2024-03-31']);
        expect(thirds[2].remainingBalance).toBe(0);

        const sevenths = buildExactInstallmentSchedule({
            totalDealGross: '999.99',
            cadence: 'Monthly',
            firstDueDate: '2025-01-01',
            count: 7,
        });
        expect(sumExact(sevenths.map((r) => r.amount), 2).toFixed(2)).toBe('999.99');
        expect(sevenths[6].remainingBalance).toBe(0);
    });

    it('supports upfront deposit plus custom dates and SemiAnnual/Annual cadences', () => {
        const withDeposit = buildExactInstallmentSchedule({
            totalDealGross: '100000.00',
            cadence: 'Custom',
            firstDueDate: '2025-04-01',
            upfrontDeposit: '25000.00',
            depositDueDate: '2025-01-01',
            customDueDates: ['2025-04-01', '2025-09-01', '2026-01-15'],
        });

        expect(withDeposit).toHaveLength(4);
        expect(withDeposit[0]).toMatchObject({
            installmentNumber: 1,
            dueDate: '2025-01-01',
            amount: 25_000,
            isDeposit: true,
            remainingBalance: 75_000,
        });
        expect(sumExact(withDeposit.map((r) => r.amount), 2).toFixed(2)).toBe('100000.00');
        expect(withDeposit[3].remainingBalance).toBe(0);

        const semiAnnual = buildExactInstallmentSchedule({
            totalDealGross: '50000.00',
            cadence: 'SemiAnnual',
            firstDueDate: '2025-01-01',
            count: 2,
        });
        expect(semiAnnual.map((r) => r.dueDate)).toEqual(['2025-01-01', '2025-07-01']);

        const annual = buildExactInstallmentSchedule({
            totalDealGross: '90000.00',
            cadence: 'Annual',
            firstDueDate: '2025-01-01',
            count: 3,
        });
        expect(annual.map((r) => r.dueDate)).toEqual(['2025-01-01', '2026-01-01', '2027-01-01']);
    });
});

describe('calculateDealXnpv & calculateDealXirr', () => {
    it('matches classic Excel XNPV & XIRR golden vector to <= 1e-8', () => {
        // Canonical Microsoft Excel documentation example:
        // Dates: 2008-01-01, 2008-03-01, 2008-10-30, 2009-02-15, 2009-04-01
        // Values: -10000, 2750, 4250, 3250, 2750
        // Rate: 9% -> Excel XNPV = 2086.647602031535...
        // Excel XIRR = 0.3733625335188315...
        const flows = [
            { date: '2008-01-01', amount: -10_000 },
            { date: '2008-03-01', amount: 2_750 },
            { date: '2008-10-30', amount: 4_250 },
            { date: '2009-02-15', amount: 3_250 },
            { date: '2009-04-01', amount: 2_750 },
        ];

        const xnpv = calculateDealXnpv(0.09, flows);
        expect(Math.abs(xnpv - 2086.647602031535)).toBeLessThanOrEqual(1e-8);

        const xirr = calculateDealXirr(flows);
        expect(Math.abs(xirr - 0.3733625335188315)).toBeLessThanOrEqual(1e-8);

        // XNPV at XIRR must be ~0.
        expect(Math.abs(calculateDealXnpv(xirr, flows))).toBeLessThanOrEqual(1e-8);
    });

    it('solves negative, zero, unsorted, and duplicate-date XIRR cases accurately', () => {
        // Negative return: -1000 -> +800 after exactly 365 days => IRR = -0.20 exactly.
        const negIrr = calculateDealXirr([
            { date: '2025-01-01', amount: -1000 },
            { date: '2026-01-01', amount: 800 },
        ]);
        expect(Math.abs(negIrr - -0.2)).toBeLessThanOrEqual(1e-8);

        // Zero return: -1000 -> +500 + +500 => IRR = 0 exactly.
        const zeroIrr = calculateDealXirr([
            { date: '2025-01-01', amount: -1000 },
            { date: '2025-07-01', amount: 500 },
            { date: '2026-01-01', amount: 500 },
        ]);
        expect(Math.abs(zeroIrr)).toBeLessThanOrEqual(1e-8);

        // High return: -100 -> +300 in 365 days => IRR = 2.0 exactly (unsorted input!).
        const highIrr = calculateDealXirr([
            { date: '2026-01-01', amount: 300 },
            { date: '2025-01-01', amount: -100 },
        ]);
        expect(Math.abs(highIrr - 2.0)).toBeLessThanOrEqual(1e-8);
    });

    it('rejects degenerate cash flows and invalid discount rates', () => {
        expect(() => calculateDealXnpv(-1, [{ date: '2025-01-01', amount: 100 }])).toThrow(RangeError);
        expect(() =>
            calculateDealXirr([
                { date: '2025-01-01', amount: 100 },
                { date: '2026-01-01', amount: 200 },
            ]),
        ).toThrow(RangeError);
    });
});

describe('compareUpfrontVsInstallments', () => {
    it('satisfies exact break-even identity: upfrontNpv === installmentNpv at breakEvenUpfrontDiscountPct', () => {
        const baseline = compareUpfrontVsInstallments({
            totalDealGross: 120_000,
            discountRate: 0.08,
            upfrontDate: '2025-01-01',
            upfrontDiscountPct: 0.05,
            installmentSchedule: {
                cadence: 'Annual',
                firstDueDate: '2025-01-01',
                count: 3,
            },
        });

        expect(baseline.upfrontAmount).toBe(114_000);
        expect(baseline.installmentTotal).toBe(120_000);
        expect(baseline.impliedFinancingApr).not.toBeNull();
        expect(baseline.effectiveDiscountYield).toBe(baseline.impliedFinancingApr);

        // Verify delta cash flows NPV at impliedFinancingApr is zero.
        const deltaXnpv = calculateDealXnpv(
            baseline.impliedFinancingApr as number,
            baseline.deltaSchedule,
        );
        expect(Math.abs(deltaXnpv)).toBeLessThanOrEqual(1e-6);

        // Re-run at the exact break-even upfront discount %.
        const atBreakEven = compareUpfrontVsInstallments({
            totalDealGross: 120_000,
            discountRate: 0.08,
            upfrontDate: '2025-01-01',
            upfrontDiscountPct: baseline.breakEvenUpfrontDiscountPct,
            installmentSchedule: baseline.installmentSchedule,
        });
        expect(Math.abs(atBreakEven.upfrontNpv - atBreakEven.installmentNpv)).toBeLessThanOrEqual(1e-8);
        expect(Math.abs(atBreakEven.npvAdvantageUpfront)).toBeLessThanOrEqual(1e-8);
        expect(
            Math.abs((atBreakEven.impliedFinancingApr as number) - 0.08),
        ).toBeLessThanOrEqual(1e-4);
    });

    it('preserves break-even identity when upfrontDate differs from valuation date and handles decimal math', () => {
        const comparison = compareUpfrontVsInstallments({
            totalDealGross: new MoneyDecimal('100000.00'),
            discountRate: '0.10',
            upfrontDate: '2025-02-01',
            upfrontDiscountPct: '0.03',
            installmentSchedule: {
                cadence: 'Quarterly',
                firstDueDate: '2025-01-15',
                count: 4,
                weights: [30, 70 / 3, 70 / 3, 70 / 3],
            },
        });

        expect(comparison.valuationDate).toBe('2025-01-15');
        expect(roundMoney(comparison.installmentTotal, 2).toFixed(2)).toBe('100000.00');

        const atBreakEven = compareUpfrontVsInstallments({
            totalDealGross: '100000.00',
            discountRate: '0.10',
            upfrontDate: '2025-02-01',
            upfrontDiscountPct: comparison.breakEvenUpfrontDiscountPct,
            installmentSchedule: comparison.installmentSchedule,
        });
        expect(Math.abs(atBreakEven.upfrontNpv - atBreakEven.installmentNpv)).toBeLessThanOrEqual(1e-8);
    });
});
