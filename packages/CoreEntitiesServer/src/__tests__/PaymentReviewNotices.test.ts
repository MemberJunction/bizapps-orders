/**
 * Unit tests for PaymentReviewNotification Edge 10 Unified Inbox fields and SendPaymentReviewNotices.
 */
import { describe, expect, it, vi } from 'vitest';
import type { UserInfo } from '@memberjunction/core';
import type { ExternalPaymentOutcome } from '@mj-biz-apps/orders-entities';
import {
    ORDERS_APPLICATION_ID,
    PAYMENT_NEEDS_REVIEW_NOTIFICATION_TYPE,
    PAYMENT_REVIEW_LOCATION,
    PaymentReviewNotification,
    SendPaymentReviewNotices,
    type ExtendedSendNotificationParams,
    type PaymentReviewItem,
} from '../PaymentReviewNotices.js';
import { EXTERNAL_PAYMENT_ENTITY } from '../entity-names.js';

const USER_A = '11111111-1111-4111-8111-111111111111';
const USER_B = '22222222-2222-4222-8222-222222222222';
const PROVIDER_ID = '33333333-3333-4333-8333-333333333333';

function makeItem(over: Partial<ExternalPaymentOutcome> = {}, railName = 'Bill.com'): PaymentReviewItem {
    return {
        RailName: railName,
        Outcome: {
            PaymentProviderID: PROVIDER_ID,
            ExternalPaymentRef: 'PAY-EXT-42',
            Amount: 2450.5,
            ExternalStatus: 'PAID',
            Disposition: 'Unmatched',
            Reason: 'Invoice INV-999 was not issued by Orders.',
            ...over,
        },
    };
}

describe('PaymentReviewNotification', () => {
    it('emits forward-compatible Edge 10 Unified Inbox fields alongside existing payload', () => {
        const params = PaymentReviewNotification(makeItem(), USER_A);

        expect(params.userId).toBe(USER_A);
        expect(params.typeNameOrId).toBe(PAYMENT_NEEDS_REVIEW_NOTIFICATION_TYPE);
        expect(params.priority).toBe('High');
        expect(params.needsAction).toBe(true);
        expect(params.sourceApplicationId).toBe(ORDERS_APPLICATION_ID);
        expect(params.resourceEntityName).toBe(EXTERNAL_PAYMENT_ENTITY);
        expect(params.resourceEntityName).toBe('MJ_BizApps_Orders: External Payments');
        expect(params.title).toBe('Payment PAY-EXT-42 (2,450.50) needs review');
        expect(params.message).toContain('Bill.com payment PAY-EXT-42 for 2,450.50 is Unmatched');
        expect(params.message).toContain(PAYMENT_REVIEW_LOCATION);
        expect(params.resourceConfiguration).toEqual({
            type: 'ExternalPayment',
            paymentProviderId: PROVIDER_ID,
            externalPaymentRef: 'PAY-EXT-42',
        });
        expect(params.templateData).toMatchObject({
            PaymentRef: 'PAY-EXT-42',
            Amount: '2,450.50',
            RailName: 'Bill.com',
            Disposition: 'Unmatched',
            WhereToAct: PAYMENT_REVIEW_LOCATION,
        });
    });

    it.each(['Unmatched', 'Refused', 'Reapplied', 'ReversalNeeded'] as const)(
        'builds high-priority actionable notice for waiting disposition %s',
        (disposition) => {
            const params = PaymentReviewNotification(makeItem({ Disposition: disposition }), USER_A);
            expect(params.priority).toBe('High');
            expect(params.needsAction).toBe(true);
            expect(params.sourceApplicationId).toBe(ORDERS_APPLICATION_ID);
            expect(params.resourceEntityName).toBe('MJ_BizApps_Orders: External Payments');
            expect(params.templateData?.Disposition).toBe(disposition);
        },
    );
});

describe('SendPaymentReviewNotices', () => {
    const ctxUser = { ID: USER_A } as UserInfo;

    it('delivers each waiting payment notice with Edge 10 fields and counts successes/failures without throwing', async () => {
        const sent: ExtendedSendNotificationParams[] = [];
        const send = vi.fn(async (params: ExtendedSendNotificationParams) => {
            sent.push(params);
            if (params.userId === USER_B) {
                return { success: false, errors: ['type missing'] };
            }
            return { success: true };
        });

        const result = await SendPaymentReviewNotices([makeItem()], [USER_A, USER_B], ctxUser, send);

        expect(result).toEqual({ Sent: 1, Failed: 1 });
        expect(sent).toHaveLength(2);
        expect(sent[0].priority).toBe('High');
        expect(sent[0].needsAction).toBe(true);
        expect(sent[0].sourceApplicationId).toBe(ORDERS_APPLICATION_ID);
        expect(sent[0].resourceEntityName).toBe('MJ_BizApps_Orders: External Payments');
    });

    it('catches thrown engine errors and counts them as failed', async () => {
        const send = vi.fn(async () => {
            throw new Error('NotificationEngine unavailable');
        });

        const result = await SendPaymentReviewNotices([makeItem()], [USER_A], ctxUser, send);
        expect(result).toEqual({ Sent: 0, Failed: 1 });
    });
});
