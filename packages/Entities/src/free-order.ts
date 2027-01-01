/**
 * @fileoverview Free / complimentary order rules — shared across browser, server, and tests.
 *
 * A free order (`OrderHeader.IsFreeOrder = true`) is an order-level decision, NEVER a property of a
 * Product: the exact same catalog product sells at its normal price on an ordinary order and can be
 * given away at $0 on a free order (e.g., CEO welcome box, standing complimentary giveaway) while
 * every line still preserves its normal catalog `UnitPrice` for giveaway value reporting.
 *
 * Marking an order as a free order requires:
 *   1. The `MJ.BizApps.Orders.Order.FreeOrder` authorization (FAILS CLOSED — missing authorization
 *      metadata is held by nobody; approved server-side system workflows bypass via
 *      `FreeOrderAuthority` on the server); AND
 *   2. A non-empty `FreeOrderReason` (<= 500 characters), persisted for audit and reporting.
 *
 * @module @mj-biz-apps/orders-entities
 */
import { Metadata, type AuthorizationInfo, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { PermissionNotSetUp } from './permission-messages';
import { LineGross, Money } from './pricing/PricingBehavior';
import { UserHasAuthorization } from './pricing/priceOverride';

export const ORDER_FREE_ORDER_AUTH = 'MJ.BizApps.Orders.Order.FreeOrder';
export const FREE_ORDER_REASON_MAX_LENGTH = 500;
export const FREE_ORDER_REASON_REQUIRED = 'Enter a reason for marking this as a free order.';

type AuthorizationSource = IMetadataProvider | { Authorizations?: AuthorizationInfo[] };

/** Minimal order fields needed to check free-order state and reason. */
export interface FreeOrderFacts {
    IsFreeOrder?: boolean | number | string | null;
    FreeOrderReason?: string | null;
}

/** True when the flag represents an enabled free order (handles boolean and raw DB 0/1 values). */
export function IsFreeOrderFlag(value: boolean | number | string | null | undefined): boolean {
    return value === true || value === 1 || value === '1' || value === 'true';
}

/** True when `reason` contains non-whitespace text. */
export function HasFreeOrderReason(reason: string | null | undefined): boolean {
    return (reason ?? '').trim().length > 0;
}

/** True when the order is flagged as a free order AND carries a non-empty reason. */
export function IsValidFreeOrder(order: FreeOrderFacts | null | undefined): boolean {
    if (!order) return false;
    return IsFreeOrderFlag(order.IsFreeOrder) && HasFreeOrderReason(order.FreeOrderReason);
}

/**
 * Refusal message when `IsFreeOrder` is set without a valid `FreeOrderReason`, or null when valid.
 */
export function FreeOrderReasonRefusal(order: FreeOrderFacts | null | undefined): string | null {
    if (!order || !IsFreeOrderFlag(order.IsFreeOrder)) return null;
    const trimmed = (order.FreeOrderReason ?? '').trim();
    if (trimmed.length === 0) return FREE_ORDER_REASON_REQUIRED;
    if (trimmed.length > FREE_ORDER_REASON_MAX_LENGTH) {
        return `Free order reason cannot exceed ${FREE_ORDER_REASON_MAX_LENGTH} characters.`;
    }
    return null;
}

/**
 * Whether `user` holds `MJ.BizApps.Orders.Order.FreeOrder` (directly or through an ancestor).
 * FAILS CLOSED: an uninstalled authorization row is held by nobody.
 */
export function UserCanCreateFreeOrder(
    user: UserInfo | null | undefined,
    provider?: AuthorizationSource,
): boolean {
    return UserHasAuthorization(ORDER_FREE_ORDER_AUTH, user, provider);
}

/**
 * Why `user` may not mark or confirm a free order, or null when they may.
 */
export function FreeOrderAuthorizationRefusal(
    user: UserInfo | null | undefined,
    provider?: AuthorizationSource,
): string | null {
    const auths = provider?.Authorizations ?? new Metadata().Authorizations ?? [];
    if (!auths.some((a) => a.Name === ORDER_FREE_ORDER_AUTH)) {
        return PermissionNotSetUp('Marking an order as a free order', ORDER_FREE_ORDER_AUTH);
    }
    if (!UserCanCreateFreeOrder(user, { Authorizations: auths })) {
        return 'You do not have permission to mark an order as a free order. Please request this from an authorized user.';
    }
    return null;
}

/** Minimal line shape for computing catalog giveaway value on a free order. */
export interface GiveawayLineFacts {
    Quantity?: number | null;
    UnitPrice?: number | null;
    ExtendedAmount?: number | null;
    IsRollupParent?: boolean | number | null;
    ReversesOrderLineID?: string | null;
}

/**
 * Total catalog value of the lines on a free order, for giveaway value reporting.
 * Excludes rollup parent lines (whose children carry the value) and reversal lines.
 */
export function OrderGiveawayValue(lines: readonly GiveawayLineFacts[]): number {
    let total = 0;
    for (const line of lines) {
        if (line.IsRollupParent === true || line.IsRollupParent === 1) continue;
        if (line.ReversesOrderLineID) continue;
        const qty = Number(line.Quantity ?? 0);
        if (qty <= 0) continue;
        total += LineGross(qty, Number(line.UnitPrice ?? 0), line.ExtendedAmount);
    }
    return Money(total);
}
