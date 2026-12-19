import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import { ApplicationSettingEngine } from '@memberjunction/core-entities';
import { CONCESSION_SELF_APPROVAL_ESCALATION_SETTING, FindOrdersApplicationID } from '@mj-biz-apps/orders-entities';

/**
 * The `ConcessionSelfApprovalEscalation` targets, in order; empty when the setting is unset
 * (bc-aidp-next-golive#320). It is an Orders application setting, read here through MJ's
 * `ApplicationSettingEngine` as `OrdersSettings` reads it on the server.
 *
 * Throws when the settings cannot be loaded, so a caller does not mistake that for "unset".
 */
export async function LoadConcessionEscalationTargets(provider?: IMetadataProvider | null): Promise<string[]> {
    const md = provider ?? Metadata.Provider;
    await ApplicationSettingEngine.Instance.Config(false, md?.CurrentUser, md ?? undefined);
    const raw = ApplicationSettingEngine.Instance.GetSetting(
        CONCESSION_SELF_APPROVAL_ESCALATION_SETTING,
        FindOrdersApplicationID(md?.Applications),
    );
    return (raw ?? '')
        .split(',')
        .map((target) => target.trim())
        .filter(Boolean);
}
