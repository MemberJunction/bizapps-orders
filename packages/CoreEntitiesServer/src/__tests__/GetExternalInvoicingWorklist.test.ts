import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

/**
 * Regression test for golive #523:
 *   1. Every RunView read in BuildExternalInvoicingWorklist MUST pass IgnoreMaxRows: true so
 *      MJ's default UserViewMaxRows (1,000) never truncates send history and re-offers already-sent
 *      invoices as unsent (duplicate-invoice risk).
 *   2. With >1,000 ExternalInvoice history rows, a sent order past row 1,000 is NEVER listed as unsent.
 *   3. GetExternalInvoicingWorklistOperation returns ALL rows when MaxCount is omitted (no 200 cap),
 *      and honors MaxCount when explicitly supplied.
 */

const mocks = vi.hoisted(() => ({
    runViewParams: [] as Array<Record<string, unknown>>,
    historyRows: [] as Array<Record<string, unknown>>,
    orderRows: [] as Array<Record<string, unknown>>,
    scheduleRows: [] as Array<Record<string, unknown>>,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class MockRunView {
            async RunView(params: Record<string, unknown>) {
                mocks.runViewParams.push(params);
                const entity = String(params['EntityName'] ?? '');
                const enforceCap = <T>(rows: T[]): T[] =>
                    params['IgnoreMaxRows'] === true ? rows : rows.slice(0, Number(params['MaxRows'] ?? 1000));
                if (entity.includes('External Invoices')) {
                    return { Success: true, Results: enforceCap(mocks.historyRows) };
                }
                if (entity.includes('Order Header Payment Schedules')) {
                    return { Success: true, Results: enforceCap(mocks.scheduleRows) };
                }
                if (entity.includes('Order Headers')) {
                    return { Success: true, Results: enforceCap(mocks.orderRows) };
                }
                return { Success: true, Results: [] };
            }
        },
    };
});

vi.mock('../InvoiceRailResolver.js', () => ({
    ListInvoiceRailProviderIDs: vi.fn(async () => [
        { ID: '11111111-1111-4111-8111-111111111111', CompanyID: '22222222-2222-4222-8222-222222222222' },
    ]),
}));

vi.mock('../IssueExternalInvoiceOperation.js', () => ({
    ScheduleSupported: vi.fn(() => true),
}));

import { BuildExternalInvoicingWorklist, GetExternalInvoicingWorklistOperation } from '../GetExternalInvoicingWorklistOperation.js';

const COMPANY_ID = '22222222-2222-4222-8222-222222222222';
const PROVIDER_ID = '11111111-1111-4111-8111-111111111111';
const uuidFor = (n: number): string => `aaaaaaaa-aaaa-4aaa-8aaa-${String(n).padStart(12, '0')}`;

describe('GetExternalInvoicingWorklistOperation (golive #523)', () => {
    it('passes IgnoreMaxRows: true and never re-lists a sent invoice past 1,000 history rows', async () => {
        mocks.runViewParams.length = 0;
        // 1,050 sent history rows: orders 1..1050 were ALREADY sent to Bill.com.
        mocks.historyRows = Array.from({ length: 1050 }, (_, i) => ({
            ID: uuidFor(5000 + i),
            OrderHeaderID: uuidFor(i + 1),
            CompanyID: COMPANY_ID,
            PaymentProviderID: PROVIDER_ID,
            OrderHeaderPaymentScheduleID: null,
            Status: 'Sent',
            Amount: 100,
            DocumentNumber: `ORD-${i + 1}`,
            LastError: null,
        }));
        mocks.scheduleRows = [];
        // Two confirmed open orders: #1025 (already sent — past the old 1,000 cap!) and #2000 (truly unsent).
        mocks.orderRows = [
            {
                ID: uuidFor(1025),
                OrderNumber: 'ORD-1025',
                Status: 'Confirmed',
                CompanyID: COMPANY_ID,
                Balance: 500,
                DueDate: '2026-12-01',
                ConfirmedAt: '2026-11-01T00:00:00Z',
                BillToOrganization: 'Already Sent Corp',
                BillToPerson: null,
                Company: 'Sidecar',
            },
            {
                ID: uuidFor(2000),
                OrderNumber: 'ORD-2000',
                Status: 'Confirmed',
                CompanyID: COMPANY_ID,
                Balance: 750,
                DueDate: '2026-12-15',
                ConfirmedAt: '2026-12-01T00:00:00Z',
                BillToOrganization: 'Truly Unsent Corp',
                BillToPerson: null,
                Company: 'Sidecar',
            },
        ];

        const rows = await BuildExternalInvoicingWorklist(
            { CompanyIDs: null, IncludeFailed: false },
            {} as IMetadataProvider,
            { ID: 'u-1' } as UserInfo,
        );

        // Every RunView call must request IgnoreMaxRows: true.
        expect(mocks.runViewParams.length).toBeGreaterThanOrEqual(3);
        for (const p of mocks.runViewParams) {
            expect(p['IgnoreMaxRows']).toBe(true);
        }
        // ORD-1025 (past row 1,000 in history) MUST NOT appear; only ORD-2000 is unsent.
        expect(rows.map((r) => r.OrderNumber)).toEqual(['ORD-2000']);
    });

    it('returns all worklist rows when MaxCount is omitted (no 200 cap) and honors explicit MaxCount', async () => {
        mocks.runViewParams.length = 0;
        mocks.historyRows = [];
        mocks.scheduleRows = [];
        // 250 unsent confirmed orders (exceeds the old 200-row DEFAULT_MAX).
        mocks.orderRows = Array.from({ length: 250 }, (_, i) => ({
            ID: uuidFor(i + 1),
            OrderNumber: `ORD-${String(i + 1).padStart(4, '0')}`,
            Status: 'Confirmed',
            CompanyID: COMPANY_ID,
            Balance: 100,
            DueDate: '2026-12-31',
            ConfirmedAt: new Date(Date.UTC(2026, 0, 1) + i * 86400000).toISOString(),
            BillToOrganization: `Customer ${i + 1}`,
            BillToPerson: null,
            Company: 'Sidecar',
        }));

        const op = new GetExternalInvoicingWorklistOperation();
        const run = (op as unknown as {
            InternalExecute(input: unknown, provider: IMetadataProvider, user: UserInfo): Promise<{
                Success: boolean;
                RowCount: number;
                Truncated: boolean;
            }>;
        }).InternalExecute.bind(op);

        const all = await run({}, {} as IMetadataProvider, { ID: 'u-1' } as UserInfo);
        expect(all.Success).toBe(true);
        expect(all.RowCount).toBe(250);
        expect(all.Truncated).toBe(false);

        const capped = await run({ MaxCount: 50 }, {} as IMetadataProvider, { ID: 'u-1' } as UserInfo);
        expect(capped.Success).toBe(true);
        expect(capped.RowCount).toBe(50);
        expect(capped.Truncated).toBe(true);
    });
});
