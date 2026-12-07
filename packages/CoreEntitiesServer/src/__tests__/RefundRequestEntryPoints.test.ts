/**
 * Server entry-point guards for refund request decisions and withdrawals (bc-aidp-next-golive#355):
 * - RecordRefundRequestDecision refuses requester and non-assignee before recording a Tasks decision.
 * - WithdrawRefundRequest refuses anyone other than the requester before cancelling or saving.
 * No database.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { RefundRequestDecisionRefusal } from '@mj-biz-apps/orders-entities';

const REQUEST_ID = '11111111-1111-1111-1111-111111111111';
const TASK_ID = '22222222-2222-2222-2222-222222222222';
const REQUESTER_ID = '33333333-3333-3333-3333-333333333333';
const APPROVER_ID = '44444444-4444-4444-4444-444444444444';
const OUTSIDER_ID = '55555555-5555-5555-5555-555555555555';

const h = vi.hoisted(() => ({
    assignees: [] as string[],
    recordDecision: vi.fn(async () => undefined),
    transitionStatus: vi.fn(async () => undefined),
    save: vi.fn(async () => true),
}));

vi.mock('@mj-biz-apps/tasks-entities', () => ({ LoadGeneratedEntities: () => undefined }));
vi.mock('@mj-biz-apps/tasks-core', () => ({
    IsApprovalOutcome: (c: string) => c === 'Approved' || c === 'ApprovedWithConditions',
    IsTaskDecisionOutcomeCode: (c: string) => c === 'Approved' || c === 'ApprovedWithConditions' || c === 'Rejected',
    TaskOrchestrationService: class {
        RecordDecision = h.recordDecision;
        TransitionStatus = h.transitionStatus;
    },
}));
vi.mock('../AccessOverride.js', () => ({ AssigneeUserIDs: vi.fn(async () => h.assignees) }));
vi.mock('../ConcessionApprovalTask.js', () => ({ ActiveRoleHolderIDs: async () => [], PERSON_ENTITY: 'People', RecordTaskActivity: async () => undefined }));
vi.mock('../OrdersSettings.js', () => ({ OrdersSettings: {} }));
vi.mock('../person-user-link.js', () => ({ ResolvePersonIDsForUsers: async () => new Map() }));
vi.mock('../ReversalAuthority.js', () => ({ ReversalGate: () => null }));
vi.mock('@memberjunction/generic-database-provider', () => ({ UserCache: { Instance: { GetSystemUser: () => null } } }));

const { RecordRefundRequestDecision, WithdrawRefundRequest } = await import('../RefundRequest.js');

function providerWithRequest(status: string, approvalTaskID: string | null = TASK_ID): IMetadataProvider {
    const request = {
        ID: REQUEST_ID,
        Status: status,
        RequestedByUserID: REQUESTER_ID,
        ApprovalTaskID: approvalTaskID,
        DecidedAt: null as Date | null,
        DecisionNotes: null as string | null,
        Load: async () => true,
        Save: h.save,
    };
    return {
        GetEntityObject: async () => request,
    } as unknown as IMetadataProvider;
}

describe('RecordRefundRequestDecision', () => {
    beforeEach(() => {
        h.assignees = [APPROVER_ID];
        h.recordDecision.mockClear();
        h.transitionStatus.mockClear();
        h.save.mockClear();
    });

    it('refuses the requester deciding their own request without recording a task decision', async () => {
        h.assignees = [REQUESTER_ID, APPROVER_ID];
        const out = await RecordRefundRequestDecision(
            { RefundRequestID: REQUEST_ID, Outcome: 'Approved' },
            providerWithRequest('Requested'),
            { ID: REQUESTER_ID } as UserInfo,
        );

        expect(out.Success).toBe(false);
        expect(out.Status).toBe('Requested');
        expect(out.Message).toBe(
            RefundRequestDecisionRefusal({
                DeciderUserID: REQUESTER_ID,
                RequesterUserID: REQUESTER_ID,
                AssigneeUserIDs: h.assignees,
            }),
        );
        expect(h.recordDecision).not.toHaveBeenCalled();
    });

    it('refuses a non-assignee deciding the request without recording a task decision', async () => {
        const out = await RecordRefundRequestDecision(
            { RefundRequestID: REQUEST_ID, Outcome: 'Rejected' },
            providerWithRequest('Requested'),
            { ID: OUTSIDER_ID } as UserInfo,
        );

        expect(out.Success).toBe(false);
        expect(out.Status).toBe('Requested');
        expect(out.Message).toMatch(/approval task is assigned to/);
        expect(h.recordDecision).not.toHaveBeenCalled();
    });
});

describe('WithdrawRefundRequest', () => {
    beforeEach(() => {
        h.transitionStatus.mockClear();
        h.save.mockClear();
    });

    it('refuses anyone other than the requester from withdrawing a Requested refund', async () => {
        const out = await WithdrawRefundRequest(
            { RefundRequestID: REQUEST_ID },
            providerWithRequest('Requested'),
            { ID: APPROVER_ID } as UserInfo,
        );

        expect(out).toEqual({
            Success: false,
            Status: 'Requested',
            Message: 'Only the person who requested a refund may withdraw it.',
        });
        expect(h.transitionStatus).not.toHaveBeenCalled();
        expect(h.save).not.toHaveBeenCalled();
    });

    it('refuses anyone other than the requester from withdrawing an Approved refund', async () => {
        const out = await WithdrawRefundRequest(
            { RefundRequestID: REQUEST_ID },
            providerWithRequest('Approved'),
            { ID: OUTSIDER_ID } as UserInfo,
        );

        expect(out).toEqual({
            Success: false,
            Status: 'Approved',
            Message: 'Only the person who requested a refund may withdraw it.',
        });
        expect(h.transitionStatus).not.toHaveBeenCalled();
        expect(h.save).not.toHaveBeenCalled();
    });
});
