import { Metadata, RunView, type IMetadataProvider } from '@memberjunction/core';
import { ApplicationSettingEngine } from '@memberjunction/core-entities';
import {
    BuildExternalReferenceUrl,
    ExternalReferenceUrlSettingName,
    FindOrdersApplicationID,
    type ExternalReferenceKind,
} from '@mj-biz-apps/orders-entities';

const PAYMENT_PROVIDER_ENTITY = 'MJ_BizApps_Orders: Payment Providers';
const PAYMENT_PROVIDER_TYPE_ENTITY = 'MJ_BizApps_Orders: Payment Provider Types';

interface ProviderRow {
    ID: string;
    PaymentProviderTypeID: string;
    IsLiveMode: boolean;
}

const key = (id: string | null | undefined): string => String(id ?? '').toLowerCase();

/**
 * Gives the address that opens a provider's reference in the provider's own site, or `null` when
 * the reference should show as plain text.
 *
 * @param paymentProviderID The `PaymentProvider` row the reference came through.
 */
export type ExternalReferenceLinker = (paymentProviderID: string | null | undefined, kind: ExternalReferenceKind, reference: string | null | undefined) => string | null;

/** Links nothing. What a screen starts with, and what it keeps when the settings cannot be read. */
export const NO_EXTERNAL_REFERENCE_LINKS: ExternalReferenceLinker = () => null;

/**
 * Loads what a screen needs to turn provider references into links (bc-aidp-next-golive#514).
 *
 * The address pattern is an Orders application setting per provider type, named from the type's
 * code (`BillComInvoiceUrlPattern`); see `external-reference-links.ts` in orders-entities. The
 * linker goes from the provider row to its type's code to that setting. The provider rows and types
 * are two small reads of seeded metadata, made once here. A screen calls the linker once per row
 * when its rows load and keeps the answer on the row.
 *
 * A provider row that is not in live mode is never linked: the pattern is the production site's.
 *
 * Never throws. A user who cannot read application settings, or a host without the setting, gets
 * {@link NO_EXTERNAL_REFERENCE_LINKS}: references show as text, which is how they showed before.
 */
export async function LoadExternalReferenceLinker(provider?: IMetadataProvider | null): Promise<ExternalReferenceLinker> {
    try {
        const md = provider ?? Metadata.Provider;
        const rv = new RunView();
        const [, types, providers] = await Promise.all([
            ApplicationSettingEngine.Instance.Config(false, md?.CurrentUser, md ?? undefined),
            rv.RunView<{ ID: string; Code: string }>({ EntityName: PAYMENT_PROVIDER_TYPE_ENTITY, Fields: ['ID', 'Code'], ResultType: 'simple' }),
            rv.RunView<ProviderRow>({ EntityName: PAYMENT_PROVIDER_ENTITY, Fields: ['ID', 'PaymentProviderTypeID', 'IsLiveMode'], ResultType: 'simple' }),
        ]);
        const codeByType = new Map((types.Results ?? []).map((t) => [key(t.ID), t.Code]));
        const providerByID = new Map((providers.Results ?? []).map((p) => [key(p.ID), p]));
        const applicationID = FindOrdersApplicationID(md?.Applications);

        return (paymentProviderID, kind, reference) => {
            try {
                const paymentProvider = providerByID.get(key(paymentProviderID));
                const name = ExternalReferenceUrlSettingName(codeByType.get(key(paymentProvider?.PaymentProviderTypeID)), kind);
                if (!paymentProvider || !name) return null;
                return BuildExternalReferenceUrl(ApplicationSettingEngine.Instance.GetSetting(name, applicationID), reference, paymentProvider.IsLiveMode);
            } catch {
                return null;
            }
        };
    } catch {
        return NO_EXTERNAL_REFERENCE_LINKS;
    }
}
