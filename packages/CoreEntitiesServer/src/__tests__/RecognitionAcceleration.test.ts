/** {@link PlanAcceleration} and {@link DescribeAcceleration} — kept revenue recognised when coverage ends (golive #380). */
import { describe, expect, it } from 'vitest';
import { DescribeAcceleration, PlanAcceleration } from '../RecognitionAcceleration.js';
import type { OriginRecognitionEntry } from '../RecognitionVoids.js';

const e = (id: string, date: string, extra: Partial<OriginRecognitionEntry> = {}): OriginRecognitionEntry => ({
    ID: id, EntryNumber: id, EffectiveDate: date, Status: 'Pending', JournalEntryBatchID: null,
    ReversesJournalEntryID: null, ReversedByJournalEntryID: null, Lines: [], ...extra,
});

describe('PlanAcceleration', () => {
    const entries = [e('jun', '2026-06-30'), e('jul', '2026-07-31'), e('aug', '2026-08-31', { Status: 'Batched', JournalEntryBatchID: 'b' }), e('next-term', '2027-01-31')];

    it('moves the pending entries after the effective date and within the term', () => {
        const plan = PlanAcceleration(entries, '2026-07-01', '2026-12-31');
        expect(plan.Move.map((x) => x.ID)).toEqual(['jul']);
        expect(plan.Stay.map((x) => x.ID)).toEqual(['aug']);
    });

    it('leaves a reversal pair alone', () => {
        const plan = PlanAcceleration([e('rev', '2026-08-31', { ReversedByJournalEntryID: 'x' })], '2026-07-01', '2026-12-31');
        expect(plan.Move).toEqual([]);
        expect(plan.Stay.map((x) => x.ID)).toEqual(['rev']);
    });

    it('moves nothing on or before the effective date', () => {
        expect(PlanAcceleration([e('d', '2026-07-01')], '2026-07-01', '2026-12-31').Move).toEqual([]);
    });
});

describe('DescribeAcceleration', () => {
    it('says nothing when nothing moves or stays', () => {
        expect(DescribeAcceleration(1, { Move: [], Stay: [] }, '2026-07-01')).toBeNull();
    });

    it('counts what moves and what stays', () => {
        expect(DescribeAcceleration(2, { Move: [e('a', '2026-08-31'), e('b', '2026-09-30')], Stay: [e('c', '2026-10-31')] }, '2026-07-01')).toBe(
            "Term 2's 2 recognition entries still to come move to 2026-07-01, so the revenue kept is recognised when coverage ends. " +
                '1 later recognition entry has already been batched or posted and stays on its date.',
        );
    });
});
