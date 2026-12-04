/**
 * Whose journals belong to an order. An installment's invoice posts its billing entry on the schedule
 * row, so the order's installments are origins too; without them an order billed by installment
 * showed no Accounts Receivable. The three reads that do not depend on each other go in one request.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';

const runView = vi.fn();
const runViews = vi.fn();

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class {
            RunView = (...args: unknown[]) => runView(...args);
            RunViews = (...args: unknown[]) => runViews(...args);
        },
    };
});

import type { UserInfo } from '@memberjunction/core';
import { BuildOrderJournalEntryRows, GetOrderJournalOrigins, type OrderJournalData } from '../orders-queries';

const ORDER = 'aaaaaaaa-0000-4000-8000-000000000001';
const LINE = 'bbbbbbbb-0000-4000-8000-000000000001';
const TERM = 'cccccccc-0000-4000-8000-000000000001';
const ROW_1 = 'dddddddd-0000-4000-8000-000000000001';
const ROW_2 = 'dddddddd-0000-4000-8000-000000000002';
const ALLOCATION = 'eeeeeeee-0000-4000-8000-000000000001';
const PAYMENT = 'ffffffff-0000-4000-8000-000000000001';

// A user is passed so the reads do not go looking for the signed-in one, which a unit test has none of.
const USER = {} as UserInfo;

const ok = (rows: object[]) => ({ Success: true, Results: rows, RowCount: rows.length, TotalRowCount: rows.length });

beforeEach(() => {
    runView.mockReset();
    runViews.mockReset();
    runView.mockResolvedValue(ok([]));
});

describe('GetOrderJournalOrigins', () => {
    it('counts the order\'s installments among its origins, reading them with the terms and allocations in one request', async () => {
        runViews.mockResolvedValue([ok([{ ID: TERM }]), ok([{ ID: ALLOCATION, PaymentHeaderID: PAYMENT, OrderHeaderID: ORDER }]), ok([{ ID: ROW_1 }, { ID: ROW_2 }])]);
        runView.mockResolvedValue(ok([{ ID: ALLOCATION, PaymentHeaderID: PAYMENT, OrderHeaderID: ORDER }]));

        const origins = await GetOrderJournalOrigins(ORDER, [LINE], USER);

        expect(runViews).toHaveBeenCalledTimes(1);
        const asked = runViews.mock.calls[0][0] as Array<{ EntityName: string; ExtraFilter: string }>;
        expect(asked.map((view) => view.EntityName)).toEqual([
            'MJ_BizApps_Orders: Subscription Terms',
            'MJ_BizApps_Orders: Payment Lines',
            'MJ_BizApps_Orders: Order Header Payment Schedules',
        ]);
        expect(asked[2].ExtraFilter).toBe(`OrderHeaderID = '${ORDER}'`);
        expect(origins.IDs).toEqual([LINE, TERM, ROW_1, ROW_2, ALLOCATION, PAYMENT]);
        // The revenue waterfall charts recognition only, which lives on lines and terms.
        expect(origins.LineAndTermIDs).toEqual([LINE, TERM]);
    });

    it('asks only for what it can name, and treats a failed read as no rows', async () => {
        runViews.mockResolvedValue([{ Success: false, ErrorMessage: 'denied', Results: [] }, ok([{ ID: ROW_1 }])]);
        const origins = await GetOrderJournalOrigins(ORDER, [], USER);
        const asked = runViews.mock.calls[0][0] as Array<{ EntityName: string }>;
        expect(asked.map((view) => view.EntityName)).toEqual(['MJ_BizApps_Orders: Payment Lines', 'MJ_BizApps_Orders: Order Header Payment Schedules']);
        expect(origins.IDs).toEqual([ROW_1]);
    });
});

describe('BuildOrderJournalEntryRows — an entry\'s own lines', () => {
    const data: OrderJournalData = {
        Journals: [
            { ID: 'je-bill', CompanyID: 'co-a', Company: 'North', EntryNumber: 'JE-7', EntryType: null, Description: 'Billing entry', EffectiveDate: '2026-12-02', JournalEntryBatchID: null, LinkedRecordID: ROW_1 },
            { ID: 'je-empty', CompanyID: 'co-a', Company: 'North', EntryNumber: 'JE-8', EntryType: null, Description: null, EffectiveDate: '2026-12-03', JournalEntryBatchID: null, LinkedRecordID: ROW_2 },
        ],
        Lines: [
            { ID: 'l-credit', JournalEntryID: 'je-bill', GLAccountID: 'gl-def', GLAccount: 'Deferred Revenue', DebitAmount: null, CreditAmount: 400 },
            { ID: 'l-debit', JournalEntryID: 'je-bill', GLAccountID: 'gl-ar', GLAccount: 'Accounts Receivable', DebitAmount: 400, CreditAmount: null },
        ],
        Dims: [],
        Accounts: [],
        Batches: {},
        SharedPaymentOrderCounts: {},
    };

    it('lists each entry\'s lines beneath it, debits first, with the amounts as numbers', () => {
        const [bill, empty] = BuildOrderJournalEntryRows(data, {});
        expect(bill.Lines.map((line) => [line.ID, line.AccountName, line.Debit, line.Credit])).toEqual([
            ['l-debit', 'Accounts Receivable', 400, 0],
            ['l-credit', 'Deferred Revenue', 0, 400],
        ]);
        expect([bill.Debit, bill.Credit]).toEqual([400, 400]);
        expect(empty.Lines).toEqual([]);
    });
});
