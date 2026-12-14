import { describe, it, expect, vi } from 'vitest';
import type { IMetadataProvider, IRunQueryProvider } from '@memberjunction/core';
import { FiguresFromLifetimeRow, formatTenure, LoadPartyOrderFigures } from '../party-order-stats';

describe('formatTenure', () => {
    it('returns a dash when there is no first order', () => {
        expect(formatTenure(null, null)).toBe('—');
    });

    it('uses whole years when the party is at least a year old', () => {
        expect(formatTenure('2020-03-01', 6)).toBe('6 yr');
    });

    it('falls back to the first-order year in the first year', () => {
        expect(formatTenure('2026-01-15', 0)).toBe('since 2026');
    });
});

describe('FiguresFromLifetimeRow', () => {
    it('includes counts, LTV, and tenure', () => {
        const figures = FiguresFromLifetimeRow({
            OrderCount: 12,
            OpenCount: 2,
            OverdueCount: 1,
            ActiveSubCount: 3,
            LifetimeValue: 41230.44,
            FirstOrderDate: '2021-06-01',
            YearsAsCustomer: 5,
        });
        expect(figures.map((f) => f.Label)).toEqual([
            'Orders',
            'Open',
            'Overdue',
            'Active subs',
            'LTV',
            'Customer',
        ]);
        expect(figures.find((f) => f.Label === 'LTV')?.Value).toBe('$41,230');
        expect(figures.find((f) => f.Label === 'Customer')?.Value).toBe('5 yr');
        expect(figures.find((f) => f.Label === 'Orders')?.Value).toBe('12');
    });
});


/**
 * A refused `Party Order Lifetime` run must not look like a party with no orders (#1225).
 * MJ 6.3 refused the query for every non-admin and the strip fell back with no trace; a fallback
 * count that also failed rendered as "0", the same as a real zero.
 */
describe('LoadPartyOrderFigures when the query or a count is refused (#1225)', () => {
    const PARTY = '00000000-0000-0000-0000-0000000000AA';
    const REFUSAL = "Invalid query 'Party Order Lifetime': query may read only registered entities";
    const ORDER_HEADERS = 'MJ_BizApps_Orders: Order Headers';
    const SUBSCRIPTIONS = 'MJ_BizApps_Orders: Subscriptions';

    function refusedQuery(): IRunQueryProvider {
        return { RunQuery: vi.fn(async () => ({ Success: false, ErrorMessage: REFUSAL, Results: [] })) } as unknown as IRunQueryProvider;
    }

    function countsProvider(
        results: Array<{ Success: boolean; TotalRowCount?: number; ErrorMessage?: string }>,
        unfilteredReads: readonly string[] = [ORDER_HEADERS, SUBSCRIPTIONS],
    ): IMetadataProvider {
        return {
            RunViews: vi.fn(async () => results.map((r) => ({ Results: [], ...r }))),
            CurrentUser: { ID: 'user-1' },
            EntityByName: (name: string) => ({ UserExemptFromRowLevelSecurity: () => unfilteredReads.includes(name) }),
        } as unknown as IMetadataProvider;
    }

    it('logs the refusal with the query, party and MJ message before falling back', async () => {
        const logSpy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
        try {
            const ok = { Success: true, TotalRowCount: 4 };
            const figures = await LoadPartyOrderFigures('person', PARTY, countsProvider([ok, ok, ok, ok]), refusedQuery());
            expect(figures.find((f) => f.Label === 'Orders')?.Value).toBe('4');
            const logged = logSpy.mock.calls.map((c) => c.map(String).join(' ')).join('\n');
            expect(logged).toContain('Party Order Lifetime');
            expect(logged).toContain(PARTY);
            expect(logged).toContain(REFUSAL);
        } finally {
            logSpy.mockRestore();
        }
    });

    it('shows a dash, not 0, for a fallback count that failed, and logs it', async () => {
        const logSpy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
        try {
            const ok = { Success: true, TotalRowCount: 0 };
            const failed = { Success: false, ErrorMessage: 'permission denied on Subscriptions' };
            const figures = await LoadPartyOrderFigures('organization', PARTY, countsProvider([ok, ok, ok, failed]), refusedQuery());
            expect(figures.find((f) => f.Label === 'Orders')?.Value).toBe('0');
            expect(figures.find((f) => f.Label === 'Active subs')?.Value).toBe('—');
            const logged = logSpy.mock.calls.map((c) => c.map(String).join(' ')).join('\n');
            expect(logged).toContain('permission denied on Subscriptions');
        } finally {
            logSpy.mockRestore();
        }
    });
    it('does not run the query for a user whose order or subscription read is filtered, and logs nothing (PR 1227 review)', async () => {
        // The query has no Record Access filter, so the server runs it only for roles that read both
        // entities unfiltered. Anyone else gets the count views, which apply the filter: that is the
        // expected path for them, not a failure to log.
        const logSpy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
        try {
            const runQuery = refusedQuery();
            const ok = { Success: true, TotalRowCount: 2 };
            const figures = await LoadPartyOrderFigures('organization', PARTY, countsProvider([ok, ok, ok, ok], [ORDER_HEADERS]), runQuery);
            expect(runQuery.RunQuery).not.toHaveBeenCalled();
            expect(figures.find((f) => f.Label === 'Orders')?.Value).toBe('2');
            expect(logSpy).not.toHaveBeenCalled();
        } finally {
            logSpy.mockRestore();
        }
    });
});
