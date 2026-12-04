/**
 * Recurring monthly / annual order-header totals (golive #485).
 *
 * Pins the `CalendarAnchored` + `ChargeFull` stub-period rule in `fnOrderHeaderRecurringMonthly`
 * (both T-SQL and PostgreSQL counterparts): confirm writes a short first period onto the line
 * while keeping the full term's price, so dividing by the stub period would inflate MRR/ARR
 * many times over the true rate.
 */
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { TypeTermMonths } from '@mj-biz-apps/orders-entities';
import {
    MonthsCovered,
    SubscriptionBehavior,
    type SubscriptionTypeRules,
} from '../SubscriptionBehavior.js';

const TSQL_MIGRATION = readFileSync(
    fileURLToPath(
        new URL('../../../../migrations/V202612041905__v6.3.x__OrderHeader_Recurring_Totals.sql', import.meta.url),
    ),
    'utf8',
);

const PG_MIGRATION = readFileSync(
    fileURLToPath(
        new URL(
            '../../../../migrations-pg/V202612041905__v6.3.x__OrderHeader_Recurring_Totals.pg.sql',
            import.meta.url,
        ),
    ),
    'utf8',
);

/**
 * Faithful TypeScript transcription of `fnOrderHeaderRecurringMonthly`'s divisor and rounding
 * logic in `V202612041905__v6.3.x__OrderHeader_Recurring_Totals.sql` (and `.pg.sql`).
 */
function recurringTotalsForLine(
    lineTotalNet: number,
    rules: SubscriptionTypeRules,
    servicePeriod?: { start: Date; end: Date } | null,
): { mrr: number; arr: number; divisorMonths: number } {
    const termMonths = TypeTermMonths(rules);
    const periodMonths =
        servicePeriod && servicePeriod.end.getTime() >= servicePeriod.start.getTime()
            ? MonthsCovered(servicePeriod.start, servicePeriod.end)
            : null;

    let divisorMonths: number;
    if (periodMonths === null) {
        divisorMonths = termMonths;
    } else if (
        rules.StartMode === 'CalendarAnchored' &&
        rules.PartialPeriodMode === 'ChargeFull' &&
        periodMonths < termMonths
    ) {
        divisorMonths = termMonths;
    } else {
        divisorMonths = periodMonths;
    }

    const mrr = Math.round((lineTotalNet / divisorMonths) * 100) / 100;
    const arr = Math.round(mrr * 12 * 100) / 100;
    return { mrr, arr, divisorMonths };
}

function makeRules(overrides: Partial<SubscriptionTypeRules> = {}): SubscriptionTypeRules {
    return {
        ID: 'st-1',
        Code: 'Test',
        SubscriberScope: 'Either',
        BenefitModel: 'Holder',
        StartMode: 'Immediate',
        DefaultTermMonths: 12,
        BillingCadence: 'Annual',
        RecognitionCadence: 'Monthly',
        TrialDays: 0,
        ConcurrencyMode: 'ExtendExisting',
        ReactivationMode: 'AlwaysCreateNew',
        AutoRenewDefault: true,
        RenewalLeadDays: 30,
        CancellationMode: 'EndOfTerm',
        CancellationRefundMode: 'NoRefund',
        GracePeriodDays: 0,
        ...overrides,
    };
}

describe('fnOrderHeaderRecurringMonthly — SQL migration guards', () => {
    it('guards CalendarAnchored + ChargeFull short stub periods in T-SQL without 3VL NOT(...) trap', () => {
        const fnStart = TSQL_MIGRATION.indexOf('CREATE FUNCTION [${flyway:defaultSchema}].[fnOrderHeaderRecurringMonthly]');
        const fnEnd = TSQL_MIGRATION.indexOf('\nGO', fnStart);
        expect(fnStart).toBeGreaterThan(-1);
        const fnBody = TSQL_MIGRATION.slice(fnStart, fnEnd);

        expect(fnBody).toContain("st.StartMode = 'CalendarAnchored'");
        expect(fnBody).toContain("st.PartialPeriodMode = 'ChargeFull'");
        expect(fnBody).toContain('p.PeriodMonths < t.TermMonths THEN t.TermMonths');
        expect(fnBody).toContain('WHEN p.PeriodMonths IS NULL THEN t.TermMonths');
    });

    it('guards CalendarAnchored + ChargeFull short stub periods in PostgreSQL counterpart', () => {
        const fnStart = PG_MIGRATION.indexOf('CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."fnOrderHeaderRecurringMonthly"');
        const fnEnd = PG_MIGRATION.indexOf('$fn$;', fnStart);
        expect(fnStart).toBeGreaterThan(-1);
        const fnBody = PG_MIGRATION.slice(fnStart, fnEnd);

        expect(fnBody).toContain(`st."StartMode" = 'CalendarAnchored'`);
        expect(fnBody).toContain(`st."PartialPeriodMode" = 'ChargeFull'`);
        expect(fnBody).toContain('p.period_months < t.term_months THEN t.term_months');
        expect(fnBody).toContain('WHEN p.period_months IS NULL THEN t.term_months');
    });

    it('preserves V202611201235 single-write __mj_UpdatedAt and trigger guard on OrderHeader', () => {
        const spStart = TSQL_MIGRATION.indexOf('CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderHeader]');
        const spEnd = TSQL_MIGRATION.indexOf('\nGO', spStart);
        expect(spStart).toBeGreaterThan(-1);
        expect(TSQL_MIGRATION.slice(spStart, spEnd)).toContain('[__mj_UpdatedAt] = GETUTCDATE()');

        const trgStart = TSQL_MIGRATION.indexOf('CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderHeader');
        const trgEnd = TSQL_MIGRATION.indexOf('\nGO', trgStart);
        expect(trgStart).toBeGreaterThan(-1);
        expect(TSQL_MIGRATION.slice(trgStart, trgEnd)).toContain('IF NOT UPDATE([__mj_UpdatedAt])');
    });
});

describe('fnOrderHeaderRecurringMonthly — CalendarAnchored ChargeFull vs Prorate', () => {
    const behavior = new SubscriptionBehavior();
    const subscriber = { OrganizationID: 'org-1', PersonID: 'person-1' };

    it('keeps true monthly/annual rate when a ChargeFull anchored subscription is confirmed mid-year', () => {
        // 12,000 annual price, anchor Jan 1, bought 2026-12-15.
        // SubscriptionBehavior writes a 17-day stub (2026-12-15..2026-12-31) with full price 12,000.
        const chargeFull = makeRules({
            StartMode: 'CalendarAnchored',
            AnchorMonth: 1,
            AnchorDay: 1,
            PartialPeriodMode: 'ChargeFull',
            DefaultTermMonths: 12,
        });

        const decision = behavior.Decide({
            Rules: chargeFull,
            PurchaseDate: new Date('2026-12-15T00:00:00Z'),
            Amount: 12000,
            Subscriber: subscriber,
        });

        const term = decision.Term!;
        expect(term.IsProrated).toBe(false);
        expect(term.Amount).toBe(12000);
        expect(term.StartDate.toISOString().slice(0, 10)).toBe('2026-12-15');
        expect(term.EndDate.toISOString().slice(0, 10)).toBe('2026-12-31');

        const preConfirm = recurringTotalsForLine(12000, chargeFull, null);
        const postConfirm = recurringTotalsForLine(term.Amount, chargeFull, {
            start: term.StartDate,
            end: term.EndDate,
        });

        expect(preConfirm).toEqual({ mrr: 1000, arr: 12000, divisorMonths: 12 });
        expect(postConfirm).toEqual({ mrr: 1000, arr: 12000, divisorMonths: 12 });
    });

    it('keeps true rate for FiscalYearJul (Jul 1 anchor, ChargeFull) joined mid-year', () => {
        const fiscalJul = makeRules({
            Code: 'FiscalYearJul',
            StartMode: 'CalendarAnchored',
            AnchorMonth: 7,
            AnchorDay: 1,
            PartialPeriodMode: 'ChargeFull',
            DefaultTermMonths: 12,
        });

        const decision = behavior.Decide({
            Rules: fiscalJul,
            PurchaseDate: new Date('2026-04-01T00:00:00Z'),
            Amount: 6000,
            Subscriber: subscriber,
        });

        expect(decision.Term!.StartDate.toISOString().slice(0, 10)).toBe('2026-04-01');
        expect(decision.Term!.EndDate.toISOString().slice(0, 10)).toBe('2026-06-30');

        const totals = recurringTotalsForLine(6000, fiscalJul, {
            start: decision.Term!.StartDate,
            end: decision.Term!.EndDate,
        });
        expect(totals).toEqual({ mrr: 500, arr: 6000, divisorMonths: 12 });
    });

    it('still divides by the stated multi-year period on a ChargeFull anchored type', () => {
        const chargeFull = makeRules({
            StartMode: 'CalendarAnchored',
            AnchorMonth: 7,
            AnchorDay: 1,
            PartialPeriodMode: 'ChargeFull',
            DefaultTermMonths: 12,
        });

        const totals = recurringTotalsForLine(24000, chargeFull, {
            start: new Date('2026-07-01T00:00:00Z'),
            end: new Date('2028-06-30T00:00:00Z'),
        });
        expect(totals).toEqual({ mrr: 1000, arr: 12000, divisorMonths: 24 });
    });

    it('divides prorated anchored stubs by their stub length because the price is already prorated', () => {
        const prorate = makeRules({
            StartMode: 'CalendarAnchored',
            AnchorMonth: 1,
            AnchorDay: 1,
            PartialPeriodMode: 'Prorate',
            DefaultTermMonths: 12,
        });

        const decision = behavior.Decide({
            Rules: prorate,
            PurchaseDate: new Date('2026-12-15T00:00:00Z'),
            Amount: 12000,
            Subscriber: subscriber,
        });

        const term = decision.Term!;
        expect(term.IsProrated).toBe(true);
        const totals = recurringTotalsForLine(term.Amount, prorate, {
            start: term.StartDate,
            end: term.EndDate,
        });

        expect(totals.divisorMonths).toBeLessThan(1);
        expect(totals.mrr).toBeGreaterThan(950);
        expect(totals.mrr).toBeLessThan(1050);
    });

    it('divides custom-length rolling lines by their stated period', () => {
        const rolling = makeRules({ StartMode: 'Immediate', DefaultTermMonths: 12 });
        const totals = recurringTotalsForLine(600, rolling, {
            start: new Date('2026-01-01T00:00:00Z'),
            end: new Date('2026-06-30T00:00:00Z'),
        });
        expect(totals).toEqual({ mrr: 100, arr: 1200, divisorMonths: 6 });
    });
});
