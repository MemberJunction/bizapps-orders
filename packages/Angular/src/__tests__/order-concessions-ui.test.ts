import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { CompositeKey, type IMetadataProvider } from '@memberjunction/core';
import type { mjBizAppsOrdersOrderConcessionEntity, mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';

const mocks = vi.hoisted(() => ({
    setting: undefined as string | undefined,
    settingsFail: false,
    asked: [] as Array<[string, string | undefined]>,
    saleApproval: false,
}));
vi.mock('@memberjunction/core-entities', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/core-entities')>()),
    ApplicationSettingEngine: {
        Instance: {
            Config: async () => {
                if (mocks.settingsFail) throw new Error('No read permission on MJ: Application Settings');
            },
            GetSetting: (name: string, applicationID?: string) => {
                mocks.asked.push([name, applicationID]);
                return mocks.setting;
            },
        },
    },
}));
vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@mj-biz-apps/orders-entities')>()),
    ProductRequiresSaleApproval: () => mocks.saleApproval,
}));

import { LoadConcessionEscalationTargets } from '../lib/custom/OrderHeader/concession-escalation-setting';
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

beforeEach(() => {
    Object.assign(mocks, { setting: undefined, settingsFail: false, asked: [], saleApproval: false });
});

describe('Order form ConcessionTargetFor (golive #511 item 1)', () => {
    const PRICE_BLOCKER =
        'Line 2 is priced 30000.00 below its engine price of 120000.00 with no approved Price concession recorded for it.';

    function orderForm(over: object = {}, record: object = {}): BizAppsOrderHeaderFormComponent {
        const form = Object.create(BizAppsOrderHeaderFormComponent.prototype) as BizAppsOrderHeaderFormComponent;
        return Object.assign(form as object, {
            record: { ID: ORDER_ID, OrderNumber: 'ORD-004925', IsSaved: true, Dirty: false, Status: 'Draft', Lines: { Items: [savedLine2] }, ...record },
            ConcessionProductNames: new Map([[PROD_SKIP, 'Skip Analyst']]),
            OrderConcessions: [],
            ConcessionDialogTarget: null,
            ...over,
        }) as BizAppsOrderHeaderFormComponent;
    }

    it('maps a line-level Price or Scope blocker to the matching saved line', () => {
        const form = orderForm();
        const target = form.ConcessionTargetFor(PRICE_BLOCKER);
        expect(target).toEqual({
            OrderHeaderID: ORDER_ID,
            OrderNumber: 'ORD-004925',
            Line: savedLine2,
            ProductName: 'Skip Analyst',
            DeliveryForm: 'Price',
        });

        expect(form.ConcessionTargetFor('A price concession worth 30000.00 (other) is awaiting approval.')).toBeNull();
    });

    it('offers no second request while one is Pending on the line, and offers it again once decided', () => {
        const withConcession = (Status: string, over: object = {}) =>
            orderForm({ OrderConcessions: [{ Status, DeliveryForm: 'Price', OrderLineID: LINE_2_ID.toUpperCase(), ...over }] });
        expect(withConcession('Pending').ConcessionTargetFor(PRICE_BLOCKER)).toBeNull();
        expect(withConcession('Rejected').ConcessionTargetFor(PRICE_BLOCKER)).not.toBeNull();
        expect(withConcession('Pending', { OrderLineID: ORDER_ID }).ConcessionTargetFor(PRICE_BLOCKER)).not.toBeNull();
        expect(withConcession('Pending', { DeliveryForm: 'Seats' }).ConcessionTargetFor(PRICE_BLOCKER)).not.toBeNull();
    });

    it('opens the dialog only when the order has no unsaved edits, which the server would not see', () => {
        const edited = orderForm({}, { Dirty: true });
        edited.OpenConcessionDialog(edited.ConcessionTargetFor(PRICE_BLOCKER)!);
        expect(edited.ConcessionRequestNeedsSave).toBe(true);
        expect(edited.ConcessionDialogTarget).toBeNull();

        const saved = orderForm();
        saved.OpenConcessionDialog(saved.ConcessionTargetFor(PRICE_BLOCKER)!);
        expect(saved.ConcessionRequestNeedsSave).toBe(false);
        expect(saved.ConcessionDialogTarget).toMatchObject({ Line: savedLine2 });
    });

    it('disables the button on unsaved edits, and hands the panel who decides and whether the order is a draft', () => {
        const html = readFileSync(resolve(__dirname, '../lib/custom/OrderHeader/order-header-form.component.html'), 'utf8');
        expect(html).toMatch(/\[disabled\]="ConcessionRequestNeedsSave"[^>]*\(click\)="OpenConcessionDialog\(target\)"/);
        expect(html).toMatch(/<mjo-order-concessions-panel[^>]*\[Escalations\]="ConcessionEscalations"[^>]*\[OrderIsEditable\]="OrderIsEditable"/);
        // A failed read has to reach the screen when there is no row to list.
        expect(html).toMatch(/OrderConcessions\.length > 0 \|\| ConcessionListError[\s\S]*<mjo-order-concessions-panel[^>]*\[LoadError\]="ConcessionListError"/);
        expect(orderForm().OrderIsEditable).toBe(true);
        expect(orderForm({}, { Status: 'Confirmed' }).OrderIsEditable).toBe(false);
    });
});

describe('LoadConcessionEscalationTargets', () => {
    const provider = { CurrentUser: {}, Applications: [{ ID: 'app-orders', Name: '__mj_BizAppsOrders' }] } as unknown as IMetadataProvider;

    it('reads the Orders application setting, as the server does', async () => {
        mocks.setting = ' CompanyCFO, Finance Director ,';
        expect(await LoadConcessionEscalationTargets(provider)).toEqual(['CompanyCFO', 'Finance Director']);
        expect(mocks.asked).toEqual([['ConcessionSelfApprovalEscalation', 'app-orders']]);
    });

    it('is empty when unset, and throws when the settings cannot be loaded', async () => {
        expect(await LoadConcessionEscalationTargets(provider)).toEqual([]);
        mocks.settingsFail = true;
        await expect(LoadConcessionEscalationTargets(provider)).rejects.toThrow(/No read permission/);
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
    /** The panel's one row, as `user` sees it. */
    function rowFor(user: { ID: string; Roles?: string[] }, concession: object = {}, inputs: object = {}) {
        const panel = Object.create(MJOOrderConcessionsPanelComponent.prototype) as MJOOrderConcessionsPanelComponent;
        Object.assign(panel as object, {
            Concessions: [
                {
                    ID: 'C1',
                    OrderLineID: LINE_2_ID,
                    DeliveryForm: 'Price',
                    ComputedValue: 30000,
                    Status: 'Pending',
                    ReasonCategory: 'Retention',
                    Reason: 'Contract rate',
                    RequestedByUserID: 'u-rep',
                    RequestedByUser: 'Andrew',
                    SalesRuleID: RULE_EXEC,
                    ...concession,
                } as unknown as mjBizAppsOrdersOrderConcessionEntity,
            ],
            Lines: [savedLine2],
            ProductNames: new Map([[PROD_SKIP, 'Skip Analyst']]),
            SalesRules: new Map([
                [RULE_EXEC, { ApprovalRequiredRoleID: ROLE_CFO, ApprovalRequiredRoleName: 'CFO', RequiresDecisionWithinAuthority: false }],
            ]),
            CurrentUserID: user.ID,
            CurrentUserRoleIDs: new Set(user.Roles ?? []),
            Escalations: new Map(),
            OrderIsEditable: true,
            ...inputs,
        });
        panel.ngOnChanges({});
        expect(panel.Rows).toHaveLength(1);
        return panel.Rows[0];
    }

    it('shows line label, approval status, and Approve/Decline for an eligible approver', () => {
        const row = rowFor({ ID: 'u-cfo', Roles: [ROLE_CFO] });
        expect(row).toMatchObject({
            LineLabel: 'Line 2 — Skip Analyst',
            Kind: 'Price',
            ValueLabel: '$30,000.00',
            Status: 'Pending',
            CanDecide: true,
            CanWithdraw: false,
        });
        expect(row.DetailText).toContain('Waiting on CFO');
    });

    it('gives an escalated decision to the person it names, not to the other holders of the role', () => {
        const inputs = { Escalations: new Map([['c1', { Target: 'CompanyCFO', UserIDs: ['u-company-cfo'] }]]) };
        const named = rowFor({ ID: 'u-company-cfo' }, {}, inputs);
        expect(named.CanDecide).toBe(true);
        expect(named.DetailText).toContain("Waiting on the company's CFO approver");
        expect(rowFor({ ID: 'u-other-holder', Roles: [ROLE_CFO] }, {}, inputs).CanDecide).toBe(false);
    });

    it('lets the requester withdraw an approved concession while the order is a draft', () => {
        const approved = { Status: 'Approved' };
        expect(rowFor({ ID: 'u-rep' }, approved)).toMatchObject({ CanDecide: false, CanWithdraw: true });
        expect(rowFor({ ID: 'u-rep' }, approved, { OrderIsEditable: false }).CanWithdraw).toBe(false);
    });

    it('does not let a requester who holds the role decide one on a product that always needs approval', () => {
        const requester = { ID: 'u-rep', Roles: [ROLE_CFO] };
        expect(rowFor(requester).CanDecide).toBe(true);
        mocks.saleApproval = true;
        expect(rowFor(requester).CanDecide).toBe(false);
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

    it('opens the picked line with a real CompositeKey, since Explorer calls ToURLSegment() on it', () => {
        const form = Object.create(BizAppsOrderConcessionFormComponent.prototype) as BizAppsOrderConcessionFormComponent;
        const navigate = vi.fn();
        Object.assign(form as object, {
            record: { OrderHeaderID: ORDER_ID, OrderLineID: LINE_2_ID },
            OnFormNavigate: navigate,
        });

        form.OpenSelectedLine();

        expect(navigate).toHaveBeenCalledTimes(1);
        const event = navigate.mock.calls[0][0] as { Kind: string; EntityName: string; PrimaryKey: CompositeKey };
        expect(event.Kind).toBe('record');
        expect(event.EntityName).toBe('MJ_BizApps_Orders: Order Lines');
        expect(event.PrimaryKey).toBeInstanceOf(CompositeKey);
        expect(event.PrimaryKey.ToURLSegment()).toContain(LINE_2_ID);
    });

    it('does nothing when no line is picked', () => {
        const form = Object.create(BizAppsOrderConcessionFormComponent.prototype) as BizAppsOrderConcessionFormComponent;
        const navigate = vi.fn();
        Object.assign(form as object, { record: { OrderHeaderID: ORDER_ID, OrderLineID: null }, OnFormNavigate: navigate });

        form.OpenSelectedLine();

        expect(navigate).not.toHaveBeenCalled();
    });
});
