/**
 * @fileoverview Pure helpers and network-transparent preview for requesting and deciding order
 * concessions from the UI (golive #511).
 *
 * Lives in `@mj-biz-apps/orders-entities` (browser-safe) so both the Angular order form / generic
 * concession form and any non-Angular caller use the same formatting, blocker matching, authority
 * preview, and approver-eligibility rules that `OrderConcessionEntityServer` enforces on save.
 *
 * @module @mj-biz-apps/orders-entities
 */
import { RunView, type IMetadataProvider, type IRunViewProvider, type RunViewParams, type RunViewResult, type UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import {
    AssessConcession,
    ConcessionAlwaysEscalates,
    ConcessionShare,
    EffectiveShareLimit,
    PickConcessionTier,
    ResolveRequiresSaleApproval,
    type ConcessionAuthority,
    type ConcessionDeliveryForm,
    type ConcessionTierRule,
    type ConcessionValuation,
    type ShareLimitMixTier,
} from './ConcessionBehavior.js';
import {
    COMPANY_CFO_ESCALATION,
    EscalationReadsFor,
    ReadActiveRoleHolderIDs,
    ResolveSelfApprovalEscalation,
    type SelfApprovalEscalationResult,
} from './concessionEscalation.js';
import { PriceLineForConcession, SaleApprovalValuation, ValueLinePrice } from './lineConcessionValue.js';
import { Money } from './PricingBehavior.js';
import { ResolveLinePriceStanding } from './linePriceContext.js';
import { LoadOrdersEngine, OrdersEngine } from './OrdersEngine.js';
import { RequireUUID, RequireUUIDs } from '../sql-guards.js';

const ORDER_CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';
const ORDER_ADJUSTMENT_ENTITY = 'MJ_BizApps_Orders: Order Adjustments';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const SALES_AUTHORITY_ENTITY = 'MJ_BizApps_Orders: Sales Authorities';
const SALES_AUTHORITY_MIX_TIER_ENTITY = 'MJ_BizApps_Orders: Sales Authority Mix Tiers';
const SALES_RULE_ENTITY = 'MJ_BizApps_Orders: Sales Rules';

export type LineConcessionForm = 'Price' | 'Scope';

export interface LineConcessionBlockerTarget {
    LineNumber: number;
    DeliveryForm: LineConcessionForm;
}

export interface OrderLineDisplayFacts {
    LineNumber?: number | null;
    ProductName?: string | null;
    Quantity?: number | null;
    UnitPrice?: number | null;
    LineTotalNet?: number | null;
    ListUnitPrice?: number | null;
}

/** Format a number as US dollars (`$90,000.00`) without depending on Angular pipes. */
export function FormatConcessionMoney(amount: number): string {
    const rounded = Money(amount);
    const sign = rounded < 0 ? '-' : '';
    return `${sign}$${Math.abs(rounded).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
}

/**
 * Human-readable label for an order line in both the Request Concession dialog and the generic
 * Order Concessions form line picker (golive #511):
 * - without list price: `"Line 2 — Skip Analyst — $90,000.00"`
 * - with list price:    `"Line 2 — Skip Analyst — $90,000.00, list $120,000.00"`
 */
export function FormatOrderLineOption(line: OrderLineDisplayFacts): string {
    const num = line.LineNumber != null ? `Line ${line.LineNumber}` : 'Line';
    const name = line.ProductName?.trim();
    const qty = Math.abs(Number(line.Quantity ?? 1));
    const net = line.LineTotalNet != null ? Number(line.LineTotalNet) : Number(line.UnitPrice ?? 0) * qty;
    const chargedText = FormatConcessionMoney(net);
    const listTotal = line.ListUnitPrice != null ? Money(Number(line.ListUnitPrice) * qty) : null;
    const pricePart = listTotal != null ? `${chargedText}, list ${FormatConcessionMoney(listTotal)}` : chargedText;
    const parts = [num];
    if (name) parts.push(name);
    parts.push(pricePart);
    return parts.join(' — ');
}

/**
 * Identify a line-level Price or Scope concession blocker returned by `Orders.ConfirmReadiness`,
 * e.g. `"Line 2 is priced 30000.00 below its engine price of 120000.00 with no approved Price
 * concession recorded for it."` Returns null for unsaved-order prompts, revenue-band prompts,
 * Pending concession waits, and order-level blockers.
 */
export function ParseLineConcessionBlocker(message: string): LineConcessionBlockerTarget | null {
    const text = (message ?? '').trim();
    if (!text) return null;
    if (/save the order without confirming it first/i.test(text)) return null;
    if (/needs? a revenue band/i.test(text)) return null;
    const lineMatch = /^Line\s+(\d+)\b/i.exec(text);
    if (!lineMatch) return null;
    const lineNumber = Number(lineMatch[1]);
    if (!Number.isInteger(lineNumber) || lineNumber <= 0) return null;
    if (/no approved Scope concession/i.test(text)) {
        return { LineNumber: lineNumber, DeliveryForm: 'Scope' };
    }
    if (/no approved Price concession/i.test(text) || /no Price or Scope concession approved/i.test(text)) {
        return { LineNumber: lineNumber, DeliveryForm: 'Price' };
    }
    return null;
}

export type ConcessionPreviewOutcomeKind = 'auto_approved_authority' | 'auto_approved_role' | 'needs_approval' | 'blocked';

export interface ConcessionPreviewOutcome {
    Outcome: ConcessionPreviewOutcomeKind;
    Message: string;
    ApproverLabel: string | null;
    CumulativeShare: number | null;
    Breaches: string[];
    /**
     * Set when the requester holds the approving role and `ConcessionSelfApprovalEscalation` is on: the role.
     * Who decides it then takes reads this pure check does not make (`ResolveSelfApprovalEscalation`).
     */
    EscalatesFromRoleID?: string;
    /** Set when the holders of this role decide it: one of them has to be someone other than the requester. */
    DecidedByRoleID?: string;
}

export interface ConcessionTierRuleWithRole extends ConcessionTierRule {
    ApprovalRequiredRoleName?: string | null;
}

export interface EvaluateConcessionPreviewInput {
    DeliveryForm: LineConcessionForm;
    Valuation: ConcessionValuation;
    CatalogTotal: number;
    OtherConcessionsTotal: number;
    RequiresSaleApproval: boolean;
    Authority: ConcessionAuthority | null;
    Tiers: readonly ConcessionTierRuleWithRole[];
    UserRoleIDs: ReadonlySet<string>;
    SelfApprovalEscalationTargets?: readonly string[];
}

function roleLabelFor(rule: ConcessionTierRuleWithRole | null): string {
    return rule?.ApprovalRequiredRoleName?.trim() || rule?.Name?.trim() || 'an approver';
}

/** An escalation target as a person reads it: a role by its name, `CompanyCFO` in words. */
export function EscalationTargetLabel(target: string): string {
    return target.trim().toLowerCase() === COMPANY_CFO_ESCALATION.toLowerCase() ? "the company's CFO approver" : target.trim();
}

function needsApprovalMessage(approver: string): string {
    return `This needs approval from ${approver}. An approval task will be sent when you save.`;
}

/**
 * Pure prediction of what `OrderConcessionEntityServer.prepareNew()` will do when a user saves a
 * Price or Scope concession (golive #511 item 3).
 */
export function EvaluateConcessionPreviewOutcome(input: EvaluateConcessionPreviewInput): ConcessionPreviewOutcome {
    const share = ConcessionShare(input.OtherConcessionsTotal + input.Valuation.Value, input.CatalogTotal);
    const measure = {
        Value: input.Valuation.Value,
        CumulativeShare: share,
        TermLengthChangeDays: null,
    };
    const tier = PickConcessionTier([...input.Tiers], measure);
    if (tier.Conflict) {
        return {
            Outcome: 'blocked',
            Message: tier.Conflict,
            ApproverLabel: null,
            CumulativeShare: share,
            Breaches: [],
        };
    }
    const rule = tier.Rule as ConcessionTierRuleWithRole | null;
    const roleName = roleLabelFor(rule);
    const escalationTargets = input.SelfApprovalEscalationTargets ?? [];
    const userHoldsApprovingRole =
        !!rule?.ApprovalRequiredRoleID && input.UserRoleIDs.has(rule.ApprovalRequiredRoleID.trim().toLowerCase());

    const routeToApprover = (breaches: string[], allowSelfApproval: boolean): ConcessionPreviewOutcome => {
        if (!rule?.ApprovalRequiredRoleID) {
            return {
                Outcome: 'blocked',
                Message:
                    'No active ConcessionLimit rule names an approving role for this concession, so it cannot be routed yet. Contact your administrator.',
                ApproverLabel: null,
                CumulativeShare: share,
                Breaches: breaches,
            };
        }
        if (allowSelfApproval && userHoldsApprovingRole && escalationTargets.length === 0) {
            return {
                Outcome: 'auto_approved_role',
                Message: `Your ${roleName} role covers this; it will be approved when you save.`,
                ApproverLabel: roleName,
                CumulativeShare: share,
                Breaches: breaches,
            };
        }
        const escalates = userHoldsApprovingRole && escalationTargets.length > 0;
        const approver = escalates ? EscalationTargetLabel(escalationTargets[0]) : roleName;
        return {
            Outcome: 'needs_approval',
            Message: needsApprovalMessage(approver),
            ApproverLabel: approver,
            CumulativeShare: share,
            Breaches: breaches,
            ...(escalates ? { EscalatesFromRoleID: rule.ApprovalRequiredRoleID } : { DecidedByRoleID: rule.ApprovalRequiredRoleID }),
        };
    };

    if (ConcessionAlwaysEscalates(input.DeliveryForm) || input.RequiresSaleApproval) {
        return routeToApprover([], false);
    }

    const assessment = AssessConcession(input.DeliveryForm, input.Valuation, input.Authority, undefined, share);
    if (assessment.WithinAuthority && input.Authority) {
        if (rule?.RequiresDecisionWithinAuthority) {
            return routeToApprover([], false);
        }
        return {
            Outcome: 'auto_approved_authority',
            Message: 'Your sales authority covers this; it will be approved when you save.',
            ApproverLabel: null,
            CumulativeShare: share,
            Breaches: [],
        };
    }

    return routeToApprover(assessment.Breaches, !rule?.RequiresDecisionWithinAuthority);
}

export interface LineConcessionPreview {
    OrderHeaderID: string;
    OrderLineID: string;
    LineNumber: number;
    ProductName: string;
    Quantity: number;
    UnitPrice: number;
    ListUnitPrice: number | null;
    LineNet: number;
    ListTotal: number | null;
    DeliveryForm: LineConcessionForm;
    ComputedValue: number;
    Percent: number | null;
    DiscountPct: number;
    HeldDiscount: number;
    CatalogTotal: number;
    CumulativeShare: number | null;
    Outcome: ConcessionPreviewOutcomeKind;
    Message: string;
    ApproverLabel: string | null;
    Breaches: string[];
    SummaryLine: string;
}

export interface PreviewLineConcessionInput {
    OrderHeaderID: string;
    OrderLineID: string;
    LineNumber: number;
    ProductID: string;
    ProductName?: string | null;
    Quantity: number;
    UnitPrice: number;
    ExtendedAmount?: number | null;
    ProductPriceID: string | null;
    DiscountPct: number | null;
    DiscountAmount?: number | null;
    LineTotalNet?: number | null;
    RenewsSubscriptionID?: string | null;
    FallbackDeliveryForm?: LineConcessionForm;
    /** The `ConcessionSelfApprovalEscalation` targets, in order. Each tier reads that setting its own way. */
    SelfApprovalEscalationTargets?: readonly string[];
}

interface PreviewLineRow {
    ID: string;
    ProductID: string | null;
    ParentOrderLineID: string | null;
    ReversesOrderLineID: string | null;
    Quantity: number;
    UnitPrice: number;
    ProductPriceID: string | null;
}

interface PreviewConcessionRow {
    Status: string;
    DeliveryForm: string;
    ComputedValue: number;
    OrderLineID: string | null;
    NewAmount: number | null;
    RequestedByUserID: string | null;
    RequestedByUser: string | null;
}

interface PreviewRows {
    Held: { Amount: number }[];
    Lines: PreviewLineRow[];
    Concessions: PreviewConcessionRow[];
    Authorities: ConcessionAuthority[];
    Tiers: ConcessionTierRuleWithRole[];
}

/**
 * Preview a line-level Price or Scope concession before saving (golive #511 items 2 & 3).
 *
 * The line is valued with the functions the server values it with (`ValueLinePrice`,
 * `SaleApprovalValuation`), and routed with the same authority, tier and escalation rules. Throws when
 * something it needs cannot be read or priced: a preview built on a missing answer would name the wrong
 * value or approver.
 */
export async function PreviewLineConcession(
    input: PreviewLineConcessionInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<LineConcessionPreview> {
    await LoadOrdersEngine(provider, user);
    const lineID = RequireUUID(input.OrderLineID, 'OrderLineID');
    const rows = await readPreviewRows(RequireUUID(input.OrderHeaderID, 'OrderHeaderID'), lineID, provider, user);
    const standing = await ResolveLinePriceStanding(
        {
            ProductID: input.ProductID,
            OrderHeaderID: input.OrderHeaderID,
            Quantity: input.Quantity,
            UnitPrice: input.UnitPrice,
            ProductPriceID: input.ProductPriceID,
        },
        provider,
        user,
    );

    const heldDiscount = Money(rows.Held.reduce((sum, r) => sum + Math.max(0, Number(r.Amount ?? 0)), 0));
    const facts = {
        Quantity: input.Quantity,
        UnitPrice: input.UnitPrice,
        DiscountPct: input.DiscountPct,
        RenewsSubscriptionID: input.RenewsSubscriptionID,
        HeldDiscount: heldDiscount,
    };
    const concession = ValueLinePrice(facts, standing).Concession;
    const requiresSaleApproval = !input.RenewsSubscriptionID && ProductRequiresSaleApproval(input.ProductID);
    // Nothing given away on a product that always needs approval: the approval is of the sale itself (#714).
    const valuation = concession?.Valuation ?? (requiresSaleApproval ? SaleApprovalValuation(input) : { Value: 0, Percent: null });
    const deliveryForm: LineConcessionForm = concession?.Form ?? input.FallbackDeliveryForm ?? 'Price';

    const orderLines = rows.Lines.filter((l) => !l.ParentOrderLineID && !l.ReversesOrderLineID && Number(l.Quantity ?? 0) >= 0);
    const catalogTotal = await catalogTotalOf(orderLines, lineID, PriceLineForConcession(facts, standing).base, input.OrderHeaderID, provider, user);

    const blocked = !concession && !requiresSaleApproval
        ? `Line ${input.LineNumber} is charged its engine price or another named price that applies, with no discount, so there is no concession on it to request.`
        : activeConcessionMessage(rows.Concessions, lineID, input.LineNumber, user.ID);
    const evaluated: ConcessionPreviewOutcome = blocked
        ? { Outcome: 'blocked', Message: blocked, ApproverLabel: null, CumulativeShare: null, Breaches: [] }
        : await resolveApprover(
              EvaluateConcessionPreviewOutcome({
                  DeliveryForm: deliveryForm,
                  Valuation: valuation,
                  CatalogTotal: catalogTotal,
                  OtherConcessionsTotal: otherConcessionsTotal(rows.Concessions, lineID),
                  RequiresSaleApproval: requiresSaleApproval,
                  Authority: await authorityForOrder(rows.Authorities[0] ?? null, orderLines, provider, user),
                  Tiers: rows.Tiers,
                  UserRoleIDs: new Set((user.UserRoles ?? []).map((ur) => String(ur.RoleID ?? '').trim().toLowerCase()).filter(Boolean)),
                  SelfApprovalEscalationTargets: input.SelfApprovalEscalationTargets ?? [],
              }),
              input,
              provider,
              user,
          );

    const engine = standing?.EngineUnitPrice ?? null;
    const qty = Math.abs(Number(input.Quantity ?? 0));
    const productName = input.ProductName?.trim() || OrdersEngine.Instance.ProductByID(input.ProductID)?.Name || 'Product';
    const lineNet = input.LineTotalNet != null ? Money(Number(input.LineTotalNet)) : SaleApprovalValuation(input).Value;

    return {
        OrderHeaderID: input.OrderHeaderID,
        OrderLineID: input.OrderLineID,
        LineNumber: input.LineNumber,
        ProductName: productName,
        Quantity: qty,
        UnitPrice: Number(input.UnitPrice ?? 0),
        ListUnitPrice: engine,
        LineNet: lineNet,
        ListTotal: engine != null ? Money(engine * qty) : null,
        DeliveryForm: deliveryForm,
        ComputedValue: valuation.Value,
        Percent: valuation.Percent,
        DiscountPct: concession?.DiscountPct ?? 0,
        HeldDiscount: heldDiscount,
        CatalogTotal: catalogTotal,
        CumulativeShare: evaluated.CumulativeShare,
        Outcome: evaluated.Outcome,
        Message: evaluated.Message,
        ApproverLabel: evaluated.ApproverLabel,
        Breaches: evaluated.Breaches,
        SummaryLine: FormatOrderLineOption({
            LineNumber: input.LineNumber,
            ProductName: productName,
            Quantity: qty,
            UnitPrice: input.UnitPrice,
            LineTotalNet: lineNet,
            ListUnitPrice: engine,
        }),
    };
}

/** Everything the preview reads about the order and the user, in one batch. */
async function readPreviewRows(orderID: string, lineID: string, provider: IMetadataProvider, user: UserInfo): Promise<PreviewRows> {
    const simple = (EntityName: string, ExtraFilter: string, Fields: string[]): RunViewParams => ({
        EntityName,
        ExtraFilter,
        Fields,
        ResultType: 'simple',
        BypassCache: true,
    });
    const params = [
        simple(
            ORDER_ADJUSTMENT_ENTITY,
            `OrderHeaderID = '${orderID}' AND OrderLineID = '${lineID}' ` +
                `AND PromotionID IS NULL AND AuthorizedBySalesAuthorityID IS NULL AND ApprovedByUserID IS NULL`,
            ['Amount'],
        ),
        simple(ORDER_LINE_ENTITY, `OrderHeaderID = '${orderID}'`, [
            'ID',
            'ProductID',
            'ParentOrderLineID',
            'ReversesOrderLineID',
            'Quantity',
            'UnitPrice',
            'ProductPriceID',
        ]),
        simple(ORDER_CONCESSION_ENTITY, `OrderHeaderID = '${orderID}' AND Status IN ('Pending', 'Approved')`, [
            'Status',
            'DeliveryForm',
            'ComputedValue',
            'OrderLineID',
            'NewAmount',
            'RequestedByUserID',
            'RequestedByUser',
        ]),
        simple(SALES_AUTHORITY_ENTITY, `SalesRepUserID = '${RequireUUID(user.ID, 'UserID')}' AND IsActive = 1`, [
            'ID',
            'MaxDiscountPct',
            'MaxConcessionValue',
            'MaxTermExtensionDays',
            'MaxConcessionPctOfContract',
        ]),
        simple(SALES_RULE_ENTITY, `RuleType = 'ConcessionLimit' AND IsActive = 1`, [
            'ID',
            'Name',
            'ApprovalRequiredRoleID',
            'ApprovalRequiredRole',
            'ConcessionTier',
            'MinConcessionValue',
            'MinConcessionPctOfContract',
            'MinTermExtensionDays',
            'RequiresDecisionWithinAuthority',
        ]),
    ];
    const results = await new RunView(provider as unknown as IRunViewProvider).RunViews(params, user);
    const rowsOf = <T>(index: number): T[] => {
        const result = results[index] as RunViewResult<T> | undefined;
        if (!result?.Success) throw new Error(`Reading ${params[index].EntityName} failed: ${result?.ErrorMessage || 'no answer'}`);
        return result.Results ?? [];
    };
    const number = (value: number | null | undefined): number | null => (value == null ? null : Number(value));
    return {
        Held: rowsOf(0),
        Lines: rowsOf(1),
        Concessions: rowsOf(2),
        Authorities: rowsOf<ConcessionAuthority>(3).map((a) => ({
            ID: a.ID,
            MaxDiscountPct: number(a.MaxDiscountPct),
            MaxConcessionValue: number(a.MaxConcessionValue),
            MaxTermExtensionDays: number(a.MaxTermExtensionDays),
            MaxConcessionPctOfContract: number(a.MaxConcessionPctOfContract),
        })),
        Tiers: rowsOf<ConcessionTierRule & { ApprovalRequiredRole?: string | null }>(4).map((r) => ({
            ID: r.ID,
            Name: r.Name,
            ApprovalRequiredRoleID: r.ApprovalRequiredRoleID ?? null,
            ApprovalRequiredRoleName: r.ApprovalRequiredRole ?? null,
            ConcessionTier: number(r.ConcessionTier),
            MinConcessionValue: number(r.MinConcessionValue),
            MinConcessionPctOfContract: number(r.MinConcessionPctOfContract),
            MinTermExtensionDays: number(r.MinTermExtensionDays),
            RequiresDecisionWithinAuthority: !!r.RequiresDecisionWithinAuthority,
        })),
    };
}

/** The order at its catalog prices, as `OrderCatalogTotal` measures it; `lineBase` is the previewed line's own. */
async function catalogTotalOf(
    lines: readonly PreviewLineRow[],
    lineID: string,
    lineBase: number,
    orderHeaderID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<number> {
    let total = 0;
    for (const line of lines) {
        if (UUIDsEqual(line.ID, lineID)) {
            total += lineBase;
            continue;
        }
        const standing = line.ProductID
            ? await ResolveLinePriceStanding({ ...line, ProductID: line.ProductID, OrderHeaderID: orderHeaderID }, provider, user)
            : null;
        total += PriceLineForConcession(line, standing).base;
    }
    return Money(total);
}

/** A Price or Scope concession on a draft line, rather than one on a booked term's amount. */
function isLinePriceConcession(row: PreviewConcessionRow, lineID: string): boolean {
    return UUIDsEqual(row.OrderLineID, lineID) && row.NewAmount == null && (row.DeliveryForm === 'Price' || row.DeliveryForm === 'Scope');
}

/**
 * Why the server would refuse a second concession on this line, with who clears it and where; null when there
 * is none. The order form offers Withdraw to the requester only.
 */
function activeConcessionMessage(
    rows: readonly PreviewConcessionRow[],
    lineID: string,
    lineNumber: number,
    userID: string,
): string | null {
    const existing = rows.find((r) => isLinePriceConcession(r, lineID));
    if (!existing) return null;
    const withdraw = UUIDsEqual(existing.RequestedByUserID, userID)
        ? 'Withdraw it under Concessions, then request a new one.'
        : `Ask ${existing.RequestedByUser?.trim() || 'the person who requested it'} to withdraw it, then request a new one.`;
    return (
        `Line ${lineNumber} already has ${existing.Status === 'Approved' ? 'an approved' : 'a pending'} concession worth ` +
        `${FormatConcessionMoney(Number(existing.ComputedValue ?? 0))}. ${withdraw}`
    );
}

/** The order's other active concessions, as the gate's `concessionTotal` adds them: each line once, at its largest. */
function otherConcessionsTotal(rows: readonly PreviewConcessionRow[], lineID: string): number {
    const perLine = new Map<string, number>();
    let total = 0;
    for (const row of rows) {
        const value = Number(row.ComputedValue ?? 0);
        if (row.OrderLineID && (row.DeliveryForm === 'Price' || row.DeliveryForm === 'Scope')) {
            if (UUIDsEqual(row.OrderLineID, lineID)) continue;
            const key = row.OrderLineID.toLowerCase();
            perLine.set(key, Math.max(perLine.get(key) ?? 0, value));
        } else {
            total += value;
        }
    }
    for (const value of perLine.values()) total += value;
    return Money(total);
}

/** The rep's authority with its share limit for this order, mix tiers applied (golive #281). */
async function authorityForOrder(
    authority: ConcessionAuthority | null,
    lines: readonly PreviewLineRow[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ConcessionAuthority | null> {
    if (!authority || authority.MaxConcessionPctOfContract == null) return authority;
    const res = await new RunView(provider as unknown as IRunViewProvider).RunView<ShareLimitMixTier>(
        {
            EntityName: SALES_AUTHORITY_MIX_TIER_ENTITY,
            ExtraFilter: `SalesAuthorityID = '${RequireUUID(authority.ID, 'SalesAuthorityID')}'`,
            Fields: ['MinProductTypes', 'MaxConcessionPctOfContract'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!res?.Success) throw new Error(`Reading ${SALES_AUTHORITY_MIX_TIER_ENTITY} failed: ${res?.ErrorMessage}`);
    const productTypes = new Set<string>();
    for (const line of lines) {
        const typeID = line.ProductID ? OrdersEngine.Instance.ProductByID(line.ProductID)?.ProductTypeID : null;
        if (typeID) productTypes.add(typeID.toLowerCase());
    }
    const tiers = (res.Results ?? []).map((t) => ({
        MinProductTypes: Number(t.MinProductTypes),
        MaxConcessionPctOfContract: Number(t.MaxConcessionPctOfContract),
    }));
    return {
        ...authority,
        MaxConcessionPctOfContract: EffectiveShareLimit(authority.MaxConcessionPctOfContract, tiers, productTypes.size),
    };
}

/**
 * Name the approver a self-requested concession escalates to, and check that someone other than the requester
 * is there to decide it. The server refuses to record one that nobody else could decide.
 */
async function resolveApprover(
    outcome: ConcessionPreviewOutcome,
    input: PreviewLineConcessionInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ConcessionPreviewOutcome> {
    if (outcome.DecidedByRoleID) {
        const holders = await ReadActiveRoleHolderIDs(outcome.DecidedByRoleID, EscalationReadsFor(provider, user));
        if (holders.some((id) => !UUIDsEqual(id, user.ID))) return outcome;
        return {
            ...outcome,
            Outcome: 'blocked',
            Message:
                `This needs approval from ${outcome.ApproverLabel}, and no active user other than you holds that role, so ` +
                `nobody could approve it. Ask your administrator to assign the role to another approver.`,
            ApproverLabel: null,
        };
    }
    if (!outcome.EscalatesFromRoleID) return outcome;
    const decider = await ResolveSelfApprovalEscalation(
        outcome.EscalatesFromRoleID,
        input.SelfApprovalEscalationTargets ?? [],
        { OrderHeaderID: input.OrderHeaderID, RequestedByUserID: user.ID },
        EscalationReadsFor(provider, user),
    );
    if (!decider) return outcome;
    if ('Refusal' in decider) return { ...outcome, Outcome: 'blocked', Message: decider.Refusal, ApproverLabel: null };
    const approver = EscalationTargetLabel(decider.Target);
    return { ...outcome, Message: needsApprovalMessage(approver), ApproverLabel: approver };
}

/** Whether the product always needs sale approval (golive #281), from the cached catalog. */
export function ProductRequiresSaleApproval(productID: string): boolean {
    const product = OrdersEngine.Instance.ProductByID(productID);
    if (!product) return false;
    const chain: (boolean | null)[] = [];
    const seen = new Set<string>();
    let current = product.ProductCategoryID?.toLowerCase() ?? null;
    while (current && !seen.has(current)) {
        seen.add(current);
        const cat = OrdersEngine.Instance.ProductCategoryByID(current);
        if (!cat) break;
        chain.push(cat.RequiresSaleApproval ?? null);
        current = cat.ParentProductCategoryID?.toLowerCase() ?? null;
    }
    const type = product.ProductTypeID ? OrdersEngine.Instance.ProductTypeByID(product.ProductTypeID) : null;
    return ResolveRequiresSaleApproval({
        Product: product.RequiresSaleApproval ?? null,
        Categories: chain,
        Type: type?.RequiresSaleApproval ?? null,
    });
}

export interface ConcessionDecisionFacts {
    Status: string;
    DeliveryForm: string;
    RequestedByUserID: string | null;
    SalesRuleID: string | null;
    /** Set on a concession on a booked term, which was applied when approved and cannot be taken back. */
    SubscriptionTermID?: string | null;
    /** The order is still a draft or a quote, so an approved concession on it can be withdrawn. */
    OrderIsEditable: boolean;
    /** The line's product always needs approval, so its requester never decides it. */
    OnSaleApprovalLine?: boolean;
}

export interface PendingConcessionRuleFacts {
    ApprovalRequiredRoleID: string | null;
    ApprovalRequiredRoleName?: string | null;
    RequiresDecisionWithinAuthority?: boolean;
}

export interface ConcessionActions {
    CanDecide: boolean;
    CanWithdraw: boolean;
    WaitingOn: string | null;
}

/**
 * Which of Approve / Decline / Withdraw to show a user on a concession in the order form (golive #511
 * item 4), and who it waits on. The server (`OrderConcessionEntityServer`) enforces the rule on save.
 *
 * @param escalation  who decides it instead of the role's holders, from {@link LoadConcessionEscalations};
 *                    null when the escalation does not apply to it.
 */
export function ConcessionActionsForUser(
    concession: ConcessionDecisionFacts,
    currentUserID: string | null | undefined,
    userRoleIDs: ReadonlySet<string>,
    rule: PendingConcessionRuleFacts | null,
    escalation: SelfApprovalEscalationResult | null = null,
): ConcessionActions {
    const isRequester = !!currentUserID && UUIDsEqual(currentUserID, concession.RequestedByUserID);
    if (concession.Status === 'Approved') {
        return { CanDecide: false, CanWithdraw: isRequester && concession.OrderIsEditable && !concession.SubscriptionTermID, WaitingOn: null };
    }
    if (concession.Status !== 'Pending') return { CanDecide: false, CanWithdraw: false, WaitingOn: null };

    const roleName = rule?.ApprovalRequiredRoleName?.trim() || 'approver';
    if (escalation) {
        // Only the people the escalation names decide it, whether or not they hold the rule's role.
        const named = 'UserIDs' in escalation ? escalation : null;
        return {
            CanDecide: !isRequester && !!currentUserID && !!named?.UserIDs.some((id) => UUIDsEqual(id, currentUserID)),
            CanWithdraw: isRequester,
            WaitingOn: named ? EscalationTargetLabel(named.Target) : roleName,
        };
    }
    const roleID = (rule?.ApprovalRequiredRoleID ?? '').trim().toLowerCase();
    const selfBlocked =
        isRequester &&
        (ConcessionAlwaysEscalates(concession.DeliveryForm as ConcessionDeliveryForm) ||
            !!rule?.RequiresDecisionWithinAuthority ||
            !!concession.OnSaleApprovalLine);
    return { CanDecide: !!roleID && userRoleIDs.has(roleID) && !selfBlocked, CanWithdraw: isRequester, WaitingOn: roleName };
}

/** A Pending concession as {@link LoadConcessionEscalations} reads it. */
export interface EscalatableConcession {
    ID: string;
    OrderHeaderID: string;
    RequestedByUserID: string;
    SalesRuleID: string | null;
    Status: string;
}

/**
 * Who decides each Pending concession whose requester holds the role that approves it, keyed by lowercased
 * concession ID (bc-aidp-next-golive#320). A concession the escalation does not apply to is left out. One
 * whose approvers could not be read is given a refusal, so nobody is offered a decision the server may refuse.
 */
export async function LoadConcessionEscalations(
    concessions: readonly EscalatableConcession[],
    rules: ReadonlyMap<string, PendingConcessionRuleFacts>,
    targets: readonly string[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<Map<string, SelfApprovalEscalationResult>> {
    const byConcession = new Map<string, SelfApprovalEscalationResult>();
    if (targets.length === 0) return byConcession;
    const reads = EscalationReadsFor(provider, user);
    // Concessions on one order with the same role and requester have the same approvers: read once.
    const answers = new Map<string, Promise<SelfApprovalEscalationResult | null>>();
    for (const concession of concessions) {
        const roleID = rules.get((concession.SalesRuleID ?? '').trim().toLowerCase())?.ApprovalRequiredRoleID;
        if (concession.Status !== 'Pending' || !roleID) continue;
        const key = [concession.OrderHeaderID, roleID, concession.RequestedByUserID].join('|').toLowerCase();
        let answer = answers.get(key);
        if (!answer) {
            answer = ResolveSelfApprovalEscalation(roleID, targets, concession, reads).catch((err: unknown) => ({
                Refusal: `Who decides this concession could not be read: ${err instanceof Error ? err.message : String(err)}`,
            }));
            answers.set(key, answer);
        }
        const resolved = await answer;
        if (resolved) byConcession.set(concession.ID.toLowerCase(), resolved);
    }
    return byConcession;
}

/** Load SalesRule approval metadata for a set of SalesRuleIDs, keyed by lowercased rule ID. Throws when they cannot be read. */
export async function LoadSalesRulesForConcessions(
    salesRuleIDs: readonly string[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<Map<string, PendingConcessionRuleFacts>> {
    const unique = [...new Set(salesRuleIDs.filter(Boolean).map((id) => id.trim().toLowerCase()))];
    const map = new Map<string, PendingConcessionRuleFacts>();
    if (unique.length === 0) return map;
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const res = await rv.RunView<{
        ID: string;
        ApprovalRequiredRoleID: string | null;
        ApprovalRequiredRole?: string | null;
        RequiresDecisionWithinAuthority?: boolean | null;
    }>(
        {
            EntityName: SALES_RULE_ENTITY,
            ExtraFilter: `ID IN (${RequireUUIDs(unique, 'SalesRuleID').map((id) => `'${id}'`).join(',')})`,
            Fields: ['ID', 'ApprovalRequiredRoleID', 'ApprovalRequiredRole', 'RequiresDecisionWithinAuthority'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!res?.Success) throw new Error(`Reading ${SALES_RULE_ENTITY} failed: ${res?.ErrorMessage || 'no answer'}`);
    for (const r of res.Results ?? []) {
        map.set(r.ID.trim().toLowerCase(), {
            ApprovalRequiredRoleID: r.ApprovalRequiredRoleID ?? null,
            ApprovalRequiredRoleName: r.ApprovalRequiredRole ?? null,
            RequiresDecisionWithinAuthority: !!r.RequiresDecisionWithinAuthority,
        });
    }
    return map;
}
