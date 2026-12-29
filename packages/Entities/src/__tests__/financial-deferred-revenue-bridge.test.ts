import { describe, expect, it } from 'vitest';
import {
    buildExactInstallmentSchedule,
    buildOrderDeferredRevenueBridge,
    sumExact,
} from '../index.js';

describe('buildOrderDeferredRevenueBridge', () => {
    it('builds balanced ASC 606 JE drafts, zero ending deferred revenue, and exact FP&A inflows', () => {
        const installments = buildExactInstallmentSchedule({
            totalDealGross: '100000.00',
            cadence: 'Quarterly',
            firstDueDate: '2025-01-01',
            count: 4,
            weights: [30, 70 / 3, 70 / 3, 70 / 3],
        });

        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-001',
            companyId: 'co-001',
            orderNumber: 'ORD-2025-001',
            currencyCode: 'USD',
            bookingDate: '2024-12-15',
            lines: [
                {
                    orderLineId: 'line-sub',
                    lineNumber: 1,
                    description: 'Annual Platform Subscription',
                    netAmount: '100.00',
                    grossAmount: '100.00',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    cadenceMonths: 1,
                    deferredRevenueAccountId: 'gl-def-rev',
                    revenueAccountId: 'gl-sales',
                    dimensions: [{ dimensionId: 'dim-dept', dimensionValueId: 'val-saas' }],
                },
                {
                    orderLineId: 'line-daily',
                    lineNumber: 2,
                    description: 'Leap-Year Support Package',
                    netAmount: '999.99',
                    grossAmount: '999.99',
                    servicePeriodStart: '2024-01-01',
                    servicePeriodEnd: '2024-12-31',
                    recognitionMethod: 'ratable-daily',
                    deferredRevenueAccountId: 'gl-def-rev',
                    revenueAccountId: 'gl-support',
                },
                {
                    orderLineId: 'line-hw',
                    lineNumber: 3,
                    description: 'Onboarding Hardware',
                    netAmount: '4210.97',
                    grossAmount: '4210.97',
                    recognitionMethod: 'point-in-time',
                    deferredRevenueAccountId: 'gl-def-rev',
                    revenueAccountId: 'gl-hw',
                },
                {
                    orderLineId: 'line-ms',
                    lineNumber: 4,
                    description: 'Implementation Milestones',
                    netAmount: '94689.04',
                    grossAmount: '94689.04',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-06-30',
                    recognitionMethod: 'milestone',
                    milestones: [
                        { date: '2025-02-15', weight: 1, label: 'Kickoff' },
                        { date: '2025-04-15', weight: 1, label: 'UAT' },
                        { date: '2025-06-30', weight: 1, label: 'Go-Live' },
                    ],
                    deferredRevenueAccountId: 'gl-def-rev',
                    revenueAccountId: 'gl-services',
                },
            ],
            installmentSchedule: installments.map((r) => ({
                installmentNumber: r.installmentNumber,
                dueDate: r.dueDate,
                amount: r.amount,
            })),
        });

        expect(bridge.totalOrderNetAmount).toBe(100_000);
        expect(bridge.totalOrderGrossAmount).toBe(100_000);

        // Every line sums exactly to its net amount with zero variance.
        for (const line of bridge.lineSchedules) {
            expect(line.variance).toBe(0);
            expect(line.scheduledTotal).toBe(line.netAmount);
        }

        // Total scheduled recognition equals total order net to exact $0.00.
        expect(bridge.accountingAsc606Schedule.totalScheduledRecognition).toBe(100_000);
        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);

        // Every JE draft satisfies debits === credits to exact $0.00.
        for (const je of bridge.accountingAsc606Schedule.journalEntryDrafts) {
            expect(je.isBalanced).toBe(true);
            expect(
                sumExact(je.lines.map((l) => l.debitAmount), 2).equals(
                    sumExact(je.lines.map((l) => l.creditAmount), 2),
                ),
            ).toBe(true);
            expect(je.totalDebits).toBe(je.totalCredits);
        }

        // Roll-forward accounting identity & zero ending deferred balance.
        const rf = bridge.deferredRevenueRollForward;
        expect(rf.length).toBeGreaterThan(0);
        for (let i = 0; i < rf.length; i++) {
            const row = rf[i];
            if (i > 0) expect(row.openingDeferred).toBe(rf[i - 1].endingDeferred);
            const expectedEnding = sumExact(
                [row.openingDeferred, row.bookingsAdded, -row.revenueRecognized],
                2,
            ).toNumber();
            expect(row.endingDeferred).toBe(expectedEnding);
        }
        expect(rf[rf.length - 1].endingDeferred).toBe(0);

        // FP&A cash-flow forecast lines tie exactly to order gross.
        expect(bridge.fpnaCashFlowForecastLines).toHaveLength(4);
        expect(
            sumExact(
                bridge.fpnaCashFlowForecastLines.map((l) => l.amount),
                2,
            ).toFixed(2),
        ).toBe('100000.00');
        expect(bridge.fpnaCashFlowForecastLines[0].sourceType).toBe('OrderInstallment');
        expect(bridge.fpnaCashFlowForecastLines[0].originOrderId).toBe('ord-001');
    });

    it('handles negative/reversal deferred lines and defaults FP&A line to bookingDate', () => {
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-rev',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            defaultProbabilityWeight: 0.9,
            sourceType: 'UpfrontBooking',
            lines: [
                {
                    orderLineId: 'line-rev',
                    netAmount: '-100.00',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-03-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-sales',
                },
            ],
        });

        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        const rf = bridge.deferredRevenueRollForward;
        expect(rf[rf.length - 1].endingDeferred).toBe(0);

        // Reversal entries credit Deferred Revenue and debit Sales.
        const firstJe = bridge.accountingAsc606Schedule.journalEntryDrafts[0];
        const defLine = firstJe.lines.find((l) => l.glAccountId === 'gl-def');
        const salesLine = firstJe.lines.find((l) => l.glAccountId === 'gl-sales');
        expect(defLine?.creditAmount).toBe(33.34);
        expect(salesLine?.debitAmount).toBe(33.34);

        expect(bridge.fpnaCashFlowForecastLines).toHaveLength(1);
        expect(bridge.fpnaCashFlowForecastLines[0].expectedCashDate).toBe('2025-01-01');
        expect(bridge.fpnaCashFlowForecastLines[0].amount).toBe(-100);
        expect(bridge.fpnaCashFlowForecastLines[0].weightedAmount).toBe(-90);
    });

    it('conserves pennies on ratable-daily leap-year schedule for $13,260.0325 - $9,049.065', () => {
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-leap',
            companyId: 'co-001',
            bookingDate: '2024-01-01',
            lines: [
                {
                    orderLineId: 'line-1',
                    netAmount: '4210.97',
                    servicePeriodStart: '2024-01-01',
                    servicePeriodEnd: '2024-12-31',
                    recognitionMethod: 'ratable-daily',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge.lineSchedules[0].slices).toHaveLength(12);
        expect(bridge.lineSchedules[0].variance).toBe(0);
        expect(bridge.deferredRevenueRollForward[11].endingDeferred).toBe(0);
    });

    it('emits one JE draft per distinct recognitionDate when monthly, milestone, and daily lines share a month', () => {
        // F-3: each slice's JE draft effectiveDate must equal its exact recognitionDate.
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-dates',
            companyId: 'co-001',
            bookingDate: '2025-06-01',
            lines: [
                {
                    orderLineId: 'l-monthly',
                    netAmount: '120.00',
                    servicePeriodStart: '2025-06-01',
                    servicePeriodEnd: '2025-06-30',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                    arAccountId: 'gl-ar', // F-13: emitted on lineSchedule
                },
                {
                    orderLineId: 'l-milestone',
                    netAmount: '5000.00',
                    recognitionMethod: 'milestone',
                    milestoneDate: '2025-06-28',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-daily',
                    netAmount: '300.00',
                    servicePeriodStart: '2025-06-01',
                    servicePeriodEnd: '2025-06-30',
                    recognitionMethod: 'ratable-daily',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge.lineSchedules[0].arAccountId).toBe('gl-ar');
        const drafts = bridge.accountingAsc606Schedule.journalEntryDrafts;
        expect(drafts.map((d) => d.effectiveDate)).toEqual([
            '2025-06-01',
            '2025-06-28',
            '2025-06-30',
        ]);
        expect(drafts[0].totalDebits).toBe(120);
        expect(drafts[1].totalDebits).toBe(5000);
        expect(drafts[2].totalDebits).toBe(300);

        for (const draft of drafts) {
            for (const jeLine of draft.lines) {
                const slice = bridge.lineSchedules
                    .flatMap((ls) => ls.slices)
                    .find((s) => s.orderLineId === jeLine.orderLineId);
                expect(slice?.recognitionDate).toBe(draft.effectiveDate);
            }
        }
    });

    it('honors explicit amounts on mixed milestone definitions and rejects excess explicit amounts', () => {
        // F-5: [{ amount: 900 }, {}] for net 1000 must give 900 and 100, NOT 500/500.
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-ms-mix',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-ms',
                    netAmount: '1000.00',
                    recognitionMethod: 'milestone',
                    milestones: [
                        { date: '2025-02-01', amount: '900.00', label: 'Primary' },
                        { date: '2025-05-01', label: 'Remainder' },
                    ],
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(bridge.lineSchedules[0].slices.map((s) => s.amount)).toEqual([900, 100]);

        expect(() =>
            buildOrderDeferredRevenueBridge({
                orderId: 'ord-ms-bad',
                companyId: 'co-001',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-ms',
                        netAmount: '1000.00',
                        recognitionMethod: 'milestone',
                        milestones: [
                            { date: '2025-02-01', amount: '1200.00' },
                            { date: '2025-05-01' },
                        ],
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);
    });

    it('buckets pre-booking releases as catch-up in booking period so positive roll-forward never goes negative', () => {
        // F-6: service starts 2025-01-01, booked 2025-06-15.
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-catchup',
            companyId: 'co-001',
            bookingDate: '2025-06-15',
            lines: [
                {
                    orderLineId: 'l-retro',
                    netAmount: '1200.00',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        const rf = bridge.deferredRevenueRollForward;
        expect(rf[0].periodKey).toBe('2025-06');
        expect(rf[0].bookingsAdded).toBe(1200);
        expect(rf[0].revenueRecognized).toBe(600); // Jan-May catch-up (500) + June (100)
        expect(rf[0].endingDeferred).toBe(600);
        for (const row of rf) {
            expect(row.openingDeferred).toBeGreaterThanOrEqual(0);
            expect(row.endingDeferred).toBeGreaterThanOrEqual(0);
        }
        expect(rf[rf.length - 1].endingDeferred).toBe(0);
    });

    it('front-loads ratable-monthly rounding remainder into period 0 matching EvenOverTimeDriver', () => {
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-even-parity',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-100-6',
                    netAmount: '100.00',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-06-30',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-1200-12',
                    netAmount: '1200.01',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-neg-100-6',
                    netAmount: '-100.00',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-06-30',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            16.65, 16.67, 16.67, 16.67, 16.67, 16.67,
        ]);
        expect(bridge.lineSchedules[1].slices.map((s) => s.amount)).toEqual([
            100.01, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100,
        ]);
        expect(bridge.lineSchedules[2].slices.map((s) => s.amount)).toEqual([
            -16.65, -16.67, -16.67, -16.67, -16.67, -16.67,
        ]);
        for (const line of bridge.lineSchedules) {
            expect(line.variance).toBe(0);
        }
        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
    });

    it('matches EvenOverTimeDriver rounding on half-cent ties and negative magnitude-first lines', () => {
        const bridge = buildOrderDeferredRevenueBridge({
            orderId: 'ord-even-ties',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-102486-12',
                    netAmount: '1024.86',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-427-2',
                    netAmount: '4.27',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-02-28',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-neg-003-2',
                    netAmount: '-0.03',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-02-28',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-neg-102486-12',
                    netAmount: '-1024.86',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            85.46, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4,
        ]);
        expect(bridge.lineSchedules[1].slices.map((s) => s.amount)).toEqual([2.14, 2.13]);
        // Magnitude-first: 0.03/2 -> [0.01, 0.02], negated -> [-0.01, -0.02] (not raw [-0.02, -0.01]).
        expect(bridge.lineSchedules[2].slices.map((s) => s.amount)).toEqual([-0.01, -0.02]);
        expect(bridge.lineSchedules[3].slices.map((s) => s.amount)).toEqual([
            -85.46, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4, -85.4,
        ]);
        for (const line of bridge.lineSchedules) {
            expect(line.variance).toBe(0);
        }
        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
    });

    it('uses exact Decimal.js rounding for ratable-monthly at non-2 decimal places including half-unit ties and negative lines', () => {
        // decimalPlaces=3: 1000.194 / 12 = 83.3495 -> HALF_UP base 83.350, first = 1000.194 - 11*83.350 = 83.344
        // decimalPlaces=3: 33.102 / 12 = 2.7585 -> HALF_UP base 2.759, first = 33.102 - 11*2.759 = 2.753
        const bridge3 = buildOrderDeferredRevenueBridge({
            orderId: 'ord-dp3',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            decimalPlaces: 3,
            roundingMode: 'ROUND_HALF_UP',
            lines: [
                {
                    orderLineId: 'l-pos-3',
                    netAmount: '1000.194',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-small-3',
                    netAmount: '33.102',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-neg-3',
                    netAmount: '-1000.194',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge3.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            83.344, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35, 83.35,
        ]);
        expect(bridge3.lineSchedules[1].slices.map((s) => s.amount)).toEqual([
            2.753, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759, 2.759,
        ]);
        expect(bridge3.lineSchedules[2].slices.map((s) => s.amount)).toEqual([
            -83.344, -83.35, -83.35, -83.35, -83.35, -83.35, -83.35, -83.35, -83.35, -83.35, -83.35,
            -83.35,
        ]);
        for (const line of bridge3.lineSchedules) {
            expect(line.variance).toBe(0);
        }
        expect(bridge3.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        const rf3 = bridge3.deferredRevenueRollForward;
        expect(rf3[rf3.length - 1].endingDeferred).toBe(0);

        // decimalPlaces=4: 100.0110 / 12 = 8.33425 -> HALF_UP base 8.3343, first = 100.0110 - 11*8.3343 = 8.3337
        const bridge4 = buildOrderDeferredRevenueBridge({
            orderId: 'ord-dp4',
            companyId: 'co-001',
            bookingDate: '2025-01-01',
            decimalPlaces: 4,
            roundingMode: 'ROUND_HALF_UP',
            lines: [
                {
                    orderLineId: 'l-pos-4',
                    netAmount: '100.0110',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
                {
                    orderLineId: 'l-neg-4',
                    netAmount: '-100.0110',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    recognitionMethod: 'ratable-monthly',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(bridge4.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            8.3337, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343, 8.3343,
            8.3343,
        ]);
        expect(bridge4.lineSchedules[1].slices.map((s) => s.amount)).toEqual([
            -8.3337, -8.3343, -8.3343, -8.3343, -8.3343, -8.3343, -8.3343, -8.3343, -8.3343, -8.3343,
            -8.3343, -8.3343,
        ]);
        for (const line of bridge4.lineSchedules) {
            expect(line.variance).toBe(0);
        }
        expect(bridge4.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        const rf4 = bridge4.deferredRevenueRollForward;
        expect(rf4[rf4.length - 1].endingDeferred).toBe(0);
    });

    it('rejects a supplied installmentSchedule that does not tie to totalOrderGross', () => {
        // F-11
        expect(() =>
            buildOrderDeferredRevenueBridge({
                orderId: 'ord-bad-sched',
                companyId: 'co-001',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-1',
                        netAmount: '1000.00',
                        recognitionMethod: 'point-in-time',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
                installmentSchedule: [{ dueDate: '2025-02-01', amount: '1.00' }],
            }),
        ).toThrow(RangeError);
    });

    it('rejects reversed service windows across every recognition method and inverted precomputed slices (F-1)', () => {
        const methods = ['point-in-time', 'milestone', 'ratable-daily', 'ratable-monthly'] as const;
        for (const recognitionMethod of methods) {
            const lineId = `line-rev-${recognitionMethod}`;
            expect(() =>
                buildOrderDeferredRevenueBridge({
                    orderId: 'ord-rev-window',
                    companyId: 'co-001',
                    bookingDate: '2026-01-01',
                    lines: [
                        {
                            orderLineId: lineId,
                            netAmount: '1200.00',
                            recognitionMethod,
                            servicePeriodStart: '2026-12-31',
                            servicePeriodEnd: '2026-01-01',
                            deferredRevenueAccountId: 'gl-def',
                            revenueAccountId: 'gl-rev',
                        },
                    ],
                }),
            ).toThrow(new RegExp(lineId));
        }

        // Precomputed slices with inverted bounds must also be rejected naming orderLineId.
        expect(() =>
            buildOrderDeferredRevenueBridge({
                orderId: 'ord-rev-precomp',
                companyId: 'co-001',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'line-inv-precomp',
                        netAmount: '500.00',
                        recognitionMethod: 'ratable-monthly',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                        precomputedSlices: [
                            {
                                periodStart: '2026-06-01',
                                periodEnd: '2026-03-01',
                                recognitionDate: '2026-06-01',
                                amount: '500.00',
                            },
                        ],
                    },
                ],
            }),
        ).toThrow(/line-inv-precomp/);
    });

    it('clamps milestone periodStart to never exceed periodEnd on early deposit milestones (F-1)', () => {
        // Multi-milestone: first milestone dated before servicePeriodStart.
        const multi = buildOrderDeferredRevenueBridge({
            orderId: 'ord-ms-early',
            companyId: 'co-001',
            bookingDate: '2026-03-01',
            lines: [
                {
                    orderLineId: 'line-ms-multi',
                    netAmount: '1000.00',
                    recognitionMethod: 'milestone',
                    servicePeriodStart: '2026-06-01',
                    servicePeriodEnd: '2026-12-31',
                    milestones: [
                        { date: '2026-03-15', amount: '300.00', label: 'Deposit' },
                        { date: '2026-09-01', amount: '700.00', label: 'Go-Live' },
                    ],
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(multi.lineSchedules[0].slices[0].periodStart).toBe('2026-03-15');
        expect(multi.lineSchedules[0].slices[0].periodEnd).toBe('2026-03-15');
        expect(multi.accountingAsc606Schedule.journalEntryDrafts[0].effectiveDate).toBe('2026-03-15');
        expect(multi.accountingAsc606Schedule.journalEntryDrafts[0].periodStart).toBe('2026-03-15');
        expect(multi.accountingAsc606Schedule.journalEntryDrafts[0].periodEnd).toBe('2026-03-15');
        for (const slice of multi.lineSchedules[0].slices) {
            expect(slice.periodStart <= slice.periodEnd).toBe(true);
        }

        // Single milestone dated before bookingDate with no servicePeriodStart.
        const single = buildOrderDeferredRevenueBridge({
            orderId: 'ord-ms-single-early',
            companyId: 'co-001',
            bookingDate: '2026-03-01',
            lines: [
                {
                    orderLineId: 'line-ms-single',
                    netAmount: '500.00',
                    recognitionMethod: 'milestone',
                    milestoneDate: '2026-01-10',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(single.lineSchedules[0].slices[0].periodStart).toBe('2026-01-10');
        expect(single.lineSchedules[0].slices[0].periodEnd).toBe('2026-01-10');
        expect(single.accountingAsc606Schedule.journalEntryDrafts[0].effectiveDate).toBe('2026-01-10');
        expect(single.accountingAsc606Schedule.journalEntryDrafts[0].periodStart).toBe('2026-01-10');
        expect(single.accountingAsc606Schedule.journalEntryDrafts[0].periodEnd).toBe('2026-01-10');
    });

    it('rejects non-positive, fractional, NaN, and infinite cadenceMonths (F-2)', () => {
        for (const badCadence of [Number.NaN, Number.POSITIVE_INFINITY, Number.NEGATIVE_INFINITY, 0, -3, 1.5]) {
            expect(() =>
                buildOrderDeferredRevenueBridge({
                    orderId: 'ord-bad-cadence',
                    companyId: 'co-001',
                    bookingDate: '2026-01-01',
                    lines: [
                        {
                            orderLineId: 'line-bad-cadence',
                            netAmount: '1200.00',
                            recognitionMethod: 'ratable-monthly',
                            cadenceMonths: badCadence,
                            servicePeriodStart: '2026-01-01',
                            servicePeriodEnd: '2026-12-31',
                            deferredRevenueAccountId: 'gl-def',
                            revenueAccountId: 'gl-rev',
                        },
                    ],
                }),
            ).toThrow(RangeError);
        }
    });
});
