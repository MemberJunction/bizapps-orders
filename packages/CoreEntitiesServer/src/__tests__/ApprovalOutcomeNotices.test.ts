/**
 * Unit tests for Wave 4 requester-only `Orders: Approval Outcome` notifications across:
 *   1. Pure builders & SendApprovalOutcomeNotice (Concession, Refund, Access Override)
 *   2. ConcessionApprovalListener (Tasks decision) & OrderConcessionEntityServer (direct decision)
 *   3. RefundRequest.ApplyRefundRequestDecision
 *   4. AccessOverride.ApplyAccessOverrideDecision
 *   5. Notification types metadata parity (.orders-notification-types.json)
 *
 * Verifies:
 *   - Original requester (`RequestedByUserID`) is notified on Approved and Rejected
 *   - Approvers / deciders are NEVER notified (zero approver duplication)
 *   - Self-decisions and null/blank requesters are skipped
 *   - Withdrawn / refused / interim / already-decided outcomes do NOT notify
 */
import fs from 'node:fs';
import path from 'node:path';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { BaseEntity, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import type { ExtendedSendNotificationParams } from '../PaymentReviewNotices.js';

const REQUESTER_ID = '11111111-1111-4111-8111-111111111111';
const APPROVER_ID = '22222222-2222-4222-8222-222222222222';
const CONCESSION_ID = '33333333-3333-4333-8333-333333333333';
const ORDER_ID = '44444444-4444-4444-8444-444444444444';
const REFUND_ID = '55555555-5555-4555-8555-555555555555';
const PAYMENT_ID = '66666666-6666-4666-8666-666666666666';
const OVERRIDE_ID = '77777777-7777-4777-8777-777777777777';
const TASK_ID = '88888888-8888-4888-8888-888888888888';
const OUTCOME_APPROVED_ID = '99999999-9999-4999-8999-999999999991';
const OUTCOME_REJECTED_ID = '99999999-9999-4999-8999-999999999992';

const h = vi.hoisted(() => ({
    sends: [] as ExtendedSendNotificationParams[],
    sendBehaviour: 'ok' as 'ok' | 'refused' | 'throws',
    linkedConcessionIDs: [] as string[],
    runViewHandler: null as null | ((params: { EntityName: string; ExtraFilter?: string }) => Promise<{ Success: boolean; Results?: unknown[]; ErrorMessage?: string }>),
    reconcileGrants: vi.fn(async () => []),
    assignees: [] as string[],
    businessDay: '2026-10-15',
}));

vi.mock('@memberjunction/notifications', () => ({
    NotificationEngine: {
        Instance: {
            Config: async () => undefined,
            SendNotification: async (params: ExtendedSendNotificationParams) => {
                if (h.sendBehaviour === 'throws') throw new Error('engine down');
                h.sends.push(params);
                if (h.sendBehaviour === 'refused') return { success: false, errors: ['type not seeded'] };
                return { success: true, deliveryChannels: { inApp: true, email: false, sms: false } };
            },
        },
    },
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class {
            async RunView(params: { EntityName: string; ExtraFilter?: string }) {
                if (h.runViewHandler) return h.runViewHandler(params);
                return { Success: true, Results: [] };
            }
        },
    };
});

vi.mock('@mj-biz-apps/tasks-entities', () => ({ LoadGeneratedEntities: () => undefined }));

vi.mock('../ConcessionApprovalTask.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../ConcessionApprovalTask.js')>();
    return {
        ...actual,
        LinkedConcessionIDs: vi.fn(async () => h.linkedConcessionIDs),
        ReleaseOrderFromTasks: vi.fn(async () => undefined),
        RaiseConcessionApprovalAgain: vi.fn(async () => 'task-reraised'),
        CloseConcessionTasks: vi.fn(async () => undefined),
        RecordTaskActivity: vi.fn(async () => undefined),
        requireSubclass: vi.fn(),
    };
});

vi.mock('../ConcessionAcknowledgment.js', () => ({
    RaiseConcessionAcknowledgment: vi.fn(async () => undefined),
}));

vi.mock('../PaymentGatedAccess.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../PaymentGatedAccess.js')>();
    return {
        ...actual,
        BusinessDay: vi.fn(async () => h.businessDay),
        ReconcilePaymentGatedGrants: h.reconcileGrants,
    };
});

vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/orders-entities')>();
    return {
        ...actual,
        LoadAccessOverrideAssignees: vi.fn(async (taskIDs: string[]) => {
            const map = new Map<string, Array<{ UserID: string | null }>>();
            for (const id of taskIDs) {
                map.set(id.toLowerCase(), h.assignees.map((u) => ({ UserID: u })));
            }
            return map;
        }),
    };
});

const {
    APPROVAL_OUTCOME_NOTIFICATION_TYPE,
    BuildApprovalOutcomeNotification,
    SendApprovalOutcomeNotice,
} = await import('../ApprovalOutcomeNotices.js');
const { ORDERS_APPLICATION_ID, PAYMENT_NEEDS_REVIEW_NOTIFICATION_TYPE } = await import('../PaymentReviewNotices.js');
const { ApplyTaskDecisionToConcessions } = await import('../ConcessionApprovalListener.js');
const { OrderConcessionEntityServer } = await import('../OrderConcessionEntityServer.js');
const { ApplyRefundRequestDecision } = await import('../RefundRequest.js');
const { ApplyAccessOverrideDecision } = await import('../AccessOverride.js');
const { ORDER_CONCESSION_ENTITY } = await import('../entity-names.js');

const approverUser = { ID: APPROVER_ID, Name: 'Dana Approver', Email: 'dana@example.com' } as UserInfo;
const requesterUser = { ID: REQUESTER_ID, Name: 'Sam Requester', Email: 'sam@example.com' } as UserInfo;

beforeEach(() => {
    h.sends = [];
    h.sendBehaviour = 'ok';
    h.linkedConcessionIDs = [CONCESSION_ID];
    h.runViewHandler = null;
    h.assignees = [APPROVER_ID];
    h.businessDay = '2026-10-15';
    h.reconcileGrants.mockClear();
});

afterEach(() => {
    vi.restoreAllMocks();
});

describe('BuildApprovalOutcomeNotification & SendApprovalOutcomeNotice', () => {
    it('builds requester-only payload with Edge 10 fields for OrderConcession Approved', () => {
        const params = BuildApprovalOutcomeNotification({
            Kind: 'OrderConcession',
            RecordID: CONCESSION_ID,
            Decision: 'Approved',
            RequestedByUserID: REQUESTER_ID,
            DecidedByUserID: APPROVER_ID,
            DecidedByName: 'Dana Approver',
            DecisionNotes: 'Within Q4 margin floor',
            OrderHeaderID: ORDER_ID,
            OrderNumber: 'ORD-1042',
            Amount: 1500,
            DeliveryForm: 'Price',
            TaskID: TASK_ID,
        });

        expect(params).not.toBeNull();
        expect(params!.userId).toBe(REQUESTER_ID);
        expect(params!.userId).not.toBe(APPROVER_ID);
        expect(params!.typeNameOrId).toBe(APPROVAL_OUTCOME_NOTIFICATION_TYPE);
        expect(params!.priority).toBe('Normal');
        expect(params!.needsAction).toBe(false);
        expect(params!.sourceApplicationId).toBe(ORDERS_APPLICATION_ID);
        expect(params!.resourceEntityName).toBe('MJ_BizApps_Orders: Order Concessions');
        expect(params!.resourceRecordId).toBe(CONCESSION_ID);
        expect(params!.title).toContain('Order concession');
        expect(params!.title).toContain('ORD-1042');
        expect(params!.title).toContain('approved');
        expect(params!.message).toContain('Dana Approver');
        expect(params!.message).toContain('Within Q4 margin floor');
        expect(params!.resourceConfiguration).toMatchObject({
            entity: 'MJ_BizApps_Orders: Order Concessions',
            recordId: CONCESSION_ID,
            approvalKind: 'OrderConcession',
            decision: 'Approved',
            orderHeaderId: ORDER_ID,
            taskId: TASK_ID,
        });
    });

    it('builds requester-only payload for RefundRequest Approved and Rejected', () => {
        const approved = BuildApprovalOutcomeNotification({
            Kind: 'RefundRequest',
            RecordID: REFUND_ID,
            Decision: 'Approved',
            RequestedByUserID: REQUESTER_ID,
            DecidedByUserID: APPROVER_ID,
            PaymentHeaderID: PAYMENT_ID,
            PaymentNumber: 'PAY-2001',
            Amount: 325.75,
        });
        expect(approved!.resourceEntityName).toBe('MJ_BizApps_Orders: Refund Requests');
        expect(approved!.title).toContain('325.75');
        expect(approved!.message).toContain('You can now issue the approved refund.');

        const rejected = BuildApprovalOutcomeNotification({
            Kind: 'RefundRequest',
            RecordID: REFUND_ID,
            Decision: 'Rejected',
            RequestedByUserID: REQUESTER_ID,
            DecidedByUserID: APPROVER_ID,
            DecisionNotes: 'Outside refund window',
            Amount: 325.75,
        });
        expect(rejected!.title).toContain('rejected');
        expect(rejected!.message).not.toContain('issue the approved refund');
        expect(rejected!.message).toContain('Outside refund window');
    });

    it('builds requester-only payload for EntitlementAccessOverride', () => {
        const params = BuildApprovalOutcomeNotification({
            Kind: 'EntitlementAccessOverride',
            RecordID: OVERRIDE_ID,
            Decision: 'Approved',
            RequestedByUserID: REQUESTER_ID,
            DecidedByUserID: APPROVER_ID,
            OrderHeaderID: ORDER_ID,
            OrderNumber: 'ORD-5500',
            OverrideType: 'WaivePaymentHold',
            EffectiveThrough: '2026-11-30',
        });
        expect(params!.resourceEntityName).toBe('MJ_BizApps_Orders: Entitlement Access Overrides');
        expect(params!.title).toContain('Waive payment hold');
        expect(params!.title).toContain('ORD-5500');
        expect(params!.message).toContain('Effective through 2026-11-30.');
    });

    it('skips when RequestedByUserID is null, undefined, or whitespace', async () => {
        for (const missing of [null, undefined, '', '   ']) {
            expect(
                BuildApprovalOutcomeNotification({
                    Kind: 'OrderConcession',
                    RecordID: CONCESSION_ID,
                    Decision: 'Approved',
                    RequestedByUserID: missing,
                    DecidedByUserID: APPROVER_ID,
                }),
            ).toBeNull();
        }
        const res = await SendApprovalOutcomeNotice(
            {
                Kind: 'OrderConcession',
                RecordID: CONCESSION_ID,
                Decision: 'Approved',
                RequestedByUserID: null,
                DecidedByUserID: APPROVER_ID,
            },
            approverUser,
        );
        expect(res).toEqual({ Sent: false, Skipped: true });
        expect(h.sends).toHaveLength(0);
    });

    it('skips self-decision (case-insensitive UUID comparison)', async () => {
        const res = await SendApprovalOutcomeNotice(
            {
                Kind: 'OrderConcession',
                RecordID: CONCESSION_ID,
                Decision: 'Approved',
                RequestedByUserID: REQUESTER_ID.toLowerCase(),
                DecidedByUserID: REQUESTER_ID.toUpperCase(),
            },
            requesterUser,
        );
        expect(res).toEqual({ Sent: false, Skipped: true });
        expect(h.sends).toHaveLength(0);
    });

    it('never throws when NotificationEngine throws or refuses', async () => {
        h.sendBehaviour = 'throws';
        const threw = await SendApprovalOutcomeNotice(
            {
                Kind: 'RefundRequest',
                RecordID: REFUND_ID,
                Decision: 'Approved',
                RequestedByUserID: REQUESTER_ID,
                DecidedByUserID: APPROVER_ID,
            },
            approverUser,
        );
        expect(threw).toEqual({ Sent: false, Skipped: false, Reason: 'engine down' });

        h.sendBehaviour = 'refused';
        const refused = await SendApprovalOutcomeNotice(
            {
                Kind: 'RefundRequest',
                RecordID: REFUND_ID,
                Decision: 'Approved',
                RequestedByUserID: REQUESTER_ID,
                DecidedByUserID: APPROVER_ID,
            },
            approverUser,
        );
        expect(refused).toEqual({ Sent: false, Skipped: false, Reason: 'type not seeded' });
    });
});

describe('ConcessionApprovalListener requester-only notification wiring', () => {
    function makeFakeConcession(opts: { requesterId?: string | null; saves: boolean }) {
        const row = Object.create(OrderConcessionEntityServer.prototype) as Record<string, unknown>;
        Object.defineProperty(row, 'ID', { value: CONCESSION_ID });
        Object.defineProperty(row, 'OrderHeaderID', { value: ORDER_ID });
        Object.defineProperty(row, 'OrderHeader', { value: 'ORD-9001' });
        Object.defineProperty(row, 'RequestedByUserID', { value: opts.requesterId === undefined ? REQUESTER_ID : opts.requesterId });
        Object.defineProperty(row, 'SalesRuleID', { value: 'rule-1' });
        Object.defineProperty(row, 'DeliveryForm', { value: 'Price' });
        Object.defineProperty(row, 'ComputedValue', { value: 750 });
        Object.defineProperty(row, 'Status', { value: 'Pending', writable: true });
        Object.defineProperty(row, 'DecisionNotes', { value: null, writable: true });
        Object.defineProperty(row, 'LatestResult', { value: { CompleteMessage: 'refused' } });
        row.DecidedThroughTask = false;
        row.Load = vi.fn().mockResolvedValue(true);
        row.Save = vi.fn().mockResolvedValue(opts.saves);
        row.ApprovingRoleID = vi.fn().mockResolvedValue('role-1');
        return row;
    }

    function makeDecision(row: Record<string, unknown>, outcome: { Code: string; IsTerminal: boolean }, decider: UserInfo = approverUser) {
        const provider = {
            GetEntityObject: vi.fn(async (name: string) =>
                name === ORDER_CONCESSION_ENTITY ? row : { Load: vi.fn().mockResolvedValue(true), ...outcome },
            ),
        };
        return {
            ContextCurrentUser: decider,
            ProviderToUse: provider,
            TaskID: TASK_ID,
            OutcomeID: OUTCOME_APPROVED_ID,
            DecisionNotes: 'Looks good',
        } as unknown as Parameters<typeof ApplyTaskDecisionToConcessions>[0];
    }

    it.each(['Approved', 'Rejected'] as const)(
        'notifies ONLY the requester when a concession task is %s (zero approver notifications)',
        async (code) => {
            const row = makeFakeConcession({ saves: true });
            const results = await ApplyTaskDecisionToConcessions(makeDecision(row, { Code: code, IsTerminal: true }));

            expect(results).toEqual([{ ConcessionID: CONCESSION_ID, Applied: true }]);
            expect(h.sends).toHaveLength(1);
            expect(h.sends[0].userId).toBe(REQUESTER_ID);
            expect(h.sends[0].userId).not.toBe(APPROVER_ID);
            expect(h.sends[0].typeNameOrId).toBe(APPROVAL_OUTCOME_NOTIFICATION_TYPE);
            expect(h.sends[0].resourceEntityName).toBe('MJ_BizApps_Orders: Order Concessions');
            expect(h.sends[0].needsAction).toBe(false);
            expect(h.sends[0].priority).toBe('Normal');
            expect(h.sends[0].sourceApplicationId).toBe(ORDERS_APPLICATION_ID);
        },
    );

    it('skips notification on self-decision or when the concession refuses the decision', async () => {
        const selfRow = makeFakeConcession({ requesterId: APPROVER_ID, saves: true });
        await ApplyTaskDecisionToConcessions(makeDecision(selfRow, { Code: 'Approved', IsTerminal: true }, approverUser));
        expect(h.sends).toHaveLength(0);

        const refusedRow = makeFakeConcession({ saves: false });
        await ApplyTaskDecisionToConcessions(makeDecision(refusedRow, { Code: 'Approved', IsTerminal: true }, approverUser));
        expect(h.sends).toHaveLength(0);
    });
});

describe('OrderConcessionEntityServer direct decision vs task-driven dedup', () => {
    function makeSavableConcession(opts: { decidedThroughTask: boolean; requesterId: string; status: 'Approved' | 'Rejected' }) {
        const scope = { Commit: vi.fn(), Rollback: vi.fn() };
        const instance = Object.create(OrderConcessionEntityServer.prototype) as Record<string, unknown> & {
            Save(): Promise<boolean>;
            DecidedThroughTask: boolean;
        };
        Object.defineProperty(instance, 'ID', { value: CONCESSION_ID });
        Object.defineProperty(instance, 'OrderHeaderID', { value: ORDER_ID });
        Object.defineProperty(instance, 'OrderHeader', { value: 'ORD-777' });
        Object.defineProperty(instance, 'RequestedByUserID', { value: opts.requesterId });
        Object.defineProperty(instance, 'DecidedByUserID', { value: APPROVER_ID });
        Object.defineProperty(instance, 'DeliveryForm', { value: 'Price' });
        Object.defineProperty(instance, 'ComputedValue', { value: 500 });
        Object.defineProperty(instance, 'DecisionNotes', { value: 'Approved directly' });
        Object.defineProperty(instance, 'Status', { value: opts.status, writable: true });
        Object.defineProperty(instance, 'IsSaved', { value: true });
        Object.defineProperty(instance, 'Fields', { value: [] });
        Object.defineProperty(instance, 'ContextCurrentUser', { value: approverUser });
        Object.defineProperty(instance, 'ProviderToUse', { value: { BeginEntityTransaction: vi.fn().mockResolvedValue(scope) } });
        instance.GetFieldByName = (name: string) => (name === 'Status' ? { Dirty: true, OldValue: 'Pending' } : undefined);
        instance.applyDecision = async () => null;
        instance.DecidedThroughTask = opts.decidedThroughTask;
        instance.RegisterResultHistoryEntry = vi.fn();
        return instance;
    }

    it('notifies the requester once on direct in-app decision, and does NOT duplicate when DecidedThroughTask is true', async () => {
        vi.spyOn(BaseEntity.prototype, 'Save').mockResolvedValue(true);

        const direct = makeSavableConcession({ decidedThroughTask: false, requesterId: REQUESTER_ID, status: 'Approved' });
        expect(await direct.Save()).toBe(true);
        expect(h.sends).toHaveLength(1);
        expect(h.sends[0].userId).toBe(REQUESTER_ID);

        h.sends = [];
        const viaTask = makeSavableConcession({ decidedThroughTask: true, requesterId: REQUESTER_ID, status: 'Approved' });
        expect(await viaTask.Save()).toBe(true);
        expect(h.sends).toHaveLength(0);
    });
});

describe('RefundRequest.ApplyRefundRequestDecision requester-only notification wiring', () => {
    function setupRefundDecision(opts: {
        taskStatus: string;
        outcomeCode: 'Approved' | 'Rejected' | null;
        requesterId?: string;
    }) {
        const request = {
            ID: REFUND_ID,
            PaymentHeaderID: PAYMENT_ID,
            PaymentHeader: 'PAY-888',
            Amount: 420.5,
            Status: 'Requested',
            RequestedByUserID: opts.requesterId ?? REQUESTER_ID,
            ApprovalTaskID: TASK_ID,
            DecidedByUserID: null as string | null,
            DecidedAt: null as Date | null,
            DecisionNotes: null as string | null,
            Save: vi.fn(async () => true),
        };
        const task = {
            ID: TASK_ID,
            Status: opts.taskStatus,
            Load: vi.fn(async () => true),
        };
        const provider = {
            GetEntityObject: vi.fn(async () => task),
        } as unknown as IMetadataProvider;

        h.runViewHandler = async ({ EntityName }) => {
            if (EntityName === 'MJ_BizApps_Orders: Refund Requests') return { Success: true, Results: [request] };
            if (EntityName === 'MJ_BizApps_Tasks: Task Decision Outcomes') {
                return {
                    Success: true,
                    Results: [
                        { ID: OUTCOME_APPROVED_ID, Code: 'Approved' },
                        { ID: OUTCOME_REJECTED_ID, Code: 'Rejected' },
                    ],
                };
            }
            if (EntityName === 'MJ_BizApps_Tasks: Task Decisions') {
                if (!opts.outcomeCode) return { Success: true, Results: [] };
                return {
                    Success: true,
                    Results: [
                        {
                            OutcomeID: opts.outcomeCode === 'Approved' ? OUTCOME_APPROVED_ID : OUTCOME_REJECTED_ID,
                            DecisionNotes: 'Finance reviewed',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        };
        return { request, provider };
    }

    it.each([
        ['Completed', 'Approved', 'Approved'],
        ['Cancelled', 'Rejected', 'Rejected'],
    ] as const)(
        'notifies ONLY the requester when refund task is %s with %s outcome',
        async (taskStatus, outcomeCode, expectedStatus) => {
            const { provider } = setupRefundDecision({ taskStatus, outcomeCode });
            const out = await ApplyRefundRequestDecision(TASK_ID, provider, approverUser);

            expect(out.Success).toBe(true);
            expect(out.Status).toBe(expectedStatus);
            expect(h.sends).toHaveLength(1);
            expect(h.sends[0].userId).toBe(REQUESTER_ID);
            expect(h.sends[0].userId).not.toBe(APPROVER_ID);
            expect(h.sends[0].typeNameOrId).toBe(APPROVAL_OUTCOME_NOTIFICATION_TYPE);
            expect(h.sends[0].resourceEntityName).toBe('MJ_BizApps_Orders: Refund Requests');
            expect(h.sends[0].resourceRecordId).toBe(REFUND_ID);
        },
    );

    it('does NOT notify when the refund task closes without a decision (Withdrawn) or is refused', async () => {
        const withdrawn = setupRefundDecision({ taskStatus: 'Cancelled', outcomeCode: null });
        const withdrawnOut = await ApplyRefundRequestDecision(TASK_ID, withdrawn.provider, approverUser);
        expect(withdrawnOut.Status).toBe('Withdrawn');
        expect(h.sends).toHaveLength(0);

        // Non-assignee decider causes refusal -> Withdrawn -> no approval outcome notification
        h.assignees = ['aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'];
        const refused = setupRefundDecision({ taskStatus: 'Completed', outcomeCode: 'Approved' });
        const refusedOut = await ApplyRefundRequestDecision(TASK_ID, refused.provider, approverUser);
        expect(refusedOut.Success).toBe(false);
        expect(refusedOut.Status).toBe('Withdrawn');
        expect(h.sends).toHaveLength(0);
    });
});

describe('AccessOverride.ApplyAccessOverrideDecision requester-only notification wiring', () => {
    function setupOverrideDecision(opts: {
        taskStatus: string;
        outcomeCode: 'Approved' | 'Rejected' | null;
        requesterId?: string;
    }) {
        const override = {
            ID: OVERRIDE_ID,
            OrderHeaderID: ORDER_ID,
            OrderHeader: 'ORD-5150',
            OverrideType: 'WaivePaymentHold',
            EffectiveThrough: new Date('2026-10-31T00:00:00Z'),
            Status: 'Requested',
            RequestedByUserID: opts.requesterId ?? REQUESTER_ID,
            ApprovalTaskID: TASK_ID,
            DecidedByUserID: null as string | null,
            DecidedAt: null as Date | null,
            DecisionNotes: null as string | null,
            Save: vi.fn(async () => true),
        };
        const task = {
            ID: TASK_ID,
            Status: opts.taskStatus,
            Load: vi.fn(async () => true),
        };
        const provider = {
            BeginTransaction: vi.fn(async () => undefined),
            CommitTransaction: vi.fn(async () => undefined),
            RollbackTransaction: vi.fn(async () => undefined),
            GetEntityObject: vi.fn(async () => task),
            EntityByName: vi.fn(() => undefined),
        } as unknown as IMetadataProvider;

        h.runViewHandler = async ({ EntityName }) => {
            if (EntityName === 'MJ_BizApps_Orders: Entitlement Access Overrides') return { Success: true, Results: [override] };
            if (EntityName === 'MJ_BizApps_Tasks: Task Decision Outcomes') {
                return {
                    Success: true,
                    Results: [
                        { ID: OUTCOME_APPROVED_ID, Code: 'Approved' },
                        { ID: OUTCOME_REJECTED_ID, Code: 'Rejected' },
                    ],
                };
            }
            if (EntityName === 'MJ_BizApps_Tasks: Task Decisions') {
                if (!opts.outcomeCode) return { Success: true, Results: [] };
                return {
                    Success: true,
                    Results: [
                        {
                            OutcomeID: opts.outcomeCode === 'Approved' ? OUTCOME_APPROVED_ID : OUTCOME_REJECTED_ID,
                            DecisionNotes: 'CFO sign-off',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        };
        return { override, provider };
    }

    it.each([
        ['Completed', 'Approved', 'Approved'],
        ['Cancelled', 'Rejected', 'Rejected'],
    ] as const)(
        'notifies ONLY the requester when access override task is %s with %s outcome',
        async (taskStatus, outcomeCode, expectedStatus) => {
            const { provider } = setupOverrideDecision({ taskStatus, outcomeCode });
            const out = await ApplyAccessOverrideDecision(TASK_ID, provider, approverUser);

            expect(out.Success).toBe(true);
            expect(out.Status).toBe(expectedStatus);
            expect(h.sends).toHaveLength(1);
            expect(h.sends[0].userId).toBe(REQUESTER_ID);
            expect(h.sends[0].userId).not.toBe(APPROVER_ID);
            expect(h.sends[0].typeNameOrId).toBe(APPROVAL_OUTCOME_NOTIFICATION_TYPE);
            expect(h.sends[0].resourceEntityName).toBe('MJ_BizApps_Orders: Entitlement Access Overrides');
            expect(h.sends[0].resourceRecordId).toBe(OVERRIDE_ID);
        },
    );

    it('does NOT notify when access override closes Withdrawn or decision is refused', async () => {
        const withdrawn = setupOverrideDecision({ taskStatus: 'Cancelled', outcomeCode: null });
        const withdrawnOut = await ApplyAccessOverrideDecision(TASK_ID, withdrawn.provider, approverUser);
        expect(withdrawnOut.Status).toBe('Withdrawn');
        expect(h.sends).toHaveLength(0);

        // Past EffectiveThrough -> refused -> Withdrawn -> no approval outcome notification
        h.businessDay = '2026-11-05';
        const refused = setupOverrideDecision({ taskStatus: 'Completed', outcomeCode: 'Approved' });
        const refusedOut = await ApplyAccessOverrideDecision(TASK_ID, refused.provider, approverUser);
        expect(refusedOut.Success).toBe(false);
        expect(refusedOut.Status).toBe('Withdrawn');
        expect(h.sends).toHaveLength(0);
    });
});

describe('metadata/notification-types/.orders-notification-types.json Wave 4 contract', () => {
    it('contains Payment Needs Review and Orders: Approval Outcome with required Wave 4 fields', () => {
        const filePath = path.resolve(import.meta.dirname, '../../../../metadata/notification-types/.orders-notification-types.json');
        const records = JSON.parse(fs.readFileSync(filePath, 'utf8')) as Array<{ fields: Record<string, unknown>; primaryKey: { ID: string } }>;

        const paymentReview = records.find((r) => r.fields.Name === PAYMENT_NEEDS_REVIEW_NOTIFICATION_TYPE);
        expect(paymentReview).toBeDefined();
        expect(paymentReview!.fields).toMatchObject({
            Name: 'Payment Needs Review',
            DefaultInApp: true,
            DefaultEmail: true,
            DefaultSMS: false,
            AllowUserPreference: true,
            Icon: 'fa-money-check-dollar',
            Color: '#B45309',
            AutoExpireDays: 30,
            Priority: 10,
            DefaultPriority: 'High',
            DefaultNeedsAction: true,
            WrapInBrandKit: true,
        });

        const approvalOutcome = records.find((r) => r.fields.Name === APPROVAL_OUTCOME_NOTIFICATION_TYPE);
        expect(approvalOutcome).toBeDefined();
        expect(approvalOutcome!.fields).toMatchObject({
            Name: 'Orders: Approval Outcome',
            Description: 'Sent to the original requester when an Order Concession, Refund Request, or Entitlement Access Override approval is approved or rejected.',
            DefaultInApp: true,
            DefaultEmail: false,
            DefaultSMS: false,
            AllowUserPreference: true,
            Icon: 'fa-receipt',
            Color: '#1F5F99',
            AutoExpireDays: 30,
            Priority: 20,
            DefaultPriority: 'Normal',
            DefaultNeedsAction: false,
            WrapInBrandKit: true,
        });
    });
});
