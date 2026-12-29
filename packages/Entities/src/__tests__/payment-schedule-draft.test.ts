import { describe, expect, it } from 'vitest';

import {
    AddScheduleRow,
    AllocatedTotal,
    AllocationPercent,
    AllocationGap,
    HasOpenAllocations,
    LineLeftAfterSchedule,
    LineLeftFor,
    RemainingBalancePercentOf,
    RemainingBalanceShareOf,
    RemainingBalanceShares,
    ScheduleDraftIssues,
    ScheduleDraftProblems,
    ScheduleGap,
    SetAllocationAmount,
    SetAllocationInvoiceText,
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
        expect(problems).toContain('Installment 1 is $100.00, but its lines total $90.00.');
        expect(problems).toContain('Line 2 (Licence) is billed $210.00 across its installments, $30.00 more than the $180.00 it has to bill.');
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
        expect(ScheduleDraftProblems(d)).toContain('Line 2 (Licence) is billed $200.00 across its installments, $20.00 more than the $180.00 it has to bill.');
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

    it('shows the percent a typed amount is of its line, and restates a typed percent the line has moved away from', () => {
        const first = row({ Amount: 90 });
        const d = draft([first]);
        SetAllocationAmount(first, LICENCE, 90);
        expect(first.Allocations[0].Percent).toBeNull();
        expect(AllocationPercent(d, first.Allocations[0])).toBe(50);

        SetAllocationPercent(d, first, LICENCE, 33.3333);
        expect(AllocationPercent(d, first.Allocations[0])).toBe(33.3333);

        // The line's price drops after the split was entered: 60 is no longer a third of it.
        d.Lines[1].Gross = 165;
        expect(AllocationPercent(d, first.Allocations[0])).toBe(36.3636);
        expect(ToReplaceScheduleInput(d).Rows[0].Allocations).toEqual([{ OrderLineID: LICENCE, Amount: 60, Percent: 36.3636 }]);

        expect(AllocationPercent(d, { OrderLineID: 'dddddddd-0000-4000-8000-000000000009', Amount: 10, Percent: null })).toBeNull();
    });

    it('sends no percent for a share too small to be one, where the operation would refuse a zero', () => {
        const first = row({ Amount: 0.01 });
        const d = draft([first]);
        d.Lines[1].Gross = 1000000;
        SetAllocationAmount(first, LICENCE, 0.01);
        expect(AllocationPercent(d, first.Allocations[0])).toBeNull();
        expect(ToReplaceScheduleInput(d).Rows[0].Allocations).toEqual([{ OrderLineID: LICENCE, Amount: 0.01, Percent: null }]);
    });

    it('marks the installment whose lines do not add up, so the screen can offer the fix, and nothing else', () => {
        const first = row({ Amount: 100, Allocations: [{ OrderLineID: LICENCE, Amount: 90, Percent: null }] });
        const second = row({ DueDate: '', Amount: 120, Allocations: [{ OrderLineID: LICENCE, Amount: 120, Percent: null }] });
        const issues = ScheduleDraftIssues(draft([first, second]));
        expect(issues.filter((i) => i.MismatchedRow !== null)).toEqual([{ Text: 'Installment 1 is $100.00, but its lines total $90.00.', MismatchedRow: 0 }]);
        expect(issues.map((i) => i.Text)).toEqual(ScheduleDraftProblems(draft([first, second])));
    });

    it('stores per-allocation invoice text, preserves it when adjusting amount/percent, and sends it in ReplacePaymentSchedule input (golive #510)', () => {
        const first = row({ Amount: 90 });
        const d = draft([first]);
        SetAllocationAmount(first, LICENCE, 90);
        SetAllocationInvoiceText(first, LICENCE, '  Licence\n  50%  ');
        expect(first.Allocations[0].InvoiceText).toBe('Licence 50%');

        // Changing percent or amount keeps the typed allocation invoice text.
        SetAllocationPercent(d, first, LICENCE, 25);
        expect(first.Allocations[0].InvoiceText).toBe('Licence 50%');
        expect(ToReplaceScheduleInput(d).Rows[0].Allocations).toEqual([
            { OrderLineID: LICENCE, Amount: 45, Percent: 25, InvoiceText: 'Licence 50%' },
        ]);

        // Clearing the text drops InvoiceText from the payload.
        SetAllocationInvoiceText(first, LICENCE, '   ');
        expect(first.Allocations[0].InvoiceText).toBeUndefined();
        expect(ToReplaceScheduleInput(d).Rows[0].Allocations).toEqual([{ OrderLineID: LICENCE, Amount: 45, Percent: 25 }]);
    });

    it('spreads Remaining balance installments across unallocated line pools and lowers Left to bill (golive #513)', () => {
        // Order lines: Team = 120, Licence = 180 (total 300).
        const first = row({ Key: 'r1', Amount: 100 });
        const second = row({ Key: 'r2', Amount: 100 });
        const d = draft([first, second]);
        d.Lines[0].Gross = 120;
        d.OrderTotal = 300;

        // Each 100 Remaining balance installment takes 40% of 100 = 40 from Team and 60 from Licence.
        expect(RemainingBalanceShareOf(d, first, TEAM)).toBe(40);
        expect(RemainingBalanceShareOf(d, first, LICENCE)).toBe(60);
        expect(RemainingBalancePercentOf(d, first, LICENCE)).toBeCloseTo(33.3333, 4);

        // Only 200 of 300 is scheduled so far -> Left to bill reflects the remaining 100 (40 Team, 60 Licence).
        expect(LineLeftAfterSchedule(d, TEAM)).toBe(40);
        expect(LineLeftAfterSchedule(d, LICENCE)).toBe(60);

        // Adding the third 100 Remaining balance installment brings Left to bill to 0 on both lines.
        const third = row({ Key: 'r3', Amount: 100 });
        d.Rows.push(third);
        expect(LineLeftAfterSchedule(d, TEAM)).toBe(0);
        expect(LineLeftAfterSchedule(d, LICENCE)).toBe(0);
        expect(RemainingBalanceShares(d).get('r3')?.get(TEAM.toLowerCase())).toBe(40);
        expect(RemainingBalanceShares(d).get('r3')?.get(LICENCE.toLowerCase())).toBe(60);
    });

    it('recomputes Remaining balance shares when another installment explicitly allocates a line (golive #513)', () => {
        // Team = 120, Licence = 180. Installment 1 explicitly bills all 120 of Team.
        const first = row({ Key: 'r1', Amount: 120, Allocations: [{ OrderLineID: TEAM, Amount: 120, Percent: 100 }] });
        const second = row({ Key: 'r2', Amount: 90 });
        const d = draft([first, second]);
        d.Lines[0].Gross = 120;
        d.OrderTotal = 300;

        // Remaining balance installment 2 only splits what is left (Licence 180), taking 90 of Licence and 0 of Team.
        expect(RemainingBalanceShareOf(d, second, TEAM)).toBe(0);
        expect(RemainingBalanceShareOf(d, second, LICENCE)).toBe(90);
        expect(RemainingBalancePercentOf(d, second, LICENCE)).toBe(50);
        expect(LineLeftAfterSchedule(d, TEAM)).toBe(0);
        expect(LineLeftAfterSchedule(d, LICENCE)).toBe(90);
    });
});
