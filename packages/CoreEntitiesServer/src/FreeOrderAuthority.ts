/**
 * @fileoverview Server-side authorization gate and approved system-workflow bypass for Free Orders.
 *
 * Interactive users marking an order as a free order (`OrderHeader.IsFreeOrder = true`) must hold
 * the `MJ.BizApps.Orders.Order.FreeOrder` authorization AND provide a non-empty `FreeOrderReason`.
 *
 * Approved server-side system workflows (for example, CEO welcome boxes or free standing orders)
 * cannot be blocked by interactive role checks, yet must never leave a client-accessible bypass
 * field on the entity. Following the same pattern as `SystemOrderOrigin` (`WeakSet`) and
 * `ReversalAuthority` (`AsyncLocalStorage`):
 *   - {@link MarkSystemFreeOrder} marks a specific `OrderHeaderEntity` instance created in-process;
 *   - {@link WithSystemFreeOrder} scopes an async workflow so any free order it creates/confirms
 *     is authorized as a system workflow.
 *
 * In ALL cases — interactive and system workflows alike — a non-empty `FreeOrderReason` is still
 * mandatory for audit and giveaway value reporting.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { AsyncLocalStorage } from 'node:async_hooks';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import {
    FreeOrderAuthorizationRefusal,
    FreeOrderReasonRefusal,
    IsFreeOrderFlag,
    type FreeOrderFacts,
    type OrderHeaderEntity,
} from '@mj-biz-apps/orders-entities';

const systemFreeOrderWrites = new WeakSet<object>();
const systemFreeOrderScope = new AsyncLocalStorage<{ Authorized: true }>();

/**
 * SERVER-ONLY: mark an order entity as a free order created by an approved system workflow
 * (for example, a CEO welcome box or standing complimentary order). Still requires a non-empty reason.
 */
export function MarkSystemFreeOrder(order: OrderHeaderEntity, reason: string): void {
    const trimmed = (reason ?? '').trim();
    if (!trimmed) {
        throw new Error('A non-empty FreeOrderReason is required even for system free orders.');
    }
    order.IsFreeOrder = true;
    order.FreeOrderReason = trimmed;
    systemFreeOrderWrites.add(order);
}

/**
 * SERVER-ONLY: execute `fn` inside an approved system-workflow scope where setting/confirming
 * `IsFreeOrder = true` bypasses the interactive user authorization check (reason is still required).
 */
export function WithSystemFreeOrder<T>(fn: () => Promise<T>): Promise<T> {
    return systemFreeOrderScope.run({ Authorized: true }, fn);
}

/** True when this order or current async execution is marked as an approved system free-order write. */
export function IsSystemFreeOrderWrite(order: object): boolean {
    return systemFreeOrderWrites.has(order) || !!systemFreeOrderScope.getStore();
}

/**
 * Why `user` may not save or confirm `order` as a free order, or null when allowed.
 *
 * Enforces both:
 *   1. Non-empty `FreeOrderReason` (required for EVERY caller, including system workflows);
 *   2. `MJ.BizApps.Orders.Order.FreeOrder` authorization (skipped only for approved system workflows).
 */
export function FreeOrderGate(
    order: object & FreeOrderFacts,
    provider: IMetadataProvider,
    user: UserInfo | null | undefined,
): string | null {
    if (!IsFreeOrderFlag(order.IsFreeOrder)) return null;
    const reasonRefusal = FreeOrderReasonRefusal(order);
    if (reasonRefusal) return reasonRefusal;
    if (IsSystemFreeOrderWrite(order)) return null;
    return FreeOrderAuthorizationRefusal(user, provider);
}
