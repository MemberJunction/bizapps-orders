import { describe, expect, it } from 'vitest';

import type { IRunViewProvider, RunViewParams } from '@memberjunction/core';

import { LoadPaymentScheduleDraft } from '../payment-schedule-draft';

const ORDER = 'aaaaaaaa-0000-4000-8000-000000000001';
const ROW_1 = 'cccccccc-0000-4000-8000-000000000001';
const ROW_2 = 'cccccccc-0000-4000-8000-000000000002';
const TEAM = 'bbbbbbbb-0000-4000-8000-000000000001';
const LICENCE = 'bbbbbbbb-0000-4000-8000-000000000002';

interface Scripted {
    Header?: object[];
    Rows?: object[];
    Lines?: object[];
    Allocations?: object[];
}

/** A read provider that records every filter it is sent and answers from `data` by entity and filter. */
function provider(data: Scripted): { Provider: IRunViewProvider; Filters: string[] } {
    const filters: string[] = [];
    const answer = (p: RunViewParams): object[] => {
        const filter = p.ExtraFilter ?? '';
        filters.push(filter);
        const entity = p.EntityName ?? '';
        if (entity.endsWith('Order Headers')) return data.Header ?? [];
        if (entity.endsWith('Order Header Payment Schedules')) return data.Rows ?? [];
        if (entity.endsWith('Instalment Line Allocations')) return data.Allocations ?? [];
        if (entity.endsWith('Order Lines') && !filter.includes('ScheduleReduction')) return data.Lines ?? [];
        return [];
    };
    const Provider = {
        RunViews: async (params: RunViewParams[]) => params.map((p) => ({ Success: true, Results: answer(p), ErrorMessage: '' })),
    } as unknown as IRunViewProvider;
    return { Provider, Filters: filters };
}

const HEADER = [{ ID: ORDER, OrderNumber: 'ORD-1', Status: 'Draft', TotalGross: 300 }];
const ROWS = [
    { ID: ROW_1, InstallmentNumber: 1, DueDate: '2026-10-01', Amount: 200, AmountPaid: 0, Status: 'Scheduled', DocumentNumber: null, Description: null, InvoiceText: 'First' },
    { ID: ROW_2, InstallmentNumber: 2, DueDate: '2026-12-15', Amount: 100, AmountPaid: 0, Status: 'Scheduled', DocumentNumber: null, Description: null, InvoiceText: null },
];
const LINES = [
    { ID: TEAM, LineNumber: 1, Product: 'Team', Description: null, LineTotalGross: 200 },
    { ID: LICENCE, LineNumber: 2, Product: 'Licence', Description: null, LineTotalGross: 100 },
];

describe('LoadPaymentScheduleDraft', () => {
    it('sends no subquery: the API refuses a client filter whose subquery reads a table', async () => {
        const { Provider, Filters } = provider({ Header: HEADER, Rows: ROWS, Lines: LINES });
        await LoadPaymentScheduleDraft(ORDER, Provider);
        expect(Filters.length).toBe(7);
        for (const filter of Filters) expect(filter).not.toMatch(/select/i);
    });

    it('reads the allocations and billings by the ids of the installments it found', async () => {
        const { Provider, Filters } = provider({
            Header: HEADER,
            Rows: ROWS,
            Lines: LINES,
            Allocations: [{ OrderHeaderPaymentScheduleID: ROW_1, OrderLineID: TEAM, Amount: 200, Percent: 100 }],
        });
        const draft = await LoadPaymentScheduleDraft(ORDER, Provider);
        const onRows = Filters.filter((f) => f.startsWith('OrderHeaderPaymentScheduleID IN ('));
        expect(onRows.length).toBe(2);
        expect(onRows[0]).toContain(ROW_1);
        expect(onRows[0]).toContain(ROW_2);
        expect(Filters.some((f) => f.includes('ReversesOrderLineID IN (') && f.includes(TEAM) && f.includes(LICENCE))).toBe(true);
        expect(draft.Rows.map((r) => r.InvoiceText)).toEqual(['First', null]);
        expect(draft.Rows[0].Allocations).toEqual([{ OrderLineID: TEAM, Amount: 200, Percent: 100 }]);
    });

    it('matches nothing, without an empty IN list, on an order with no installments or lines', async () => {
        const { Provider, Filters } = provider({ Header: HEADER });
        const draft = await LoadPaymentScheduleDraft(ORDER, Provider);
        expect(draft.Rows).toEqual([]);
        expect(Filters.filter((f) => f.includes('1 = 0')).length).toBe(3);
        for (const filter of Filters) expect(filter).not.toMatch(/IN \(\s*\)/);
    });

    it('loads per-allocation and order-line invoice text onto the draft (golive #510)', async () => {
        const { Provider } = provider({
            Header: HEADER,
            Rows: ROWS,
            Lines: [
                { ID: TEAM, LineNumber: 1, Product: 'Team', Description: null, InvoiceText: 'Team Line Default', LineTotalGross: 200 },
                { ID: LICENCE, LineNumber: 2, Product: 'Licence', Description: null, InvoiceText: null, LineTotalGross: 100 },
            ],
            Allocations: [{ OrderHeaderPaymentScheduleID: ROW_1, OrderLineID: TEAM, Amount: 200, Percent: 100, InvoiceText: 'Q1 Team Milestone' }],
        });
        const draft = await LoadPaymentScheduleDraft(ORDER, Provider);
        expect(draft.Lines[0].InvoiceText).toBe('Team Line Default');
        expect(draft.Lines[1].InvoiceText).toBeUndefined();
        expect(draft.Rows[0].Allocations).toEqual([{ OrderLineID: TEAM, Amount: 200, Percent: 100, InvoiceText: 'Q1 Team Milestone' }]);
    });
});
