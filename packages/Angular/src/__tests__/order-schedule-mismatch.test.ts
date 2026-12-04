import { describe, expect, it } from 'vitest';

import { ScheduleMismatchMessage } from '../lib/custom/OrderHeader/order-payment-schedule';

describe('ScheduleMismatchMessage', () => {
    it('says nothing when the installments add up to the order, or there are none', () => {
        expect(ScheduleMismatchMessage(1000, [{ Amount: 600 }, { Amount: 400 }])).toBeNull();
        expect(ScheduleMismatchMessage(1000, [])).toBeNull();
        expect(ScheduleMismatchMessage(1000, null)).toBeNull();
        expect(ScheduleMismatchMessage(0.3, [{ Amount: 0.1 }, { Amount: 0.2 }])).toBeNull();
    });

    it('names both totals and the difference when the schedule is over', () => {
        expect(ScheduleMismatchMessage(1000, [{ Amount: 700 }, { Amount: 400 }])).toBe(
            'The payment schedule totals $1,100.00, $100.00 more than the order total of $1,000.00.',
        );
    });

    it('says less when the schedule is short, and leaves canceled installments out', () => {
        expect(ScheduleMismatchMessage(1000, [{ Amount: 600 }, { Amount: 400, Status: 'Canceled' }])).toBe(
            'The payment schedule totals $600.00, $400.00 less than the order total of $1,000.00.',
        );
    });
});
