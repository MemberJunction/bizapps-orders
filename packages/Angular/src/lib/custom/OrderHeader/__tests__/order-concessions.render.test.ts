// @vitest-environment jsdom
/**
 * Requesting, deciding and listing concessions on the order form (golive #511), by the clicks that do it: the
 * request dialog and the concessions panel through their real templates, and the order form's reads behind them.
 */
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { PreviewLineConcessionInput, mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';

interface SavedRow extends Record<string, unknown> {
    Status: string;
}
type ViewAnswer = { Success: boolean; ErrorMessage?: string; Results?: unknown[] };

const mocks = vi.hoisted(() => ({
    /** Every concession written, as it stood when saved. */
    saved: [] as Record<string, unknown>[],
    saveError: null as string | null,
    previewInputs: [] as unknown[],
    preview: {} as object | Error,
    targets: [] as string[] | Error,
    concessions: { Success: true, Results: [] } as { Success: boolean; ErrorMessage?: string; Results?: unknown[] },
    rulesError: null as string | null,
    views: 0,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class FakeMetadata {
        public static Provider = {};
        public CurrentUser = { ID: 'u-rep', UserRoles: [{ RoleID: 'role-cfo' }] };
        public async GetEntityObject() {
            const row: Record<string, unknown> = {
                LatestResult: { CompleteMessage: mocks.saveError },
                Load: async (id: string) => {
                    row.ID = id;
                    return true;
                },
                Save: async () => {
                    if (mocks.saveError) return false;
                    const { LatestResult: _result, Load: _load, Save: _save, ...values } = row;
                    mocks.saved.push(values);
                    return true;
                },
            };
            return row;
        }
    }
    class FakeRunView {
        public async RunView(): Promise<ViewAnswer> {
            mocks.views++;
            return mocks.concessions;
        }
    }
    return { ...actual, Metadata: FakeMetadata, RunView: FakeRunView };
});
vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@mj-biz-apps/orders-entities')>()),
    ProductRequiresSaleApproval: () => false,
    PreviewLineConcession: async (input: unknown) => {
        mocks.previewInputs.push(input);
        if (mocks.preview instanceof Error) throw mocks.preview;
        return mocks.preview;
    },
    LoadSalesRulesForConcessions: async () => {
        if (mocks.rulesError) throw new Error(mocks.rulesError);
        return new Map([['rule-1', { ApprovalRequiredRoleID: 'role-cfo', ApprovalRequiredRoleName: 'CFO' }]]);
    },
}));
vi.mock('../concession-escalation-setting', () => ({
    LoadConcessionEscalationTargets: async () => {
        if (mocks.targets instanceof Error) throw mocks.targets;
        return mocks.targets;
    },
}));

import { MJOConcessionRequestDialogComponent } from '../concession-request-dialog.component';
import { MJOOrderConcessionsPanelComponent } from '../order-concessions-panel.component';
import { BizAppsOrderHeaderFormComponent } from '../order-header-form.component';

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const LINE = {
    ID: '22222222-2222-4222-8222-222222222222',
    IsSaved: true,
    LineNumber: 2,
    ProductID: '33333333-3333-4333-8333-333333333333',
    Quantity: 1,
    UnitPrice: 90000,
    LineTotalNet: 90000,
} as unknown as mjBizAppsOrdersOrderLineEntity;

const PREVIEW = {
    SummaryLine: 'Line 2 — Skip Analyst — $90,000.00, list $120,000.00',
    DeliveryForm: 'Scope',
    ComputedValue: 30000,
    CumulativeShare: 0.25,
    Outcome: 'needs_approval',
    Message: 'This needs approval from CFO.',
    ApproverLabel: 'CFO',
    Breaches: [],
};

beforeAll(() => {
    getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
});
beforeEach(() => {
    Object.assign(mocks, {
        saved: [],
        saveError: null,
        previewInputs: [],
        preview: PREVIEW,
        targets: [],
        concessions: { Success: true, Results: [] },
        rulesError: null,
        views: 0,
    });
    TestBed.resetTestingModule();
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection()] });
});

/** The rendered component, with its buttons by the words on them. */
function mount<T extends object>(type: new () => T, inputs: object) {
    const fixture = TestBed.createComponent(type);
    for (const [name, value] of Object.entries(inputs)) fixture.componentRef.setInput(name, value);
    const el = fixture.nativeElement as HTMLElement;
    const settle = async () => {
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();
    };
    const button = (text: string) => [...el.querySelectorAll('button')].find((b) => b.textContent?.trim() === text);
    return {
        instance: fixture.componentInstance,
        text: () => (el.textContent ?? '').replace(/\s+/g, ' '),
        button,
        async click(text: string) {
            const found = button(text);
            if (!found) throw new Error(`No "${text}" button in: ${el.textContent}`);
            found.click();
            await settle();
        },
        async type(selector: string, value: string) {
            const box = el.querySelector(selector) as HTMLInputElement;
            box.value = value;
            box.dispatchEvent(new Event('input'));
            box.dispatchEvent(new Event('change'));
            await settle();
        },
        settle,
    };
}

describe('the request dialog', () => {
    async function open() {
        const dialog = mount(MJOConcessionRequestDialogComponent, {
            Target: { OrderHeaderID: ORDER_ID, OrderNumber: 'ORD-004925', Line: LINE, ProductName: 'Skip Analyst', DeliveryForm: 'Price' },
        });
        const emitted = vi.fn();
        dialog.instance.Saved.subscribe(emitted);
        await dialog.settle();
        return { dialog, emitted };
    }

    it('records the line, the form the preview found and the reason, once a reason is given', async () => {
        const { dialog, emitted } = await open();
        expect(dialog.text()).toContain(PREVIEW.SummaryLine);
        expect(dialog.text()).toContain('25.0% of order');
        expect(dialog.button('Request concession')!.disabled).toBe(true);

        await dialog.type('select', 'Retention');
        await dialog.type('textarea', '  Contract rate ');
        await dialog.click('Request concession');
        expect(mocks.saved).toEqual([
            { OrderHeaderID: ORDER_ID, OrderLineID: LINE.ID, DeliveryForm: 'Scope', ReasonCategory: 'Retention', Reason: 'Contract rate' },
        ]);
        expect(emitted).toHaveBeenCalledTimes(1);
    });

    it("shows the server's refusal and stays open", async () => {
        mocks.saveError = 'Line 2 already has an approved concession.';
        const { dialog, emitted } = await open();
        await dialog.type('textarea', 'Contract rate');
        await dialog.click('Request concession');

        expect(dialog.text()).toContain(mocks.saveError);
        expect(emitted).not.toHaveBeenCalled();
        expect(dialog.button('Request concession')!.disabled).toBe(false);
    });

    it('previews with the escalation setting as it reads when the dialog opens', async () => {
        mocks.targets = ['CompanyCFO'];
        await open();
        expect(mocks.previewInputs).toHaveLength(1);
        expect((mocks.previewInputs[0] as PreviewLineConcessionInput).SelfApprovalEscalationTargets).toEqual(['CompanyCFO']);
    });

    it('promises nothing when that setting cannot be read, and still lets the request through', async () => {
        mocks.targets = new Error('No read permission');
        mocks.preview = { ...PREVIEW, Outcome: 'auto_approved_role', Message: 'Your CFO role covers this; it will be approved when you save.' };
        const { dialog } = await open();

        expect(mocks.previewInputs).toEqual([]);
        expect(dialog.text()).not.toContain('will be approved when you save');
        expect(dialog.text()).toContain('Could not preview approval routing (No read permission)');
        await dialog.type('textarea', 'Contract rate');
        expect(dialog.button('Request concession')!.disabled).toBe(false);
    });

    it('cannot be submitted when the preview says the server would refuse it', async () => {
        mocks.preview = { ...PREVIEW, Outcome: 'blocked', Message: 'nobody could approve it' };
        const { dialog } = await open();
        await dialog.type('textarea', 'Contract rate');
        expect(dialog.text()).toContain('nobody could approve it');
        expect(dialog.button('Request concession')!.disabled).toBe(true);
    });
});

describe('the concessions panel', () => {
    const row = (over: object = {}) => ({
        ID: 'C1',
        OrderLineID: LINE.ID,
        DeliveryForm: 'Price',
        ComputedValue: 30000,
        Status: 'Pending',
        ReasonCategory: 'Retention',
        Reason: 'Contract rate',
        RequestedByUserID: 'u-rep',
        SalesRuleID: 'rule-1',
        ...over,
    });
    async function panelFor(CurrentUserID: string, concession: object = {}, inputs: object = {}) {
        const panel = mount(MJOOrderConcessionsPanelComponent, {
            Concessions: [row(concession)],
            Lines: [LINE],
            SalesRules: new Map([['rule-1', { ApprovalRequiredRoleID: 'role-cfo', ApprovalRequiredRoleName: 'CFO' }]]),
            CurrentUserID,
            CurrentUserRoleIDs: new Set(CurrentUserID === 'u-cfo' ? ['role-cfo'] : []),
            OrderIsEditable: true,
            ...inputs,
        });
        const changed = vi.fn();
        panel.instance.Changed.subscribe(changed);
        await panel.settle();
        return { panel, changed };
    }

    it('approves in one click', async () => {
        const { panel, changed } = await panelFor('u-cfo');
        await panel.click('Approve');
        expect(mocks.saved).toEqual([{ ID: 'C1', Status: 'Approved' }]);
        expect(changed).toHaveBeenCalledTimes(1);
    });

    it('declines with the note given, after a second click', async () => {
        const { panel, changed } = await panelFor('u-cfo');
        await panel.click('Decline');
        expect(mocks.saved).toEqual([]);
        await panel.type('input', ' Too deep ');
        await panel.click('Confirm decline');
        expect(mocks.saved).toEqual([{ ID: 'C1', Status: 'Rejected', DecisionNotes: 'Too deep' }]);
        expect(changed).toHaveBeenCalledTimes(1);
    });

    it.each([
        ['Approved', 'Withdraw this approval? The line will need a new request.'],
        ['Pending', 'Withdraw this request?'],
    ])('asks before withdrawing one that is %s', async (Status, question) => {
        const { panel, changed } = await panelFor('u-rep', { Status });
        await panel.click('Withdraw');
        expect(panel.text()).toContain(question);
        expect(mocks.saved).toEqual([]);

        await panel.click('Cancel');
        expect(panel.text()).not.toContain(question);
        expect(changed).not.toHaveBeenCalled();

        await panel.click('Withdraw');
        await panel.click('Confirm withdraw');
        expect(mocks.saved).toEqual([{ ID: 'C1', Status: 'Withdrawn' }]);
        expect(changed).toHaveBeenCalledTimes(1);
    });

    it("shows the server's refusal and changes nothing", async () => {
        mocks.saveError = 'Another approver needs to decide it.';
        const { panel, changed } = await panelFor('u-cfo');
        await panel.click('Approve');
        expect(panel.text()).toContain(mocks.saveError);
        expect(changed).not.toHaveBeenCalled();
    });

    it('says why an edit to the line withdrew one', async () => {
        const DecisionNotes = 'Withdrawn because line 2 was edited: it no longer gives anything away.';
        const { panel } = await panelFor('u-rep', { Status: 'Withdrawn', DecisionNotes });
        expect(panel.text()).toContain(DecisionNotes);
    });

    it('shows why there is nothing to list when the read failed', async () => {
        const { panel } = await panelFor('u-rep', {}, { Concessions: [], LoadError: 'could not be read: timeout' });
        expect(panel.text()).toContain('could not be read: timeout');
        expect(panel.text()).not.toContain('Actions');
    });
});

describe("the order form's list of concessions", () => {
    interface ConcessionForm {
        OrderConcessions: unknown[];
        ConcessionListError: string | null;
        ConcessionSalesRules: Map<string, unknown>;
        loadOrderConcessions(): Promise<void>;
        watchRecordForReadiness(): void;
        SaveRecord(stop: boolean): Promise<boolean>;
        RefreshRecord(): Promise<boolean>;
    }
    function orderForm() {
        let onEvent: (event: { type: string }) => void = () => undefined;
        const form = Object.assign(Object.create(BizAppsOrderHeaderFormComponent.prototype) as object, {
            record: {
                ID: ORDER_ID,
                IsSaved: true,
                Status: 'Draft',
                Lines: { Items: [] },
                RegisterEventHandler: (handler: typeof onEvent) => {
                    onEvent = handler;
                    return { unsubscribe: () => undefined };
                },
            },
            concessionsSeq: 0,
            concessionsReload: null,
            recordEvents: null,
            OrderConcessions: [],
            ConcessionListError: null,
            cdr: { detectChanges: () => undefined },
            loadInstalments: async () => undefined,
            RefreshConfirmReadiness: async () => undefined,
        }) as unknown as ConcessionForm;
        form.watchRecordForReadiness();
        return { form, emit: (type: string) => onEvent({ type }) };
    }
    const concession: SavedRow = { ID: 'C1', OrderHeaderID: ORDER_ID, Status: 'Pending', SalesRuleID: 'rule-1' };

    it('lists them with the rules that say who approves', async () => {
        mocks.concessions = { Success: true, Results: [concession] };
        const { form } = orderForm();
        await form.loadOrderConcessions();
        expect(form.OrderConcessions).toEqual([concession]);
        expect(form.ConcessionSalesRules.size).toBe(1);
        expect(form.ConcessionListError).toBeNull();
    });

    it('says the read failed instead of showing an order with none, until a read works', async () => {
        mocks.concessions = { Success: false, ErrorMessage: 'timeout' };
        const { form } = orderForm();
        await form.loadOrderConcessions();
        expect(form.ConcessionListError).toBe("This order's concessions could not be read: timeout");

        mocks.concessions = { Success: true, Results: [] };
        await form.loadOrderConcessions();
        expect(form.ConcessionListError).toBeNull();
    });

    it('keeps the list and says so when who approves cannot be read', async () => {
        mocks.concessions = { Success: true, Results: [concession] };
        mocks.rulesError = 'timeout';
        const { form } = orderForm();
        await form.loadOrderConcessions();
        expect(form.OrderConcessions).toEqual([concession]);
        expect(form.ConcessionListError).toContain('Approve and Decline are not shown: timeout');
    });

    describe('reads them once', () => {
        const base = Object.getPrototypeOf(BizAppsOrderHeaderFormComponent.prototype) as {
            SaveRecord(stop: boolean): Promise<boolean>;
            RefreshRecord(): Promise<boolean>;
        };

        it.each(['SaveRecord', 'RefreshRecord'] as const)('after %s, whatever events it raises', async (method) => {
            const { form, emit } = orderForm();
            const spy = vi.spyOn(base, method).mockImplementation(async () => {
                emit('save');
                emit('load_complete');
                expect(mocks.views).toBe(0);
                return true;
            });
            expect(await form[method](true)).toBe(true);
            expect(mocks.views).toBe(1);
            spy.mockRestore();
        });

        it('when the header saved and the rest did not, and not at all when nothing did', async () => {
            const { form, emit } = orderForm();
            const spy = vi.spyOn(base, 'SaveRecord').mockResolvedValue(false);
            expect(await form.SaveRecord(true)).toBe(false);
            expect(mocks.views).toBe(0);

            spy.mockImplementation(async () => {
                emit('save');
                return false;
            });
            await form.SaveRecord(true);
            expect(mocks.views).toBe(1);
            spy.mockRestore();
        });

        it('for a save made outside the form', () => {
            const { emit } = orderForm();
            emit('save');
            expect(mocks.views).toBe(1);
        });
    });
});
