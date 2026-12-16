import '@angular/compiler';
import { describe, expect, it } from 'vitest';
import type { mjBizAppsOrdersOrderConcessionEntity, mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';
import { BizAppsOrderHeaderFormComponent } from '../lib/custom/OrderHeader/order-header-form.component';
import { MJOConcessionRequestDialogComponent } from '../lib/custom/OrderHeader/concession-request-dialog.component';
import { MJOOrderConcessionsPanelComponent } from '../lib/custom/OrderHeader/order-concessions-panel.component';
import { BizAppsOrderConcessionFormComponent } from '../lib/custom/OrderConcession/order-concession-form.component';

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const LINE_2_ID = '22222222-2222-4222-8222-222222222222';
const PROD_SKIP = '33333333-3333-4333-8333-333333333333';
const ROLE_CFO = '44444444-4444-4444-8444-444444444444';
const RULE_EXEC = '55555555-5555-4555-8555-555555555555';

const savedLine2 = {
    ID: LINE_2_ID,
    IsSaved: true,
    LineNumber: 2,
    ProductID: PROD_SKIP,
    Quantity: 1,
    UnitPrice: 90000,
    LineTotalNet: 90000,
} as unknown as mjBizAppsOrdersOrderLineEntity;

describe('Order form ConcessionTargetFor (golive #511 item 1)', () => {
    it('maps a line-level Price or Scope blocker to the matching saved line', () => {
        const form = Object.create(BizAppsOrderHeaderFormComponent.prototype) as BizAppsOrderHeaderFormComponent;
        Object.assign(form as object, {
            record: { ID: ORDER_ID, OrderNumber: 'ORD-004925', IsSaved: true, Status: 'Draft', Lines: { Items: [savedLine2] } },
            ConcessionProductNames: new Map([[PROD_SKIP, 'Skip Analyst']]),
        });

        const target = form.ConcessionTargetFor(
            'Line 2 is priced 30000.00 below its engine price of 120000.00 with no approved Price concession recorded for it.',
        );
        expect(target).toEqual({
            OrderHeaderID: ORDER_ID,
            OrderNumber: 'ORD-004925',
            Line: savedLine2,
            ProductName: 'Skip Analyst',
            DeliveryForm: 'Price',
        });

        expect(form.ConcessionTargetFor('A price concession worth 30000.00 (other) is awaiting approval.')).toBeNull();
    });
});

describe('MJOConcessionRequestDialogComponent (golive #511 items 2 & 3)', () => {
    it('formats the line summary and requires a reason before enabling submit', () => {
        const dlg = Object.create(MJOConcessionRequestDialogComponent.prototype) as MJOConcessionRequestDialogComponent;
        Object.assign(dlg as object, {
            Target: {
                OrderHeaderID: ORDER_ID,
                OrderNumber: 'ORD-004925',
                Line: savedLine2,
                ProductName: 'Skip Analyst',
                DeliveryForm: 'Price',
            },
            Preview: {
                SummaryLine: 'Line 2 — Skip Analyst — $90,000.00, list $120,000.00',
                DeliveryForm: 'Price',
                ComputedValue: 30000,
                CumulativeShare: 0.167,
                Outcome: 'auto_approved_authority',
                Message: 'Your sales authority covers this; it will be approved when you save.',
                ApproverLabel: null,
                Breaches: [],
            },
            Loading: false,
            Saving: false,
            ReasonCategory: 'Retention',
            Reason: '',
        });

        expect(dlg.LineSummary).toBe('Line 2 — Skip Analyst — $90,000.00, list $120,000.00');
        expect(dlg.ShareText).toBe('16.7% of order');
        expect(dlg.SubmitLabel).toBe('Save & approve');
        expect(dlg.CanSubmit).toBe(false);

        dlg.Reason = 'Signed annual contract rate';
        expect(dlg.CanSubmit).toBe(true);
    });
});

describe('MJOOrderConcessionsPanelComponent (golive #511 item 4)', () => {
    it('shows line label, approval status, and Approve/Decline for an eligible approver', () => {
        const panel = Object.create(MJOOrderConcessionsPanelComponent.prototype) as MJOOrderConcessionsPanelComponent;
        const pending = {
            ID: 'c1',
            OrderLineID: LINE_2_ID,
            DeliveryForm: 'Price',
            ComputedValue: 30000,
            Status: 'Pending',
            ReasonCategory: 'Retention',
            Reason: 'Contract rate',
            RequestedByUserID: 'u-rep',
            RequestedByUser: 'Andrew',
            SalesRuleID: RULE_EXEC,
        } as unknown as mjBizAppsOrdersOrderConcessionEntity;

        Object.assign(panel as object, {
            Concessions: [pending],
            Lines: [savedLine2],
            ProductNames: new Map([[PROD_SKIP, 'Skip Analyst']]),
            SalesRules: new Map([
                [RULE_EXEC, { ApprovalRequiredRoleID: ROLE_CFO, ApprovalRequiredRoleName: 'CFO', RequiresDecisionWithinAuthority: false }],
            ]),
            CurrentUserID: 'u-cfo',
            CurrentUserRoleIDs: new Set([ROLE_CFO]),
            SelfApprovalEscalationTargets: [],
        });

        panel.ngOnChanges({});
        expect(panel.Rows).toHaveLength(1);
        expect(panel.Rows[0]).toMatchObject({
            LineLabel: 'Line 2 — Skip Analyst',
            Kind: 'Price',
            ValueLabel: '$30,000.00',
            Status: 'Pending',
            CanDecide: true,
            CanWithdraw: false,
        });
        expect(panel.Rows[0].DetailText).toContain('Waiting on CFO');
    });
});

describe('BizAppsOrderConcessionFormComponent (golive #511 item 5)', () => {
    it('shows formatted line label instead of GUID and updates record.OrderLineID on pick', () => {
        const form = Object.create(BizAppsOrderConcessionFormComponent.prototype) as BizAppsOrderConcessionFormComponent;
        const record = { OrderHeaderID: ORDER_ID, OrderLineID: LINE_2_ID as string | null };
        Object.assign(form as object, {
            record,
            EditMode: true,
            cdr: { markForCheck: () => undefined },
            LineOptions: [{ ID: LINE_2_ID, LineNumber: 2, Label: 'Line 2 — Skip Analyst — $90,000.00' }],
        });

        expect(form.SelectedLineLabel).toBe('Line 2 — Skip Analyst — $90,000.00');
        expect(form.IsLineSelected(LINE_2_ID.toUpperCase())).toBe(true);

        form.OnLinePicked('');
        expect(record.OrderLineID).toBeNull();

        form.OnLinePicked(LINE_2_ID);
        expect(record.OrderLineID).toBe(LINE_2_ID);
    });
});
