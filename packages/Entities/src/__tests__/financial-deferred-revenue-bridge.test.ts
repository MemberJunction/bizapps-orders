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
});
