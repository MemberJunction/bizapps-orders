/**
 * Requester-only approval outcome notifications for Orders (Wave 4 Unified Inbox).
 *
 * Sent through MJ's `NotificationEngine` as `'Orders: Approval Outcome'` ONLY to the original
 * requester (`RequestedByUserID`) when an Order Concession, Refund Request, or Entitlement Access
 * Override approval is decided (`Approved` or `Rejected`).
 *
 * DEDUP INVARIANT:
 *   - NEVER notifies approvers or operational alert owners (those are notified via `bizapps-tasks`
 *     `'Task Approval Requested'` / `'Task Assignment'`).
 *   - Skips silently when `RequestedByUserID` is missing or matches the decider (`DecidedByUserID`).
 *   - External customer emails stay strictly on `CommunicationEngine`.
 *   - Best-effort and never thrown: the approval decision has already persisted when this runs.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { LogError, type UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import { NotificationEngine } from '@memberjunction/notifications';
import { REFUND_REQUEST_ENTITY } from '@mj-biz-apps/orders-entities';
import { ORDER_CONCESSION_ENTITY } from './entity-names.js';
import { ACCESS_OVERRIDE_ENTITY } from './PaymentGatedAccess.js';
import {
    ORDERS_APPLICATION_ID,
    type ExtendedSendNotificationParams,
} from './PaymentReviewNotices.js';

/** The `MJ: User Notification Types` name; the record ships in `metadata/notification-types/`. */
export const APPROVAL_OUTCOME_NOTIFICATION_TYPE = 'Orders: Approval Outcome';

/** Terminal approval decisions announced to the requester. */
export type ApprovalOutcomeDecision = 'Approved' | 'Rejected';

/** Orders domain records whose approval outcome notifies the original requester. */
export type ApprovalOutcomeKind = 'OrderConcession' | 'RefundRequest' | 'EntitlementAccessOverride';

const ENTITY_BY_KIND: Record<ApprovalOutcomeKind, string> = {
    OrderConcession: ORDER_CONCESSION_ENTITY,
    RefundRequest: REFUND_REQUEST_ENTITY,
    EntitlementAccessOverride: ACCESS_OVERRIDE_ENTITY,
};

const LABEL_BY_KIND: Record<ApprovalOutcomeKind, string> = {
    OrderConcession: 'Order concession',
    RefundRequest: 'Refund request',
    EntitlementAccessOverride: 'Access override',
};

const OVERRIDE_TYPE_LABEL: Record<string, string> = {
    WaivePaymentHold: 'Waive payment hold',
    DeferCutoff: 'Defer renewal cutoff',
};

/** Facts about a decided Orders approval needed to build the requester notification. */
export interface ApprovalOutcomeNoticeInput {
    Kind: ApprovalOutcomeKind;
    RecordID: string;
    Decision: ApprovalOutcomeDecision;
    /** The user who originally requested the approval. Notification is sent ONLY to this user. */
    RequestedByUserID: string | null | undefined;
    /** The user who decided the approval. When equal to `RequestedByUserID`, no notice is sent. */
    DecidedByUserID: string | null | undefined;
    DecidedByName?: string | null;
    DecisionNotes?: string | null;
    OrderHeaderID?: string | null;
    OrderNumber?: string | null;
    PaymentHeaderID?: string | null;
    PaymentNumber?: string | null;
    Amount?: number | null;
    DeliveryForm?: string | null;
    OverrideType?: string | null;
    EffectiveThrough?: string | null;
    TaskID?: string | null;
}

/** Injectable send seam for unit tests without a database or live `NotificationEngine`. */
export type ApprovalOutcomeSend = (
    params: ExtendedSendNotificationParams,
    contextUser: UserInfo,
) => Promise<{ success: boolean; errors?: string[] }>;

/** Outcome of attempting to deliver an approval outcome notification. */
export interface ApprovalOutcomeSendResult {
    Sent: boolean;
    Skipped: boolean;
    Reason?: string;
}

function formatAmount(amount: number | null | undefined): string | null {
    if (amount == null || !Number.isFinite(amount)) return null;
    return Number(amount).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

function describeSubject(input: ApprovalOutcomeNoticeInput): string {
    const label = LABEL_BY_KIND[input.Kind];
    switch (input.Kind) {
        case 'OrderConcession': {
            const detailParts: string[] = [];
            if (input.DeliveryForm) detailParts.push(input.DeliveryForm);
            const amt = formatAmount(input.Amount);
            if (amt && Number(input.Amount) > 0) detailParts.push(amt);
            const detail = detailParts.length > 0 ? ` (${detailParts.join(', ')})` : '';
            const orderSuffix = input.OrderNumber ? ` on order ${input.OrderNumber}` : '';
            return `${label}${detail}${orderSuffix}`;
        }
        case 'RefundRequest': {
            const amt = formatAmount(input.Amount);
            const amtText = amt ? ` (${amt})` : '';
            const paymentSuffix = input.PaymentNumber ? ` on payment ${input.PaymentNumber}` : '';
            return `${label}${amtText}${paymentSuffix}`;
        }
        case 'EntitlementAccessOverride': {
            const typeText = input.OverrideType ? (OVERRIDE_TYPE_LABEL[input.OverrideType] ?? input.OverrideType) : null;
            const detail = typeText ? ` (${typeText})` : '';
            const orderSuffix = input.OrderNumber ? ` on order ${input.OrderNumber}` : '';
            return `${label}${detail}${orderSuffix}`;
        }
    }
}

/**
 * Builds the `Orders: Approval Outcome` notification payload for the original requester, or returns
 * `null` when no notification should be sent (missing requester or self-decision).
 */
export function BuildApprovalOutcomeNotification(input: ApprovalOutcomeNoticeInput): ExtendedSendNotificationParams | null {
    const requesterId = input.RequestedByUserID?.trim();
    if (!requesterId) return null;
    if (input.DecidedByUserID && UUIDsEqual(requesterId, input.DecidedByUserID)) return null;

    const entityName = ENTITY_BY_KIND[input.Kind];
    const subject = describeSubject(input);
    const decisionVerb = input.Decision === 'Approved' ? 'approved' : 'rejected';
    const byText = input.DecidedByName?.trim() ? ` by ${input.DecidedByName.trim()}` : '';
    const notesText = input.DecisionNotes?.trim() ? ` Notes: ${input.DecisionNotes.trim()}` : '';
    const nextStep =
        input.Kind === 'RefundRequest' && input.Decision === 'Approved'
            ? ' You can now issue the approved refund.'
            : input.Kind === 'EntitlementAccessOverride' && input.Decision === 'Approved' && input.EffectiveThrough
              ? ` Effective through ${input.EffectiveThrough}.`
              : '';

    const title = `${subject} ${decisionVerb}`;
    const message = `Your ${subject.charAt(0).toLowerCase()}${subject.slice(1)} was ${decisionVerb}${byText}.${nextStep}${notesText}`;
    const formattedAmount = formatAmount(input.Amount);

    return {
        userId: requesterId,
        typeNameOrId: APPROVAL_OUTCOME_NOTIFICATION_TYPE,
        title,
        message,
        priority: 'Normal',
        needsAction: false,
        sourceApplicationId: ORDERS_APPLICATION_ID,
        resourceEntityName: entityName,
        resourceRecordId: input.RecordID,
        resourceConfiguration: {
            type: 'Record',
            entity: entityName,
            recordId: input.RecordID,
            approvalKind: input.Kind,
            decision: input.Decision,
            ...(input.OrderHeaderID ? { orderHeaderId: input.OrderHeaderID } : {}),
            ...(input.PaymentHeaderID ? { paymentHeaderId: input.PaymentHeaderID } : {}),
            ...(input.TaskID ? { taskId: input.TaskID } : {}),
        },
        templateData: {
            ApprovalKind: input.Kind,
            ApprovalLabel: LABEL_BY_KIND[input.Kind],
            EntityName: entityName,
            RecordID: input.RecordID,
            Decision: input.Decision,
            DecidedByName: input.DecidedByName ?? null,
            DecisionNotes: input.DecisionNotes ?? null,
            OrderNumber: input.OrderNumber ?? null,
            PaymentNumber: input.PaymentNumber ?? null,
            Amount: formattedAmount,
            DeliveryForm: input.DeliveryForm ?? null,
            OverrideType: input.OverrideType ?? null,
            EffectiveThrough: input.EffectiveThrough ?? null,
        },
    };
}

async function sendThroughEngine(
    params: ExtendedSendNotificationParams,
    contextUser: UserInfo,
): Promise<{ success: boolean; errors?: string[] }> {
    await NotificationEngine.Instance.Config(false, contextUser);
    return NotificationEngine.Instance.SendNotification(params, contextUser);
}

/** Safely reads an optional display field off an entity (returns null on partial test doubles without `_fields`). */
export function SafeReadNoticeField<T>(read: () => T): T | null {
    try {
        const value = read();
        return value === undefined ? null : value;
    } catch {
        return null;
    }
}

/**
 * Best-effort requester-only notification when an Orders approval is decided.
 * Never throws; logs failures and returns a structured result.
 */
export async function SendApprovalOutcomeNotice(
    input: ApprovalOutcomeNoticeInput,
    contextUser: UserInfo,
    send: ApprovalOutcomeSend = sendThroughEngine,
): Promise<ApprovalOutcomeSendResult> {
    const params = BuildApprovalOutcomeNotification(input);
    if (!params) {
        return { Sent: false, Skipped: true };
    }
    try {
        const result = await send(params, contextUser);
        if (result.success) {
            return { Sent: true, Skipped: false };
        }
        const reason = (result.errors ?? []).join('; ') || 'no reason given';
        LogError(`[BizAppsOrders] ${APPROVAL_OUTCOME_NOTIFICATION_TYPE} for ${input.Kind} ${input.RecordID} was not sent: ${reason}`);
        return { Sent: false, Skipped: false, Reason: reason };
    } catch (err) {
        const reason = err instanceof Error ? err.message : String(err);
        LogError(`[BizAppsOrders] ${APPROVAL_OUTCOME_NOTIFICATION_TYPE} for ${input.Kind} ${input.RecordID} failed: ${reason}`);
        return { Sent: false, Skipped: false, Reason: reason };
    }
}
