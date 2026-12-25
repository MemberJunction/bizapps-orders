import { describe, expect, it } from 'vitest';
import {
    ExcelFormulaError,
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

    it('rejects non-integer installment count', () => {
        expect(() =>
            buildExactInstallmentSchedule({
                totalDealGross: '1000.00',
                cadence: 'Monthly',
                firstDueDate: '2025-01-01',
                count: 2.5,
            }),
        ).toThrow(RangeError);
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

    it('selects the root nearest guess on multiple-root cash flows and handles extreme returns', () => {
        // F-7: -1000, +2500, -1540 at annual intervals has exact roots r = 0.10 and r = 0.40:
        // -1000 + 2500/(1+r) - 1540/(1+r)^2 = 0  => (1+r) = 1.1 or 1.4.
        const multiRoot = [
            { date: '2025-01-01', amount: -1000 },
            { date: '2026-01-01', amount: 2500 },
            { date: '2027-01-01', amount: -1540 },
        ];
        expect(Math.abs(calculateDealXirr(multiRoot, 0.1) - 0.1)).toBeLessThanOrEqual(1e-8);
        expect(Math.abs(calculateDealXirr(multiRoot, 0.12) - 0.1)).toBeLessThanOrEqual(1e-8);
        expect(Math.abs(calculateDealXirr(multiRoot, 0.4) - 0.4)).toBeLessThanOrEqual(1e-8);
        expect(Math.abs(calculateDealXirr(multiRoot, 0.38) - 0.4)).toBeLessThanOrEqual(1e-8);

        // High return: -100 -> +110 in 1 day => (1.1)^365 - 1 ≈ 1.28557e15.
        const oneDayHigh = calculateDealXirr([
            { date: '2025-01-01', amount: -100 },
            { date: '2025-01-02', amount: 110 },
        ]);
        const expectedHigh = Math.pow(1.1, 365) - 1;
        expect(Math.abs(oneDayHigh - expectedHigh) / expectedHigh).toBeLessThanOrEqual(1e-8);

        // Extreme negative representable in float64: -100 -> +1 in 90 days => 0.01^(365/90) - 1.
        const ninetyDayLoss = calculateDealXirr([
            { date: '2025-01-01', amount: -100 },
            { date: '2025-04-01', amount: 1 },
        ]);
        const expectedLoss = Math.pow(0.01, 365 / 90) - 1;
        expect(Math.abs(ninetyDayLoss - expectedLoss)).toBeLessThanOrEqual(1e-8);

        // Extreme negative that underflows IEEE-754 number precision near -100% (-100 -> +1 in 30 days)
        // throws typed ExcelFormulaError('#NUM!').
        try {
            calculateDealXirr([
                { date: '2025-01-01', amount: -100 },
                { date: '2025-01-31', amount: 1 },
            ]);
            expect.fail('Expected ExcelFormulaError(#NUM!)');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#NUM!');
        }
    });

    it('re-anchors offsets past zero-net leading dates even with large guesses', () => {
        // Leading exact zero cash flow: only real root is (60 / 50) - 1 = 0.2.
        const leadingZero = [
            { date: '2025-01-01', amount: 0 },
            { date: '2026-01-01', amount: -50 },
            { date: '2027-01-01', amount: 60 },
        ];
        for (const guess of [0.1, 10, 1000]) {
            expect(Math.abs(calculateDealXirr(leadingZero, guess) - 0.2)).toBeLessThanOrEqual(1e-8);
        }

        // Same-day offsetting flows (+100 / -100) netting to zero on the earliest date.
        const offsettingLead = [
            { date: '2025-01-01', amount: 100 },
            { date: '2025-01-01', amount: -100 },
            { date: '2026-01-01', amount: -50 },
            { date: '2027-01-01', amount: 60 },
        ];
        for (const guess of [0.1, 10, 1000]) {
            expect(Math.abs(calculateDealXirr(offsettingLead, guess) - 0.2)).toBeLessThanOrEqual(1e-8);
        }

        // Offsetting leading date leaving only positive net flows must throw #NUM!.
        try {
            calculateDealXirr([
                { date: '2025-01-01', amount: 100 },
                { date: '2025-01-01', amount: -100 },
                { date: '2026-01-01', amount: 50 },
                { date: '2027-01-01', amount: 60 },
            ]);
            expect.fail('Expected ExcelFormulaError(#NUM!)');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#NUM!');
        }
    });

    it('throws typed ExcelFormulaError (#NUM! / #VALUE!) for invalid XNPV & XIRR inputs', () => {
        // F-9: rate <= -1 -> #NUM!
        try {
            calculateDealXnpv(-1, [{ date: '2025-01-01', amount: 100 }]);
            expect.fail('Expected #NUM!');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#NUM!');
        }

        // F-9: flow dated before first flow -> #NUM!
        try {
            calculateDealXnpv(0.08, [
                { date: '2025-06-01', amount: -1000 },
                { date: '2025-01-01', amount: 1200 },
            ]);
            expect.fail('Expected #NUM!');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#NUM!');
        }

        // F-9: empty flows -> #VALUE!
        try {
            calculateDealXnpv(0.08, []);
            expect.fail('Expected #VALUE!');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#VALUE!');
        }

        // F-9: same-sign XIRR -> #NUM!
        try {
            calculateDealXirr([
                { date: '2025-01-01', amount: 100 },
                { date: '2026-01-01', amount: 200 },
            ]);
            expect.fail('Expected #NUM!');
        } catch (err) {
            expect(err).toBeInstanceOf(ExcelFormulaError);
            expect((err as ExcelFormulaError).code).toBe('#NUM!');
        }

        // F-1: non-ISO date strings must surface #VALUE! from both XNPV and XIRR.
        for (const badDate of ['2026/01/15', '2025-2-29', '1', '2026', '2026-01-15 00:00:00']) {
            try {
                calculateDealXnpv(0.08, [
                    { date: badDate, amount: -1000 },
                    { date: '2026-12-31', amount: 1200 },
                ]);
                expect.fail(`Expected #VALUE! from XNPV for '${badDate}'`);
            } catch (err) {
                expect(err).toBeInstanceOf(ExcelFormulaError);
                expect((err as ExcelFormulaError).code).toBe('#VALUE!');
            }

            try {
                calculateDealXirr([
                    { date: badDate, amount: -1000 },
                    { date: '2026-12-31', amount: 1200 },
                ]);
                expect.fail(`Expected #VALUE! from XIRR for '${badDate}'`);
            } catch (err) {
                expect(err).toBeInstanceOf(ExcelFormulaError);
                expect((err as ExcelFormulaError).code).toBe('#VALUE!');
            }
        }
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
        expect(baseline.effectiveDiscountYield).not.toBeNull();
        // F-8: effectiveDiscountYield = (discount / upfrontAmount) / weightedAvgLifeYears.
        // For 40k at t=0, 40k at t=1yr, 40k at t=2yr (non-leap 2025 & 2026): W = (0+365+730)/(3*365) = 1.0 yr.
        // Expected yield = (6,000 / 114,000) / 1.0 = 0.0526315789... (distinct from compound XIRR ~0.053564).
        expect(
            Math.abs((baseline.effectiveDiscountYield as number) - 6000 / 114_000),
        ).toBeLessThanOrEqual(1e-8);
        expect(baseline.effectiveDiscountYield).not.toBe(baseline.impliedFinancingApr);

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

    it('rejects a supplied installmentSchedule that does not tie to totalDealGross', () => {
        // F-11: non-tying schedule must throw RangeError.
        expect(() =>
            compareUpfrontVsInstallments({
                totalDealGross: '1000.00',
                discountRate: 0.08,
                upfrontDate: '2025-01-01',
                installmentSchedule: [
                    {
                        installmentNumber: 1,
                        dueDate: '2025-06-01',
                        amount: 1.0,
                        cumulativeAmount: 1.0,
                        remainingBalance: 999.0,
                        isDeposit: false,
                    },
                ],
            }),
        ).toThrow(RangeError);
    });

    it('reports negative breakEvenUpfrontDiscountPct for negative discount rates', () => {
        const result = compareUpfrontVsInstallments({
            totalDealGross: '1000.00',
            discountRate: -0.05,
            upfrontDate: '2025-01-01',
            installmentSchedule: {
                cadence: 'Annual',
                firstDueDate: '2026-01-01',
                count: 1,
            },
        });
        expect(result.breakEvenUpfrontDiscountPct).toBeLessThan(0);
    });
});
