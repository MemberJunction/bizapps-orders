import { describe, expect, it } from 'vitest';

import {
    AddScheduleRow,
    AllocatedTotal,
    AllocationGap,
    HasOpenAllocations,
    LineLeftFor,
    ScheduleDraftProblems,
    ScheduleGap,
    SetAllocationAmount,
    SetAllocationPercent,
    SetAmountToAllocated,
    ToReplaceScheduleInput,
    type PaymentScheduleDraft,
    type ScheduleDraftRow,
} from '../payment-schedule-draft';

const ORDER = 'aaaaaaaa-0000-4000-8000-000000000001';
const TEAM = 'bbbbbbbb-0000-4000-8000-000000000001';
const LICENCE = 'bbbbbbbb-0000-4000-8000-000000000002';

const row = (over: Partial<ScheduleDraftRow>): ScheduleDraftRow => ({
    Key: `k${Math.random()}`,
    ID: null,
    InstallmentNumber: null,
    DueDate: '2026-10-01',
    Amount: 0,
    Description: null,
    InvoiceText: null,
    Status: 'Scheduled',
    DocumentNumber: null,
    AmountPaid: 0,
    Locked: false,
    Allocations: [],
    ...over,
});

const draft = (rows: ScheduleDraftRow[]): PaymentScheduleDraft => ({
    OrderHeaderID: ORDER,
    OrderNumber: 'ORD-1',
    OrderStatus: 'Draft',
    OrderTotal: 1780,
    Lines: [
        { ID: TEAM, LineNumber: 1, Label: 'Team', Gross: 1600, Invoiced: 0 },
        { ID: LICENCE, LineNumber: 2, Label: 'Licence', Gross: 180, Invoiced: 0 },
    ],
    Rows: rows,
});

describe('the payment schedule draft', () => {
    it('turns a percent of a line into dollars and keeps the percent beside them', () => {
        const first = row({ Amount: 490 });
        const d = draft([first]);
        SetAllocationPercent(d, first, LICENCE, 50);
        SetAllocationAmount(first, TEAM, 400);
        expect(first.Allocations).toEqual([
            { OrderLineID: LICENCE, Amount: 90, Percent: 50 },
            { OrderLineID: TEAM, Amount: 400, Percent: null },
        ]);
        expect(AllocatedTotal(first)).toBe(490);
        expect(AllocationGap(first)).toBe(0);
    });

    it('forgets the percent when the dollars are typed over it, and drops a line set to nothing', () => {
        const first = row({ Amount: 90 });
        const d = draft([first]);
        SetAllocationPercent(d, first, LICENCE, 50);
        SetAllocationAmount(first, LICENCE, 80);
        expect(first.Allocations).toEqual([{ OrderLineID: LICENCE, Amount: 80, Percent: null }]);
        SetAllocationAmount(first, LICENCE, null);
        expect(first.Allocations).toEqual([]);
        expect(AllocationGap(first)).toBe(0);
    });

    it('says what a line has left once the other installments and the invoices are counted', () => {
        const first = row({ Amount: 90, Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: 50 }] });
        const second = row({ Amount: 90 });
        const d = draft([first, second]);
        expect(LineLeftFor(d, LICENCE, second)).toBe(90);
        d.Lines[1].Invoiced = 30;
        expect(LineLeftFor(d, LICENCE, second)).toBe(60);
        // An invoiced instalment's own allocation is already in what was invoiced.
        first.Locked = true;
        expect(LineLeftFor(d, LICENCE, second)).toBe(150);
    });

    it('reports an installment whose lines do not add up, and a line billed more than it has left', () => {
        const first = row({ Amount: 100, Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: null }] });
        const second = row({ Amount: 120, Allocations: [{ OrderLineID: LICENCE, Amount: 120, Percent: null }] });
        const problems = ScheduleDraftProblems(draft([first, second]));
        expect(problems).toContain('Installment 1 is 100.00 but its lines add up to 90.00.');
        expect(problems.some((p) => p.startsWith('Installment 2 bills 120.00 of line 2, which has 90.00 left.'))).toBe(true);
        SetAmountToAllocated(first);
        expect(first.Amount).toBe(90);
    });

    it('needs a due date and an amount on every installment it can change', () => {
        const d = draft([row({ DueDate: '', Amount: null }), row({ Locked: true, DueDate: '', Amount: null })]);
        expect(ScheduleDraftProblems(d)).toEqual(['Installment 1 needs a due date.', 'Installment 1 needs an amount greater than zero.']);
    });

    it('rounds a percent to the cent, and refuses to read a percent of a line it does not know', () => {
        const first = row({ Amount: 60 });
        const d = draft([first]);
        SetAllocationPercent(d, first, LICENCE, 33.3333);
        expect(first.Allocations).toEqual([{ OrderLineID: LICENCE, Amount: 60, Percent: 33.3333 }]);
        SetAllocationPercent(d, first, LICENCE, null);
        expect(first.Allocations).toEqual([]);
    });

    it('flags an installment on a line with nothing left even when every other installment is unallocated', () => {
        const d = draft([row({ Amount: 200, Allocations: [{ OrderLineID: LICENCE, Amount: 200, Percent: null }] }), row({ Amount: 1580 })]);
        expect(ScheduleGap(d)).toBe(0);
        expect(ScheduleDraftProblems(d).some((p) => p.startsWith('Installment 1 bills 200.00 of line 2, which has 180.00 left.'))).toBe(true);
    });

    it('gives the installment that finishes a line exactly what is left: two halves of an odd cent, and three thirds', () => {
        const [a, b, c] = [row({ Amount: 60 }), row({ Amount: 60 }), row({ Amount: 60 })];
        const d = draft([a, b, c]);
        d.Lines[1].Gross = 180.01;
        SetAllocationPercent(d, a, LICENCE, 50);
        SetAllocationPercent(d, b, LICENCE, 50);
        expect([a.Allocations[0].Amount, b.Allocations[0].Amount]).toEqual([90.01, 90]);
        expect(ScheduleDraftProblems(d).filter((p) => p.includes('line 2'))).toEqual([]);

        d.Lines[1].Gross = 100;
        for (const r of [a, b, c]) r.Allocations = [];
        for (const r of [a, b, c]) SetAllocationPercent(d, r, LICENCE, 33.3333);
        expect([a, b, c].map((r) => r.Allocations[0].Amount)).toEqual([33.33, 33.33, 33.34]);
    });

    it('starts a new installment at what the order has not scheduled yet', () => {
        const d = draft([row({ Amount: 490 })]);
        expect(ScheduleGap(d)).toBe(-1290);
        expect(AddScheduleRow(d).Amount).toBe(1290);
        expect(ScheduleGap(d)).toBe(0);
    });

    it('sends every changeable installment with its lines, even when it has none, and leaves invoiced ones alone', () => {
        const d = draft([
            row({ Amount: 490, Locked: true, Status: 'Invoiced', Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: 50 }] }),
            row({ Amount: 90, DueDate: '2026-12-15', Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: 50 }] }),
            row({ Amount: 1200, DueDate: '2027-01-01', Description: '  Q2  ', InvoiceText: ' Second quarter ' }),
        ]);
        expect(HasOpenAllocations(d)).toBe(true);
        expect(ToReplaceScheduleInput(d)).toEqual({
            OrderHeaderID: ORDER,
            Rows: [
                { DueDate: '2026-10-01', Amount: 490, Description: null, InvoiceText: null },
                { DueDate: '2026-12-15', Amount: 90, Description: null, InvoiceText: null, Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: 50 }] },
                { DueDate: '2027-01-01', Amount: 1200, Description: 'Q2', InvoiceText: 'Second quarter', Allocations: [] },
            ],
        });
    });
});
