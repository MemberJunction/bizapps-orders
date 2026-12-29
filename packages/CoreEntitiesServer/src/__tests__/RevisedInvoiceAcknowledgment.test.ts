/**
 * Acknowledgment task descriptions and revision reads for revised invoices (golive #221):
 * - RaiseRecutAcknowledgment appends the revised-invoice note for service-period re-cuts, but NOT when
 *   RevisesInvoice is false (amount changes, which credit or reduce the amount instead).
 * - RaiseConcessionAcknowledgment appends the revised-invoice note only for revision delivery forms.
 * - BuildInvoiceDocuments filters revision concessions by Status = 'Approved' and revision DeliveryForm values.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { RunViewParams } from '@memberjunction/core';
import {
    EXTERNAL_INVOICE_ENTITY,
    ORDER_CONCESSION_ENTITY,
    ORDER_HEADER_ENTITY,
    ORDER_LINE_ENTITY,
} from '../entity-names.js';

const ORDER_ID = '11111111-1111-1111-1111-111111111111';
const TERM_ID = '22222222-2222-2222-2222-222222222222';
const CONCESSION_ID = '33333333-3333-3333-3333-333333333333';
const USER_ID = '44444444-4444-4444-4444-444444444444';
const REQUESTER_ID = '55555555-5555-5555-5555-555555555555';
const ROLE_ID = '66666666-6666-6666-6666-666666666666';
const TASK_TYPE_ID = '77777777-7777-7777-7777-777777777777';
const COMPANY_ID = '88888888-8888-8888-8888-888888888888';

const state = vi.hoisted(() => ({
    savedTasks: [] as Array<{ Name: string; Description: string }>,
    capturedBatchParams: [] as RunViewParams[],
}));

vi.mock('@mj-biz-apps/tasks-entities', () => ({
    mjBizAppsTasksTaskEntity: class {},
    mjBizAppsTasksTaskLinkEntity: class {},
    mjBizAppsTasksTaskAssignmentEntity: class {},
}));

vi.mock('../AccountingBridge.js', () => ({
    EntityIDFor: (name: string) => `entity-id:${name}`,
}));

vi.mock('../OrdersSettings.js', () => ({
    OrdersSettings: {
        Load: vi.fn(async () => undefined),
        AmendmentAcknowledgmentRole: 'Finance',
    },
}));

vi.mock('../OrdersEngine.js', () => ({
    LoadOrdersEngine: vi.fn(async () => undefined),
    OrdersEngine: {
        Instance: {
            PaymentTermsByID: () => null,
            ChargeTypeByID: () => null,
        },
    },
}));

vi.mock('../ConcessionApprovalTask.js', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../ConcessionApprovalTask.js')>();
    return {
        ...actual,
        requireSubclass: vi.fn(),
        EnsureTaskLink: vi.fn(async () => undefined),
        EnsureTaskAssignment: vi.fn(async () => undefined),
    };
});

function answerView(params: RunViewParams): { Success: boolean; Results: unknown[] } {
    switch (params.EntityName) {
        case TASK_TYPE_ENTITY:
            return { Success: true, Results: [{ ID: TASK_TYPE_ID }] };
        case EXTERNAL_INVOICE_ENTITY:
            return { Success: true, Results: [{ DocumentNumber: 'ORD-1', PaymentProvider: 'Bill.com' }] };
        case ORDER_HEADER_ENTITY:
            return {
                Success: true,
                Results: [
                    {
                        ID: ORDER_ID,
                        OrderNumber: 'ORD-1',
                        OrderType: 'Sale',
                        OrderDate: '2026-01-01',
                        Status: 'Confirmed',
                        CompanyID: COMPANY_ID,
                        TotalGross: 100,
                        AmountPaid: 0,
                        Balance: 100,
                        DueDate: '2026-01-31',
                        BillToAddressID: null,
                        ShipToAddressID: null,
                        PaymentTermsTypeID: null,
                    },
                ],
            };
        case ORDER_LINE_ENTITY:
            return { Success: true, Results: [] };
        case 'MJ: Roles':
            return { Success: true, Results: [{ ID: ROLE_ID }] };
        case 'MJ: User Roles':
            return { Success: true, Results: [{ UserID: USER_ID }] };
        case 'MJ: Users':
            return { Success: true, Results: [{ ID: USER_ID, IsActive: true }] };
        default:
            return { Success: true, Results: [] };
    }
}

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class MockRunView {
            static FromMetadataProvider() {
                return new MockRunView();
            }
            async RunView(params: RunViewParams) {
                return answerView(params);
            }
            async RunViews(paramsList: RunViewParams[]) {
                state.capturedBatchParams.push(...paramsList);
                return paramsList.map((p) => answerView(p));
            }
        },
    };
});

import { TASK_TYPE_ENTITY } from '../ConcessionApprovalTask.js';
import { RaiseRecutAcknowledgment } from '../TermExtension.js';
import { RaiseConcessionAcknowledgment } from '../ConcessionAcknowledgment.js';
import { BuildInvoiceDocuments } from '../InvoiceBuilder.js';

function makeContext() {
    const provider = {
        Entities: [],
        EntityByName: () => ({ GetUserPermisions: () => ({ CanRead: true }) }),
        RunViews: vi.fn(async (paramsList: RunViewParams[]) => {
            state.capturedBatchParams.push(...paramsList);
            return paramsList.map((p) => answerView(p));
        }),
        GetEntityObject: vi.fn(async () => {
            const task = {
                ID: 'task-1',
                TypeID: '',
                Name: '',
                Description: '',
                Priority: '',
                Status: '',
                NewRecord: vi.fn(),
                Save: vi.fn(async () => {
                    state.savedTasks.push({ Name: task.Name, Description: task.Description });
                    return true;
                }),
            };
            return task;
        }),
    };
    return { Provider: provider as never, User: {} as never };
}

beforeEach(() => {
    state.savedTasks.length = 0;
    state.capturedBatchParams.length = 0;
});

describe('RaiseRecutAcknowledgment revised-invoice note (golive #221)', () => {
    const baseFacts = {
        Name: 'Confirm the recognition re-cut: term 1 of SUB-1',
        Description: 'The reduction of 200.00 was credited on ORD-1-CM1.',
        TermID: TERM_ID,
        OrderConcessionID: CONCESSION_ID,
        OrderHeaderID: ORDER_ID,
        AcknowledgerIDs: [USER_ID],
    };

    it('omits the revised-invoice note when RevisesInvoice is false (amount change)', async () => {
        await RaiseRecutAcknowledgment({ ...baseFacts, RevisesInvoice: false }, makeContext());
        expect(state.savedTasks).toHaveLength(1);
        expect(state.savedTasks[0].Description).toBe(baseFacts.Description);
        expect(state.savedTasks[0].Description).not.toContain('amount due has not changed');
        expect(state.savedTasks[0].Description).not.toContain('revised invoice');
    });

    it('appends the revised-invoice note when RevisesInvoice is omitted (extension, shift, shorten)', async () => {
        await RaiseRecutAcknowledgment(baseFacts, makeContext());
        expect(state.savedTasks).toHaveLength(1);
        expect(state.savedTasks[0].Description).toContain(
            "This order's invoice already went out through Bill.com (ORD-1). Send the customer the revised invoice: the same number, marked revised; the amount due has not changed.",
        );
    });
});

describe('RaiseConcessionAcknowledgment revised-invoice note (golive #221)', () => {
    const baseConcession = {
        ID: CONCESSION_ID,
        OrderHeaderID: ORDER_ID,
        ReasonCategory: 'Retention',
        Reason: 'Customer request',
        ComputedValue: 0,
        CumulativeShare: null,
        AddedDays: 15,
        AddedQuantity: null,
        RequestedByUserID: REQUESTER_ID,
        ApprovedOnAuthority: true,
    };

    it('appends the revised-invoice note for revision delivery forms', async () => {
        await RaiseConcessionAcknowledgment({ ...baseConcession, DeliveryForm: 'Terms' }, makeContext());
        expect(state.savedTasks).toHaveLength(1);
        expect(state.savedTasks[0].Description).toContain('Send the customer the revised invoice');
    });

    it('omits the revised-invoice note for non-revision delivery forms', async () => {
        await RaiseConcessionAcknowledgment({ ...baseConcession, DeliveryForm: 'Price', ComputedValue: 100 }, makeContext());
        expect(state.savedTasks).toHaveLength(1);
        expect(state.savedTasks[0].Description).not.toContain('revised invoice');
        expect(state.savedTasks[0].Description).not.toContain('amount due has not changed');
    });
});

describe('BuildInvoiceDocuments revision concession filter (golive #221)', () => {
    it('reads only approved Duration, Shift, Shorten, and Terms concessions for revisions', async () => {
        const ctx = makeContext();
        await BuildInvoiceDocuments(ORDER_ID, ctx.Provider, ctx.User, { AsOf: '2026-12-01' });
        const revisionQuery = state.capturedBatchParams.find(
            (p) => p.EntityName === ORDER_CONCESSION_ENTITY && p.ExtraFilter?.includes('DeliveryForm'),
        );
        expect(revisionQuery).toBeDefined();
        expect(revisionQuery?.ExtraFilter).toBe(
            `OrderHeaderID = '${ORDER_ID}' AND Status = 'Approved' AND DeliveryForm IN ('Duration','Shift','Shorten','Terms')`,
        );
    });
});
