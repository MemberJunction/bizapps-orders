import { describe, expect, it } from 'vitest';

import { SortJournalEntryRows } from '../lib/custom/OrderHeader/order-payment-schedule';

const rows = [
    { EntryNumber: 'JE-10', EffectiveDate: '2027-01-01', BatchPostingDate: null, Debit: 100, Credit: 100, Batch: 'B-2', Text: 'beta' },
    { EntryNumber: 'JE-9', EffectiveDate: '2026-12-02', BatchPostingDate: '2026-12-31', Debit: 4700, Credit: 4700, Batch: '', Text: 'Alpha' },
    { EntryNumber: 'JE-11', EffectiveDate: new Date('2026-12-01T00:00:00Z'), BatchPostingDate: '2026-12-15', Debit: 50, Credit: 80, Batch: 'B-10', Text: 'alpha' },
];
const sort = (key: Parameters<typeof SortJournalEntryRows>[1], descending = false): string[] =>
    SortJournalEntryRows(rows, key, descending, (r) => r.Batch, (r) => r.Text).map((r) => r.EntryNumber);

describe('SortJournalEntryRows', () => {
    it('sorts dates by day, whether they arrive as text or as a Date', () => {
        expect(sort('effective')).toEqual(['JE-11', 'JE-9', 'JE-10']);
        expect(sort('effective', true)).toEqual(['JE-10', 'JE-9', 'JE-11']);
    });

    it('puts an entry with no posting date last in both directions', () => {
        expect(sort('posting')).toEqual(['JE-11', 'JE-9', 'JE-10']);
        expect(sort('posting', true)).toEqual(['JE-9', 'JE-11', 'JE-10']);
    });

    it('sorts amounts by value, and net by debit less credit', () => {
        expect(sort('debit')).toEqual(['JE-11', 'JE-10', 'JE-9']);
        expect(sort('credit', true)).toEqual(['JE-9', 'JE-10', 'JE-11']);
        expect(sort('net')).toEqual(['JE-11', 'JE-10', 'JE-9']);
    });

    it('sorts text with numbers in number order and without regard to case, keeping ties as they came', () => {
        expect(sort('entry')).toEqual(['JE-9', 'JE-10', 'JE-11']);
        expect(sort('batch')).toEqual(['JE-9', 'JE-10', 'JE-11']);
        expect(sort('description')).toEqual(['JE-9', 'JE-11', 'JE-10']);
    });

    it('returns a new array and leaves the rows it was given in place', () => {
        const before = rows.map((r) => r.EntryNumber);
        sort('debit', true);
        expect(rows.map((r) => r.EntryNumber)).toEqual(before);
    });
});
