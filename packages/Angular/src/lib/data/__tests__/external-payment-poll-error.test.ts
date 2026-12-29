import { describe, expect, it } from 'vitest';
import { FormatExternalPaymentPollError } from '../external-payment-poll-error';
import { SubscriptionViewParams } from '../orders-queries';

describe('FormatExternalPaymentPollError (golive #512)', () => {
    it('turns GraphQL Error (Code: 504) into a calm timeout warning for the order form', () => {
        const notice = FormatExternalPaymentPollError('GraphQL Error (Code: 504)', 'order');
        expect(notice.Tone).toBe('warning');
        expect(notice.Text).toContain('taking longer than expected');
        expect(notice.Text).toContain('refresh this order');
        expect(notice.Text).not.toContain('504');
        expect(notice.Text).not.toContain('GraphQL');
    });

    it('handles thrown Error instances with Gateway Timeout for the queue page', () => {
        const notice = FormatExternalPaymentPollError(new Error('504 Gateway Timeout'), 'queue');
        expect(notice.Tone).toBe('warning');
        expect(notice.Text).toContain('refresh this page');
    });

    it('turns 502/503 and network errors into a friendly unreachable message', () => {
        expect(FormatExternalPaymentPollError('GraphQL Error (Code: 502)').Tone).toBe('error');
        expect(FormatExternalPaymentPollError(new Error('Failed to fetch')).Text).toContain('Could not reach the payment service');
    });

    it('replaces bare GraphQL Error (Code: ...) strings with a friendly fallback', () => {
        const notice = FormatExternalPaymentPollError('GraphQL Error (Code: 500)');
        expect(notice.Tone).toBe('error');
        expect(notice.Text).not.toContain('GraphQL');
        expect(notice.Text).toContain('could not be completed');
    });

    it('preserves meaningful domain messages from the server', () => {
        const notice = FormatExternalPaymentPollError('No active Bill.com rail is configured for this company.');
        expect(notice.Tone).toBe('error');
        expect(notice.Text).toBe('No active Bill.com rail is configured for this company.');
    });
});

describe('SubscriptionViewParams (golive #522)', () => {
    const LINE_1 = '11111111-1111-4111-8111-111111111111';
    const SUB_1 = '22222222-2222-4222-8222-222222222222';

    it('returns null when neither line IDs nor subscription IDs are provided', () => {
        expect(SubscriptionViewParams([], [])).toBeNull();
    });

    it('matches both subscriptions created by order lines and subscriptions renewed/extended by them', () => {
        const params = SubscriptionViewParams([LINE_1], [SUB_1]);
        expect(params).not.toBeNull();
        expect(params!.ExtraFilter).toContain(`OrderLineID IN ('${LINE_1}')`);
        expect(params!.ExtraFilter).toContain(`ID IN ('${SUB_1}')`);
        expect(params!.ExtraFilter).toContain(' OR ');
    });

    it('still works when only line IDs are provided (original signature)', () => {
        const params = SubscriptionViewParams([LINE_1]);
        expect(params?.ExtraFilter).toContain(`OrderLineID IN ('${LINE_1}')`);
    });
});
