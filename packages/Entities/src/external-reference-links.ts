/**
 * Links from a payment provider's reference to the page that shows it in the provider's own site.
 *
 * An external invoice carries the provider's reference for it (`ExternalInvoice.ExternalInvoiceRef`),
 * an external payment its own (`ExternalPayment.ExternalPaymentRef`), and a bill-to party the
 * provider's customer (`ExternalCustomer.ExternalCustomerRef`). A person who wants to see one of
 * those in the provider's site otherwise copies the reference and builds the address by hand
 * (bc-aidp-next-golive#514).
 *
 * THE PATTERN IS A SETTING, ONE PER PROVIDER TYPE. The address is the provider's, and it differs by
 * provider and by environment (a sandbox has another host), so it is not in code. Each provider type
 * has its own Orders application setting, named from the type's `Code`:
 * `<Code><Kind>UrlPattern`, for example `BillComInvoiceUrlPattern`. A second provider is a second
 * setting row and no code change. A type with no setting, or an empty one, has no link, and its
 * references stay plain text.
 *
 * THE PATTERN IS FOR LIVE PROVIDERS. A provider row that is not in live mode (`IsLiveMode` off) talks
 * to the provider's sandbox, whose site has another host, so its references are never linked: a link
 * to the production site for a sandbox reference opens nothing.
 *
 * Pure: this module names the setting and builds the address. Reading the setting is the caller's,
 * because the two tiers read settings differently (`OrdersSettings` on the server, MJ's
 * `ApplicationSettingEngine` in the browser).
 *
 * @module @mj-biz-apps/orders-entities
 */

/**
 * The names the Orders `MJ: Applications` row has gone by, the current one first. Orders application
 * settings hang off that row, so both tiers find it by these names: `OrdersSettings` on the server,
 * the link loader in the browser.
 */
export const ORDERS_APPLICATION_NAMES: readonly string[] = ['__mj_BizAppsOrders', 'MJ_BizApps_Orders', 'Orders'];

/**
 * The ID of the application row the Orders settings hang off, or `undefined` when there is none.
 *
 * The names are tried in order, not the applications: a host can hold both `__mj_BizAppsOrders` and
 * a navigation application called `Orders`, and the settings are on the first. Taking whichever of
 * the two the metadata lists first would read every app-scoped setting as unset.
 */
export function FindOrdersApplicationID(applications: ReadonlyArray<{ ID: string; Name: string }> | null | undefined): string | undefined {
    for (const name of ORDERS_APPLICATION_NAMES) {
        const match = applications?.find((a) => a.Name === name);
        if (match) return match.ID;
    }
    return undefined;
}

/** What the reference names in the provider's site. Each kind has its own page, so its own pattern. */
export type ExternalReferenceKind = 'Invoice' | 'Payment' | 'Customer';

/** Where the reference goes in a pattern, for example `https://provider.example/invoice/{ref}`. */
export const EXTERNAL_REFERENCE_PLACEHOLDER = '{ref}';

/**
 * The Orders application setting that holds a provider type's pattern for one kind of reference, or
 * `null` when the type code cannot name a setting.
 *
 * @param typeCode `PaymentProviderType.Code`, for example `BillCom`.
 */
export function ExternalReferenceUrlSettingName(typeCode: string | null | undefined, kind: ExternalReferenceKind): string | null {
    const code = (typeCode ?? '').trim();
    return /^[A-Za-z0-9_]+$/.test(code) ? `${code}${kind}UrlPattern` : null;
}

/**
 * The address a reference opens, or `null` when it should show as plain text.
 *
 * `null` for a provider that is not in live mode, an empty reference, an empty pattern, a pattern
 * without `{ref}`, and anything that is not an http(s) address: the result becomes an `href`, so a
 * `javascript:` value must never pass.
 * The reference is percent-encoded, so one carrying `/`, `?` or `#` cannot change where the link goes.
 */
export function BuildExternalReferenceUrl(
    pattern: string | null | undefined,
    reference: string | null | undefined,
    isLiveMode: boolean | null | undefined,
): string | null {
    if (!isLiveMode) return null;
    const template = (pattern ?? '').trim();
    const ref = (reference ?? '').trim();
    if (!template || !ref || !template.includes(EXTERNAL_REFERENCE_PLACEHOLDER)) return null;

    const address = template.split(EXTERNAL_REFERENCE_PLACEHOLDER).join(encodeURIComponent(ref));
    try {
        const url = new URL(address);
        return url.protocol === 'https:' || url.protocol === 'http:' ? url.href : null;
    } catch {
        return null;
    }
}
