import { describe, expect, it } from 'vitest';
import {
    BuildCarriedRenewalSchedule,
    PriorSchedulesMatchShape,
    ShiftIsoDateByTerm,
    ShiftTextDates,
    TextStatesMoneyFigures,
} from '../RenewalCarryForward.js';

describe('RenewalCarryForward (golive #529)', () => {
    it('shifts dates in copied InvoiceText and Description including leap-year month ends', () => {
        expect(
            ShiftTextDates(
                'AI Learning Hub Annual (03/01/2026 - 02/28/2027)',
                '2026-03-01',
                '2027-02-28',
                '2027-03-01',
                '2028-02-29',
            ),
        ).toBe('AI Learning Hub Annual (03/01/2027 - 02/29/2028)');

        expect(
            ShiftTextDates(
                'Jane Doe - Senior Engineer (01/01/2026 - 01/31/2026)',
                '2026-01-01',
                '2026-01-31',
                '2026-02-01',
                '2026-02-28',
            ),
        ).toBe('Jane Doe - Senior Engineer (02/01/2026 - 02/28/2026)');

        expect(
            ShiftTextDates(
                'Coverage 2026-04-01 to 2026-06-30',
                '2026-01-01',
                '2026-12-31',
                '2027-01-01',
                '2027-12-31',
            ),
        ).toBe('Coverage 2027-04-01 to 2027-06-30');
    });

    it('detects explicit money figures in copied text', () => {
        expect(TextStatesMoneyFigures('AUD 6,300.00 @ 0.657184 = USD 4,140.26')).toBe(true);
        expect(TextStatesMoneyFigures('Quarterly installment ($1,250.00)')).toBe(true);
        expect(TextStatesMoneyFigures('Jane Doe - Engineer (01/01/2027 - 01/31/2027)')).toBe(false);
    });

    it('carries a four-quarter schedule forward with shifted dates, proportional penny-exact amounts, and shifted text', () => {
        const prior = [
            { OrderHeaderID: 'o1', InstallmentNumber: 1, DueDate: '2026-01-01', Amount: 2500, InvoiceText: 'Q1 (01/01/2026 - 03/31/2026)', Description: 'Quarter 1' },
            { OrderHeaderID: 'o1', InstallmentNumber: 2, DueDate: '2026-04-01', Amount: 2500, InvoiceText: 'Q2 (04/01/2026 - 06/30/2026)', Description: 'Quarter 2' },
            { OrderHeaderID: 'o1', InstallmentNumber: 3, DueDate: '2026-07-01', Amount: 2500, InvoiceText: 'Q3 (07/01/2026 - 09/30/2026)', Description: 'Quarter 3' },
            { OrderHeaderID: 'o1', InstallmentNumber: 4, DueDate: '2026-10-01', Amount: 2500, InvoiceText: 'Q4 (10/01/2026 - 12/31/2026)', Description: 'Quarter 4' },
        ];
        const result = BuildCarriedRenewalSchedule({
            PriorRows: prior,
            PriorTermStart: '2026-01-01',
            PriorTermEnd: '2026-12-31',
            NewTermStart: '2027-01-01',
            NewTermEnd: '2027-12-31',
            NewGrossTotal: 10500.01,
            OrderCompanyID: 'co-1',
        });

        expect(result.ReasonSkipped).toBeUndefined();
        expect(result.Rows).toHaveLength(4);
        expect(result.Rows.map((r) => r.DueDate)).toEqual(['2027-01-01', '2027-04-01', '2027-07-01', '2027-10-01']);
        // Penny-exact sum equals NewGrossTotal.
        const sum = Math.round(result.Rows.reduce((s, r) => s + r.Amount, 0) * 100) / 100;
        expect(sum).toBe(10500.01);
        expect(result.Rows[0].InvoiceText).toBe('Q1 (01/01/2027 - 03/31/2027)');
        expect(result.Rows[3].InvoiceText).toBe('Q4 (10/01/2027 - 12/31/2027)');
    });

    it('skips converted schedules whose due dates fall outside the expiring term', () => {
        const prior = [
            { OrderHeaderID: 'o1', InstallmentNumber: 1, DueDate: '2025-01-01', Amount: 500, InvoiceText: null, Description: null },
            { OrderHeaderID: 'o1', InstallmentNumber: 2, DueDate: '2026-06-01', Amount: 500, InvoiceText: null, Description: null },
        ];
        const result = BuildCarriedRenewalSchedule({
            PriorRows: prior,
            PriorTermStart: '2026-01-01',
            PriorTermEnd: '2026-12-31',
            NewTermStart: '2027-01-01',
            NewTermEnd: '2027-12-31',
            NewGrossTotal: 1000,
            OrderCompanyID: 'co-1',
        });
        expect(result.Rows).toHaveLength(0);
        expect(result.ReasonSkipped).toContain('outside the expiring term');
    });

    it('checks whether multi-subscription grouped renewals share the same prior schedule shape', () => {
        const q = (id: string, total: number) => [
            { OrderHeaderID: id, InstallmentNumber: 1, DueDate: '2026-01-01', Amount: total / 2, InvoiceText: null, Description: null },
            { OrderHeaderID: id, InstallmentNumber: 2, DueDate: '2026-07-01', Amount: total / 2, InvoiceText: null, Description: null },
        ];
        expect(PriorSchedulesMatchShape([q('o1', 1000), q('o2', 2000)])).toBe(true);
        expect(PriorSchedulesMatchShape([q('o1', 1000), [{ OrderHeaderID: 'o2', InstallmentNumber: 1, DueDate: '2026-01-01', Amount: 2000, InvoiceText: null, Description: null }]])).toBe(false);
    });

    it('shifts calendar-month ISO dates preserving month-end alignment', () => {
        expect(ShiftIsoDateByTerm('2026-01-31', '2026-01-01', '2026-02-01')).toBe('2026-02-28');
        expect(ShiftIsoDateByTerm('2027-02-28', '2026-03-01', '2027-03-01')).toBe('2028-02-29');
    });
});
