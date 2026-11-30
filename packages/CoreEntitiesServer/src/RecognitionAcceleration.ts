/**
 * RecognitionAcceleration — revenue kept on a cancelled term is recognised when coverage ends
 * (golive #380, g380.3).
 *
 * A cancellation that reverses nothing — a no-refund type whose money was invoiced — used to leave
 * the term's recognition entries on their original months, so revenue kept recognising for months
 * after coverage ended, with nothing left to deliver. Finance's rule: the kept revenue is recognised
 * on the termination date. The entries still to come are MOVED to that date, not rebooked: they have
 * not left the subledger, so re-dating them in place (`Accounting.RedatePendingJournalEntries`) keeps
 * their accounts, amounts and dimension tags exactly, and adds no entries.
 *
 * WHICH ENTRIES. The term's recognition entries dated after the effective date and on or before the
 * term's end, that are still Pending in no batch and not part of a reversal pair. One already batched
 * or posted has left the subledger and stays where it is; the result names how many.
 *
 * CONNECTS TO:
 *   CALLER:  CancelSubscriptionOperation — in the cancel's transaction, after the terms are stamped
 *   READS:   LoadOriginRecognition (./RecognitionVoids.ts)
 *   WRITES:  Accounting.RedatePendingJournalEntries (./AccountingBridge.ts)
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { IsVoidable, LoadOriginRecognition, type OriginRecognitionEntry } from './RecognitionVoids.js';

/** What accelerating one term's recognition will do. */
export interface AccelerationPlan {
    /** Entries to move to the effective date. */
    Move: OriginRecognitionEntry[];
    /** Entries after the effective date that have left the subledger and stay on their dates. */
    Stay: OriginRecognitionEntry[];
}

/**
 * Split a term's recognition entries into those to move and those that must stay — pure. Dates are
 * `YYYY-MM-DD`; entries on or before `effective`, or after `termEnd`, are not this term's future.
 */
export function PlanAcceleration(entries: readonly OriginRecognitionEntry[], effective: string, termEnd: string): AccelerationPlan {
    const future = entries.filter((e) => e.EffectiveDate > effective && e.EffectiveDate <= termEnd);
    return { Move: future.filter(IsVoidable), Stay: future.filter((e) => !IsVoidable(e)) };
}

/** The recognition entries booked for the term the line `orderLineID` sold. */
export async function LoadTermRecognition(orderLineID: string, provider: IMetadataProvider, user: UserInfo): Promise<OriginRecognitionEntry[]> {
    const byLine = await LoadOriginRecognition([{ ID: orderLineID, ReversesOrderLineID: orderLineID }], provider, user);
    return byLine.get(orderLineID.toLowerCase()) ?? [];
}

/** The sentence a preview and the result add, or null when nothing moves or stays. */
export function DescribeAcceleration(termNumber: number, plan: AccelerationPlan, effective: string): string | null {
    const parts: string[] = [];
    if (plan.Move.length) {
        parts.push(
            `Term ${termNumber}'s ${plan.Move.length} recognition ${plan.Move.length === 1 ? 'entry' : 'entries'} still to come ` +
                `${plan.Move.length === 1 ? 'moves' : 'move'} to ${effective}, so the revenue kept is recognised when coverage ends.`,
        );
    }
    if (plan.Stay.length) {
        parts.push(
            `${plan.Stay.length} later recognition ${plan.Stay.length === 1 ? 'entry has' : 'entries have'} already been batched or posted ` +
                `and ${plan.Stay.length === 1 ? 'stays' : 'stay'} on ${plan.Stay.length === 1 ? 'its date' : 'their dates'}.`,
        );
    }
    return parts.length ? parts.join(' ') : null;
}
