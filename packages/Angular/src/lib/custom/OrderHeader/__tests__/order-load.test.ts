import { describe, expect, it } from 'vitest';
import { OrderLoadFailureMessage } from '../order-load';

describe('OrderLoadFailureMessage', () => {
    it('gives the reader’s reason after the sentence', () => {
        expect(OrderLoadFailureMessage(new Error('Invalid ExtraFilter: subquery must use an entity base view'))).toBe(
            'This order did not load completely, so it cannot be confirmed yet. Invalid ExtraFilter: subquery must use an entity base view.',
        );
    });
    it('does not double the full stop', () => {
        expect(OrderLoadFailureMessage(new Error('The lines were not returned.'))).toBe(
            'This order did not load completely, so it cannot be confirmed yet. The lines were not returned.',
        );
    });
    it('accepts a string and anything else', () => {
        expect(OrderLoadFailureMessage(' timeout ')).toBe('This order did not load completely, so it cannot be confirmed yet. timeout.');
        expect(OrderLoadFailureMessage(undefined)).toBe('This order did not load completely, so it cannot be confirmed yet.');
        expect(OrderLoadFailureMessage(new Error('  '))).toBe('This order did not load completely, so it cannot be confirmed yet.');
    });
});
