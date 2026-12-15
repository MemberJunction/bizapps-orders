/**
 * Two-level order-line price override, gated by MJ authorizations.
 *
 *   MJ.BizApps.Orders.Price.Override        parent
 *   MJ.BizApps.Orders.Price.OverrideList    pick another named applicable price
 *   MJ.BizApps.Orders.Price.OverrideAny     type any unit price (implies list via parent)
 *
 * The catalog missing the parent row means metadata has not been synced — the gate is off so
 * existing IT / pre-sync saves keep working. Once the rows exist, a stated price that is not
 * the engine result needs a grant.
 */
import {
    AuthorizationEvaluator,
    Metadata,
    type AuthorizationInfo,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { Money } from './PricingBehavior.js';

export const PRICE_OVERRIDE_AUTH = {
    Parent: 'MJ.BizApps.Orders.Price.Override',
    List: 'MJ.BizApps.Orders.Price.OverrideList',
    Any: 'MJ.BizApps.Orders.Price.OverrideAny',
} as const;

export type PriceOverrideKind = 'none' | 'list' | 'any';

function authorizationCatalog(provider?: IMetadataProvider | { Authorizations?: AuthorizationInfo[] }): AuthorizationInfo[] {
    return provider?.Authorizations ?? new Metadata().Authorizations ?? [];
}

export function priceOverrideCatalogInstalled(provider?: IMetadataProvider | { Authorizations?: AuthorizationInfo[] }): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    return authorizationCatalog(provider).some((a) => a.Name === PRICE_OVERRIDE_AUTH.Parent);
}

export function userPriceOverrideKind(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    user: UserInfo | null | undefined,
    provider?: IMetadataProvider | { Authorizations?: AuthorizationInfo[] },
): PriceOverrideKind {
    if (!user) return 'none';
    const auths = authorizationCatalog(provider);
    const find = (name: string) => auths.find((a) => a.Name === name);
    const evaluator = new AuthorizationEvaluator();
    const any = find(PRICE_OVERRIDE_AUTH.Any);
    if (any && evaluator.UserCanExecuteWithAncestors(any, user, auths)) return 'any';
    const list = find(PRICE_OVERRIDE_AUTH.List);
    if (list && evaluator.UserCanExecuteWithAncestors(list, user, auths)) return 'list';
    const parent = find(PRICE_OVERRIDE_AUTH.Parent);
    if (parent && evaluator.UserCanExecuteWithAncestors(parent, user, auths)) return 'any';
    return 'none';
}

/**
 * Whether `user` holds the named authorization (directly or through an ancestor). FAILS CLOSED:
 * an authorization missing from the catalog is held by nobody. The price-override gate stays open
 * before its metadata is synced; a caller that must never be open — progress attestation — uses this.
 */
export function UserHasAuthorization(
    name: string,
    user: UserInfo | null | undefined,
    provider?: IMetadataProvider | { Authorizations?: AuthorizationInfo[] },
): boolean {
    if (!user) return false;
    const auths = authorizationCatalog(provider);
    const auth = auths.find((a) => a.Name === name);
    return !!auth && new AuthorizationEvaluator().UserCanExecuteWithAncestors(auth, user, auths);
}

export function moneyEqual(a: number, b: number): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    return Money(a) === Money(b);
}

const uuidKey = (id: string | null | undefined): string => (id ?? '').trim().toLowerCase();

export function isEnginePrice(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    line: { UnitPrice?: number | null; ProductPriceID?: string | null },
    engine: { UnitPrice: number; ProductPriceID: string | null },
): boolean {
    if (!moneyEqual(Number(line.UnitPrice ?? 0), engine.UnitPrice)) return false;
    return uuidKey(line.ProductPriceID) === uuidKey(engine.ProductPriceID);
}

export function isNamedListPick(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    line: { UnitPrice?: number | null; ProductPriceID?: string | null },
    applicable: Array<{ ID: string; UnitPrice: number }>,
): boolean {
    const id = uuidKey(line.ProductPriceID);
    if (!id) return false;
    const hit = applicable.find((p) => uuidKey(p.ID) === id);
    if (!hit) return false;
    return moneyEqual(Number(line.UnitPrice ?? 0), hit.UnitPrice);
}

/**
 * The line says its price was overridden and gives no reason for it.
 *
 * `PriceOverrideReason` is the audit trail for a price that left the rules: who reviews the order
 * later reads it instead of guessing at a concession. Whitespace is not a reason. The flag is read
 * loosely because it arrives as a boolean from the entity and as 0/1 from a raw row.
 *
 * Nothing here decides WHETHER the flag is right — that is the client's job at the moment of the
 * pick, comparing against the engine default — only whether a flagged line explains itself.
 */
export function priceOverrideReasonMissing(line: {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    PriceOverridden?: boolean | number | string | null;
    PriceOverrideReason?: string | null;
}): boolean {
    const flag = line.PriceOverridden;
    const overridden = flag === true || flag === 1 || flag === '1' || flag === 'true';
    if (!overridden) return false;
    return (line.PriceOverrideReason ?? '').trim() === '';
}

/** The refusal an operator sees when a flagged line carries no reason. */
export const PRICE_OVERRIDE_REASON_REQUIRED = 'Enter a reason for the price override';
