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
import { RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import {
    AssessConcession,
    ConcessionAlwaysEscalates,
    ConcessionShare,
    ConcessionValue,
    EffectiveShareLimit,
    PickConcessionTier,
    ResolveRequiresSaleApproval,
    type ConcessionAuthority,
    type ConcessionTierRule,
    type ConcessionValuation,
    type ShareLimitMixTier,
} from './ConcessionBehavior.js';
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
const SETTING_ENTITY = 'MJ_BizApps_Orders: Orders Settings';

const MONEY_TOLERANCE = 0.005;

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

function escalationLabel(targets: readonly string[]): string {
    const first = targets.find((t) => t.trim().length > 0)?.trim();
    if (!first) return 'the next approver';
    return first === 'CompanyCFO' ? "the company's CFO approver" : first;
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
        const approver = userHoldsApprovingRole && escalationTargets.length > 0 ? escalationLabel(escalationTargets) : roleName;
        return {
            Outcome: 'needs_approval',
            Message: `This needs approval from ${approver}. An approval task will be sent when you save.`,
            ApproverLabel: approver,
            CumulativeShare: share,
            Breaches: breaches,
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
    ProductPriceID: string | null;
    DiscountPct: number | null;
    DiscountAmount?: number | null;
    LineTotalNet?: number | null;
    RenewsSubscriptionID?: string | null;
    FallbackDeliveryForm?: LineConcessionForm;
}

/**
 * Preview a line-level Price or Scope concession before saving (golive #511 items 2 & 3).
 * Uses the same pricing standing, valuation, authority mix tiers, and ConcessionLimit tier rules
 * that `OrderConcessionEntityServer` runs on save.
 */
export async function PreviewLineConcession(
    input: PreviewLineConcessionInput,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<LineConcessionPreview> {
    await LoadOrdersEngine(provider, user);
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const orderID = RequireUUID(input.OrderHeaderID, 'OrderHeaderID');
    const lineID = RequireUUID(input.OrderLineID, 'OrderLineID');

    const [standing, heldRes, linesRes, concessionsRes, authRes, rulesRes, settingRes] = await Promise.all([
        ResolveLinePriceStanding(
            {
                ProductID: input.ProductID,
                OrderHeaderID: input.OrderHeaderID,
                Quantity: input.Quantity,
                UnitPrice: input.UnitPrice,
                ProductPriceID: input.ProductPriceID,
            },
            provider,
            user,
        ).catch(() => null),
        rv.RunView<{ OrderLineID: string; Amount: number }>(
            {
                EntityName: ORDER_ADJUSTMENT_ENTITY,
                ExtraFilter:
                    `OrderHeaderID = '${orderID}' AND OrderLineID = '${lineID}' ` +
                    `AND PromotionID IS NULL AND AuthorizedBySalesAuthorityID IS NULL AND ApprovedByUserID IS NULL`,
                Fields: ['OrderLineID', 'Amount'],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        ),
        rv.RunView<{
            ID: string;
            ProductID: string | null;
            ParentOrderLineID: string | null;
            ReversesOrderLineID: string | null;
            Quantity: number;
            UnitPrice: number;
            ProductPriceID: string | null;
        }>(
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}'`,
                Fields: ['ID', 'ProductID', 'ParentOrderLineID', 'ReversesOrderLineID', 'Quantity', 'UnitPrice', 'ProductPriceID'],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        ),
        rv.RunView<{ Status: string; DeliveryForm: string; ComputedValue: number; OrderLineID: string | null }>(
            {
                EntityName: ORDER_CONCESSION_ENTITY,
                ExtraFilter: `OrderHeaderID = '${orderID}' AND Status IN ('Pending', 'Approved')`,
                Fields: ['Status', 'DeliveryForm', 'ComputedValue', 'OrderLineID'],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        ),
        rv.RunView<ConcessionAuthority>(
            {
                EntityName: SALES_AUTHORITY_ENTITY,
                ExtraFilter: `SalesRepUserID = '${RequireUUID(user.ID, 'UserID')}' AND IsActive = 1`,
                Fields: ['ID', 'MaxDiscountPct', 'MaxConcessionValue', 'MaxTermExtensionDays', 'MaxConcessionPctOfContract'],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        ),
        rv.RunView<ConcessionTierRuleWithRole>(
            {
                EntityName: SALES_RULE_ENTITY,
                ExtraFilter: `RuleType = 'ConcessionLimit' AND IsActive = 1`,
                Fields: [
                    'ID',
                    'Name',
                    'ApprovalRequiredRoleID',
                    'ApprovalRequiredRole',
                    'ConcessionTier',
                    'MinConcessionValue',
                    'MinConcessionPctOfContract',
                    'MinTermExtensionDays',
                    'RequiresDecisionWithinAuthority',
                ],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        ),
        rv
            .RunView<{ SettingValue: string | null }>(
                {
                    EntityName: SETTING_ENTITY,
                    ExtraFilter: `SettingKey = 'ConcessionSelfApprovalEscalation'`,
                    Fields: ['SettingValue'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            )
            .catch(() => ({ Success: false, Results: [] as Array<{ SettingValue: string | null }> })),
    ]);

    const qty = Math.abs(Number(input.Quantity ?? 0));
    const charged = Number(input.UnitPrice ?? 0);
    const engine = standing?.EngineUnitPrice ?? null;
    const priceConcession = engine != null && !standing?.IsEnginePrice && !standing?.IsNamedListPick && charged < engine;
    const priceValue = priceConcession
        ? ConcessionValue({ Form: 'Price', ReferenceUnitPrice: engine, ChargedUnitPrice: charged, Quantity: qty }).Value
        : 0;
    const discountPct = input.RenewsSubscriptionID ? 0 : Math.min(1, Math.max(0, Number(input.DiscountPct ?? 0)));
    const discountValue = Money(Math.max(0, charged) * qty * discountPct);
    const heldDiscount = Money(
        (heldRes?.Results ?? []).reduce((sum, r) => sum + Math.max(0, Number(r.Amount ?? 0)), 0),
    );
    const base = (priceConcession ? engine! : Math.max(0, charged)) * qty;
    const totalValue = Money(priceValue + discountValue + heldDiscount);
    const chargedNothing = (priceConcession && charged <= 0) || (base > 0 && totalValue + MONEY_TOLERANCE >= base);
    const deliveryForm: LineConcessionForm =
        totalValue > 0 ? (chargedNothing ? 'Scope' : 'Price') : (input.FallbackDeliveryForm ?? 'Price');
    const valuation: ConcessionValuation = {
        Value: totalValue,
        Percent: base > 0 ? totalValue / base : null,
    };

    const orderLines = (linesRes?.Results ?? []).filter(
        (l) => !l.ParentOrderLineID && !l.ReversesOrderLineID && Number(l.Quantity ?? 0) >= 0,
    );
    let catalogTotal = 0;
    const productTypeIDs = new Set<string>();
    for (const l of orderLines) {
        const lQty = Math.abs(Number(l.Quantity ?? 0));
        const lCharged = Math.max(0, Number(l.UnitPrice ?? 0));
        if (l.ID.toLowerCase() === lineID.toLowerCase()) {
            catalogTotal += base;
        } else if (l.ProductID) {
            const st = await ResolveLinePriceStanding(
                {
                    ProductID: l.ProductID,
                    OrderHeaderID: input.OrderHeaderID,
                    Quantity: l.Quantity,
                    UnitPrice: l.UnitPrice,
                    ProductPriceID: l.ProductPriceID,
                },
                provider,
                user,
            ).catch(() => null);
            const lEngine = st?.EngineUnitPrice ?? null;
            const lBelow = lEngine != null && !st?.IsEnginePrice && !st?.IsNamedListPick && lCharged < lEngine;
            catalogTotal += (lBelow ? lEngine! : lCharged) * lQty;
        } else {
            catalogTotal += lCharged * lQty;
        }
        const prod = l.ProductID ? OrdersEngine.Instance.ProductByID(l.ProductID) : null;
        if (prod?.ProductTypeID) productTypeIDs.add(prod.ProductTypeID.toLowerCase());
    }
    catalogTotal = Money(catalogTotal);

    // Other active concessions on the order (matching ConcessionGate.concessionTotal).
    const activeConcessions = concessionsRes?.Results ?? [];
    const lineMax = new Map<string, number>();
    let otherTotal = 0;
    for (const r of activeConcessions) {
        if (r.OrderLineID && r.OrderLineID.toLowerCase() === lineID.toLowerCase() && (r.DeliveryForm === 'Price' || r.DeliveryForm === 'Scope')) {
            continue;
        }
        const val = Number(r.ComputedValue ?? 0);
        if (r.OrderLineID && (r.DeliveryForm === 'Price' || r.DeliveryForm === 'Scope')) {
            const k = r.OrderLineID.toLowerCase();
            lineMax.set(k, Math.max(lineMax.get(k) ?? 0, val));
        } else {
            otherTotal += val;
        }
    }
    for (const v of lineMax.values()) otherTotal += v;
    otherTotal = Money(otherTotal);

    // Authority + mix tiers
    let authority: ConcessionAuthority | null = authRes?.Results?.[0] ?? null;
    if (authority) {
        authority = {
            ID: authority.ID,
            MaxDiscountPct: authority.MaxDiscountPct == null ? null : Number(authority.MaxDiscountPct),
            MaxConcessionValue: authority.MaxConcessionValue == null ? null : Number(authority.MaxConcessionValue),
            MaxTermExtensionDays: authority.MaxTermExtensionDays == null ? null : Number(authority.MaxTermExtensionDays),
            MaxConcessionPctOfContract:
                authority.MaxConcessionPctOfContract == null ? null : Number(authority.MaxConcessionPctOfContract),
        };
        if (authority.MaxConcessionPctOfContract != null) {
            const mixRes = await rv
                .RunView<ShareLimitMixTier>(
                    {
                        EntityName: SALES_AUTHORITY_MIX_TIER_ENTITY,
                        ExtraFilter: `SalesAuthorityID = '${RequireUUID(authority.ID, 'SalesAuthorityID')}'`,
                        Fields: ['MinProductTypes', 'MaxConcessionPctOfContract'],
                        ResultType: 'simple',
                        BypassCache: true,
                    },
                    user,
                )
                .catch(() => ({ Success: false, Results: [] as ShareLimitMixTier[] }));
            const tiers = (mixRes?.Results ?? []).map((t) => ({
                MinProductTypes: Number(t.MinProductTypes),
                MaxConcessionPctOfContract: Number(t.MaxConcessionPctOfContract),
            }));
            if (tiers.length > 0) {
                authority = {
                    ...authority,
                    MaxConcessionPctOfContract: EffectiveShareLimit(
                        authority.MaxConcessionPctOfContract,
                        tiers,
                        productTypeIDs.size,
                    ),
                };
            }
        }
    }

    // Sale approval requirement from cached product/category/type hierarchy
    const requiresSaleApproval = !input.RenewsSubscriptionID && productRequiresSaleApprovalCached(input.ProductID);

    const tiers: ConcessionTierRuleWithRole[] = (rulesRes?.Results ?? []).map((r) => ({
        ID: r.ID,
        Name: r.Name,
        ApprovalRequiredRoleID: r.ApprovalRequiredRoleID ?? null,
        ApprovalRequiredRoleName: (r as unknown as { ApprovalRequiredRole?: string | null }).ApprovalRequiredRole ?? null,
        ConcessionTier: r.ConcessionTier == null ? null : Number(r.ConcessionTier),
        MinConcessionValue: r.MinConcessionValue == null ? null : Number(r.MinConcessionValue),
        MinConcessionPctOfContract: r.MinConcessionPctOfContract == null ? null : Number(r.MinConcessionPctOfContract),
        MinTermExtensionDays: r.MinTermExtensionDays == null ? null : Number(r.MinTermExtensionDays),
        RequiresDecisionWithinAuthority: !!r.RequiresDecisionWithinAuthority,
    }));

    const userRoleIDs = new Set<string>(
        (user.UserRoles ?? []).map((ur) => String(ur.RoleID ?? '').trim().toLowerCase()).filter(Boolean),
    );
    const rawEscalation = settingRes?.Results?.[0]?.SettingValue ?? '';
    const escalationTargets = rawEscalation
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);

    const evaluated = EvaluateConcessionPreviewOutcome({
        DeliveryForm: deliveryForm,
        Valuation: valuation,
        CatalogTotal: catalogTotal,
        OtherConcessionsTotal: otherTotal,
        RequiresSaleApproval: requiresSaleApproval,
        Authority: authority,
        Tiers: tiers,
        UserRoleIDs: userRoleIDs,
        SelfApprovalEscalationTargets: escalationTargets,
    });

    const productName = input.ProductName?.trim() || OrdersEngine.Instance.ProductByID(input.ProductID)?.Name || 'Product';
    const lineNet =
        input.LineTotalNet != null
            ? Money(Number(input.LineTotalNet))
            : Money(Math.max(0, charged * qty * (1 - discountPct) - Number(input.DiscountAmount ?? 0)));
    const listTotal = engine != null ? Money(engine * qty) : null;

    return {
        OrderHeaderID: input.OrderHeaderID,
        OrderLineID: input.OrderLineID,
        LineNumber: input.LineNumber,
        ProductName: productName,
        Quantity: qty,
        UnitPrice: charged,
        ListUnitPrice: engine,
        LineNet: lineNet,
        ListTotal: listTotal,
        DeliveryForm: deliveryForm,
        ComputedValue: totalValue,
        Percent: valuation.Percent,
        DiscountPct: discountPct,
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
            UnitPrice: charged,
            LineTotalNet: lineNet,
            ListUnitPrice: engine,
        }),
    };
}

function productRequiresSaleApprovalCached(productID: string): boolean {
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

export interface PendingConcessionDecisionFacts {
    Status: string;
    DeliveryForm: string;
    RequestedByUserID: string | null;
    SalesRuleID: string | null;
}

export interface PendingConcessionRuleFacts {
    ApprovalRequiredRoleID: string | null;
    ApprovalRequiredRoleName?: string | null;
    RequiresDecisionWithinAuthority?: boolean;
}

export interface PendingConcessionDecisionEligibility {
    CanDecide: boolean;
    CanWithdraw: boolean;
    WaitingOn: string | null;
}

/**
 * Pure UI eligibility check for showing Approve / Decline / Withdraw buttons on a Pending
 * concession row in the Order form (golive #511 item 4). The server (`OrderConcessionEntityServer`)
 * always enforces the final rule on save.
 */
export function PendingConcessionActionsForUser(
    concession: PendingConcessionDecisionFacts,
    currentUserID: string | null | undefined,
    userRoleIDs: ReadonlySet<string>,
    rule: PendingConcessionRuleFacts | null,
    selfApprovalEscalationTargets: readonly string[] = [],
): PendingConcessionDecisionEligibility {
    if (concession.Status !== 'Pending') {
        return { CanDecide: false, CanWithdraw: false, WaitingOn: null };
    }
    const uid = (currentUserID ?? '').trim().toLowerCase();
    const requesterID = (concession.RequestedByUserID ?? '').trim().toLowerCase();
    const isRequester = !!uid && !!requesterID && uid === requesterID;
    const roleID = (rule?.ApprovalRequiredRoleID ?? '').trim().toLowerCase();
    const roleName = rule?.ApprovalRequiredRoleName?.trim() || 'approver';

    let waitingOn = roleName;
    let canDecide = false;

    if (roleID && userRoleIDs.has(roleID)) {
        const selfBlocked =
            isRequester &&
            (ConcessionAlwaysEscalates(concession.DeliveryForm as never) ||
                !!rule?.RequiresDecisionWithinAuthority ||
                selfApprovalEscalationTargets.length > 0);
        canDecide = !selfBlocked;
    }

    if (isRequester && selfApprovalEscalationTargets.length > 0 && roleID && userRoleIDs.has(roleID)) {
        waitingOn = escalationLabel(selfApprovalEscalationTargets);
    }

    return {
        CanDecide: canDecide,
        CanWithdraw: isRequester,
        WaitingOn: waitingOn,
    };
}

/** Load SalesRule approval metadata for a set of SalesRuleIDs, keyed by lowercased rule ID. */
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
    for (const r of res?.Results ?? []) {
        map.set(r.ID.trim().toLowerCase(), {
            ApprovalRequiredRoleID: r.ApprovalRequiredRoleID ?? null,
            ApprovalRequiredRoleName: r.ApprovalRequiredRole ?? null,
            RequiresDecisionWithinAuthority: !!r.RequiresDecisionWithinAuthority,
        });
    }
    return map;
}
