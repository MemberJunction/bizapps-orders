import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import { ApplicationSettingEngine } from '@memberjunction/core-entities';
import {
    BuildExternalReferenceUrl,
    ExternalReferenceUrlSettingName,
    FindOrdersApplicationID,
    LoadOrdersEngine,
    OrdersEngine,
    type ExternalReferenceKind,
} from '@mj-biz-apps/orders-entities';

/**
 * Gives the address that opens a provider's reference in the provider's own site, or `null` when
 * the reference should show as plain text.
 *
 * @param paymentProviderID The `PaymentProvider` row the reference came through.
 */
export type ExternalReferenceLinker = (paymentProviderID: string | null | undefined, kind: ExternalReferenceKind, reference: string | null | undefined) => string | null;

/** Links nothing. What a screen starts with, and what it keeps when the settings cannot be read. */
export const NO_EXTERNAL_REFERENCE_LINKS: ExternalReferenceLinker = () => null;  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout

/**
 * Loads what a screen needs to turn provider references into links (bc-aidp-next-golive#514).
 *
 * The address pattern is an Orders application setting per provider type, named from the type's
 * code (`BillComInvoiceUrlPattern`); see `external-reference-links.ts` in orders-entities. The
 * linker goes from the provider row to its type's code to that setting, all from the two engines'
 * caches. A screen calls it once per row when its rows load and keeps the answer on the row.
 *
 * A provider row that is not in live mode is never linked: the pattern is the production site's.
 *
 * Never throws. A user who cannot read application settings, or a host without the setting, gets
 * {@link NO_EXTERNAL_REFERENCE_LINKS}: references show as text, which is how they showed before.
 */
export async function LoadExternalReferenceLinker(provider?: IMetadataProvider | null): Promise<ExternalReferenceLinker> {
    try {
        const md = provider ?? Metadata.Provider;
        await Promise.all([
            LoadOrdersEngine(md, md?.CurrentUser),
            ApplicationSettingEngine.Instance.Config(false, md?.CurrentUser, md ?? undefined),
        ]);
        const applicationID = FindOrdersApplicationID(md?.Applications);

        return (paymentProviderID, kind, reference) => {
            try {
                const engine = OrdersEngine.Instance;
                const paymentProvider = engine.PaymentProviderByID(paymentProviderID);
                const name = ExternalReferenceUrlSettingName(engine.PaymentProviderTypeByID(paymentProvider?.PaymentProviderTypeID)?.Code, kind);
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
