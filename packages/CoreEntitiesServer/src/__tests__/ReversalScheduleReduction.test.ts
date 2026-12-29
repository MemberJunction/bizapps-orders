import { describe, expect, it } from 'vitest';
import { PlanReduction, ReduceLineAmounts } from '../AmountChangePlan';
import { BilledSoFar } from '../InstalmentBilledSoFar';
import { SliceLayout, TiedSlice } from '../InstalmentInvoiceEntry';
import { ReturnScheduleReduction, SplitReturnReduction, StillToBillByLine, type SlicedInstalment } from '../ReversalScheduleReduction';

/**
 * #661: a partial return against an order billed by instalment takes the returned units' share of what is not
 * yet invoiced off the origin's instalments, and the lowered instalments still tie to the origin's lines read
 * less that reduction.
 */

const A = 'AAAAAAAA-0000-0000-0000-000000000001';
const B = 'BBBBBBBB-0000-0000-0000-000000000002';
const TAX_ACCOUNT = 'CCCCCCCC-0000-0000-0000-000000000003';
const TAX_TYPE = 'DDDDDDDD-0000-0000-0000-000000000004';

function line(id: string, net: number, tax = 0) {
    return {
        ID: id,
        Quantity: 2,
        Net: net,
        Tax: tax,
        Charges: 0,
        Gross: net + tax,
        ChargeCredits: tax ? [{ GLAccountID: TAX_ACCOUNT, Amount: tax, Label: 'Tax', ChargeTypeID: TAX_TYPE }] : [],
    };
}

function rows(amounts: number[], invoiced: number): SlicedInstalment[] {
    return amounts.map((Amount, i) => ({
        ID: `row-${i + 1}`,
        Amount,
        Status: i < invoiced ? 'Invoiced' : 'Scheduled',
        DocumentNumber: i < invoiced ? `INV-${i + 1}` : null,
    }));
}

/** Still to bill, with the invoiced rows' pieces rebuilt as their invoices sliced them (no record yet). */
function stillToBill(lines: ReturnType<typeof line>[], schedule: SlicedInstalment[]) {
    return StillToBillByLine(lines, schedule, BilledSoFar(lines, lines, schedule, []));
}

describe('StillToBillByLine', () => {
    it('sums the uninvoiced installments’ slices of each line', () => {
        const still = stillToBill([line(A, 600), line(B, 600)], rows([300, 300, 300, 300], 1));
        expect(still.get(A.toLowerCase())).toEqual({ Net: 450, Tax: 0 });
        expect(still.get(B.toLowerCase())).toEqual({ Net: 450, Tax: 0 });
    });

    it('keeps the tax apart from the net', () => {
        const still = stillToBill([line(A, 600, 60), line(B, 600, 60)], rows([330, 330, 330, 330], 1));
        expect(still.get(A.toLowerCase())).toEqual({ Net: 450, Tax: 45 });
    });

    it('bills nothing more once every installment is invoiced', () => {
        const still = stillToBill([line(A, 600)], rows([300, 300], 2));
        expect(still.get(A.toLowerCase())).toEqual({ Net: 0, Tax: 0 });
    });
});

describe('ReturnScheduleReduction', () => {
    it('takes the returned units’ share of what is not yet invoiced, not the returned value less the memo', () => {
        // A 600 line, 150 invoiced, 50 earned; half returned. The memo credits 50 of the 75 invoiced for that half.
        // The half kept still owes 300, so the instalments lose 225 of their 450. Returned value less the memo
        // would take 250 and leave the 25 earned on the returned half unbilled.
        expect(ReturnScheduleReduction({ Net: 450, Tax: 0 }, 1, 2)).toBe(225);
    });

    it('includes the tax still to bill', () => {
        expect(ReturnScheduleReduction({ Net: 450, Tax: 45 }, -1, 2)).toBe(247.5);
    });

    it('measures against what is left after earlier returns', () => {
        // 4 of 10 already returned on another order; 3 of the 6 left come back now.
        expect(ReturnScheduleReduction({ Net: 360, Tax: 0 }, 3, 6)).toBe(180);
    });

    it('refuses to return more than is left', () => {
        expect(() => ReturnScheduleReduction({ Net: 450, Tax: 0 }, 3, 2)).toThrow(/left to take back/);
    });
});

describe('SplitReturnReduction', () => {
    it('splits in the origin line’s own proportion', () => {
        expect(SplitReturnReduction(110, { Net: 600, Tax: 60 })).toEqual({ Net: 100, Tax: 10 });
    });

    it('is all net on an untaxed line', () => {
        expect(SplitReturnReduction(225, { Net: 600, Tax: 0 })).toEqual({ Net: 225, Tax: 0 });
    });
});

describe('a partial return on an order billed in four installments', () => {
    // Two subscription lines billed in four instalments; instalment 1 invoiced; half of line A returned.
    const lines = [line(A, 600, 60), line(B, 600, 60)];
    const schedule = rows([330, 330, 330, 330], 1);
    const gross = ReturnScheduleReduction(stillToBill(lines, schedule).get(A.toLowerCase())!, 1, 2);
    const plan = PlanReduction({
        GrossReduction: gross,
        Instalments: schedule.map((r, i) => ({
            ID: `row-${i + 1}`,
            InstallmentNumber: i + 1,
            DueDate: `2027-0${i + 1}-01`,
            Amount: r.Amount,
            Balance: r.Amount,
            Status: r.Status,
            DocumentNumber: r.DocumentNumber ?? null,
        })),
        OrderBalance: 0,
    });
    if (typeof plan === 'string') throw new Error(plan);
    const lowered = schedule.map((r, i) => plan.Instalments.find((c) => c.ID === `row-${i + 1}`)?.NewAmount ?? r.Amount);
    const split = SplitReturnReduction(gross, { Net: 600, Tax: 60 });
    const reduced = lines.map((l) => ReduceLineAmounts(l, [{ OrderLineID: A, ...split }]));

    it('lowers only the uninvoiced installments, by the whole reduction', () => {
        expect(gross).toBe(247.5);
        expect(plan.CreditMemo).toBe(0);
        expect(lowered[0]).toBe(330);
        expect(lowered.slice(1).reduce((t, a) => t + a, 0)).toBeCloseTo(990 - 247.5, 2);
    });

    const loweredRows = schedule.map((r, i) => ({ ...r, Amount: lowered[i] }));
    const billed = { Amounts: BilledSoFar(reduced, lines, loweredRows, []), Invoiced: loweredRows.map((r) => !!r.DocumentNumber) };

    it('still ties, so every remaining installment can be invoiced', () => {
        const layout = reduced.map(SliceLayout).flat();
        for (let index = 1; index < lowered.length; index++) {
            const pieces = TiedSlice(layout, lowered, index, billed);
            expect(pieces.reduce((t, p) => t + p, 0)).toBeCloseTo(lowered[index], 2);
        }
    });

    it('bills each line exactly what it has left (#681)', () => {
        const layout = reduced.map(SliceLayout).flat();
        const rest = [1, 2, 3].map((index) => TiedSlice(layout, lowered, index, billed));
        // Line A: net then tax (the unallocated slot is between them); invoiced 150 + 15, half returned.
        const lineA = (k: number) => rest.reduce((t, p) => t + p[k], 0);
        expect(lineA(0)).toBeCloseTo(600 - 150 - split.Net, 2);
        expect(lineA(2)).toBeCloseTo(60 - 15 - split.Tax, 2);
        expect(rest.reduce((t, p) => t + p[3], 0)).toBeCloseTo(450, 2);
    });

    it('does not tie when nothing is taken off the lines, which is the refusal the issue reports', () => {
        const layout = lines.map(SliceLayout).flat();
        const unreduced = { Amounts: BilledSoFar(lines, lines, loweredRows, []), Invoiced: billed.Invoiced };
        expect(() => TiedSlice(layout, lowered, 1, unreduced)).toThrow(/cannot be sliced/);
    });
});
