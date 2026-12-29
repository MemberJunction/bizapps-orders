import { describe, expect, it } from 'vitest';
import {
    NormaliseReplacementRows,
    PlanScheduleReplacement,
    type ExistingScheduleRow,
    type ScheduleReplacementPlan,
    type ScheduleReplacementRow,
} from '../PaymentScheduleReplacement.js';
import { ScheduleShortfalls } from '../PaymentScheduleBehavior.js';

const CO = 'cccccccc-0000-4000-8000-000000000001';
const OTHER = 'cccccccc-0000-4000-8000-000000000002';
const QUOTED = { OrderNumber: 'ORD-1', Status: 'Quoted', CompanyID: CO };
const CONFIRMED = { ...QUOTED, Status: 'Confirmed' };

const FOUR: ScheduleReplacementRow[] = [
    { DueDate: '2026-10-15', Amount: 2500 },
    { DueDate: '2027-01-15', Amount: 2500 },
    { DueDate: '2027-04-15', Amount: 2500 },
    { DueDate: '2027-07-15', Amount: 2500.03 },
];

const row = (n: number, status: string, due: string, amount: number, extra: Partial<ExistingScheduleRow> = {}): ExistingScheduleRow => ({
    ID: `row-${n}`,
    CompanyID: CO,
    InstallmentNumber: n,
    DueDate: due,
    Amount: amount,
    Status: status,
    ...extra,
});

function plan(order = QUOTED, existing: ExistingScheduleRow[] = [], supplied = FOUR): ScheduleReplacementPlan {
    const out = PlanScheduleReplacement(order, existing, supplied);
    if ('Refused' in out) throw new Error(`refused: ${out.Message}`);
    return out;
}

describe('NormaliseReplacementRows', () => {
    it('trims invoice text, reads empty as cleared, leaves an absent one absent, and refuses one too long', () => {
        expect(
            NormaliseReplacementRows([
                { DueDate: '2026-10-15', Amount: 10, InvoiceText: '  First half ' },
                { DueDate: '2026-11-15', Amount: 10, InvoiceText: '   ' },
                { DueDate: '2026-12-15', Amount: 10 },
            ]),
        ).toEqual([
            { DueDate: '2026-10-15', Amount: 10, Description: null, InvoiceText: 'First half' },
            { DueDate: '2026-11-15', Amount: 10, Description: null, InvoiceText: null },
            { DueDate: '2026-12-15', Amount: 10, Description: null },
        ]);
        expect(NormaliseReplacementRows([{ DueDate: '2026-10-15', Amount: 10, InvoiceText: 'x'.repeat(501) }])).toMatchObject({ Refused: true, Code: 'INVALID_ROW' });
    });

    it('accepts days and Dates, rounds to the cent, trims descriptions', () => {
        const out = NormaliseReplacementRows([
            { DueDate: '2026-10-15', Amount: 10.005, Description: '  Q1 ' },
            { DueDate: new Date('2027-01-15T00:00:00Z'), Amount: 5 },
        ]);
        expect(out).toEqual([
            { DueDate: '2026-10-15', Amount: 10.01, Description: 'Q1' },
            { DueDate: '2027-01-15', Amount: 5, Description: null },
        ]);
    });

    it.each([
        [{ DueDate: null, Amount: 1 }, 'no valid due date'],
        [{ DueDate: '2026-02-30', Amount: 1 }, 'no valid due date'],
        [{ DueDate: '2026-10-15', Amount: null }, 'greater than zero'],
        [{ DueDate: '2026-10-15', Amount: 0 }, 'greater than zero'],
        [{ DueDate: '2026-10-15', Amount: 0.004 }, 'greater than zero'],
        [{ DueDate: '11/01/2026', Amount: 1 }, 'no valid due date'],
        [{ DueDate: '2026-11-01 junk', Amount: 1 }, 'no valid due date'],
        [{ DueDate: '2026-11-01T00:00:00Z', Amount: 1 }, 'no valid due date'],
        [{ DueDate: new Date('nonsense'), Amount: 1 }, 'no valid due date'],
        [{ DueDate: '2026-10-15', Amount: '5' }, 'greater than zero'],
        [{ DueDate: '2026-10-15', Amount: true }, 'greater than zero'],
        [{ DueDate: '2026-10-15', Amount: [5] }, 'greater than zero'],
    ])('refuses %j', (bad, words) => {
        const out = NormaliseReplacementRows([bad]);
        expect('Refused' in out && out.Code).toBe('INVALID_ROW');
        expect('Refused' in out && out.Message).toContain(words);
    });
});

describe('PlanScheduleReplacement', () => {
    it('creates one row per supplied row on an order with none, numbered by due date', () => {
        const p = plan(QUOTED, [], [...FOUR].reverse());
        expect(p.Insert.map((r) => [r.InstallmentNumber, r.DueDate])).toEqual([
            [1, '2026-10-15'],
            [2, '2027-01-15'],
            [3, '2027-04-15'],
            [4, '2027-07-15'],
        ]);
        expect(p.Delete).toEqual([]);
        expect(p.Update).toEqual([]);
    });

    it('writes nothing when the order already has the schedule', () => {
        const existing = FOUR.map((r, i) => row(i + 1, 'Scheduled', r.DueDate, r.Amount, { Description: null }));
        expect(plan(QUOTED, existing).Unchanged).toBe(true);
    });

    it('re-dates and re-amounts Scheduled rows in place, deleting only the surplus', () => {
        const existing = [
            row(1, 'Scheduled', '2026-10-15', 5000),
            row(2, 'Scheduled', '2027-01-15', 2500),
            row(3, 'Scheduled', '2027-04-15', 2500.03),
        ];
        const p = plan(QUOTED, existing, [
            { DueDate: '2026-11-01', Amount: 6000 },
            { DueDate: '2027-02-01', Amount: 4000.03 },
        ]);
        expect(p.Delete).toEqual(['row-3']);
        expect(p.Update.map((u) => [u.ID, u.InstallmentNumber, u.DueDate, u.Amount])).toEqual([
            ['row-1', 1, '2026-11-01', 6000],
            ['row-2', 2, '2027-02-01', 4000.03],
        ]);
        expect(p.Insert).toEqual([]);
    });

    it('keeps an invoiced row that the list repeats, and numbers new rows around it', () => {
        const existing = [
            row(1, 'Invoiced', '2026-10-15', 2500, { DocumentNumber: 'ORD-1-1' }),
            row(2, 'Scheduled', '2027-01-15', 7500.03),
        ];
        const p = plan(CONFIRMED, existing);
        expect(p.Final.map((r) => [r.InstallmentNumber, r.DueDate, r.Amount, r.Kept])).toEqual([
            [1, '2026-10-15', 2500, true],
            [2, '2027-01-15', 2500, false],
            [3, '2027-04-15', 2500, false],
            [4, '2027-07-15', 2500.03, false],
        ]);
        expect(p.Update).toEqual([{ ID: 'row-2', InstallmentNumber: 2, DueDate: '2027-01-15', Amount: 2500, Description: null, InvoiceText: null }]);
        expect(p.Insert.map((r) => r.InstallmentNumber)).toEqual([3, 4]);
    });

    it('refuses a list that changes an invoiced row, naming it', () => {
        const existing = [row(1, 'Paid', '2026-10-15', 2500, { DocumentNumber: 'ORD-1-1' }), row(2, 'Scheduled', '2027-01-15', 7500.03)];
        const out = PlanScheduleReplacement(CONFIRMED, existing, [
            { DueDate: '2026-10-15', Amount: 2600 },
            { DueDate: '2027-01-15', Amount: 7400.03 },
        ]);
        expect('Refused' in out && out.Code).toBe('INVOICED_ROW_CHANGED');
        expect('Refused' in out && out.Message).toContain('Installment 1 of order ORD-1 (due 2026-10-15, 2500.00) was invoiced as ORD-1-1');
    });

    it('never reuses a cancelled row or its number', () => {
        const existing = [row(1, 'Canceled', '2026-10-15', 100), row(2, 'Scheduled', '2026-12-01', 9900)];
        const p = plan(QUOTED, existing, [{ DueDate: '2026-12-01', Amount: 10000 }]);
        expect(p.Update).toEqual([{ ID: 'row-2', InstallmentNumber: 2, DueDate: '2026-12-01', Amount: 10000, Description: null, InvoiceText: null }]);
        expect(p.Final.map((r) => r.ID)).toEqual(['row-2']);
    });

    it('moves each reused row to a number at or below the one it holds', () => {
        const existing = [
            row(1, 'Invoiced', '2026-10-15', 100, { DocumentNumber: 'ORD-1-1' }),
            row(3, 'Scheduled', '2027-01-01', 100),
            row(5, 'Scheduled', '2027-02-01', 100),
            row(6, 'Scheduled', '2027-03-01', 100),
        ];
        const p = plan(CONFIRMED, existing, [
            { DueDate: '2026-10-15', Amount: 100 },
            { DueDate: '2027-01-01', Amount: 150 },
            { DueDate: '2027-02-01', Amount: 150 },
        ]);
        expect(p.Delete).toEqual(['row-6']);
        for (const u of p.Update) {
            const before = existing.find((r) => r.ID === u.ID)!;
            expect(u.InstallmentNumber).toBeLessThanOrEqual(before.InstallmentNumber);
        }
        expect(p.Update.map((u) => [u.ID, u.InstallmentNumber])).toEqual([
            ['row-3', 2],
            ['row-5', 3],
        ]);
    });

    it('refuses on a voided order', () => {
        const out = PlanScheduleReplacement({ ...QUOTED, Status: 'Voided' }, [], FOUR);
        expect('Refused' in out && out.Code).toBe('ORDER_VOIDED');
    });

    it('refuses on an order still billed per product company', () => {
        const out = PlanScheduleReplacement(CONFIRMED, [row(1, 'Invoiced', '2026-10-15', 100, { CompanyID: OTHER })], FOUR);
        expect('Refused' in out && out.Code).toBe('PER_COMPANY_SCHEDULE');
    });

    it('refuses to add a schedule to a confirmed order billed in full', () => {
        const out = PlanScheduleReplacement(CONFIRMED, [], FOUR);
        expect('Refused' in out && out.Code).toBe('BILLED_WITHOUT_SCHEDULE');
    });

    it('refuses to remove the schedule of a confirmed order', () => {
        const out = PlanScheduleReplacement(CONFIRMED, [row(1, 'Scheduled', '2026-10-15', 10000.03)], []);
        expect('Refused' in out && out.Code).toBe('SCHEDULE_REQUIRED');
    });

    it('removes the schedule of an order not yet confirmed', () => {
        const p = plan(QUOTED, [row(1, 'Scheduled', '2026-10-15', 10000.03)], []);
        expect(p.Delete).toEqual(['row-1']);
        expect(p.Final).toEqual([]);
    });

    it('leaves the tie to ScheduleShortfalls on the final rows', () => {
        const lines = [{ CompanyID: CO, LineTotalGross: 10000.03 }];
        expect(ScheduleShortfalls(plan().Final, lines, CO)).toEqual([]);
        const short = plan(QUOTED, [], FOUR.slice(0, 3)).Final;
        expect(ScheduleShortfalls(short, lines, CO)).toEqual([
            { CompanyID: CO, Scheduled: 7500, Lines: 10000.03, Difference: 2500.03 },
        ]);
    });

    // Each of these fails if the planner drops one of its checks: the Description comparison and the
    // InstallmentNumber comparison in sameRow, the used-row guard in matchFrozenRows, and the Canceled
    // filter before the company and booked-order checks.
    it('writes a description-only edit', () => {
        const existing = [row(1, 'Scheduled', '2026-10-15', 10000.03, { Description: 'Old' })];
        const p = plan(QUOTED, existing, [{ DueDate: '2026-10-15', Amount: 10000.03, Description: 'New' }]);
        expect(p.Unchanged).toBe(false);
        expect(p.Update).toEqual([{ ID: 'row-1', InstallmentNumber: 1, DueDate: '2026-10-15', Amount: 10000.03, Description: 'New', InvoiceText: null }]);
    });

    describe('invoice text', () => {
        const TWO = [
            { DueDate: '2026-10-15', Amount: 100 },
            { DueDate: '2027-01-15', Amount: 100 },
        ];

        it('keeps the text of a row sent without one, and writes nothing', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100)];
            const p = plan(QUOTED, existing, TWO);
            expect(p.Unchanged).toBe(true);
            expect(p.Final.map((r) => r.InvoiceText)).toEqual(['First half', null]);
        });

        it('clears the text when the row is sent with null, and sets it when sent with text', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100)];
            const p = plan(QUOTED, existing, [{ ...TWO[0], InvoiceText: null }, { ...TWO[1], InvoiceText: 'Second half' }]);
            expect(p.Update.map((u) => [u.ID, u.InvoiceText])).toEqual([['row-1', null], ['row-2', 'Second half']]);
        });

        it('moves the text with its installment when an earlier row is added in front of it', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100, { InvoiceText: 'Second half' })];
            const p = plan(QUOTED, existing, [{ DueDate: '2026-09-01', Amount: 50 }, ...TWO]);
            expect(p.Final.map((r) => [r.DueDate, r.InvoiceText])).toEqual([
                ['2026-09-01', null],
                ['2026-10-15', 'First half'],
                ['2027-01-15', 'Second half'],
            ]);
        });

        it('drops the text of a row whose date or amount changed, when the caller sends none, and says which', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100, { InvoiceText: 'Second half' })];
            const p = plan(QUOTED, existing, [{ DueDate: '2026-11-15', Amount: 100 }, TWO[1]]);
            expect(p.Final.map((r) => r.InvoiceText)).toEqual([null, 'Second half']);
            expect(p.InvoiceTextDropped).toEqual([1]);
        });

        it('reports nothing dropped when the caller set, cleared or moved the text, or removed the row', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100, { InvoiceText: 'Second half' })];
            const cleared = plan(QUOTED, existing, [{ DueDate: '2026-11-15', Amount: 100, InvoiceText: null }, TWO[1]]);
            expect(cleared.InvoiceTextDropped).toEqual([]);
            const moved = plan(QUOTED, existing, [{ DueDate: '2026-09-01', Amount: 50 }, ...TWO]);
            expect(moved.InvoiceTextDropped).toEqual([]);
            const removed = plan(QUOTED, existing, [TWO[0]]);
            expect(removed.InvoiceTextDropped).toEqual([]);
        });

        it('keeps both texts, once each, when two rows with one date and amount both move down a place', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'A' }), row(2, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'B' })];
            const p = plan(QUOTED, existing, [{ DueDate: '2026-09-01', Amount: 50 }, TWO[0], TWO[0]]);
            // The two are the same instalment to a caller that sends no text, so which one comes first is not promised.
            expect(p.Final[0].InvoiceText).toBeNull();
            expect(p.Final.slice(1).map((r) => r.InvoiceText).sort()).toEqual(['A', 'B']);
            expect(p.InvoiceTextDropped).toEqual([]);
        });

        it('does not copy a text onto a second row added with the same date and amount', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'A' })];
            const p = plan(QUOTED, existing, [TWO[0], TWO[0]]);
            expect(p.Final.map((r) => r.InvoiceText)).toEqual(['A', null]);
        });

        it('stores the text as one line', () => {
            expect(NormaliseReplacementRows([{ DueDate: '2026-10-15', Amount: 10, InvoiceText: ' First\n  half ' }])).toEqual([
                { DueDate: '2026-10-15', Amount: 10, Description: null, InvoiceText: 'First half' },
            ]);
        });

        it('does not trade the texts of two rows with one date and amount', () => {
            const existing = [row(1, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'A' }), row(2, 'Scheduled', '2026-10-15', 100, { InvoiceText: 'B' })];
            const p = plan(QUOTED, existing, [TWO[0], TWO[0]]);
            expect(p.Unchanged).toBe(true);
            expect(p.Final.map((r) => r.InvoiceText)).toEqual(['A', 'B']);
        });

        it('leaves an invoiced row its text, whatever the caller sends for it', () => {
            const existing = [row(1, 'Invoiced', '2026-10-15', 100, { InvoiceText: 'First half' }), row(2, 'Scheduled', '2027-01-15', 100)];
            const p = plan(CONFIRMED, existing, [{ ...TWO[0], InvoiceText: 'Changed' }, TWO[1]]);
            expect(p.Unchanged).toBe(true);
            expect(p.Final[0].InvoiceText).toBe('First half');
        });

        it('normalises per-allocation invoice text, refuses over 500 chars, and detects changes (golive #510)', () => {
            const LINE = '11111111-1111-4111-8111-111111111111';
            const normalised = NormaliseReplacementRows([
                { DueDate: '2026-10-15', Amount: 100, Allocations: [{ OrderLineID: LINE, Amount: 100, InvoiceText: '  License\n  50%  ' }] },
            ]);
            expect(Array.isArray(normalised) && normalised[0].Allocations).toEqual([
                { OrderLineID: LINE, Amount: 100, Percent: null, InvoiceText: 'License 50%' },
            ]);
            const tooLong = NormaliseReplacementRows([
                { DueDate: '2026-10-15', Amount: 100, Allocations: [{ OrderLineID: LINE, Amount: 100, InvoiceText: 'x'.repeat(501) }] },
            ]);
            expect('Refused' in tooLong && tooLong.Code).toBe('ALLOCATION_INVALID');

            const existing = [row(1, 'Scheduled', '2026-10-15', 100)];
            const existingAllocs = new Map([['row-1', [{ OrderLineID: LINE, Amount: 100, Percent: 50, InvoiceText: 'Old wording' }]]]);
            const changed = PlanScheduleReplacement(
                QUOTED,
                existing,
                [{ DueDate: '2026-10-15', Amount: 100, Allocations: [{ OrderLineID: LINE, Amount: 100, Percent: 50, InvoiceText: 'New wording' }] }],
                existingAllocs,
            );
            expect('Refused' in changed).toBe(false);
            if (!('Refused' in changed)) {
                expect(changed.AllocationsChanged).toBe(true);
                expect(changed.Unchanged).toBe(false);
                expect(changed.Final[0].Allocations[0].InvoiceText).toBe('New wording');
            }
            const carried = PlanScheduleReplacement(QUOTED, existing, [{ DueDate: '2026-10-15', Amount: 100 }], existingAllocs);
            expect(!('Refused' in carried) && carried.Unchanged).toBe(true);
            expect(!('Refused' in carried) && carried.Final[0].Allocations[0].InvoiceText).toBe('Old wording');
        });
    });

    it('renumbers a lone Scheduled row #5 to 1', () => {
        const p = plan(QUOTED, [row(5, 'Scheduled', '2026-10-15', 10000.03)], [{ DueDate: '2026-10-15', Amount: 10000.03 }]);
        expect(p.Unchanged).toBe(false);
        expect(p.Update).toEqual([{ ID: 'row-5', InstallmentNumber: 1, DueDate: '2026-10-15', Amount: 10000.03, Description: null, InvoiceText: null }]);
    });

    it('needs one supplied row for each of two identical invoiced rows', () => {
        const existing = [
            row(1, 'Invoiced', '2026-10-15', 5000, { DocumentNumber: 'ORD-1-1' }),
            row(2, 'Invoiced', '2026-10-15', 5000, { DocumentNumber: 'ORD-1-2' }),
        ];
        const one = PlanScheduleReplacement(CONFIRMED, existing, [{ DueDate: '2026-10-15', Amount: 5000 }]);
        expect('Refused' in one && one.Code).toBe('INVOICED_ROW_CHANGED');
        expect('Refused' in one && one.Message).toContain('Installment 2');
        const both = plan(CONFIRMED, existing, [
            { DueDate: '2026-10-15', Amount: 5000 },
            { DueDate: '2026-10-15', Amount: 5000 },
        ]);
        expect(both.Unchanged).toBe(true);
        expect(both.Final.map((r) => r.ID)).toEqual(['row-1', 'row-2']);
    });

    it('ignores a cancelled row from another company', () => {
        const existing = [row(1, 'Canceled', '2026-10-15', 100, { CompanyID: OTHER }), row(2, 'Scheduled', '2026-12-01', 9900)];
        const p = plan(QUOTED, existing, [{ DueDate: '2026-12-01', Amount: 10000 }]);
        expect(p.Update.map((u) => [u.ID, u.InstallmentNumber, u.Amount])).toEqual([['row-2', 2, 10000]]);
    });

    it('treats a confirmed order with only cancelled rows as billed without a schedule', () => {
        const out = PlanScheduleReplacement(CONFIRMED, [row(1, 'Canceled', '2026-10-15', 10000.03)], FOUR);
        expect('Refused' in out && out.Code).toBe('BILLED_WITHOUT_SCHEDULE');
    });
});

describe('a row a payment names', () => {
    const paid = (n: number, due: string, amount: number, amountPaid: number) =>
        row(n, 'Scheduled', due, amount, { AmountPaid: amountPaid, NamedByPayment: true });

    it('refuses to re-date it, naming the installment', () => {
        // Reuse is by position: prepending a row would move #1 (and its payment) to 2026-11-01.
        const out = PlanScheduleReplacement(QUOTED, [paid(1, '2026-12-01', 500, 500)], [
            { DueDate: '2026-11-01', Amount: 300 },
            { DueDate: '2026-12-01', Amount: 500 },
        ]);
        expect('Refused' in out && out.Code).toBe('PAID_ROW_CHANGED');
        expect('Refused' in out && out.Message).toContain('Installment 1 of order ORD-1 (due 2026-12-01, 500.00) has a payment applied to it (500.00 paid)');
        expect('Refused' in out && out.Message).toContain('moves it to 2026-11-01');
    });

    it('refuses to lower it below what is paid', () => {
        const out = PlanScheduleReplacement(QUOTED, [paid(1, '2026-12-01', 500, 400)], [{ DueDate: '2026-12-01', Amount: 399.99 }]);
        expect('Refused' in out && out.Code).toBe('PAID_ROW_CHANGED');
        expect('Refused' in out && out.Message).toContain('lowers it to 399.99');
    });

    it('refuses to delete it', () => {
        const out = PlanScheduleReplacement(QUOTED, [row(1, 'Scheduled', '2026-11-01', 500), paid(2, '2026-12-01', 500, 100)], [
            { DueDate: '2026-11-01', Amount: 1000 },
        ]);
        expect('Refused' in out && out.Code).toBe('PAID_ROW_CHANGED');
        expect('Refused' in out && out.Message).toContain('Installment 2');
        expect('Refused' in out && out.Message).toContain('removes it');
    });

    it('allows a higher amount, a lower one still covering the payment, a new description and a new number', () => {
        const raised = plan(QUOTED, [paid(1, '2026-12-01', 500, 500)], [{ DueDate: '2026-12-01', Amount: 600, Description: 'Q4' }]);
        expect(raised.Update).toEqual([{ ID: 'row-1', InstallmentNumber: 1, DueDate: '2026-12-01', Amount: 600, Description: 'Q4', InvoiceText: null }]);
        const lowered = plan(QUOTED, [paid(1, '2026-12-01', 500, 400)], [{ DueDate: '2026-12-01', Amount: 400 }]);
        expect(lowered.Update.map((u) => u.Amount)).toEqual([400]);
        const renumbered = plan(QUOTED, [paid(3, '2026-12-01', 500, 500)], [{ DueDate: '2026-12-01', Amount: 500 }]);
        expect(renumbered.Update.map((u) => u.InstallmentNumber)).toEqual([1]);
    });

    it('does not limit a row whose AmountPaid comes only from payments that name no installment', () => {
        const p = plan(QUOTED, [row(1, 'Scheduled', '2026-12-01', 500, { AmountPaid: 500 })], [{ DueDate: '2026-11-01', Amount: 300 }]);
        expect(p.Update.map((u) => [u.DueDate, u.Amount])).toEqual([['2026-11-01', 300]]);
    });
});
