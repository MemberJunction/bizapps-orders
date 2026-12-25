import { describe, expect, it } from 'vitest';
import { sumExact } from '@mj-biz-apps/orders-entities';
import {
    BuildBridgeFromRevRecSchedule,
    BuildOrderBridgeFromLines,
    BuildPaymentSchedule,
    EvenOverTimeDriver,
    VerifyRevRecScheduleExact,
} from '../index.js';

describe('DeferredRevenueBridge (CoreEntitiesServer adapter)', () => {
    it('verifies exact RevRecSchedule totals and catches penny drift', () => {
        const driver = new EvenOverTimeDriver();
        const schedule = driver.BuildSchedule({
            Amount: 100.0,
            BookingDate: new Date('2025-01-01T00:00:00.000Z'),
            ServicePeriodStart: new Date('2025-01-01T00:00:00.000Z'),
            ServicePeriodEnd: new Date('2025-03-31T00:00:00.000Z'),
        });

        const ok = VerifyRevRecScheduleExact(schedule, 100.0);
        expect(ok.valid).toBe(true);
        expect(ok.exactVariance).toBe('0.00');

        const drifted = {
            Entries: schedule.Entries.map((e) => ({ ...e, Amount: 33.33 })),
        };
        const bad = VerifyRevRecScheduleExact(drifted, 100.0);
        expect(bad.valid).toBe(false);
        expect(bad.exactVariance).toBe('0.01');
    });

    it('bridges EvenOverTime RevRecSchedule + PaymentScheduleBehavior rows into balanced JE drafts', () => {
        const driver = new EvenOverTimeDriver();
        const revRecSchedule = driver.BuildSchedule({
            Amount: 100_000,
            BookingDate: new Date('2025-01-01T00:00:00.000Z'),
            ServicePeriodStart: new Date('2025-01-01T00:00:00.000Z'),
            ServicePeriodEnd: new Date('2025-12-31T00:00:00.000Z'),
        });

        const paymentSchedule = BuildPaymentSchedule({
            Total: 100_000,
            Count: 4,
            Cadence: 'Quarterly',
            FirstDueDate: '2025-01-01',
            Weights: [30, 70 / 3, 70 / 3, 70 / 3],
        });

        const bridge = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-srv-1',
            companyId: 'co-srv-1',
            orderNumber: 'ORD-SRV-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'line-1',
                    lineNumber: 1,
                    description: 'Enterprise Annual Subscription',
                    netAmount: 100_000,
                    schedule: revRecSchedule,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                    subscriptionTermId: 'term-1',
                },
            ],
            installmentSchedule: paymentSchedule,
        });

        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        expect(bridge.accountingAsc606Schedule.totalScheduledRecognition).toBe(100_000);
        expect(bridge.accountingAsc606Schedule.journalEntryDrafts).toHaveLength(12);
        expect(
            bridge.deferredRevenueRollForward[bridge.deferredRevenueRollForward.length - 1]
                .endingDeferred,
        ).toBe(0);
        expect(
            sumExact(
                bridge.fpnaCashFlowForecastLines.map((l) => l.amount),
                2,
            ).toFixed(2),
        ).toBe('100000.00');
    });

    it('rejects penny-drifted RevRecSchedule by default and reconciles when enabled', () => {
        const driftedSchedule = {
            Entries: [
                {
                    RecognitionDate: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-01-31T00:00:00.000Z'),
                    Amount: 33.33,
                },
                {
                    RecognitionDate: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-02-28T00:00:00.000Z'),
                    Amount: 33.33,
                },
                {
                    RecognitionDate: new Date('2025-03-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-03-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-03-31T00:00:00.000Z'),
                    Amount: 33.33,
                },
            ],
        };

        expect(() =>
            BuildBridgeFromRevRecSchedule({
                orderId: 'ord-drift',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'line-d',
                        netAmount: 100,
                        schedule: driftedSchedule,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);

        const reconciled = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-drift',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            reconcileRoundingDrift: true,
            lines: [
                {
                    orderLineId: 'line-d',
                    netAmount: 100,
                    schedule: driftedSchedule,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        expect(reconciled.accountingAsc606Schedule.totalScheduledRecognition).toBe(100);
        expect(reconciled.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        expect(reconciled.deferredRevenueRollForward[2].endingDeferred).toBe(0);
    });

    it('builds end-to-end bridge from order lines using built-in drivers', () => {
        const bridge = BuildOrderBridgeFromLines({
            orderId: 'ord-lines-1',
            companyId: 'co-1',
            orderNumber: 'ORD-L-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-upfront',
                    lineNumber: 1,
                    description: 'Setup Fee',
                    netAmount: '500.00',
                    driverCode: 'UpFront',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-setup',
                },
                {
                    orderLineId: 'l-sub',
                    lineNumber: 2,
                    description: 'Quarterly Subscription',
                    netAmount: '999.99',
                    driverCode: 'EvenOverTime',
                    periodMonths: 3,
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-sub',
                },
                {
                    orderLineId: 'l-event',
                    lineNumber: 3,
                    description: 'Annual Conference',
                    netAmount: '2500.00',
                    driverCode: 'AllBackEnd',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-10-15',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-event',
                },
            ],
        });

        expect(bridge.totalOrderNetAmount).toBe(3999.99);
        expect(bridge.accountingAsc606Schedule.totalScheduledRecognition).toBe(3999.99);
        expect(bridge.accountingAsc606Schedule.allEntriesBalanced).toBe(true);
        const rf = bridge.deferredRevenueRollForward;
        expect(rf[rf.length - 1].endingDeferred).toBe(0);
    });
});
