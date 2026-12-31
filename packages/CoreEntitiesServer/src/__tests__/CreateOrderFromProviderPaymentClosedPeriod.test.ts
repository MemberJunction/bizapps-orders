import { describe, expect, it } from 'vitest';
import { ResolveUnmatchedChargeBookingDay } from '../CreateOrderFromProviderPaymentOperation.js';

describe('ResolveUnmatchedChargeBookingDay (#881)', () => {
    it('keeps the charge day when no fiscal period is closed', () => {
        expect(ResolveUnmatchedChargeBookingDay('2026-09-14', null)).toEqual({
            BookingDay: '2026-09-14',
            ShiftedFromChargeDay: null,
        });
    });

    it('keeps the charge day when it is after BooksClosedThroughDate', () => {
        expect(ResolveUnmatchedChargeBookingDay('2026-10-01', '2026-09-30')).toEqual({
            BookingDay: '2026-10-01',
            ShiftedFromChargeDay: null,
        });
    });

    it('moves a charge day on or before BooksClosedThroughDate to the first open day and preserves the charge day', () => {
        expect(ResolveUnmatchedChargeBookingDay('2026-09-30', '2026-09-30')).toEqual({
            BookingDay: '2026-10-01',
            ShiftedFromChargeDay: '2026-09-30',
        });
        expect(ResolveUnmatchedChargeBookingDay('2026-08-15', '2026-09-30')).toEqual({
            BookingDay: '2026-10-01',
            ShiftedFromChargeDay: '2026-08-15',
        });
    });
});
