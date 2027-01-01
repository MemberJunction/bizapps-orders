/**
 * @fileoverview ShippingProviderResolver — resolves a company's `ShippingProviderAccount` into
 * a configured `BaseShippingProvider` driver using `MJ: Credentials` (`@memberjunction/credentials`).
 *
 * Security & operational invariants (v2 §3):
 *   1. Account and carrier catalog rows come from `OrdersEngine.Instance` (Rule 1 — cached, zero secrets).
 *   2. Unregistered driver codes are REFUSED (never silently falling back to BaseShippingProvider).
 *   3. Credential decryption elevates via `IntegrationSystemUser(user)` (same pattern as BillComGateway,
 *      since Finance/Ops users intentionally do not hold Read on `MJ: Credentials`).
 *   4. `CredentialEngine.Instance.GetCredential` enforces `ExpiresAt` (throwing `CredentialExpiredError`)
 *      and writes a credential access-audit row.
 *   5. Environment guard refuses any mismatch between `account.IsLiveMode` and `values.environment`.
 *   6. Decrypted credential values live ONLY on the returned per-call driver instance.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { CredentialEngine, CredentialExpiredError } from '@memberjunction/credentials';
import { MJGlobal } from '@memberjunction/global';
import {
    BuildAddressSnapshot,
    LoadOrdersEngine,
    OrdersEngine,
    ParseAddressSnapshot,
    type OrderAddressSnapshot,
} from '@mj-biz-apps/orders-entities';
import { RequireUUID } from './sql-guards.js';
import { IntegrationSystemUser } from './BillComGateway.js';
import {
    BaseShippingProvider,
    type ShippingCredentialValues,
    type ShippingLabelFormat,
    type ShippingProviderAccountConfig,
} from './BaseShippingProvider.js';
import { EnvironmentMismatchReason } from './ShippingBehavior.js';

export class ShippingProviderNotConfiguredError extends Error {
    public readonly ErrorCode: string;
    constructor(message: string, errorCode = 'AuthFailed') {
        super(message);
        this.name = 'ShippingProviderNotConfiguredError';
        this.ErrorCode = errorCode;
    }
}

export interface ShippingCredentialLoader {
    load(
        credentialID: string,
        provider: IMetadataProvider,
        sysUser: UserInfo,
    ): Promise<{ values: ShippingCredentialValues; isExpired: boolean }>;
}

let customCredentialLoader: ShippingCredentialLoader | null = null;

/** Swap the credential loader in unit tests; pass `null` to restore `CredentialEngine.Instance`. */
export function UseShippingCredentialLoader(loader: ShippingCredentialLoader | null): void {
    customCredentialLoader = loader;
}

const defaultCredentialLoader: ShippingCredentialLoader = {
    async load(credentialID: string, provider: IMetadataProvider, sysUser: UserInfo) {
        await CredentialEngine.Instance.Config(false, sysUser, provider);
        const resolved = await CredentialEngine.Instance.GetCredential<Record<string, string>>('', {
            credentialId: credentialID,
            contextUser: sysUser,
            subsystem: 'Orders.Shipping',
        });
        return {
            values: resolved.values,
            isExpired: resolved.expirationStatus === 'expired',
        };
    },
};

function parseConfigJSON(raw: string | null | undefined): Record<string, unknown> {
    if (!raw || !raw.trim()) return {};
    try {
        const parsed = JSON.parse(raw) as unknown;
        return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
            ? (parsed as Record<string, unknown>)
            : {};
    } catch {
        return {};
    }
}

export interface ResolvedShippingDriver {
    Driver: BaseShippingProvider;
    Account: ShippingProviderAccountConfig;
}

/**
 * Resolve a `ShippingProviderAccount` ID to a freshly configured `BaseShippingProvider` instance.
 */
export async function ResolveShippingDriver(
    shippingProviderAccountID: string,
    provider: IMetadataProvider,
    user: UserInfo,
    shipFromOverride?: (OrderAddressSnapshot & { RecipientName?: string | null; Phone?: string | null }) | null,
): Promise<ResolvedShippingDriver> {
    await LoadOrdersEngine(provider, user);

    const account = OrdersEngine.Instance.ShippingProviderAccountByID(shippingProviderAccountID);
    if (!account) {
        throw new ShippingProviderNotConfiguredError(
            `ShippingProviderAccount '${shippingProviderAccountID}' was not found.`,
        );
    }
    if (account.Status !== 'Active') {
        throw new ShippingProviderNotConfiguredError(
            `ShippingProviderAccount '${account.Name}' has Status '${account.Status}'; only Active accounts may call carriers.`,
        );
    }

    const carrier = OrdersEngine.Instance.ShippingProviderByID(account.ShippingProviderID);
    if (!carrier) {
        throw new ShippingProviderNotConfiguredError(
            `ShippingProvider '${account.ShippingProviderID}' for account '${account.Name}' was not found.`,
        );
    }
    if (!carrier.IsActive) {
        throw new ShippingProviderNotConfiguredError(
            `ShippingProvider '${carrier.Name}' (${carrier.Code}) is inactive.`,
        );
    }

    const driver = MJGlobal.Instance.ClassFactory.CreateInstance<BaseShippingProvider>(
        BaseShippingProvider,
        carrier.Code,
    );
    if (!driver || driver.constructor === BaseShippingProvider) {
        throw new ShippingProviderNotConfiguredError(
            `No shipping driver is registered for carrier code '${carrier.Code}'.`,
        );
    }

    let values: ShippingCredentialValues = {};
    if (carrier.CredentialTypeID) {
        if (!account.CredentialID) {
            throw new ShippingProviderNotConfiguredError(
                `ShippingProviderAccount '${account.Name}' requires an MJ: Credentials record for '${carrier.Name}'.`,
                'AuthFailed',
            );
        }
        const sysUser = IntegrationSystemUser(user);
        const loader = customCredentialLoader ?? defaultCredentialLoader;
        let loaded: { values: ShippingCredentialValues; isExpired: boolean };
        try {
            loaded = await loader.load(account.CredentialID, provider, sysUser);
        } catch (err) {
            if (err instanceof CredentialExpiredError) {
                throw new ShippingProviderNotConfiguredError(
                    `The MJ Credential for '${account.Name}' has expired: ${err.message}`,
                    'CredentialExpired',
                );
            }
            throw err;
        }
        if (loaded.isExpired) {
            throw new ShippingProviderNotConfiguredError(
                `The MJ Credential for '${account.Name}' is expired and cannot be used.`,
                'CredentialExpired',
            );
        }
        values = loaded.values;

        // Environment guard (v2 §3): IsLiveMode must match credential.environment
        const envVal = (values as Record<string, string | undefined>).environment;
        const mismatch = EnvironmentMismatchReason(Boolean(account.IsLiveMode), envVal);
        if (mismatch) {
            throw new ShippingProviderNotConfiguredError(mismatch, 'EnvironmentMismatch');
        }
    }

    const configObj = parseConfigJSON(account.ConfigJSON);
    const configShipFrom =
        (configObj.shipFrom as (OrderAddressSnapshot & { RecipientName?: string | null; Phone?: string | null }) | undefined) ??
        null;

    // F-3: Load ShipFromAddressID from MJ_BizApps_Common: Addresses before falling back to ConfigJSON.shipFrom
    let accountShipFrom = shipFromOverride ?? null;
    if (!accountShipFrom && account.ShipFromAddressID) {
        const addrID = RequireUUID(account.ShipFromAddressID, 'ShipFromAddressID');
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const addrRes = await rv.RunView<Record<string, unknown>>(
            {
                EntityName: 'MJ_BizApps_Common: Addresses',
                ExtraFilter: `ID = '${addrID}'`,
                MaxRows: 1,
                ResultType: 'simple',
            },
            user,
        );
        const addrRow = addrRes.Success ? addrRes.Results?.[0] : undefined;
        if (addrRow) {
            const parsed = ParseAddressSnapshot(
                BuildAddressSnapshot(addrRow as unknown as Parameters<typeof BuildAddressSnapshot>[0]),
            );
            if (parsed) {
                accountShipFrom = {
                    ...parsed,
                    RecipientName: configShipFrom?.RecipientName ?? account.Name,
                    Phone: configShipFrom?.Phone ?? null,
                };
            }
        }
    }
    if (!accountShipFrom) {
        accountShipFrom = configShipFrom;
    }

    const accountConfig: ShippingProviderAccountConfig = {
        AccountID: account.ID,
        ShippingProviderID: account.ShippingProviderID,
        ProviderCode: carrier.Code,
        CompanyID: account.CompanyID,
        Name: account.Name,
        CredentialID: account.CredentialID ?? null,
        CarrierAccountNumber: account.CarrierAccountNumber ?? null,
        IsLiveMode: Boolean(account.IsLiveMode),
        DefaultServiceLevel: account.DefaultServiceLevel ?? null,
        LabelFormat: (account.LabelFormat as ShippingLabelFormat) || 'PDF',
        TrackingUrlTemplate: carrier.TrackingUrlTemplate ?? null,
        ShipFrom: accountShipFrom,
        Config: configObj,
    };

    driver.Configure(accountConfig, values);
    return { Driver: driver, Account: accountConfig };
}
