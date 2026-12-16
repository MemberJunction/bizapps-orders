/**
 * The concession preview and the escalation, over the reads they make (golive #511). The preview has to
 * come to the value, the tier and the approver the server does when the concession is saved.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

const mocks = vi.hoisted(() => ({
    standing: null as { EngineUnitPrice: number | null; IsEnginePrice: boolean; IsNamedListPick: boolean } | null,
    requiresSaleApproval: false,
}));

vi.mock('../pricing/linePriceContext.js', () => ({ ResolveLinePriceStanding: async () => mocks.standing }));
vi.mock('../pricing/OrdersEngine.js', () => ({
    LoadOrdersEngine: async () => undefined,
    OrdersEngine: {
        Instance: {
            ProductByID: () => ({ Name: 'Skip Analyst', ProductTypeID: null, ProductCategoryID: null, RequiresSaleApproval: mocks.requiresSaleApproval }),
            ProductCategoryByID: () => undefined,
            ProductTypeByID: () => undefined,
        },
    },
}));

const { LoadConcessionEscalations, LoadSalesRulesForConcessions, PreviewLineConcession } = await import('../pricing/concessionPreview.js');

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const LINE_ID = '22222222-2222-4222-8222-222222222222';
const PRODUCT_ID = '33333333-3333-4333-8333-333333333333';
const COMPANY_ID = '66666666-6666-4666-8666-666666666666';
const ROLE_DIRECTOR = '44444444-4444-4444-8444-444444444441';
const ROLE_EXEC = '44444444-4444-4444-8444-444444444442';
const REP = '55555555-5555-4555-8555-555555555551';
const COMPANY_CFO = '55555555-5555-4555-8555-555555555552';
const APPROVER = '55555555-5555-4555-8555-555555555553';

const CONCESSIONS = 'MJ_BizApps_Orders: Order Concessions';
const LINES = 'MJ_BizApps_Orders: Order Lines';
const ADJUSTMENTS = 'MJ_BizApps_Orders: Order Adjustments';
const RULES = 'MJ_BizApps_Orders: Sales Rules';

const tier = (over: object) => ({
    MinConcessionPctOfContract: null,
    MinTermExtensionDays: null,
    RequiresDecisionWithinAuthority: false,
    ...over,
});

/** Rows by entity; an Error for an entity makes its read fail. Records each call. */
function providerWith(rows: Record<string, unknown[] | Error>) {
    const calls: { Batch: string[][]; Single: string[] } = { Batch: [], Single: [] };
    const answer = (name: string) => {
        const found = rows[name] ?? [];
        return found instanceof Error ? { Success: false, ErrorMessage: found.message, Results: [] } : { Success: true, Results: found };
    };
    const provider = {
        EntityByName: () => ({}),
        RunView: async (params: { EntityName: string }) => {
            calls.Single.push(params.EntityName);
            return answer(params.EntityName);
        },
        RunViews: async (params: { EntityName: string }[]) => {
            calls.Batch.push(params.map((p) => p.EntityName));
            return params.map((p) => answer(p.EntityName));
        },
    };
    return { provider: provider as unknown as IMetadataProvider, calls };
}

const orderRows = (): Record<string, unknown[] | Error> => ({
    'MJ: User Roles': [{ ID: 'ur-2', UserID: APPROVER }],
    'MJ: Users': [{ ID: APPROVER }],
    [LINES]: [{ ID: LINE_ID, ProductID: PRODUCT_ID, ParentOrderLineID: null, ReversesOrderLineID: null, Quantity: 1, UnitPrice: 90000, ProductPriceID: null }],
    [RULES]: [
        tier({ ID: 'r1', Name: 'Director', ApprovalRequiredRoleID: ROLE_DIRECTOR, ApprovalRequiredRole: 'Sales Director', ConcessionTier: 1, MinConcessionValue: null }),
        tier({ ID: 'r2', Name: 'Executive', ApprovalRequiredRoleID: ROLE_EXEC, ApprovalRequiredRole: 'CFO', ConcessionTier: 2, MinConcessionValue: 25000 }),
    ],
});

const userHolding = (...roles: string[]) => ({ ID: REP, UserRoles: roles.map((RoleID) => ({ RoleID })) }) as unknown as UserInfo;

const line = {
    OrderHeaderID: ORDER_ID,
    OrderLineID: LINE_ID,
    LineNumber: 2,
    ProductID: PRODUCT_ID,
    Quantity: 1,
    UnitPrice: 90000,
    ProductPriceID: null,
    DiscountPct: 0,
    DiscountAmount: 0,
};

beforeEach(() => {
    mocks.standing = { EngineUnitPrice: 120000, IsEnginePrice: false, IsNamedListPick: false };
    mocks.requiresSaleApproval = false;
});

describe('PreviewLineConcession', () => {
    it('values the line against its engine price and names the tier, in one batch of reads', async () => {
        const { provider, calls } = providerWith(orderRows());
        const preview = await PreviewLineConcession(line, provider, userHolding());

        expect(preview).toMatchObject({
            DeliveryForm: 'Price',
            ComputedValue: 30000,
            CatalogTotal: 120000,
            CumulativeShare: 0.25,
            Outcome: 'needs_approval',
            ApproverLabel: 'CFO',
        });
        expect(calls.Batch).toHaveLength(1);
        // Then who holds the role it names.
        expect(calls.Single).toEqual(['MJ: User Roles', 'MJ: Users']);
    });

    it.each([
        ['nobody holds the role', [], []],
        ['only the requester holds it', [{ ID: 'ur-1', UserID: REP }], [{ ID: REP.toUpperCase() }]],
    ])('is blocked when %s, as the server would refuse the request', async (_label, roles, users) => {
        const { provider } = providerWith({ ...orderRows(), 'MJ: User Roles': roles, 'MJ: Users': users });
        const preview = await PreviewLineConcession(line, provider, userHolding());
        expect(preview).toMatchObject({ Outcome: 'blocked', ComputedValue: 30000, ApproverLabel: null });
        expect(preview.Message).toContain('needs approval from CFO, and no active user other than you holds that role');
    });

    it('is blocked for a sole role holder whose product always needs approval', async () => {
        mocks.requiresSaleApproval = true;
        const { provider } = providerWith({ ...orderRows(), 'MJ: User Roles': [{ ID: 'ur-1', UserID: REP }], 'MJ: Users': [{ ID: REP }] });
        expect((await PreviewLineConcession(line, provider, userHolding(ROLE_EXEC))).Outcome).toBe('blocked');
    });

    it("needs nobody else when the requester's own role approves it", async () => {
        const { provider, calls } = providerWith({ ...orderRows(), 'MJ: User Roles': [] });
        expect((await PreviewLineConcession(line, provider, userHolding(ROLE_EXEC))).Outcome).toBe('auto_approved_role');
        expect(calls.Single).toEqual([]);
    });

    it('adds a manual discount held for approval', async () => {
        const { provider } = providerWith({ ...orderRows(), [ADJUSTMENTS]: [{ Amount: 5000 }] });
        expect(await PreviewLineConcession(line, provider, userHolding())).toMatchObject({ ComputedValue: 35000, HeldDiscount: 5000 });
    });

    it('values a product that always needs approval and has no engine price at its net amount', async () => {
        mocks.standing = null;
        mocks.requiresSaleApproval = true;
        const { provider } = providerWith(orderRows());
        const preview = await PreviewLineConcession({ ...line, DiscountAmount: 2000 }, provider, userHolding());

        // $0.00 here would have named the Sales Director, the lowest tier.
        expect(preview).toMatchObject({ ComputedValue: 88000, Percent: null, Outcome: 'needs_approval', ApproverLabel: 'CFO' });
    });

    it.each([
        ['Approved', 'an approved'],
        ['Pending', 'a pending'],
    ])('says so when the line already has a %s concession, which the server would keep', async (Status, words) => {
        const messageFor = async (requester: object) => {
            const { provider } = providerWith({
                ...orderRows(),
                [CONCESSIONS]: [{ Status, DeliveryForm: 'Price', ComputedValue: 20000, OrderLineID: LINE_ID, NewAmount: null, ...requester }],
            });
            const preview = await PreviewLineConcession(line, provider, userHolding());
            expect(preview.Outcome).toBe('blocked');
            return preview.Message;
        };

        const already = `already has ${words} concession worth $20,000.00.`;
        expect(await messageFor({ RequestedByUserID: REP.toUpperCase() })).toContain(`${already} Withdraw it under Concessions`);
        // Only the requester is offered Withdraw on the order form.
        expect(await messageFor({ RequestedByUserID: APPROVER, RequestedByUser: 'Andrew' })).toContain(`${already} Ask Andrew to withdraw it`);
        expect(await messageFor({ RequestedByUserID: APPROVER, RequestedByUser: null })).toContain('Ask the person who requested it');
    });

    it('says so when the line gives nothing away', async () => {
        mocks.standing = { EngineUnitPrice: 90000, IsEnginePrice: true, IsNamedListPick: false };
        const preview = await PreviewLineConcession(line, providerWith(orderRows()).provider, userHolding());
        expect(preview).toMatchObject({ Outcome: 'blocked', ComputedValue: 0 });
        expect(preview.Message).toContain('there is no concession on it to request');
    });

    it.each([ADJUSTMENTS, LINES, CONCESSIONS, RULES, 'MJ: User Roles'])('throws rather than guess when %s cannot be read', async (entity) => {
        const { provider } = providerWith({ ...orderRows(), [entity]: new Error('timeout') });
        await expect(PreviewLineConcession(line, provider, userHolding())).rejects.toThrow(/failed: timeout/);
    });

    it("names who decides the requester's own concession when it escalates", async () => {
        const { provider } = providerWith({ ...orderRows(), ...escalationRows() });
        const preview = await PreviewLineConcession({ ...line, SelfApprovalEscalationTargets: ['CompanyCFO'] }, provider, userHolding(ROLE_EXEC));
        expect(preview).toMatchObject({ Outcome: 'needs_approval', ApproverLabel: "the company's CFO approver" });
    });

    it('is blocked when the escalation reaches nobody but the requester', async () => {
        const { provider } = providerWith({ ...orderRows(), ...escalationRows(REP) });
        const preview = await PreviewLineConcession({ ...line, SelfApprovalEscalationTargets: ['CompanyCFO'] }, provider, userHolding(ROLE_EXEC));
        expect(preview.Outcome).toBe('blocked');
        expect(preview.Message).toContain('no one other than the requester is there');
    });
});

/** The requester holds the approving role, and the order's company names `cfo` as its CFO approver. */
function escalationRows(cfo = COMPANY_CFO): Record<string, unknown[] | Error> {
    return {
        'MJ: User Roles': [{ ID: 'ur-1', UserID: REP }],
        'MJ_BizApps_Orders: Order Headers': [{ CompanyID: COMPANY_ID }],
        'MJ_BizApps_Accounting: Accounting Company Profiles': [{ ApprovalCFOUserID: cfo }],
        'MJ: Users': [{ ID: cfo }],
    };
}

describe('LoadConcessionEscalations', () => {
    const concession = (ID: string, over: object = {}) => ({
        ID,
        OrderHeaderID: ORDER_ID,
        RequestedByUserID: REP,
        SalesRuleID: 'R2',
        Status: 'Pending',
        ...over,
    });
    const rules = new Map([['r2', { ApprovalRequiredRoleID: ROLE_EXEC }]]);
    const load = (rows: Record<string, unknown[] | Error>, concessions: ReturnType<typeof concession>[], targets = ['CompanyCFO']) => {
        const { provider, calls } = providerWith(rows);
        return LoadConcessionEscalations(concessions, rules, targets, provider, userHolding()).then((map) => ({ map, calls }));
    };

    it('names the company CFO for a concession requested by a holder of the role', async () => {
        const { map } = await load(escalationRows(), [concession('C1')]);
        expect(map.get('c1')).toEqual({ Target: 'CompanyCFO', UserIDs: [COMPANY_CFO] });
    });

    it('leaves out a concession whose requester does not hold the role', async () => {
        const { map } = await load({ ...escalationRows(), 'MJ: User Roles': [] }, [concession('C1')]);
        expect(map.size).toBe(0);
    });

    it('reads nothing when the setting is unset, or the concession is decided', async () => {
        expect((await load(escalationRows(), [concession('C1')], [])).calls.Single).toEqual([]);
        expect((await load(escalationRows(), [concession('C1', { Status: 'Approved' })])).calls.Single).toEqual([]);
    });

    it('reads once for concessions with the same order, role and requester', async () => {
        const one = await load(escalationRows(), [concession('C1')]);
        const two = await load(escalationRows(), [concession('C1'), concession('C2')]);
        expect(two.map.size).toBe(2);
        expect(two.calls.Single).toEqual(one.calls.Single);
    });

    it.each(['MJ: User Roles', 'MJ_BizApps_Orders: Order Headers', 'MJ: Users'])(
        'offers the decision to nobody when %s cannot be read',
        async (entity) => {
            const { map } = await load({ ...escalationRows(), [entity]: new Error('timeout') }, [concession('C1')]);
            expect(map.get('c1')).toEqual({ Refusal: expect.stringContaining('could not be read') });
        },
    );
});

describe('LoadSalesRulesForConcessions', () => {
    const load = (rules: unknown[] | Error) => LoadSalesRulesForConcessions([ROLE_EXEC], providerWith({ [RULES]: rules }).provider, userHolding());

    it('gives each rule its approving role, and throws when the rules cannot be read', async () => {
        const rules = await load([{ ID: ROLE_EXEC.toUpperCase(), ApprovalRequiredRoleID: ROLE_DIRECTOR, ApprovalRequiredRole: 'Sales Director' }]);
        expect(rules.get(ROLE_EXEC)).toMatchObject({ ApprovalRequiredRoleID: ROLE_DIRECTOR, ApprovalRequiredRoleName: 'Sales Director' });
        await expect(load(new Error('timeout'))).rejects.toThrow(/Sales Rules failed: timeout/);
    });
});
