import { describe, expect, it } from 'vitest';
import {
    ConcessionActionsForUser,
    EvaluateConcessionPreviewOutcome,
    FormatOrderLineOption,
    ParseLineConcessionBlocker,
    type ConcessionAuthority,
    type ConcessionTierRuleWithRole,
} from '../pricing/concessionPreview.js';

const ROLE_DIR = 'r1000000-0000-4000-8000-000000000001';
const ROLE_CFO = 'r2000000-0000-4000-8000-000000000002';

const baseTier: ConcessionTierRuleWithRole = {
    ID: 't1',
    Name: 'Director Tier',
    ApprovalRequiredRoleID: ROLE_DIR,
    ApprovalRequiredRoleName: 'Sales Director',
    ConcessionTier: 1,
    MinConcessionValue: null,
    MinConcessionPctOfContract: null,
    MinTermExtensionDays: null,
    RequiresDecisionWithinAuthority: false,
};

const execTier: ConcessionTierRuleWithRole = {
    ID: 't2',
    Name: 'Executive Tier',
    ApprovalRequiredRoleID: ROLE_CFO,
    ApprovalRequiredRoleName: 'CFO',
    ConcessionTier: 2,
    MinConcessionValue: 25000,
    MinConcessionPctOfContract: null,
    MinTermExtensionDays: null,
    RequiresDecisionWithinAuthority: false,
};

const authority: ConcessionAuthority = {
    ID: 'a1',
    MaxDiscountPct: 0.15,
    MaxConcessionValue: 10000,
    MaxTermExtensionDays: 30,
    MaxConcessionPctOfContract: 0.2,
};

describe('FormatOrderLineOption (golive #511)', () => {
    it('formats line number, product name, net amount, and list price for the dialog', () => {
        expect(
            FormatOrderLineOption({
                LineNumber: 2,
                ProductName: 'Skip Analyst',
                Quantity: 1,
                UnitPrice: 90000,
                LineTotalNet: 90000,
                ListUnitPrice: 120000,
            }),
        ).toBe('Line 2 — Skip Analyst — $90,000.00, list $120,000.00');
    });

    it('omits list price when not supplied (generic concession form picker)', () => {
        expect(
            FormatOrderLineOption({
                LineNumber: 2,
                ProductName: 'Skip Analyst',
                Quantity: 1,
                UnitPrice: 90000,
                LineTotalNet: 90000,
            }),
        ).toBe('Line 2 — Skip Analyst — $90,000.00');
    });
});

describe('ParseLineConcessionBlocker (golive #511)', () => {
    it('parses Price concession blockers', () => {
        expect(
            ParseLineConcessionBlocker(
                'Line 2 is priced 30000.00 below its engine price of 120000.00 with no approved Price concession recorded for it.',
            ),
        ).toEqual({ LineNumber: 2, DeliveryForm: 'Price' });
        expect(
            ParseLineConcessionBlocker(
                'Line 4 is discounted 10%, a concession worth 1000.00 with no approved Price concession recorded for it.',
            ),
        ).toEqual({ LineNumber: 4, DeliveryForm: 'Price' });
    });

    it('parses Scope concession blockers', () => {
        expect(
            ParseLineConcessionBlocker(
                'Line 3 is priced 0.00 against an engine price of 5000.00 with no approved Scope concession recorded for it.',
            ),
        ).toEqual({ LineNumber: 3, DeliveryForm: 'Scope' });
    });

    it('parses product sale-approval blockers', () => {
        expect(
            ParseLineConcessionBlocker(
                'Line 1 is for a product that always needs approval, and no Price or Scope concession approved by the ConcessionLimit approver is recorded for it.',
            ),
        ).toEqual({ LineNumber: 1, DeliveryForm: 'Price' });
    });

    it('ignores unsaved-order, revenue-band, Pending, and order-level blockers', () => {
        expect(
            ParseLineConcessionBlocker(
                'Line 1 is priced 500.00 below its engine price. Save the order without confirming it first, then record the Price concession against the line.',
            ),
        ).toBeNull();
        expect(ParseLineConcessionBlocker('Line 2 (Care Plus) needs a revenue band.')).toBeNull();
        expect(ParseLineConcessionBlocker('A price concession worth 30000.00 (other) is awaiting approval.')).toBeNull();
        expect(
            ParseLineConcessionBlocker('Its payment timing needs approval: Net 30, and no approved Timing concession is recorded for it.'),
        ).toBeNull();
    });
});

describe('EvaluateConcessionPreviewOutcome (golive #511)', () => {
    it('says sales authority covers it when within limits', () => {
        const res = EvaluateConcessionPreviewOutcome({
            DeliveryForm: 'Price',
            Valuation: { Value: 5000, Percent: 0.1 },
            CatalogTotal: 50000,
            OtherConcessionsTotal: 0,
            RequiresSaleApproval: false,
            Authority: authority,
            Tiers: [baseTier, execTier],
            UserRoleIDs: new Set(),
        });
        expect(res.Outcome).toBe('auto_approved_authority');
        expect(res.Message).toMatch(/Your sales authority covers this/);
    });

    it('routes above-authority concessions to the matching ConcessionLimit tier role', () => {
        const res = EvaluateConcessionPreviewOutcome({
            DeliveryForm: 'Price',
            Valuation: { Value: 30000, Percent: 0.25 },
            CatalogTotal: 120000,
            OtherConcessionsTotal: 0,
            RequiresSaleApproval: false,
            Authority: authority,
            Tiers: [baseTier, execTier],
            UserRoleIDs: new Set(),
        });
        expect(res.Outcome).toBe('needs_approval');
        expect(res.ApproverLabel).toBe('CFO');
        expect(res.Message).toContain('This needs approval from CFO');
        expect(res.Breaches.length).toBeGreaterThan(0);
    });

    it('auto-approves when requester holds the tier role and self-approval escalation is off', () => {
        const res = EvaluateConcessionPreviewOutcome({
            DeliveryForm: 'Price',
            Valuation: { Value: 30000, Percent: 0.25 },
            CatalogTotal: 120000,
            OtherConcessionsTotal: 0,
            RequiresSaleApproval: false,
            Authority: null,
            Tiers: [baseTier, execTier],
            UserRoleIDs: new Set([ROLE_CFO]),
            SelfApprovalEscalationTargets: [],
        });
        expect(res.Outcome).toBe('auto_approved_role');
        expect(res.Message).toContain('Your CFO role covers this');
    });

    it('escalates when requester holds the tier role and self-approval escalation is configured', () => {
        const res = EvaluateConcessionPreviewOutcome({
            DeliveryForm: 'Price',
            Valuation: { Value: 30000, Percent: 0.25 },
            CatalogTotal: 120000,
            OtherConcessionsTotal: 0,
            RequiresSaleApproval: false,
            Authority: null,
            Tiers: [baseTier, execTier],
            UserRoleIDs: new Set([ROLE_CFO]),
            SelfApprovalEscalationTargets: ['CompanyCFO'],
        });
        expect(res.Outcome).toBe('needs_approval');
        expect(res.ApproverLabel).toBe("the company's CFO approver");
    });

    it('always requires approval when the product requires sale approval, even within authority', () => {
        const res = EvaluateConcessionPreviewOutcome({
            DeliveryForm: 'Price',
            Valuation: { Value: 1000, Percent: 0.05 },
            CatalogTotal: 20000,
            OtherConcessionsTotal: 0,
            RequiresSaleApproval: true,
            Authority: authority,
            Tiers: [baseTier],
            UserRoleIDs: new Set([ROLE_DIR]),
        });
        expect(res.Outcome).toBe('needs_approval');
        expect(res.ApproverLabel).toBe('Sales Director');
    });
});

describe('ConcessionActionsForUser (golive #511)', () => {
    const pending = {
        Status: 'Pending',
        DeliveryForm: 'Price',
        RequestedByUserID: 'u-rep',
        SalesRuleID: 't2',
        OrderIsEditable: true,
    };
    const approved = { ...pending, Status: 'Approved' };
    const rule = {
        ApprovalRequiredRoleID: ROLE_CFO,
        ApprovalRequiredRoleName: 'CFO',
        RequiresDecisionWithinAuthority: false,
    };
    const holder = new Set([ROLE_CFO]);
    const nobody = new Set<string>();

    it('allows a holder of the approving role to approve/decline, and lets the requester withdraw', () => {
        expect(ConcessionActionsForUser(pending, 'u-cfo', holder, rule)).toEqual({ CanDecide: true, CanWithdraw: false, WaitingOn: 'CFO' });
        expect(ConcessionActionsForUser(pending, 'u-rep', nobody, rule)).toEqual({ CanDecide: false, CanWithdraw: true, WaitingOn: 'CFO' });
    });

    it('lets a requester who holds the role decide their own when no escalation applies', () => {
        expect(ConcessionActionsForUser(pending, 'u-rep', holder, rule).CanDecide).toBe(true);
    });

    it.each([
        ['the form always needs a second person', { DeliveryForm: 'Timing' }, {}],
        ['the rule needs a decision within authority', {}, { RequiresDecisionWithinAuthority: true }],
        ['the product always needs approval', { OnSaleApprovalLine: true }, {}],
    ])('does not let the requester decide their own when %s', (_label, concession, ruleChange) => {
        const facts = { ...pending, ...concession };
        expect(ConcessionActionsForUser(facts, 'u-rep', holder, { ...rule, ...ruleChange }).CanDecide).toBe(false);
        expect(ConcessionActionsForUser(facts, 'u-cfo', holder, { ...rule, ...ruleChange }).CanDecide).toBe(true);
    });

    describe('when the requester holds the role and it escalates to the company CFO', () => {
        const escalation = { Target: 'CompanyCFO', UserIDs: ['u-company-cfo'] };

        it('shows the decision to the person named, who holds no role here', () => {
            expect(ConcessionActionsForUser(pending, 'u-company-cfo', nobody, rule, escalation)).toEqual({
                CanDecide: true,
                CanWithdraw: false,
                WaitingOn: "the company's CFO approver",
            });
        });

        it('hides it from another holder of the role, whom the server refuses', () => {
            expect(ConcessionActionsForUser(pending, 'u-other-holder', holder, rule, escalation).CanDecide).toBe(false);
        });

        it('leaves the requester only Withdraw', () => {
            expect(ConcessionActionsForUser(pending, 'u-rep', holder, rule, escalation)).toMatchObject({ CanDecide: false, CanWithdraw: true });
        });

        it('offers the decision to nobody when no one is there to take it', () => {
            const refusal = { Refusal: 'no one other than the requester is there' };
            expect(ConcessionActionsForUser(pending, 'u-other-holder', holder, rule, refusal)).toEqual({
                CanDecide: false,
                CanWithdraw: false,
                WaitingOn: 'CFO',
            });
        });
    });

    it('lets only the requester withdraw an approved one, and only on an order still being drafted', () => {
        const actions = (facts: object, user: string) => ConcessionActionsForUser({ ...approved, ...facts }, user, holder, rule);
        expect(actions({}, 'u-rep')).toEqual({ CanDecide: false, CanWithdraw: true, WaitingOn: null });
        expect(actions({}, 'u-cfo').CanWithdraw).toBe(false);
        expect(actions({ OrderIsEditable: false }, 'u-rep').CanWithdraw).toBe(false);
        expect(actions({ SubscriptionTermID: 'term-1' }, 'u-rep').CanWithdraw).toBe(false);
    });

    it.each(['Rejected', 'Withdrawn'])('offers nothing on a %s one', (Status) => {
        expect(ConcessionActionsForUser({ ...pending, Status }, 'u-rep', holder, rule)).toEqual({
            CanDecide: false,
            CanWithdraw: false,
            WaitingOn: null,
        });
    });
});
