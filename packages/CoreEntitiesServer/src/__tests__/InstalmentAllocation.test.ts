/**
 * Instalments allocated to chosen lines (golive #505). The main fixture is a team billed quarterly,
 * with advisory and two licences billed half with the first quarter and half on a date of their own.
 * One licence belongs to another company.
 */
import { describe, expect, it } from 'vitest';

import { AllocationLinesOf, AllocationProblems, CommittedParts, FixedCompanyPieces, OpenAllocations, PiecesOfRow, type AllocationRow, type LineAllocation } from '../InstalmentAllocation';
import { BilledSoFar, type RecordedBilledPart } from '../InstalmentBilledSoFar';
import { CashByRow, RowLineWeights, WeightLinesByCash } from '../InstalmentCashWeights';
import { SliceLayout, TiedSlice } from '../InstalmentInvoiceEntry';
import { AllocateByCompany, SliceByDimensions, type OrderLineShare } from '../PaymentAllocationFactory';
import { CompanySlices, type InstalmentCashFacts } from '../PaymentScheduleBehavior';
import { NormaliseReplacementRows, PlanScheduleReplacement, type ExistingScheduleRow, type ScheduleReplacementAllocation, type ScheduleReplacementRow } from '../PaymentScheduleReplacement';

const CO_A = 'CO-A';
const CO_B = 'CO-B';

const line = (ID: string, CompanyID: string, gross: number) => ({ ID, CompanyID, LineNumber: 0, Gross: gross, Quantity: 1, Net: gross, Tax: 0, Charges: 0, ChargeCredits: [], LineTotalGross: gross });
const MAIN_LINES = [line('team', CO_A, 1600), line('licA', CO_A, 90), line('advisory', CO_A, 50), line('licB', CO_B, 180)];
const LINES = MAIN_LINES;
const LINE_COMPANY = new Map(LINES.map((l) => [l.ID, l.CompanyID]));

const rows = (): AllocationRow[] =>
    [560, 160, 400, 400, 400].map((Amount, i) => ({ ID: `r${i + 1}`, CompanyID: CO_A, InstallmentNumber: i + 1, Amount, Status: 'Scheduled', DocumentNumber: null }));
const alloc = (row: string, lineID: string, Amount: number): LineAllocation => ({ OrderHeaderPaymentScheduleID: row, OrderLineID: lineID, Amount });
const CONTRACT: LineAllocation[] = [
    alloc('r1', 'team', 400), alloc('r1', 'advisory', 25), alloc('r1', 'licA', 45), alloc('r1', 'licB', 90),
    alloc('r2', 'advisory', 25), alloc('r2', 'licA', 45), alloc('r2', 'licB', 90),
];

/** Issue one row the way the operation does, returning what it billed each line and recording it. */
function issue(state: { Rows: AllocationRow[]; Recorded: RecordedBilledPart[]; Allocations: LineAllocation[] }, rowID: string, LINES: ReturnType<typeof line>[] = MAIN_LINES): Record<string, number> {
    const LINE_COMPANY = new Map(LINES.map((l) => [l.ID, l.CompanyID]));
    const live = state.Rows.filter((r) => r.Status !== 'Canceled');
    const slices = CompanySlices(
        live,
        LINES.map((l) => ({ CompanyID: l.CompanyID, LineTotalGross: l.Gross })),
        CO_A,
        FixedCompanyPieces(live, new Map([...LINE_COMPANY].map(([k, v]) => [k.toLowerCase(), v])), state.Recorded, state.Allocations),
    );
    const allocated = OpenAllocations(live, state.Allocations).some((a) => a.OrderHeaderPaymentScheduleID === rowID);
    const billed: Record<string, number> = {};
    const parts: RecordedBilledPart[] = [];
    for (const piece of slices.filter((s) => s.ID === rowID && s.Amount !== 0)) {
        const companyLines = LINES.filter((l) => l.CompanyID === piece.CompanyID);
        const companyRows = slices.filter((s) => s.CompanyID === piece.CompanyID).sort((a, b) => a.InstallmentNumber - b.InstallmentNumber);
        const committed = CommittedParts(companyLines, live, BilledSoFar(companyLines, companyLines, companyRows, state.Recorded), state.Allocations);
        const others = committed.filter((p) => p.OrderHeaderPaymentScheduleID !== rowID);
        const committedRows = new Set(others.map((p) => p.OrderHeaderPaymentScheduleID));
        const pieces = allocated
            ? PiecesOfRow(companyLines, rowID, committed)
            : TiedSlice(
                  companyLines.map(SliceLayout).flat(),
                  companyRows.map((r) => r.Amount),
                  companyRows.findIndex((r) => r.ID === rowID),
                  {
                      Amounts: BilledSoFar(companyLines, companyLines, companyRows, [...state.Recorded, ...others]),
                      Invoiced: companyRows.map((r) => !!r.DocumentNumber || committedRows.has(r.ID)),
                  },
              );
        expect(Math.round(pieces.reduce((t, p) => t + p, 0) * 100)).toBe(Math.round(piece.Amount * 100));
        companyLines.forEach((l, j) => {
            const net = pieces[j * 2];
            if (net) {
                billed[l.ID] = net;
                parts.push({ OrderHeaderPaymentScheduleID: rowID, OrderLineID: l.ID, Part: 'Net', ChargeTypeID: null, Amount: net });
            }
        });
    }
    state.Recorded.push(...parts);
    const row = state.Rows.find((r) => r.ID === rowID) as AllocationRow;
    row.DocumentNumber = `INV-${row.InstallmentNumber}`;
    row.Status = 'Invoiced';
    return billed;
}

describe('installments allocated to lines', () => {
    it('bills each installment what the contract says, and the rest to what is left', () => {
        const state = { Rows: rows(), Recorded: [] as RecordedBilledPart[], Allocations: CONTRACT };
        expect(issue(state, 'r1')).toEqual({ team: 400, advisory: 25, licA: 45, licB: 90 });
        expect(issue(state, 'r2')).toEqual({ advisory: 25, licA: 45, licB: 90 });
        expect(issue(state, 'r3')).toEqual({ team: 400 });
        expect(issue(state, 'r4')).toEqual({ team: 400 });
        expect(issue(state, 'r5')).toEqual({ team: 400 });
    });

    it('lets an unallocated installment be invoiced before an allocated one', () => {
        const state = { Rows: rows(), Recorded: [] as RecordedBilledPart[], Allocations: CONTRACT };
        expect(issue(state, 'r3')).toEqual({ team: 400 });
        expect(issue(state, 'r2')).toEqual({ advisory: 25, licA: 45, licB: 90 });
        expect(issue(state, 'r1')).toEqual({ team: 400, advisory: 25, licA: 45, licB: 90 });
    });

    it('is unchanged without allocations: every installment bills every line pro rata', () => {
        const state = { Rows: rows(), Recorded: [] as RecordedBilledPart[], Allocations: [] as LineAllocation[] };
        expect(issue(state, 'r1')).toEqual({ licB: 52.5, team: 466.67, licA: 26.25, advisory: 14.58 });
        expect(issue(state, 'r2')).toEqual({ licB: 15, team: 133.33, licA: 7.5, advisory: 4.17 });
    });

    it('gives each company the lines its installments bill, not its share of the order', () => {
        const live = rows();
        const fixed = FixedCompanyPieces(live, new Map([...LINE_COMPANY].map(([k, v]) => [k.toLowerCase(), v])), [], CONTRACT);
        const slices = CompanySlices(live, LINES.map((l) => ({ CompanyID: l.CompanyID, LineTotalGross: l.Gross })), CO_A, fixed);
        const piece = (row: string, company: string): number => slices.find((s) => s.ID === row && s.CompanyID === company)?.Amount ?? 0;
        expect([piece('r1', CO_A), piece('r1', CO_B)]).toEqual([470, 90]);
        expect([piece('r2', CO_A), piece('r2', CO_B)]).toEqual([70, 90]);
        expect([piece('r3', CO_A), piece('r3', CO_B)]).toEqual([400, 0]);
        expect([piece('r5', CO_A), piece('r5', CO_B)]).toEqual([400, 0]);
    });
});

describe('allocation rules', () => {
    const check = (allocations: LineAllocation[], over: Partial<{ Rows: AllocationRow[]; Recorded: RecordedBilledPart[] }> = {}): string[] =>
        AllocationProblems({ Rows: over.Rows ?? rows(), Lines: LINES, Allocations: allocations, Recorded: over.Recorded ?? [], OrderCompanyID: CO_A });

    it('accepts the contract, and an order with no allocations', () => {
        expect(check(CONTRACT)).toEqual([]);
        expect(check([])).toEqual([]);
    });

    it('refuses an installment whose lines do not add up to it', () => {
        const problems = check([alloc('r2', 'advisory', 25), alloc('r2', 'licA', 45)]);
        expect(problems).toHaveLength(1);
        expect(problems[0]).toContain('Installment 2 is 160.00 but its line allocations add up to 70.00');
    });

    it('refuses a line allocated more than it has left', () => {
        const problems = check([...CONTRACT, alloc('r3', 'licB', 400)]);
        expect(problems.some((p) => p.includes('400.00 too much'))).toBe(true);
    });

    it('counts what invoiced installments already billed against the line', () => {
        const invoiced = rows();
        invoiced[0] = { ...invoiced[0], Status: 'Invoiced', DocumentNumber: 'INV-1' };
        const recorded: RecordedBilledPart[] = CONTRACT.filter((a) => a.OrderHeaderPaymentScheduleID === 'r1').map((a) => ({ ...a, Part: 'Net', ChargeTypeID: null }));
        expect(check(CONTRACT, { Rows: invoiced, Recorded: recorded })).toEqual([]);
        const problems = check([alloc('r2', 'licA', 90), alloc('r2', 'advisory', 25), alloc('r2', 'licB', 45)], { Rows: invoiced, Recorded: recorded });
        expect(problems.some((p) => p.includes('45.00 already invoiced plus 90.00 allocated'))).toBe(true);
    });

    it('refuses allocations beside an invoice that has no record of what it billed', () => {
        const invoiced = rows();
        invoiced[0] = { ...invoiced[0], Status: 'Invoiced', DocumentNumber: 'INV-1' };
        expect(check(CONTRACT, { Rows: invoiced })[0]).toContain('Installment 1 was invoiced before');
    });
});

describe('cash on an allocated order', () => {
    const facts = (invoiced: string[]): InstalmentCashFacts[] => {
        const live = rows().map((r) => (invoiced.includes(r.ID) ? { ...r, Status: 'Invoiced', DocumentNumber: `INV-${r.InstallmentNumber}` } : r));
        const recorded = CONTRACT.filter((a) => invoiced.includes(a.OrderHeaderPaymentScheduleID));
        return CompanySlices(
            live.map((r) => ({ ...r, AmountPaid: 0, AmountCredited: 0, DocumentNumber: r.DocumentNumber ?? null })),
            LINES.map((l) => ({ CompanyID: l.CompanyID, LineTotalGross: l.Gross })),
            CO_A,
            FixedCompanyPieces(live, new Map([...LINE_COMPANY].map(([k, v]) => [k.toLowerCase(), v])), recorded, CONTRACT),
        );
    };
    const dim = (value: string) => [{ DimensionID: 'product', DimensionValueID: value }];
    const ORDER_LINES: OrderLineShare[] = LINES.map((l) => ({ OrderLineID: l.ID, CompanyID: l.CompanyID, Amount: l.Gross, Dimensions: dim(l.ID) }));
    const weigh = (amount: number, named: string | null, before: InstalmentCashFacts[], recordedRows: string[]): OrderLineShare[] =>
        WeightLinesByCash(
            ORDER_LINES,
            CashByRow(amount, named, false, before),
            RowLineWeights(before, LINES.map((l) => ({ ID: l.ID, CompanyID: l.CompanyID, Gross: l.Gross })), CONTRACT.filter((a) => recordedRows.includes(a.OrderHeaderPaymentScheduleID)), CONTRACT),
        );

    it('applies a payment naming an installment to the companies and lines it billed', () => {
        const lines = weigh(160, 'r2', facts(['r1', 'r2']), ['r1', 'r2']);
        const shares = AllocateByCompany(160, lines);
        expect(shares.find((s) => s.CompanyID === CO_A)?.Amount).toBe(70);
        expect(shares.find((s) => s.CompanyID === CO_B)?.Amount).toBe(90);
        const owner = SliceByDimensions({ CompanyID: CO_A, Amount: 70 }, lines);
        expect(owner.map((s) => [s.Dimensions[0].DimensionValueID, s.Amount]).sort()).toEqual([['advisory', 25], ['licA', 45]]);
    });

    it('keeps a team payment out of the licence company', () => {
        const shares = AllocateByCompany(400, weigh(400, 'r3', facts(['r1', 'r2', 'r3']), ['r1', 'r2']));
        expect(shares).toEqual([{ CompanyID: CO_A, Amount: 400 }]);
    });

    it('treats a prepayment of an installment not yet invoiced the same way', () => {
        const shares = AllocateByCompany(400, weigh(400, 'r4', facts(['r1']), ['r1']));
        expect(shares).toEqual([{ CompanyID: CO_A, Amount: 400 }]);
    });

    it('follows unnamed cash onto the installments it lands on, billed ones first', () => {
        // Instalments 1 and 2 are invoiced and unpaid: 720 fills both, in order.
        const shares = AllocateByCompany(720, weigh(720, null, facts(['r1', 'r2']), ['r1', 'r2']));
        expect(shares.find((s) => s.CompanyID === CO_A)?.Amount).toBe(540);
        expect(shares.find((s) => s.CompanyID === CO_B)?.Amount).toBe(180);
    });

    it('without allocations, gives each company its piece of the named installment, as the schedule holds it', () => {
        const live = rows();
        const before = CompanySlices(
            live.map((r) => ({ ...r, AmountPaid: 0, AmountCredited: 0, DocumentNumber: null })),
            LINES.map((l) => ({ CompanyID: l.CompanyID, LineTotalGross: l.Gross })),
            CO_A,
        );
        const lines = WeightLinesByCash(
            ORDER_LINES,
            CashByRow(560, 'r1', false, before),
            RowLineWeights(before, LINES.map((l) => ({ ID: l.ID, CompanyID: l.CompanyID, Gross: l.Gross })), [], []),
        );
        const shares = AllocateByCompany(560, lines);
        expect(shares.find((s) => s.CompanyID === CO_B)?.Amount).toBe(52.5);
        expect(shares.find((s) => s.CompanyID === CO_A)?.Amount).toBe(507.5);
        // Beyond the whole schedule there is no instalment to follow, so the excess goes by gross as before.
        const over = CashByRow(2000, null, false, before);
        expect(over.Unplaced).toBe(8000);
    });

    it('reads cash coming back from the installments it left', () => {
        const before = facts(['r1', 'r2']).map((f) => (f.ID === 'r2' ? { ...f, AmountPaid: f.Amount } : f));
        const after = facts(['r1', 'r2']);
        const cash = CashByRow(-160, null, true, before, after);
        expect([...cash.ByRow]).toEqual([['r2', 16000]]);
        expect(cash.Unplaced).toBe(0);
    });
});

describe('replacing a schedule that has allocations', () => {
    const LINE = '11111111-1111-4111-8111-111111111111';
    const order = { OrderNumber: 'ORD-1', Status: 'Draft', CompanyID: CO_A };
    const existing: ExistingScheduleRow[] = [
        { ID: 'e1', CompanyID: CO_A, InstallmentNumber: 1, DueDate: '2026-10-01', Amount: 100, Status: 'Scheduled' },
        { ID: 'e2', CompanyID: CO_A, InstallmentNumber: 2, DueDate: '2026-12-15', Amount: 200, Status: 'Scheduled' },
    ];
    const held = new Map<string, ScheduleReplacementAllocation[]>([['e2', [{ OrderLineID: LINE, Amount: 200, Percent: 50 }]]]);
    const plan = (rows: ScheduleReplacementRow[]) => {
        const out = PlanScheduleReplacement(order, existing, rows, held);
        if ('Refused' in out) throw new Error(out.Message);
        return out;
    };

    it('keeps an installment\'s lines when the same schedule is sent without them, and writes nothing', () => {
        const out = plan([{ DueDate: '2026-10-01', Amount: 100 }, { DueDate: '2026-12-15', Amount: 200 }]);
        expect(out.Final[1].Allocations).toEqual([{ OrderLineID: LINE, Amount: 200, Percent: 50 }]);
        expect(out.Unchanged).toBe(true);
    });

    it('moves the lines with the installment they were entered for when rows are reused by position', () => {
        // A new first instalment pushes the allocated one from position 2 to position 3.
        const out = plan([{ DueDate: '2026-09-01', Amount: 50 }, { DueDate: '2026-10-01', Amount: 100 }, { DueDate: '2026-12-15', Amount: 200 }]);
        expect(out.Final.map((r) => r.Allocations.length)).toEqual([0, 0, 1]);
        expect(out.AllocationsChanged).toBe(true);
    });

    it('drops the lines when the installment\'s amount changes, and clears them when sent an empty list', () => {
        const changed = plan([{ DueDate: '2026-10-01', Amount: 100 }, { DueDate: '2026-12-15', Amount: 150 }]);
        expect(changed.Final[1].Allocations).toEqual([]);
        expect(changed.AllocationsDropped).toEqual([2]);
        const cleared = plan([{ DueDate: '2026-10-01', Amount: 100 }, { DueDate: '2026-12-15', Amount: 200, Allocations: [] }]);
        expect(cleared.Final[1].Allocations).toEqual([]);
        expect(cleared.AllocationsChanged).toBe(true);
        expect(cleared.AllocationsDropped).toEqual([]);
    });

    it('refuses an allocation that names no line, repeats one, or has no amount', () => {
        const check = (allocations: unknown) => NormaliseReplacementRows([{ DueDate: '2026-10-01', Amount: 100, Allocations: allocations }]);
        expect(check([{ OrderLineID: 'nope', Amount: 100 }])).toMatchObject({ Code: 'ALLOCATION_INVALID' });
        expect(check([{ OrderLineID: LINE, Amount: 60 }, { OrderLineID: LINE, Amount: 40 }])).toMatchObject({ Code: 'ALLOCATION_INVALID' });
        expect(check([{ OrderLineID: LINE, Amount: 0 }])).toMatchObject({ Code: 'ALLOCATION_INVALID' });
        expect(check([{ OrderLineID: LINE, Amount: 100, Percent: 150 }])).toMatchObject({ Code: 'ALLOCATION_INVALID' });
        expect(check([{ OrderLineID: LINE, Amount: 100, Percent: 50 }])).toEqual([{ DueDate: '2026-10-01', Amount: 100, Description: null, Allocations: [{ OrderLineID: LINE, Amount: 100, Percent: 50 }] }]);
    });
});

describe('allocations on other shapes of order', () => {
    const scheduled = (amounts: number[]): AllocationRow[] =>
        amounts.map((Amount, i) => ({ ID: `r${i + 1}`, CompanyID: CO_A, InstallmentNumber: i + 1, Amount, Status: 'Scheduled', DocumentNumber: null }));

    it('works on an order with one company: the allocated installments bill their lines and the other bills what is left', () => {
        const lines = [line('team', CO_A, 1600), line('licence', CO_A, 180)];
        const allocations = [alloc('r1', 'team', 610), alloc('r1', 'licence', 90), alloc('r3', 'licence', 90), alloc('r3', 'team', 450)];
        const state = { Rows: scheduled([700, 540, 540]), Recorded: [] as RecordedBilledPart[], Allocations: allocations };
        expect(AllocationProblems({ Rows: state.Rows, Lines: lines, Allocations: allocations, Recorded: [], OrderCompanyID: CO_A })).toEqual([]);
        expect(issue(state, 'r2', lines)).toEqual({ team: 540 });
        expect(issue(state, 'r1', lines)).toEqual({ team: 610, licence: 90 });
        expect(issue(state, 'r3', lines)).toEqual({ team: 450, licence: 90 });
    });

    it('bills every line to the cent when part of a line is allocated and the rest is shared', () => {
        const lines = [line('a', CO_A, 100.01), line('b', CO_A, 200.02), line('c', CO_A, 33.34)];
        const allocations = [alloc('r1', 'a', 33.33), alloc('r1', 'b', 66.67)];
        const state = { Rows: scheduled([100, 77.79, 77.79, 77.79]), Recorded: [] as RecordedBilledPart[], Allocations: allocations };
        const billed: Record<string, number> = { a: 0, b: 0, c: 0 };
        for (const id of ['r1', 'r2', 'r3', 'r4']) {
            const out = issue(state, id, lines);
            for (const [lineID, amount] of Object.entries(out)) billed[lineID] = Math.round((billed[lineID] + amount) * 100) / 100;
            if (id === 'r1') expect(out).toEqual({ a: 33.33, b: 66.67 });
        }
        expect(billed).toEqual({ a: 100.01, b: 200.02, c: 33.34 });
    });

    it('divides an allocation across a line\'s net and tax, the last one taking what is left of each', () => {
        const taxed = [{ ID: 't', Quantity: 1, Net: 100, Tax: 10, Charges: 0, ChargeCredits: [] }];
        const twoRows = scheduled([36.67, 73.33]);
        const committed = CommittedParts(taxed, twoRows, [0, 0], [alloc('r1', 't', 36.67), alloc('r2', 't', 73.33)]);
        const sum = (rowID: string | null, part: string | null): number =>
            Math.round(committed.filter((p) => (!rowID || p.OrderHeaderPaymentScheduleID === rowID) && (!part || p.Part === part)).reduce((t, p) => t + p.Amount, 0) * 100) / 100;
        expect([sum('r1', null), sum('r2', null)]).toEqual([36.67, 73.33]);
        expect([sum(null, 'Net'), sum(null, 'Unallocated')]).toEqual([100, 10]);
        expect(PiecesOfRow(taxed, 'r1', committed).reduce((t, p) => t + p, 0)).toBeCloseTo(36.67, 2);
    });

    it('refuses to commit an allocation to more than a line has left to bill', () => {
        const one = [{ ID: 't', Quantity: 1, Net: 100, Tax: 0, Charges: 0, ChargeCredits: [] }];
        expect(() => CommittedParts(one, scheduled([80]), [50, 0], [alloc('r1', 't', 80)])).toThrow(/only 50\.00 left to bill/);
    });
});

describe('allocation rules at the edges', () => {
    const check = (allocations: LineAllocation[], over: Partial<{ Rows: AllocationRow[]; Lines: typeof LINES }> = {}): string[] =>
        AllocationProblems({ Rows: over.Rows ?? rows(), Lines: over.Lines ?? LINES, Allocations: allocations, Recorded: [], OrderCompanyID: CO_A });

    it('ignores the allocations of a cancelled installment', () => {
        const withCancelled = rows();
        withCancelled[2] = { ...withCancelled[2], Status: 'Canceled' };
        const extra = [...CONTRACT, alloc('r3', 'licB', 400)];
        expect(OpenAllocations(withCancelled, extra)).toHaveLength(CONTRACT.length);
        expect(check(extra, { Rows: withCancelled })).toEqual([]);
    });

    it('reads a line after what returns and amount changes took off it', () => {
        const lowered = AllocationLinesOf(LINES, [{ OrderLineID: 'LICB', Gross: 100 }]);
        expect(lowered.find((l) => l.ID === 'licB')?.Gross).toBe(80);
        const problems = AllocationProblems({ Rows: rows(), Lines: lowered, Allocations: CONTRACT, Recorded: [], OrderCompanyID: CO_A });
        expect(problems).toHaveLength(1);
        expect(problems[0]).toContain('is 80.00: 0.00 already invoiced plus 180.00 allocated to installments not yet invoiced is 100.00 too much');
    });

    it('refuses a line that is not on the order, and an order that still has a product company\'s own installments', () => {
        expect(check([alloc('r3', 'ghost', 400)])).toContain('Installment 3 is allocated to a line that is not on this order.');
        const legacy = rows();
        legacy[4] = { ...legacy[4], CompanyID: CO_B };
        expect(check(CONTRACT, { Rows: legacy })[0]).toContain('belong to a product company');
    });

    it('matches ids whatever their case', () => {
        const upper = CONTRACT.map((a) => ({ ...a, OrderHeaderPaymentScheduleID: a.OrderHeaderPaymentScheduleID.toUpperCase(), OrderLineID: a.OrderLineID.toUpperCase() }));
        expect(check(upper)).toEqual([]);
        const fixed = FixedCompanyPieces(rows(), new Map([...LINE_COMPANY].map(([k, v]) => [k.toLowerCase(), v])), [], upper);
        expect(fixed.get('r1')?.get(CO_B.toLowerCase())).toBe(90);
    });

    it('says nothing about an order that has no open allocation, whatever else is true of it', () => {
        const legacy = rows().map((r, i) => (i === 0 ? { ...r, Status: 'Invoiced', DocumentNumber: 'INV-1', CompanyID: CO_B } : r));
        expect(check([], { Rows: legacy })).toEqual([]);
        // The only allocation left is on an invoiced instalment: history, not a rule.
        expect(check([alloc('r1', 'licB', 999)], { Rows: legacy })).toEqual([]);
    });
});

describe('replacing a schedule: rows that look alike, and rows already invoiced', () => {
    const LINE = '11111111-1111-4111-8111-111111111111';
    const order = { OrderNumber: 'ORD-1', Status: 'Draft', CompanyID: CO_A };

    it('keeps the lines on one of two installments with the same date and amount, not both', () => {
        const existing: ExistingScheduleRow[] = [
            { ID: 'e1', CompanyID: CO_A, InstallmentNumber: 1, DueDate: '2026-10-01', Amount: 100, Status: 'Scheduled' },
            { ID: 'e2', CompanyID: CO_A, InstallmentNumber: 2, DueDate: '2026-10-01', Amount: 100, Status: 'Scheduled' },
        ];
        const held = new Map<string, ScheduleReplacementAllocation[]>([['e2', [{ OrderLineID: LINE, Amount: 100, Percent: null }]]]);
        const out = PlanScheduleReplacement(order, existing, [{ DueDate: '2026-10-01', Amount: 100 }, { DueDate: '2026-10-01', Amount: 100 }], held);
        if ('Refused' in out) throw new Error(out.Message);
        expect(out.Final.map((r) => r.Allocations.length)).toEqual([0, 1]);
        expect(out.Unchanged).toBe(true);
    });

    it('leaves an invoiced installment and its lines alone whatever is sent for it', () => {
        const existing: ExistingScheduleRow[] = [
            { ID: 'e1', CompanyID: CO_A, InstallmentNumber: 1, DueDate: '2026-10-01', Amount: 100, Status: 'Invoiced' },
            { ID: 'e2', CompanyID: CO_A, InstallmentNumber: 2, DueDate: '2026-12-15', Amount: 200, Status: 'Scheduled' },
        ];
        const held = new Map<string, ScheduleReplacementAllocation[]>([['e1', [{ OrderLineID: LINE, Amount: 100, Percent: null }]]]);
        const out = PlanScheduleReplacement({ ...order, Status: 'Confirmed' }, existing, [
            { DueDate: '2026-10-01', Amount: 100, Allocations: [] },
            { DueDate: '2026-12-15', Amount: 200 },
        ], held);
        if ('Refused' in out) throw new Error(out.Message);
        expect(out.Final[0].Allocations).toEqual([{ OrderLineID: LINE, Amount: 100, Percent: null }]);
        expect(out.AllocationsChanged).toBe(false);
    });
});
