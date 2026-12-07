/**
 * RefundRequestEntityServer guard checks (bc-aidp-next-golive#355):
 * - Direct save of Approved or Rejected delegates to RefundDecisionRefusalFor.
 * - Disallowed status transitions are refused in the entity server before hitting the DB trigger.
 * No database.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';

const REQUESTER = '11111111-1111-1111-1111-111111111111';
const APPROVER = '22222222-2222-2222-2222-222222222222';
const PAYMENT = '33333333-3333-3333-3333-333333333333';
const REFUND_PAYMENT = '44444444-4444-4444-4444-444444444444';
const TASK = '55555555-5555-5555-5555-555555555555';

const h = vi.hoisted(() => ({
    superSave: vi.fn(async () => true),
    decisionRefusal: vi.fn(async () => null as string | null),
    reversalGate: vi.fn(() => null as string | null),
    taskStatus: 'Completed' as string | null,
    refundReversesPaymentID: '33333333-3333-3333-3333-333333333333' as string | null,
}));

vi.mock('@memberjunction/global', () => ({
    RegisterClass: () => () => {},
    UUIDsEqual: (a?: string | null, b?: string | null) => !!a && !!b && a.toLowerCase() === b.toLowerCase(),
}));

vi.mock('@memberjunction/core', () => ({
    BaseEntity: class {},
    BaseEntityResult: class {
        Success = true;
        Type = '';
        Message = '';
        OriginalValues: unknown[] = [];
        NewValues: unknown[] = [];
        StartedAt?: Date;
        EndedAt?: Date;
    },
}));

vi.mock('@mj-biz-apps/orders-entities', () => ({
    REFUND_REQUEST_ENTITY: 'MJ_BizApps_Orders: Refund Requests',
    mjBizAppsOrdersRefundRequestEntity: class {
        IsSaved = true;
        Status = 'Requested';
        RequestedByUserID = REQUESTER;
        DecidedByUserID: string | null = null;
        DecidedAt: Date | null = null;
        ApprovalTaskID: string | null = TASK;
        PaymentHeaderID = PAYMENT;
        RefundPaymentHeaderID: string | null = null;
        ContextCurrentUser: { ID: string } | null = { ID: APPROVER };
        ProviderToUse: unknown = null;
        Fields: Array<{ Name: string; Value: unknown; OldValue: unknown }> = [];
        ResultHistory: Array<{ Message: string; Success: boolean }> = [];

        GetFieldByName(name: string) {
            return this.Fields.find((f) => f.Name === name);
        }

        RegisterResultHistoryEntry(entry: { Message: string; Success: boolean }) {
            this.ResultHistory.push(entry);
        }

        async Save() {
            return h.superSave();
        }
    },
}));

vi.mock('../RefundRequest.js', () => ({
    RefundDecisionRefusalFor: h.decisionRefusal,
}));

vi.mock('../ReversalAuthority.js', () => ({
    ReversalGate: h.reversalGate,
}));

const { RefundRequestEntityServer } = await import('../RefundRequestEntityServer.js');

interface RequestInit {
    fromStatus: string;
    toStatus: string;
    userID?: string;
    decidedByUserID?: string | null;
    approvalTaskID?: string | null;
    refundPaymentHeaderID?: string | null;
}

function makeEntity(init: RequestInit) {
    const entity = new RefundRequestEntityServer() as unknown as {
        IsSaved: boolean;
        Status: string;
        RequestedByUserID: string;
        DecidedByUserID: string | null;
        DecidedAt: Date | null;
        ApprovalTaskID: string | null;
        PaymentHeaderID: string;
        RefundPaymentHeaderID: string | null;
        ContextCurrentUser: { ID: string } | null;
        ProviderToUse: unknown;
        Fields: Array<{ Name: string; Value: unknown; OldValue: unknown }>;
        ResultHistory: Array<{ Message: string; Success: boolean }>;
        Save: () => Promise<boolean>;
    };
    entity.IsSaved = true;
    entity.Status = init.toStatus;
    entity.RequestedByUserID = REQUESTER;
    entity.DecidedByUserID = init.decidedByUserID ?? null;
    entity.ApprovalTaskID = init.approvalTaskID === undefined ? TASK : init.approvalTaskID;
    entity.PaymentHeaderID = PAYMENT;
    entity.RefundPaymentHeaderID = init.refundPaymentHeaderID ?? null;
    entity.ContextCurrentUser = { ID: init.userID ?? APPROVER };
    entity.Fields = [{ Name: 'Status', Value: init.toStatus, OldValue: init.fromStatus }];
    entity.ProviderToUse = {
        GetEntityObject: async (name: string) => {
            if (name === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Status: h.taskStatus,
                    Load: async () => h.taskStatus != null,
                };
            }
            if (name === 'MJ_BizApps_Orders: Payment Headers') {
                return {
                    ReversesPaymentHeaderID: h.refundReversesPaymentID,
                    Load: async () => h.refundReversesPaymentID != null,
                };
            }
            throw new Error(`Unexpected entity load: ${name}`);
        },
    };
    return entity;
}

describe('RefundRequestEntityServer', () => {
    beforeEach(() => {
        h.superSave.mockReset().mockResolvedValue(true);
        h.decisionRefusal.mockReset().mockResolvedValue(null);
        h.reversalGate.mockReset().mockReturnValue(null);
        h.taskStatus = 'Completed';
        h.refundReversesPaymentID = PAYMENT;
    });

    it('refuses a direct Approved save when RefundDecisionRefusalFor refuses the decider', async () => {
        h.decisionRefusal.mockResolvedValue('You cannot approve or reject your own refund request.');
        const entity = makeEntity({ fromStatus: 'Requested', toStatus: 'Approved', userID: REQUESTER, decidedByUserID: REQUESTER });

        const saved = await entity.Save();

        expect(saved).toBe(false);
        expect(h.decisionRefusal).toHaveBeenCalledTimes(1);
        expect(h.superSave).not.toHaveBeenCalled();
        expect(entity.ResultHistory[0]?.Message).toMatch(/own refund request/);
    });

    it('refuses a direct Rejected save when RefundDecisionRefusalFor refuses a non-assignee', async () => {
        h.taskStatus = 'Cancelled';
        h.decisionRefusal.mockResolvedValue('Only someone assigned to the approval task may approve or reject this refund request.');
        const entity = makeEntity({ fromStatus: 'Requested', toStatus: 'Rejected', userID: APPROVER, decidedByUserID: APPROVER });

        const saved = await entity.Save();

        expect(saved).toBe(false);
        expect(h.decisionRefusal).toHaveBeenCalledTimes(1);
        expect(h.superSave).not.toHaveBeenCalled();
        expect(entity.ResultHistory[0]?.Message).toMatch(/assigned to the approval task/);
    });

    it('allows Approved save when task is Completed and RefundDecisionRefusalFor returns null', async () => {
        const entity = makeEntity({ fromStatus: 'Requested', toStatus: 'Approved', userID: APPROVER, decidedByUserID: APPROVER });

        const saved = await entity.Save();

        expect(saved).toBe(true);
        expect(h.decisionRefusal).toHaveBeenCalledTimes(1);
        expect(h.superSave).toHaveBeenCalledTimes(1);
    });

    it('refuses Issued -> Withdrawn and Rejected -> Withdrawn before hitting the trigger', async () => {
        for (const fromStatus of ['Issued', 'Rejected']) {
            const entity = makeEntity({ fromStatus, toStatus: 'Withdrawn', userID: REQUESTER, approvalTaskID: null });
            const saved = await entity.Save();

            expect(saved).toBe(false);
            expect(h.superSave).not.toHaveBeenCalled();
            expect(entity.ResultHistory[0]?.Message).toMatch(/only be Withdrawn from Requested or Approved/);
        }
    });

    it('refuses Issued from any status other than Approved before hitting the trigger', async () => {
        for (const fromStatus of ['Requested', 'Rejected', 'Withdrawn']) {
            const entity = makeEntity({
                fromStatus,
                toStatus: 'Issued',
                userID: REQUESTER,
                refundPaymentHeaderID: REFUND_PAYMENT,
            });
            const saved = await entity.Save();

            expect(saved).toBe(false);
            expect(h.superSave).not.toHaveBeenCalled();
            expect(entity.ResultHistory[0]?.Message).toMatch(/only be Issued from Approved/);
        }
    });

    it('refuses Approved or Rejected from any status other than Requested before hitting the trigger', async () => {
        h.taskStatus = 'Cancelled';
        const entity = makeEntity({ fromStatus: 'Approved', toStatus: 'Rejected', userID: APPROVER, decidedByUserID: APPROVER });

        const saved = await entity.Save();

        expect(saved).toBe(false);
        expect(h.superSave).not.toHaveBeenCalled();
        expect(entity.ResultHistory[0]?.Message).toMatch(/only be Rejected from Requested/);
    });
});
