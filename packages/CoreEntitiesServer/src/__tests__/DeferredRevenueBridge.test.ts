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

    it('defaults isDeferred=false for point-in-time schedules in BuildBridgeFromRevRecSchedule (F-1)', () => {
        const upFrontSchedule = new UpFrontDriver().BuildSchedule({
            Amount: 500,
            BookingDate: new Date('2025-01-01T00:00:00.000Z'),
        });

        const bridge = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-upfront-bridge',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-upfront',
                    netAmount: 500,
                    schedule: upFrontSchedule,
                    recognitionMethod: 'point-in-time',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-sales',
                },
            ],
        });

        expect(bridge.lineSchedules[0].isDeferred).toBe(false);
        expect(bridge.accountingAsc606Schedule.totalDeferredBooked).toBe(0);
        expect(bridge.accountingAsc606Schedule.journalEntryDrafts).toHaveLength(0);
        expect(bridge.accountingAsc606Schedule.totalScheduledRecognition).toBe(500);

        // Explicit isDeferred: true still overrides when a caller wants deferral on point-in-time.
        const explicitDeferred = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-upfront-explicit-def',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-upfront',
                    netAmount: 500,
                    schedule: upFrontSchedule,
                    recognitionMethod: 'point-in-time',
                    isDeferred: true,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-sales',
                },
            ],
        });

        expect(explicitDeferred.lineSchedules[0].isDeferred).toBe(true);
        expect(explicitDeferred.accountingAsc606Schedule.totalDeferredBooked).toBe(500);
        expect(explicitDeferred.accountingAsc606Schedule.journalEntryDrafts).toHaveLength(1);
    });

    it('matches amounts and recognition dates on mid-month annual terms while preserving documented periodEnd convention (F-3)', () => {
        const byMethod = BuildOrderBridgeFromLines({
            orderId: 'ord-pe-method',
            companyId: 'co-1',
            bookingDate: '2026-01-15',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '1200.00',
                    recognitionMethod: 'ratable-monthly',
                    servicePeriodStart: '2026-01-15',
                    servicePeriodEnd: '2027-01-14',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        const byDriver = BuildOrderBridgeFromLines({
            orderId: 'ord-pe-driver',
            companyId: 'co-1',
            bookingDate: '2026-01-15',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '1200.00',
                    driverCode: 'EvenOverTime',
                    servicePeriodStart: '2026-01-15',
                    servicePeriodEnd: '2027-01-14',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });

        const methodDrafts = byMethod.accountingAsc606Schedule.journalEntryDrafts;
        const driverDrafts = byDriver.accountingAsc606Schedule.journalEntryDrafts;
        expect(methodDrafts).toHaveLength(12);
        expect(driverDrafts).toHaveLength(12);

        // First slice periodEnd differs intentionally: inclusive (2026-02-14) vs exclusive next-start (2026-02-15).
        expect(methodDrafts[0].periodEnd).toBe('2026-02-14');
        expect(driverDrafts[0].periodEnd).toBe('2026-02-15');
        // Final slice ends on servicePeriodEnd on both paths.
        expect(methodDrafts[11].periodEnd).toBe('2027-01-14');
        expect(driverDrafts[11].periodEnd).toBe('2027-01-14');

        // Amounts, recognition dates, periodKey, periodStart, totals, balance, and lines match exactly.
        for (let i = 0; i < 12; i++) {
            expect(methodDrafts[i].effectiveDate).toBe(driverDrafts[i].effectiveDate);
            expect(methodDrafts[i].periodKey).toBe(driverDrafts[i].periodKey);
            expect(methodDrafts[i].periodStart).toBe(driverDrafts[i].periodStart);
            expect(methodDrafts[i].totalDebits).toBe(driverDrafts[i].totalDebits);
            expect(methodDrafts[i].totalCredits).toBe(driverDrafts[i].totalCredits);
            expect(methodDrafts[i].isBalanced).toBe(driverDrafts[i].isBalanced);
            expect(
                methodDrafts[i].lines.map((l) => ({
                    ...l,
                    memo: l.memo.replace('ord-pe-method', '<order>'),
                })),
            ).toEqual(
                driverDrafts[i].lines.map((l) => ({
                    ...l,
                    memo: l.memo.replace('ord-pe-driver', '<order>'),
                })),
            );
        }
    });

    it('rejects non-2 decimalPlaces with shipped 2-decimal drivers while allowing direct Decimal.js and custom drivers (F-5)', () => {
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-jpy-shipped',
                companyId: 'co-1',
                currencyCode: 'JPY',
                decimalPlaces: 0,
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-1',
                        netAmount: 1000,
                        driverCode: 'EvenOverTime',
                        servicePeriodStart: '2025-01-01',
                        servicePeriodEnd: '2025-03-31',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/incompatible with decimalPlaces=0/);

        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-kwd-shipped',
                companyId: 'co-1',
                currencyCode: 'KWD',
                decimalPlaces: 3,
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-1',
                        netAmount: '100.001',
                        driver: new UpFrontDriver(),
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/incompatible with decimalPlaces=3/);

        // Direct Decimal.js path (no driver/driverCode) supports 0 and 3 decimal places cleanly.
        const jpyDirect = BuildOrderBridgeFromLines({
            orderId: 'ord-jpy-direct',
            companyId: 'co-1',
            currencyCode: 'JPY',
            decimalPlaces: 0,
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: 1000,
                    recognitionMethod: 'ratable-monthly',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-03-31',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(jpyDirect.lineSchedules[0].slices.map((s) => s.amount)).toEqual([334, 333, 333]);
        expect(jpyDirect.accountingAsc606Schedule.totalScheduledRecognition).toBe(1000);

        const kwdDirect = BuildOrderBridgeFromLines({
            orderId: 'ord-kwd-direct',
            companyId: 'co-1',
            currencyCode: 'KWD',
            decimalPlaces: 3,
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: '100.001',
                    recognitionMethod: 'ratable-monthly',
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-03-31',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(kwdDirect.lineSchedules[0].slices.map((s) => s.amount)).toEqual([
            33.333, 33.334, 33.334,
        ]);
        expect(kwdDirect.accountingAsc606Schedule.totalScheduledRecognition).toBe(100.001);

        // Custom subclass overriding rounding for 0-decimal currencies is NOT blocked.
        class CustomYenDriver extends RevenueRecognitionDriver {
            public BuildSchedule(ctx: RevRecContext): RevRecSchedule {
                const start = new Date(ctx.ServicePeriodStart ?? ctx.BookingDate);
                return {
                    Entries: [
                        { RecognitionDate: start, PeriodStart: start, PeriodEnd: start, Amount: Math.round(ctx.Amount) },
                    ],
                };
            }
        }
        const jpyCustom = BuildOrderBridgeFromLines({
            orderId: 'ord-jpy-custom',
            companyId: 'co-1',
            currencyCode: 'JPY',
            decimalPlaces: 0,
            bookingDate: '2025-01-01',
            lines: [
                {
                    orderLineId: 'l-1',
                    netAmount: 1000,
                    driver: new CustomYenDriver(),
                    isDeferred: true,
                    servicePeriodStart: '2025-01-01',
                    servicePeriodEnd: '2025-01-31',
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(jpyCustom.accountingAsc606Schedule.totalScheduledRecognition).toBe(1000);
    });

    it('rejects impossible dates, non-ISO dates, and reversed service windows on the driver path (F-2)', () => {
        // Impossible calendar date under EvenOverTime driver must throw RangeError (never roll over to 2026-03-02).
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-bad-date',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'l-bad-start',
                        netAmount: '1200.00',
                        driverCode: 'EvenOverTime',
                        servicePeriodStart: '2026-02-30',
                        servicePeriodEnd: '2026-12-31',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);

        // Non-ISO bookingDate or servicePeriodEnd must throw RangeError via parseUtcDate.
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-bad-booking',
                companyId: 'co-1',
                bookingDate: '2026/01/01',
                lines: [
                    {
                        orderLineId: 'l-ok',
                        netAmount: '500.00',
                        driverCode: 'UpFront',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);

        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-bad-end',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'l-bad-end',
                        netAmount: '1200.00',
                        driverCode: 'EvenOverTime',
                        servicePeriodStart: '2026-01-01',
                        servicePeriodEnd: '2026-2-28',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);

        // Reversed service window under EvenOverTime must throw RangeError naming the orderLineId.
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-rev-even',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'line-rev-even',
                        netAmount: '1200.00',
                        driverCode: 'EvenOverTime',
                        servicePeriodStart: '2026-03-01',
                        servicePeriodEnd: '2026-01-31',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/line-rev-even/);

        // Reversed service window under AllBackEnd must also throw RangeError naming the orderLineId.
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-rev-backend',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'line-rev-backend',
                        netAmount: '1200.00',
                        driverCode: 'AllBackEnd',
                        servicePeriodStart: '2026-12-31',
                        servicePeriodEnd: '2026-01-01',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/line-rev-backend/);
    });

    it('rejects invalid periodMonths, reversed milestone windows, and inverted RevRecSchedule bounds (F-1, F-2)', () => {
        // Direct path (no driver): NaN / Infinity / 0 / negative / fractional periodMonths.
        for (const badPeriod of [Number.NaN, Number.POSITIVE_INFINITY, 0, -2, 1.5]) {
            expect(() =>
                BuildOrderBridgeFromLines({
                    orderId: 'ord-bad-pm-direct',
                    companyId: 'co-1',
                    bookingDate: '2026-01-01',
                    lines: [
                        {
                            orderLineId: 'line-bad-pm',
                            netAmount: '1200.00',
                            recognitionMethod: 'ratable-monthly',
                            periodMonths: badPeriod,
                            servicePeriodStart: '2026-01-01',
                            servicePeriodEnd: '2026-12-31',
                            deferredRevenueAccountId: 'gl-def',
                            revenueAccountId: 'gl-rev',
                        },
                    ],
                }),
            ).toThrow(/line-bad-pm/);

            // Driver path: same validation naming orderLineId.
            expect(() =>
                BuildOrderBridgeFromLines({
                    orderId: 'ord-bad-pm-driver',
                    companyId: 'co-1',
                    bookingDate: '2026-01-01',
                    lines: [
                        {
                            orderLineId: 'line-bad-pm-drv',
                            netAmount: '1200.00',
                            driverCode: 'EvenOverTime',
                            periodMonths: badPeriod,
                            servicePeriodStart: '2026-01-01',
                            servicePeriodEnd: '2026-12-31',
                            deferredRevenueAccountId: 'gl-def',
                            revenueAccountId: 'gl-rev',
                        },
                    ],
                }),
            ).toThrow(/line-bad-pm-drv/);
        }

        // Direct path milestone with reversed service window throws naming orderLineId.
        expect(() =>
            BuildOrderBridgeFromLines({
                orderId: 'ord-ms-rev',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'line-ms-rev',
                        netAmount: '1000.00',
                        recognitionMethod: 'milestone',
                        servicePeriodStart: '2026-12-31',
                        servicePeriodEnd: '2026-01-01',
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/line-ms-rev/);

        // Pre-built RevRecSchedule with PeriodEnd < PeriodStart throws naming orderLineId.
        expect(() =>
            BuildBridgeFromRevRecSchedule({
                orderId: 'ord-inv-sched',
                companyId: 'co-1',
                bookingDate: '2026-01-01',
                lines: [
                    {
                        orderLineId: 'line-inv-sched',
                        netAmount: '500.00',
                        schedule: {
                            Entries: [
                                {
                                    PeriodStart: new Date('2026-06-01T00:00:00.000Z'),
                                    PeriodEnd: new Date('2026-03-01T00:00:00.000Z'),
                                    RecognitionDate: new Date('2026-06-01T00:00:00.000Z'),
                                    Amount: 500,
                                },
                            ],
                        },
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(/line-inv-sched/);
    });

    it('preserves entry signs and adjusts only minor-unit variance on mixed-sign schedules with rounding drift (F-2)', () => {
        const mixedSchedule: RevRecSchedule = {
            Entries: [
                {
                    RecognitionDate: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-01-31T00:00:00.000Z'),
                    Amount: 600.0,
                },
                {
                    RecognitionDate: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-02-28T00:00:00.000Z'),
                    Amount: -100.0,
                },
            ],
        };

        // Without reconcileRoundingDrift, variance throws RangeError.
        expect(() =>
            BuildBridgeFromRevRecSchedule({
                orderId: 'ord-mixed-strict',
                companyId: 'co-1',
                bookingDate: '2025-01-01',
                lines: [
                    {
                        orderLineId: 'l-mixed',
                        netAmount: '500.01',
                        schedule: mixedSchedule,
                        deferredRevenueAccountId: 'gl-def',
                        revenueAccountId: 'gl-rev',
                    },
                ],
            }),
        ).toThrow(RangeError);

        // Positive 1-cent drift: exact reproduction case -> [600.01, -100.00] (NOT [428.58, 71.43]).
        const plusOne = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-mixed-plus1',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            reconcileRoundingDrift: true,
            lines: [
                {
                    orderLineId: 'l-mixed',
                    netAmount: '500.01',
                    schedule: mixedSchedule,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(plusOne.lineSchedules[0].slices.map((s) => s.amount)).toEqual([600.01, -100]);
        expect(plusOne.accountingAsc606Schedule.totalScheduledRecognition).toBe(500.01);
        expect(plusOne.accountingAsc606Schedule.allEntriesBalanced).toBe(true);

        // Negative 1-cent drift: adjusts largest magnitude entry -> [599.99, -100.00].
        const minusOne = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-mixed-minus1',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            reconcileRoundingDrift: true,
            lines: [
                {
                    orderLineId: 'l-mixed',
                    netAmount: '499.99',
                    schedule: mixedSchedule,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(minusOne.lineSchedules[0].slices.map((s) => s.amount)).toEqual([599.99, -100]);

        // Reversed magnitude order [100.00, -600.00] with netAmount -499.99 -> [100.00, -599.99].
        const reversedMixed: RevRecSchedule = {
            Entries: [
                {
                    RecognitionDate: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-01-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-01-31T00:00:00.000Z'),
                    Amount: 100.0,
                },
                {
                    RecognitionDate: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodStart: new Date('2025-02-01T00:00:00.000Z'),
                    PeriodEnd: new Date('2025-02-28T00:00:00.000Z'),
                    Amount: -600.0,
                },
            ],
        };
        const reversedResult = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-mixed-rev',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            reconcileRoundingDrift: true,
            lines: [
                {
                    orderLineId: 'l-mixed-rev',
                    netAmount: '-499.99',
                    schedule: reversedMixed,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(reversedResult.lineSchedules[0].slices.map((s) => s.amount)).toEqual([100, -599.99]);
        expect(reversedResult.accountingAsc606Schedule.allEntriesBalanced).toBe(true);

        // Two-cent drift across 2 entries (at tolerance ceiling): moves 1 cent per entry -> [600.01, -99.99].
        const plusTwo = BuildBridgeFromRevRecSchedule({
            orderId: 'ord-mixed-plus2',
            companyId: 'co-1',
            bookingDate: '2025-01-01',
            reconcileRoundingDrift: true,
            lines: [
                {
                    orderLineId: 'l-mixed-2',
                    netAmount: '500.02',
                    schedule: mixedSchedule,
                    deferredRevenueAccountId: 'gl-def',
                    revenueAccountId: 'gl-rev',
                },
            ],
        });
        expect(plusTwo.lineSchedules[0].slices.map((s) => s.amount)).toEqual([600.01, -99.99]);
    });
});
