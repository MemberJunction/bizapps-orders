/**
 * @fileoverview Caller permission gate run before external-rail gateways elevate to the system user.
 *
 * `DefaultBillComGateway`, `DefaultHubSpotPaymentsGateway`, and `ConnectorForCompanyIntegration`
 * read `MJ: Credentials` / `MJ: Company Integrations` / `MJ: Integrations` and invoke external
 * connectors as the server's system user so non-admin roles (e.g. Finance) can operate external
 * invoicing and payment polling without being granted Read on `MJ: Credentials`.
 *
 * Because the connector call often happens BEFORE the operation's first local write as the caller,
 * each external-rail operation must verify up front that the signed-in caller holds the Orders
 * entity write permissions the operation will exercise — failing closed if user, entity metadata,
 * or permission checks are absent.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

export type RailRequiredAction = 'Create' | 'Update';

export interface RailEntityRequirement {
    EntityName: string;
    Action: RailRequiredAction;
}

/**
 * Verify the signed-in caller holds the Orders entity write permissions an external-rail operation
 * will exercise BEFORE the gateway elevates to the system user to read `MJ: Credentials` or invoke
 * the external connector. Fails closed when the user, entity metadata, or permission check is absent.
 *
 * Returns `null` when permitted, or a refusal message naming the missing permission.
 */
export function CheckRailCallerPermissions(
    provider: IMetadataProvider,
    user: UserInfo | null | undefined,
    requirements: readonly RailEntityRequirement[],
): string | null {
    if (!user) {
        return 'Permission denied: a signed-in user is required to run external rail operations.';
    }
    for (const req of requirements) {
        const entity = typeof provider?.EntityByName === 'function' ? provider.EntityByName(req.EntityName) : undefined;
        const perms = entity && typeof entity.GetUserPermisions === 'function' ? entity.GetUserPermisions(user) : null;
        const allowed = perms ? (req.Action === 'Create' ? !!perms.CanCreate : !!perms.CanUpdate) : false;
        if (!allowed) {
            return `Permission denied: you do not have permission to ${req.Action} ${req.EntityName} records.`;
        }
    }
    return null;
}
