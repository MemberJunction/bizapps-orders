import '@angular/compiler';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, IRunQueryProvider } from '@memberjunction/core';
import { PartyOrdersOverviewComponent } from '../party-orders-overview.component';

/**
 * Which load path the Person / Organization overview takes. `Party Orders Overview` applies no Record
 * Access filter, so it is for users who read orders and subscriptions unfiltered (PR 1227 review);
 * everyone else reads through RunViews, which apply the filter. A refusal for a user it is meant for
 * is logged, because the fallback is partial (#1225).
 */
describe('PartyOrdersOverviewComponent.LoadOverviewData', () => {
    const ORDER_HEADERS = 'MJ_BizApps_Orders: Order Headers';
    const SUBSCRIPTIONS = 'MJ_BizApps_Orders: Subscriptions';
    const PARTY = '00000000-0000-0000-0000-0000000000BB';

    interface PanelStub {
        Mode: 'person' | 'organization';
        PartyID: string;
        Loading: boolean;
        Provider: IMetadataProvider;
        RunQueryProvider: IRunQueryProvider;
        cdr: { detectChanges: () => void };
        LoadViaRunView: ReturnType<typeof vi.fn>;
    }

    function panel(unfilteredReads: readonly string[], runQuery: IRunQueryProvider['RunQuery']): PanelStub {
        return {
            Mode: 'organization',
            PartyID: PARTY,
            Loading: false,
            Provider: {
                CurrentUser: { ID: 'user-1' },
                EntityByName: (name: string) => ({ UserExemptFromRowLevelSecurity: () => unfilteredReads.includes(name) }),
            } as unknown as IMetadataProvider,
            RunQueryProvider: { RunQuery: runQuery } as unknown as IRunQueryProvider,
            cdr: { detectChanges: () => undefined },
            LoadViaRunView: vi.fn(async () => undefined),
        };
    }

    async function load(self: PanelStub): Promise<void> {
        const proto = PartyOrdersOverviewComponent.prototype as unknown as { LoadOverviewData(this: PanelStub): Promise<void> };
        await proto.LoadOverviewData.call(self);
    }

    afterEach(() => vi.restoreAllMocks());

    it('reads through RunViews, without the query or an error log, for a user whose subscription read is filtered', async () => {
        const logSpy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
        const runQuery = vi.fn();
        const self = panel([ORDER_HEADERS], runQuery);
        await load(self);
        expect(runQuery).not.toHaveBeenCalled();
        expect(self.LoadViaRunView).toHaveBeenCalledOnce();
        expect(logSpy).not.toHaveBeenCalled();
    });

    it('logs a refusal for a user who reads both unfiltered, then falls back', async () => {
        const logSpy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
        const refusal = "Query 'Orders/Party Orders Overview' does not exist or you do not have permission to run it.";
        const runQuery = vi.fn(async () => ({ Success: false, ErrorMessage: refusal, Results: [] }));
        const self = panel([ORDER_HEADERS, SUBSCRIPTIONS], runQuery);
        await load(self);
        expect(runQuery).toHaveBeenCalledOnce();
        expect(self.LoadViaRunView).toHaveBeenCalledOnce();
        const logged = logSpy.mock.calls.map((c) => c.map(String).join(' ')).join('\n');
        expect(logged).toContain('Party Orders Overview');
        expect(logged).toContain(PARTY);
        expect(logged).toContain(refusal);
    });
});
