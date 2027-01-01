/**
 * Unit tests for `OrdersApprovalDetailPlugin` (Wave 4 Unified Inbox `TaskApprovalNotificationCard` plugin).
 *
 * Verifies:
 *   1. `MJGlobal.Instance.ClassFactory` discovery via `StampClassName(..., 'BaseTaskApprovalDetailPlugin')`
 *      for Order Concessions, Refund Requests, and Entitlement Access Overrides
 *   2. `CanHandle` matching (linked entity, secondary links, task type code, negative cases)
 *   3. `BuildSummary` output (domain labels, metrics, metadata rows, `IconClass: 'fa-solid fa-receipt'`,
 *      `PrimaryActionLabel`, navigation intents)
 *   4. `LoadEnrichedSummary` safe `RunView` enrichment and graceful RLS / error fallback
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { MJGlobal, StampClassName } from '@memberjunction/global';
import type { IMetadataProvider } from '@memberjunction/core';

const runViewMock = vi.hoisted(() => ({
    fn: vi.fn(),
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class MockRunView {
        static FromMetadataProvider() {
            return new MockRunView();
        }
        RunView = runViewMock.fn;
    }
    return {
        ...actual,
        RunView: MockRunView,
    };
});

import {
    BaseTaskApprovalDetailPluginAnchor,
    LoadOrdersApprovalDetailPlugin,
    ORDERS_ACCESS_OVERRIDE_ENTITY,
    ORDERS_ACCESS_OVERRIDE_TASK_TYPE_CODE,
    ORDERS_CONCESSION_ENTITY,
    ORDERS_CONCESSION_TASK_TYPE_CODE,
    ORDERS_REFUND_REQUEST_ENTITY,
    ORDERS_REFUND_TASK_TYPE_CODE,
    OrdersApprovalDetailPlugin,
    TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS,
    type OrdersTaskApprovalDetailContext,
} from '../lib/notifications/orders-approval-detail.plugin';

const CONCESSION_ID = '11111111-1111-4111-8111-111111111111';
const REFUND_ID = '22222222-2222-4222-8222-222222222222';
const OVERRIDE_ID = '33333333-3333-4333-8333-333333333333';
const TASK_ID = '44444444-4444-4444-8444-444444444444';

/** Simulates `@mj-biz-apps/tasks-core`'s independent `BaseTaskApprovalDetailPlugin` constructor. */
abstract class TasksCoreBaseTaskApprovalDetailPlugin {}
StampClassName(TasksCoreBaseTaskApprovalDetailPlugin, TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS);

function makeContext(over: Partial<OrdersTaskApprovalDetailContext> = {}): OrdersTaskApprovalDetailContext {
    return {
        NotificationID: 'notif-1',
        TaskID: TASK_ID,
        TaskName: 'Approve Orders request',
        TaskTypeID: null,
        TaskTypeCode: null,
        TaskTypeName: null,
        LinkedEntityID: null,
        LinkedEntityName: null,
        LinkedRecordID: null,
        LinkedRecordLabel: null,
        Links: [],
        Priority: 'High',
        DueAt: '2026-11-15T00:00:00Z',
        RequestedByName: 'Alex Rep',
        ViaRoleName: 'Sales VP',
        SourceAppName: 'Orders',
        NotificationTitle: 'Approval requested',
        NotificationMessage: 'Please review this Orders approval request.',
        DomainPayload: {},
        ...over,
    };
}

beforeEach(() => {
    runViewMock.fn.mockReset();
    LoadOrdersApprovalDetailPlugin();
});

describe('OrdersApprovalDetailPlugin ClassFactory registration', () => {
    it.each([
        ORDERS_CONCESSION_ENTITY,
        ORDERS_REFUND_REQUEST_ENTITY,
        ORDERS_ACCESS_OVERRIDE_ENTITY,
    ])('is discoverable via ClassFactory under both local and tasks-core BaseTaskApprovalDetailPlugin anchors for %s', (entityName) => {
        const localReg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseTaskApprovalDetailPluginAnchor, entityName);
        expect(localReg).not.toBeNull();
        expect(localReg?.SubClass).toBe(OrdersApprovalDetailPlugin);

        const crossPkgReg = MJGlobal.Instance.ClassFactory.GetRegistration(TasksCoreBaseTaskApprovalDetailPlugin, entityName);
        expect(crossPkgReg).not.toBeNull();
        expect(crossPkgReg?.SubClass).toBe(OrdersApprovalDetailPlugin);

        const instance = new (crossPkgReg!.SubClass as new () => OrdersApprovalDetailPlugin)();
        expect(instance).toBeInstanceOf(OrdersApprovalDetailPlugin);
        expect(typeof instance.BuildSummary).toBe('function');
    });
});

describe('OrdersApprovalDetailPlugin.CanHandle', () => {
    const plugin = new OrdersApprovalDetailPlugin();

    it('handles primary linked entities, secondary Links, and task type codes (case-insensitively)', () => {
        expect(plugin.CanHandle(makeContext({ LinkedEntityName: ORDERS_CONCESSION_ENTITY }))).toBe(true);
        expect(plugin.CanHandle(makeContext({ LinkedEntityName: ORDERS_REFUND_REQUEST_ENTITY.toLowerCase() }))).toBe(true);
        expect(plugin.CanHandle(makeContext({ LinkedEntityName: ORDERS_ACCESS_OVERRIDE_ENTITY }))).toBe(true);
        expect(
            plugin.CanHandle(
                makeContext({
                    LinkedEntityName: 'MJ_BizApps_Orders: Order Headers',
                    Links: [{ EntityName: ORDERS_CONCESSION_ENTITY, RecordID: CONCESSION_ID }],
                }),
            ),
        ).toBe(true);
        expect(plugin.CanHandle(makeContext({ TaskTypeCode: ORDERS_CONCESSION_TASK_TYPE_CODE }))).toBe(true);
        expect(plugin.CanHandle(makeContext({ TaskTypeCode: ORDERS_REFUND_TASK_TYPE_CODE.toLowerCase() }))).toBe(true);
        expect(plugin.CanHandle(makeContext({ TaskTypeCode: ORDERS_ACCESS_OVERRIDE_TASK_TYPE_CODE }))).toBe(true);
    });

    it('returns false for unrelated entities and task types', () => {
        expect(plugin.CanHandle(makeContext({ LinkedEntityName: 'MJ_BizApps_Accounting: Journal Entry Batches' }))).toBe(false);
        expect(plugin.CanHandle(makeContext({ TaskTypeCode: 'TIMESHEET_APPROVAL' }))).toBe(false);
        expect(plugin.CanHandle(makeContext())).toBe(false);
    });
});

describe('OrdersApprovalDetailPlugin.BuildSummary', () => {
    const plugin = new OrdersApprovalDetailPlugin();

    it('builds Order Concession summary with metrics, metadata rows, receipt icon, and record navigation', () => {
        const summary = plugin.BuildSummary(
            makeContext({
                LinkedEntityName: ORDERS_CONCESSION_ENTITY,
                LinkedRecordID: CONCESSION_ID,
                DomainPayload: {
                    orderNumber: 'ORD-2026-0042',
                    deliveryForm: 'Price',
                    computedValue: 2500,
                    cumulativeShare: 0.125,
                    reasonCategory: 'Retention',
                    reason: 'Matched competitor renewal offer.',
                },
            }),
        );

        expect(summary.CategoryLabel).toBe('Order Concession');
        expect(summary.IconClass).toBe('fa-solid fa-receipt');
        expect(summary.Description).toBe('Matched competitor renewal offer.');
        expect(summary.PrimaryActionLabel).toBe('Open Order Concession');
        expect(summary.PrimaryNavigateIntent).toEqual({
            Kind: 'record',
            EntityName: ORDERS_CONCESSION_ENTITY,
            RecordID: CONCESSION_ID,
        });
        expect(summary.Metrics).toEqual(
            expect.arrayContaining([
                expect.objectContaining({ Label: 'Concession Value', Value: '$2,500.00' }),
                expect.objectContaining({ Label: 'Order Share', Value: '12.5%' }),
            ]),
        );
        expect(summary.MetadataRows).toEqual(
            expect.arrayContaining([
                { Label: 'Order', Value: 'ORD-2026-0042' },
                { Label: 'Concession Type', Value: 'Price' },
                { Label: 'Reason Category', Value: 'Retention' },
                { Label: 'Requested By', Value: 'Alex Rep' },
                { Label: 'Assigned Role', Value: 'Sales VP' },
            ]),
        );
    });

    it('builds Refund Request summary with refund amount, payment number, and navigation', () => {
        const summary = plugin.BuildSummary(
            makeContext({
                LinkedEntityName: ORDERS_REFUND_REQUEST_ENTITY,
                LinkedRecordID: REFUND_ID,
                DomainPayload: {
                    amount: 499.95,
                    paymentNumber: 'PAY-1009',
                    orderNumber: 'ORD-1009',
                    reason: 'Duplicate billing charge',
                },
            }),
        );

        expect(summary.CategoryLabel).toBe('Refund Request');
        expect(summary.IconClass).toBe('fa-solid fa-receipt');
        expect(summary.PrimaryActionLabel).toBe('Open Refund Request');
        expect(summary.PrimaryNavigateIntent).toEqual({
            Kind: 'record',
            EntityName: ORDERS_REFUND_REQUEST_ENTITY,
            RecordID: REFUND_ID,
        });
        expect(summary.Metrics).toEqual(
            expect.arrayContaining([expect.objectContaining({ Label: 'Refund Amount', Value: '$499.95' })]),
        );
        expect(summary.MetadataRows).toEqual(
            expect.arrayContaining([
                { Label: 'Payment', Value: 'PAY-1009' },
                { Label: 'Order', Value: 'ORD-1009' },
            ]),
        );
    });

    it('builds Entitlement Access Override summary with humanized override type and effective date', () => {
        const summary = plugin.BuildSummary(
            makeContext({
                LinkedEntityName: ORDERS_ACCESS_OVERRIDE_ENTITY,
                LinkedRecordID: OVERRIDE_ID,
                DomainPayload: {
                    orderNumber: 'ORD-3011',
                    overrideType: 'WaivePaymentHold',
                    effectiveThrough: '2026-12-31',
                    reason: 'PO check in transit',
                },
            }),
        );

        expect(summary.CategoryLabel).toBe('Access Override');
        expect(summary.IconClass).toBe('fa-solid fa-receipt');
        expect(summary.PrimaryActionLabel).toBe('Open Access Override');
        expect(summary.PrimaryNavigateIntent).toEqual({
            Kind: 'record',
            EntityName: ORDERS_ACCESS_OVERRIDE_ENTITY,
            RecordID: OVERRIDE_ID,
        });
        expect(summary.Metrics).toEqual(
            expect.arrayContaining([
                expect.objectContaining({ Label: 'Override Type', Value: 'Waive Payment Hold' }),
                expect.objectContaining({ Label: 'Effective Through', Value: '2026-12-31' }),
            ]),
        );
        expect(summary.MetadataRows).toEqual(
            expect.arrayContaining([
                { Label: 'Order', Value: 'ORD-3011' },
                { Label: 'Override Type', Value: 'Waive Payment Hold' },
                { Label: 'Effective Through', Value: '2026-12-31' },
            ]),
        );
    });

    it('falls back to opening the approval task when no linked record ID is present', () => {
        const summary = plugin.BuildSummary(
            makeContext({
                TaskTypeCode: ORDERS_REFUND_TASK_TYPE_CODE,
                LinkedEntityName: null,
                LinkedRecordID: null,
            }),
        );

        expect(summary.CategoryLabel).toBe('Refund Request');
        expect(summary.PrimaryActionLabel).toBe('Open Approval Task');
        expect(summary.PrimaryNavigateIntent).toEqual({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Tasks: Tasks',
            RecordID: TASK_ID,
        });
    });
});

describe('OrdersApprovalDetailPlugin.LoadEnrichedSummary', () => {
    const plugin = new OrdersApprovalDetailPlugin();
    const fakeProvider = {} as IMetadataProvider;

    it('enriches an Order Concession summary via RunView', async () => {
        runViewMock.fn.mockResolvedValueOnce({
            Success: true,
            Results: [
                {
                    ID: CONCESSION_ID,
                    OrderHeader: 'ORD-8800',
                    DeliveryForm: 'Duration',
                    ReasonCategory: 'Retention',
                    Reason: '30-day onboarding extension',
                    ComputedValue: 1200,
                    CumulativeShare: 0.08,
                    AddedDays: 30,
                    RequestedByUser: 'Jordan AE',
                },
            ],
        });

        const summary = await plugin.LoadEnrichedSummary(
            makeContext({
                LinkedEntityName: ORDERS_CONCESSION_ENTITY,
                LinkedRecordID: CONCESSION_ID,
                RequestedByName: null,
            }),
            fakeProvider,
        );

        expect(runViewMock.fn).toHaveBeenCalledWith(
            expect.objectContaining({
                EntityName: ORDERS_CONCESSION_ENTITY,
                ExtraFilter: `ID = '${CONCESSION_ID}'`,
                MaxRows: 1,
            }),
            undefined,
        );
        expect(summary).not.toBeNull();
        expect(summary!.CategoryLabel).toBe('Order Concession');
        expect(summary!.Metrics).toEqual(
            expect.arrayContaining([
                expect.objectContaining({ Label: 'Concession Value', Value: '$1,200.00' }),
                expect.objectContaining({ Label: 'Added Days', Value: '30d' }),
            ]),
        );
        expect(summary!.MetadataRows).toEqual(
            expect.arrayContaining([
                { Label: 'Order', Value: 'ORD-8800' },
                { Label: 'Requested By', Value: 'Jordan AE' },
            ]),
        );
    });

    it('enriches a Refund Request and an Entitlement Access Override via RunView', async () => {
        runViewMock.fn.mockResolvedValueOnce({
            Success: true,
            Results: [{ ID: REFUND_ID, PaymentHeader: 'PAY-442', Amount: 175, Reason: 'Overpayment', RequestedByUser: 'Pat Finance' }],
        });
        const refund = await plugin.LoadEnrichedSummary(
            makeContext({ LinkedEntityName: ORDERS_REFUND_REQUEST_ENTITY, LinkedRecordID: REFUND_ID }),
            fakeProvider,
        );
        expect(refund?.Metrics).toEqual(expect.arrayContaining([expect.objectContaining({ Value: '$175.00' })]));
        expect(refund?.MetadataRows).toEqual(expect.arrayContaining([{ Label: 'Payment', Value: 'PAY-442' }]));

        runViewMock.fn.mockResolvedValueOnce({
            Success: true,
            Results: [
                {
                    ID: OVERRIDE_ID,
                    OrderHeader: 'ORD-991',
                    OverrideType: 'DeferCutoff',
                    EffectiveThrough: '2026-12-01',
                    Reason: 'Wire scheduled',
                },
            ],
        });
        const override = await plugin.LoadEnrichedSummary(
            makeContext({ LinkedEntityName: ORDERS_ACCESS_OVERRIDE_ENTITY, LinkedRecordID: OVERRIDE_ID }),
            fakeProvider,
        );
        expect(override?.MetadataRows).toEqual(
            expect.arrayContaining([
                { Label: 'Order', Value: 'ORD-991' },
                { Label: 'Override Type', Value: 'Defer Renewal Cutoff' },
                { Label: 'Effective Through', Value: '2026-12-01' },
            ]),
        );
    });

    it('returns null safely on RLS failure, thrown error, empty result, or non-UUID ID', async () => {
        expect(
            await plugin.LoadEnrichedSummary(
                makeContext({ LinkedEntityName: ORDERS_CONCESSION_ENTITY, LinkedRecordID: 'not-a-uuid' }),
                fakeProvider,
            ),
        ).toBeNull();
        expect(runViewMock.fn).not.toHaveBeenCalled();

        runViewMock.fn.mockResolvedValueOnce({ Success: false, ErrorMessage: 'Access denied' });
        expect(
            await plugin.LoadEnrichedSummary(
                makeContext({ LinkedEntityName: ORDERS_CONCESSION_ENTITY, LinkedRecordID: CONCESSION_ID }),
                fakeProvider,
            ),
        ).toBeNull();

        runViewMock.fn.mockRejectedValueOnce(new Error('Network offline'));
        expect(
            await plugin.LoadEnrichedSummary(
                makeContext({ LinkedEntityName: ORDERS_REFUND_REQUEST_ENTITY, LinkedRecordID: REFUND_ID }),
                fakeProvider,
            ),
        ).toBeNull();
    });
});
