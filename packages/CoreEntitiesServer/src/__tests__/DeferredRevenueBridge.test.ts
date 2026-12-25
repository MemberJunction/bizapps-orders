import { describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { sumExact } from '@mj-biz-apps/orders-entities';
import {
    BuildBridgeFromRevRecSchedule,
    BuildOrderBridgeFromLines,
    BuildPaymentSchedule,
    EvenOverTimeDriver,
    RevenueRecognitionDriver,
    UpFrontDriver,
    VerifyRevRecScheduleExact,
    type RevRecContext,
    type RevRecSchedule,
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

    it('resolves driverCode via ClassFactory so registered overrides win and fails on unregistered keys', () => {
        // F-4(a): register a custom override under a unique key and verify ClassFactory resolves it.
        class CustomTwoSplitDriver extends RevenueRecognitionDriver {
            public BuildSchedule(ctx: RevRecContext): RevRecSchedule {
                const start = new Date(ctx.ServicePeriodStart ?? ctx.BookingDate);
                const end = new Date(ctx.ServicePeriodEnd ?? ctx.BookingDate);
                const half = Math.round((ctx.Amount / 2) * 100) / 100;
                const rest = Math.round((ctx.Amount - half) * 100) / 100;
                return {
                    Entries: [
                        { RecognitionDate: start, PeriodStart: start, PeriodEnd: start, Amount: half },
                        { RecognitionDate: end, PeriodStart: end, PeriodEnd: end, Amount: rest },
                    ],
                };
            }
        }
        MJGlobal.Instance.ClassFactory.Register(
            RevenueRecognitionDriver,
            CustomTwoSplitDriver,
            'TestCustomTwoSplit',
        );

        const bridge = BuildOrderBridgeFromLines({
            orderId: 'ord-cf-1',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-custom',
                    netAmount: '100.01',
                    driverCode: 'TestCustomTwoSplit',
                    isDeferred: true,
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-06-30',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(bridge.lineSchedules[0].slices.map((s) => s.amount)).toEqual([50.01, 50]);

        // Unregistered key throws explicit "not registered" error both with and without isDeferred.
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-cf-missing',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-missing',
                        netAmount: '100.00',
                        driverCode: 'DefinitelyNotRegisteredDriver',
                        isDeferred: true,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/Revenue recognition driver 'DefinitelyNotRegisteredDriver' is not registered/);

        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-cf-missing-no-flag',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-missing',
                        netAmount: '100.00',
                        driverCode: 'DefinitelyNotRegisteredDriver',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/Revenue recognition driver 'DefinitelyNotRegisteredDriver' is not registered/);
    });

    it('matches EvenOverTimeDriver.BuildSchedule per-period amounts for ratable-monthly lines including half-cent ties and negative lines', () => {
        const driver = new EvenOverTimeDriver();
        const cases: Array<{ amount: number; end: string }> = [
            { amount: 100.0, end: '2025-06-30' },
            { amount: 1200.01, end: '2025-12-31' },
            { amount: -100.0, end: '2025-06-30' },
            // Half-cent tie cases where Decimal ROUND_HALF_UP differs from EvenOverTimeDriver's money():
            { amount: 1024.86, end: '2025-12-31' },
            { amount: 4.27, end: '2025-02-28' },
            // Negative tie cases matching OrderJournalEntryFactory (driver on Math.abs, mirrored):
            { amount: -0.03, end: '2025-02-28' },
            { amount: -4.27, end: '2025-02-28' },
            { amount: -1024.86, end: '2025-12-31' },
        ];

        for (const c of cases) {
            const isNegative = c.amount < 0;
            const expected = driver
                .BuildSchedule({
                    Amount: Math.abs(c.amount),
                    BookingDate: new Date('2025-01-01T00:00:00.000Z'),
                    ServicePeriodStart: new Date('2025-01-01T00:00:00.000Z'),
                    ServicePeriodEnd: new Date(`${c.end}T00:00:00.000Z`),
                })
                .Entries.map((e) => (isNegative ? (e.Amount === 0 ? 0 : -e.Amount) : e.Amount));

            const byMethod = BuildOrderBridgeFromLines({
                orderId: `ord-method-${c.amount}`,
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-1',
                        netAmount: c.amount,
                        recognitionMethod: 'ratable-monthly',
                        servicePeriodStart: '2025-01-01',
                        servicePeriodEnd: c.end,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            });
            const byDriver = BuildOrderBridgeFromLines({
                orderId: `ord-driver-${c.amount}`,
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-1',
                        netAmount: c.amount,
                        driverCode: 'EvenOverTime',
                        servicePeriodStart: '2025-01-01',
                        servicePeriodEnd: c.end,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            });

            expect(byMethod.lineSchedules[0].slices.map((s) => s.amount)).toEqual(expected);
            expect(byDriver.lineSchedules[0].slices.map((s) => s.amount)).toEqual(expected);
            // JE drafts match on effectiveDate, periodKey, periodStart, totals, balance, and lines.
            // (periodEnd intentionally differs: EvenOverTimeDriver emits exclusive next-period start,
            // while buildRatableMonthlyPeriods emits inclusive period end.)
            const stripOrderLabels = (
                drafts: typeof byMethod.accountingAsc606Schedule.journalEntryDrafts,
                orderId: string,
            ) =>
                drafts.map(({ periodEnd: _periodEnd, ...d }) => ({
                    ...d,
                    orderId: '<order>',
                    memo: d.memo.replace(orderId, '<order>'),
                    lines: d.lines.map((l) => ({
                        ...l,
                        memo: l.memo.replace(orderId, '<order>'),
                    })),
                }));
            expect(
                stripOrderLabels(
                    byMethod.accountingAsc606Schedule.journalEntryDrafts,
                    `ord-method-${c.amount}`,
                ),
            ).toEqual(
                stripOrderLabels(
                    byDriver.accountingAsc606Schedule.journalEntryDrafts,
                    `ord-driver-${c.amount}`,
                ),
            );
        }

        // Explicit assertions on the reported reproduction cases:
        const tie102486 = BuildOrderBridgeFromLines({
            orderId: 'ord-tie-1',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '1024.86',
                    recognitionMethod: 'ratable-monthly',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-12-31',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(tie102486.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            85.46, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4, 85.4,
        ]);

        const tie427 = BuildOrderBridgeFromLines({
            orderId: 'ord-tie-2',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '4.27',
                    recognitionMethod: 'ratable-monthly',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-02-28',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(tie427.lineSchedules[0].slices.map((s) => s.amount)).toEqual([2.14, 2.13]);

        const negTie = BuildOrderBridgeFromLines({
            orderId: 'ord-tie-neg',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '-0.03',
                    driverCode: 'EvenOverTime',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-02-28',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(negTie.lineSchedules[0].slices.map((s) => s.amount)).toEqual([-0.01, -0.02]);
    });

    it('infers isDeferred=false for UpFrontDriver instances and requires isDeferred for custom instances', () => {
        // F-4(b): passing driver: new UpFrontDriver() must NOT defer revenue.
        const bridge = BuildOrderBridgeFromLines({
            orderId: 'ord-upfront-inst',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-upfront',
                    netAmount: '500.00',
                    driver: new UpFrontDriver(),
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-sales',
                },
            ],
        });
        expect(bridge.lineSchedules[0].isDeferred).toBe(false);
        expect(bridge.accountingAsc606Schedule.totalDeferredBooked).toBe(0);
        expect(bridge.accountingAsc606Schedule.journalEntryDrafts).toHaveLength(0);

        // Custom driver instance without isDeferred must throw RangeError.
        class OpaqueDriver extends RevenueRecognitionDriver {
            public BuildSchedule(ctx: RevRecContext): RevRecSchedule {
                return {
                    Entries: [
                        {
                            RecognitionDate: ctx.BookingDate,
                            PeriodStart: ctx.BookingDate,
                            PeriodEnd: ctx.BookingDate,
                            Amount: ctx.Amount,
                        },
                    ],
                };
            }
        }
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-opaque',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-opaque',
                        netAmount: '500.00',
                        driver: new OpaqueDriver(),
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-sales',
                    },
                ],
            }),
        ).toThrow(RangeError);
    });

    it('refuses reconcileRoundingDrift when variance exceeds 1 minor unit per entry', () => {
        // F-12: 1.00 schedule vs 100,000 line must throw even with reconcileRoundingDrift: true.
        const grosslyWrongSchedule = {
            Entries: [
                {
                    RecognitionDate: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-01-31T00:00:00.000Z'),
                    Amount: 1.0,
                },
            ],
        };
        expect(() =>
            BuildBridgeFromRevRecSchedule({
                orderId: 'ord-huge-var',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                reconcileRoundingDrift: true,
                lines: [
                    {
                        orderLineId: 'l-bad',
                        netAmount: 100_000,
                        schedule: grosslyWrongSchedule,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);
    });
});
