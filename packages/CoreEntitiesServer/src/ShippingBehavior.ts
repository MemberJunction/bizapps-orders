/**
 * @fileoverview Pure domain rules for the Shipping Engine — zero database dependencies.
 *
 * Covers:
 *   - `ShippingAccountSelector.Select`: active window, default & priority ordering
 *   - `NextShipmentStatus`: monotonic status transitions with terminal locks
 *   - `LinesNowFulfilled`: partial-box fulfillment rollup across `OrderShipmentLine`
 *   - `IsEnvironmentMismatch`: sandbox vs production credential guard
 *   - `ComputeWeeklyRemaining`: ISO-week batch label throttle arithmetic
 *   - `VerifyHmacSha256`: constant-time webhook signature validation (Web Crypto)
 *   - `SanitizeShippingError`: strips bearer tokens / secrets before persisting `LastError`
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { CanonicalShipmentEventCode, ShippingEnvironment } from './BaseShippingProvider.js';

export type OrderShipmentStatus =
    | 'Pending'
    | 'LabelRequested'
    | 'LabelFailed'
    | 'LabelCreated'
    | 'InTransit'
    | 'OutForDelivery'
    | 'Delivered'
    | 'Exception'
    | 'CancelRequested'
    | 'Cancelled'
    | 'Returned';

export const TERMINAL_SHIPMENT_STATUSES: ReadonlySet<OrderShipmentStatus> = new Set([
    'Delivered',
    'Cancelled',
    'Returned',
]);

/** Monotonic progress sequence per status (matches ShipmentEventType.Sequence). */
export const SHIPMENT_STATUS_SEQUENCE: Readonly<Record<OrderShipmentStatus, number>> = {
    Pending: 0,
    LabelRequested: 5,
    LabelFailed: 5,
    LabelCreated: 10,
    InTransit: 30,
    OutForDelivery: 40,
    Delivered: 50,
    Exception: 60,
    CancelRequested: 65,
    Cancelled: 70,
    Returned: 80,
};

export interface SelectableShippingAccount {
    ID: string;
    ShippingProviderID: string;
    CompanyID: string;
    Name: string;
    Status: string;
    Priority: number;
    StartsAt: Date | string | null;
    EndsAt: Date | string | null;
    IsDefault: boolean;
}

export interface SelectableShippingProvider {
    ID: string;
    Code: string;
    IsActive: boolean;
}

/**
 * Pure company shipping-account selector (v2 §1).
 *
 * 1. Filters to `CompanyID` match, `Status === 'Active'`, and `StartsAt <= asOf < EndsAt`
 *    (where NULL bounds are open).
 * 2. When `carrierCode` is supplied, restricts to accounts whose provider matches `carrierCode`
 *    (case-insensitive).
 * 3. Orders deterministically by `IsDefault DESC, Priority ASC, Name ASC`.
 *
 * This is the single seam a future `ShippingAccountRule` table plugs into without schema changes.
 */
export class ShippingAccountSelector {
    public static Select<T extends SelectableShippingAccount>(
        accounts: readonly T[],
        companyID: string,
        asOf: Date,
        carrierCode?: string | null,
        providersByID?: ReadonlyMap<string, SelectableShippingProvider>,
    ): T | null {
        const ordered = ShippingAccountSelector.RankEligible(accounts, companyID, asOf, carrierCode, providersByID);
        return ordered[0] ?? null;
    }

    public static RankEligible<T extends SelectableShippingAccount>(
        accounts: readonly T[],
        companyID: string,
        asOf: Date,
        carrierCode?: string | null,
        providersByID?: ReadonlyMap<string, SelectableShippingProvider>,
    ): T[] {
        const targetCompany = companyID.trim().toLowerCase();
        const targetCarrier = carrierCode ? carrierCode.trim().toLowerCase() : null;
        const asOfMs = asOf.getTime();

        return accounts
            .filter((a) => {
                if ((a.CompanyID ?? '').trim().toLowerCase() !== targetCompany) return false;
                if (a.Status !== 'Active') return false;
                if (a.StartsAt != null) {
                    const startMs = new Date(a.StartsAt).getTime();
                    if (Number.isNaN(startMs) || asOfMs < startMs) return false;
                }
                if (a.EndsAt != null) {
                    const endMs = new Date(a.EndsAt).getTime();
                    if (Number.isNaN(endMs) || asOfMs >= endMs) return false;
                }
                if (providersByID) {
                    const provider = providersByID.get((a.ShippingProviderID ?? '').trim().toLowerCase());
                    if (provider && !provider.IsActive) return false;
                    if (targetCarrier) {
                        if (!provider || (provider.Code ?? '').trim().toLowerCase() !== targetCarrier) return false;
                    }
                }
                return true;
            })
            .sort((a, b) => {
                const defDiff = (b.IsDefault ? 1 : 0) - (a.IsDefault ? 1 : 0);
                if (defDiff !== 0) return defDiff;
                const prioDiff = Number(a.Priority ?? 100) - Number(b.Priority ?? 100);
                if (prioDiff !== 0) return prioDiff;
                return (a.Name ?? '').localeCompare(b.Name ?? '');
            });
    }
}

export interface ShipmentEventTypeTransitionFacts {
    Code: CanonicalShipmentEventCode | string;
    Sequence: number;
    ResultingStatus: OrderShipmentStatus;
    IsTerminal: boolean;
    IsException: boolean;
}

/**
 * Pure monotonic shipment status transition (v1 A-3.2).
 *
 * - Terminal statuses (`Delivered`, `Cancelled`, `Returned`) NEVER regress or change.
 * - `Exception` and `Returned` are always allowed from any non-terminal state.
 * - From `Exception`, normal carrier progress scans (`InTransit`, `OutForDelivery`, `Delivered`)
 *   are allowed to recover the shipment once the exception clears.
 * - Otherwise, status only moves forward by `Sequence`: an out-of-order older scan is stored on
 *   `OrderShipmentEvent` without regressing `OrderShipment.Status`.
 */
export function NextShipmentStatus(
    current: OrderShipmentStatus,
    eventType: ShipmentEventTypeTransitionFacts,
): OrderShipmentStatus {
    if (TERMINAL_SHIPMENT_STATUSES.has(current)) return current;

    const target = eventType.ResultingStatus;
    if (target === 'Exception' || target === 'Returned') return target;
    if (target === 'Cancelled') {
        return current === 'Pending' || current === 'LabelFailed' || current === 'LabelCreated' || current === 'CancelRequested'
            ? 'Cancelled'
            : current;
    }

    // Recovery out of Exception when the carrier resumes normal transit/delivery
    if (current === 'Exception' && (target === 'InTransit' || target === 'OutForDelivery' || target === 'Delivered')) {
        return target;
    }

    const currentSeq = SHIPMENT_STATUS_SEQUENCE[current] ?? 0;
    const nextSeq = SHIPMENT_STATUS_SEQUENCE[target] ?? eventType.Sequence;
    return nextSeq > currentSeq ? target : current;
}

export interface FulfillableOrderLineFacts {
    ID: string;
    Quantity: number;
    FulfillmentStatus: string | null;
}

export interface ShipmentLineQuantityFacts {
    OrderShipmentID: string;
    OrderLineID: string;
    Quantity: number;
}

export interface ShipmentPossessionFacts {
    ID: string;
    Status: string;
    CarrierAcceptedAt: Date | string | null;
}

/**
 * Pure multi-box partial fulfillment rule (v1 A-3.4).
 *
 * For each `OrderLine`, `ShippedQty` = sum of `OrderShipmentLine.Quantity` across shipments where
 * `CarrierAcceptedAt != null` AND `Status !== 'Cancelled'`. A line transitions to `Fulfilled`
 * only when `ShippedQty >= OrderLine.Quantity` (within 1e-6 tolerance) AND `FulfillmentStatus === 'Pending'`.
 */
export function LinesNowFulfilled(
    orderLines: readonly FulfillableOrderLineFacts[],
    shipmentLines: readonly ShipmentLineQuantityFacts[],
    shipments: readonly ShipmentPossessionFacts[],
): string[] {
    const possessedShipmentIDs = new Set<string>();
    for (const s of shipments) {
        if (s.CarrierAcceptedAt != null && s.Status !== 'Cancelled') {
            possessedShipmentIDs.add(s.ID.toLowerCase());
        }
    }

    const shippedByLine = new Map<string, number>();
    for (const sl of shipmentLines) {
        if (!possessedShipmentIDs.has(sl.OrderShipmentID.toLowerCase())) continue;
        const lineKey = sl.OrderLineID.toLowerCase();
        shippedByLine.set(lineKey, (shippedByLine.get(lineKey) ?? 0) + Number(sl.Quantity ?? 0));
    }

    const done: string[] = [];
    for (const line of orderLines) {
        if ((line.FulfillmentStatus ?? 'Pending') !== 'Pending') continue;
        const required = Number(line.Quantity ?? 0);
        if (required <= 0) continue;
        const shipped = shippedByLine.get(line.ID.toLowerCase()) ?? 0;
        if (shipped + 1e-6 >= required) {
            done.push(line.ID);
        }
    }
    return done;
}

/** Sum of planned (non-cancelled) and carrier-accepted quantities for one OrderLine. */
export function SummarizeLineShipmentQuantities(
    orderLineID: string,
    shipmentLines: readonly ShipmentLineQuantityFacts[],
    shipments: readonly ShipmentPossessionFacts[],
): { PlannedQuantity: number; ShippedQuantity: number } {
    const lineKey = orderLineID.toLowerCase();
    const shipmentById = new Map(shipments.map((s) => [s.ID.toLowerCase(), s]));
    let planned = 0;
    let shipped = 0;
    for (const sl of shipmentLines) {
        if (sl.OrderLineID.toLowerCase() !== lineKey) continue;
        const s = shipmentById.get(sl.OrderShipmentID.toLowerCase());
        if (!s || s.Status === 'Cancelled') continue;
        const qty = Number(sl.Quantity ?? 0);
        planned += qty;
        if (s.CarrierAcceptedAt != null) shipped += qty;
    }
    return {
        PlannedQuantity: Math.round(planned * 1e4) / 1e4,
        ShippedQuantity: Math.round(shipped * 1e4) / 1e4,
    };
}

/**
 * Environment guard (v2 §3, mirroring Bill.com §7):
 * refuses live accounts pointed at sandbox credentials, sandbox accounts pointed at production
 * credentials, or credentials missing a valid `environment` field.
 */
export function EnvironmentMismatchReason(
    isLiveMode: boolean,
    credentialEnvironment: string | null | undefined,
): string | null {
    const env = (credentialEnvironment ?? '').trim().toLowerCase() as ShippingEnvironment | '';
    if (env !== 'sandbox' && env !== 'production') {
        return `Shipping credential environment '${credentialEnvironment ?? ''}' must be 'sandbox' or 'production'.`;
    }
    if (isLiveMode && env !== 'production') {
        return `ShippingProviderAccount has IsLiveMode=true, but its MJ Credential targets '${env}'. Refusing to mix live and sandbox environments.`;
    }
    if (!isLiveMode && env !== 'sandbox') {
        return `ShippingProviderAccount has IsLiveMode=false (test/sandbox), but its MJ Credential targets '${env}'. Refusing to call production from a test account.`;
    }
    return null;
}

/** Compute remaining weekly label budget for a provider account; `null` means unlimited. */
export function ComputeWeeklyRemaining(weeklyLimit: number | null | undefined, usedThisWeek: number): number | null {
    if (weeklyLimit == null) return null;
    const limit = Math.max(0, Math.floor(weeklyLimit));
    return Math.max(0, limit - Math.max(0, Math.floor(usedThisWeek)));
}

/** Start of the current ISO week (Monday 00:00:00 UTC) for weekly batch throttle counting. */
export function StartOfISOWeekUTC(now: Date): Date {
    const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0, 0));
    const day = d.getUTCDay(); // 0=Sun, 1=Mon..6=Sat
    const diff = day === 0 ? -6 : 1 - day;
    d.setUTCDate(d.getUTCDate() + diff);
    return d;
}

/** Expand a carrier TrackingUrlTemplate (`{TrackingNumber}`) safely. */
export function BuildTrackingUrl(template: string | null | undefined, trackingNumber: string | null | undefined): string | null {
    if (!template || !trackingNumber) return null;
    return template.replace(/\{TrackingNumber\}/gi, encodeURIComponent(trackingNumber.trim()));
}

/** Parse a carrier scan timestamp (ISO string or Date). Returns `null` when missing or unparseable. */
export function ParseCarrierEventTimestamp(raw: string | Date | null | undefined): Date | null {
    if (raw instanceof Date) return Number.isNaN(raw.getTime()) ? null : raw;
    if (typeof raw === 'string' && raw.trim()) {
        const parsed = new Date(raw);
        return Number.isNaN(parsed.getTime()) ? null : parsed;
    }
    return null;
}

const textEncoder = new TextEncoder();

/** Base64-encode a UTF-8 string (runtime-portable, no Buffer dependency). */
export function Base64EncodeUtf8(input: string): string {
    const bytes = textEncoder.encode(input);
    let binary = '';
    for (const b of bytes) binary += String.fromCharCode(b);
    return btoa(binary);
}

/** Deterministic FNV-1a 128-bit hex key for synchronous carrier event deduplication (no node:crypto needed). */
export function DeterministicEventKey(parts: readonly (string | null | undefined)[]): string {
    const input = parts.map((p) => (p ?? '').trim()).join('|');
    // Two independent 64-bit FNV-1a passes -> 32-char collision-resistant deterministic hex key
    let h1 = 0xcbf29ce484222325n;
    let h2 = 0x84222325cbf29ce4n;
    const prime = 0x100000001b3n;
    const mask = 0xffffffffffffffffn;
    for (let i = 0; i < input.length; i++) {
        const c = BigInt(input.charCodeAt(i));
        h1 = ((h1 ^ c) * prime) & mask;
        h2 = ((h2 ^ (c + BigInt(i + 1))) * prime) & mask;
    }
    return `${h1.toString(16).padStart(16, '0')}${h2.toString(16).padStart(16, '0')}`;
}

async function hmacSha256Bytes(secret: string, rawBody: string): Promise<Uint8Array> {
    const key = await crypto.subtle.importKey(
        'raw',
        textEncoder.encode(secret),
        { name: 'HMAC', hash: 'SHA-256' },
        false,
        ['sign'],
    );
    const sig = await crypto.subtle.sign('HMAC', key, textEncoder.encode(rawBody));
    return new Uint8Array(sig);
}

export async function ComputeHmacSha256Hex(secret: string, rawBody: string): Promise<string> {
    const bytes = await hmacSha256Bytes(secret, rawBody);
    return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

export async function ComputeHmacSha256Base64(secret: string, rawBody: string): Promise<string> {
    const bytes = await hmacSha256Bytes(secret, rawBody);
    let binary = '';
    for (const b of bytes) binary += String.fromCharCode(b);
    return btoa(binary);
}

/** Constant-time string comparison (UTF-8 bytes) for shared header secrets and HMAC digests. */
export function TimingSafeStringEqual(a: string | null | undefined, b: string | null | undefined): boolean {
    if (!a || !b) return false;
    const bytesA = textEncoder.encode(a);
    const bytesB = textEncoder.encode(b);
    if (bytesA.length !== bytesB.length) return false;
    let diff = 0;
    for (let i = 0; i < bytesA.length; i++) {
        diff |= bytesA[i] ^ bytesB[i];
    }
    return diff === 0;
}

/** Constant-time HMAC-SHA256 verification supporting hex (optional `hmac-sha256-hex=` / `sha256=` prefix) or base64. */
export async function VerifyHmacSha256(
    secret: string,
    rawBody: string,
    providedHeader: string | null | undefined,
): Promise<boolean> {
    if (!secret || !providedHeader) return false;
    const cleaned = providedHeader
        .trim()
        .replace(/^hmac-sha256-hex=/i, '')
        .replace(/^sha256=/i, '')
        .trim();
    if (!cleaned) return false;

    const [expectedHex, expectedB64] = await Promise.all([
        ComputeHmacSha256Hex(secret, rawBody),
        ComputeHmacSha256Base64(secret, rawBody),
    ]);
    return TimingSafeStringEqual(cleaned, expectedHex) || TimingSafeStringEqual(cleaned, expectedB64);
}

/** Redact tokens, keys, or Authorization headers before storing errors in `OrderShipment.LastError`. */
export function SanitizeShippingError(err: unknown, maxLength = 2000): string {
    const raw = err instanceof Error ? err.message : String(err ?? 'Unknown shipping error');
    const redacted = raw
        .replace(/Bearer\s+[A-Za-z0-9._~+/=-]+/gi, 'Bearer [REDACTED]')
        .replace(/Basic\s+[A-Za-z0-9+/=]+/gi, 'Basic [REDACTED]')
        .replace(/(client_secret|api[_-]?key|api[_-]?secret|access_token|webhook[_-]?secret|authorization)\s*[:=]\s*["']?[^\s,"'}]+["']?/gi, '$1=[REDACTED]');
    return redacted.slice(0, maxLength);
}

/** Keys forbidden inside `ShippingProviderAccount.ConfigJSON` (secrets belong ONLY in MJ: Credentials). */
const FORBIDDEN_CONFIG_SECRET_KEY_RE = /(secret|password|apikey|api_key|token|privatekey|private_key|authorization|credential_value)/i;

/** Returns the first forbidden secret-looking key path in parsed `ConfigJSON`, or null if clean. */
export function FindSecretKeyInConfigJSON(config: unknown, prefix = ''): string | null {
    if (!config || typeof config !== 'object') return null;
    if (Array.isArray(config)) {
        for (let i = 0; i < config.length; i++) {
            const hit = FindSecretKeyInConfigJSON(config[i], `${prefix}[${i}]`);
            if (hit) return hit;
        }
        return null;
    }
    for (const [k, v] of Object.entries(config as Record<string, unknown>)) {
        const path = prefix ? `${prefix}.${k}` : k;
        if (FORBIDDEN_CONFIG_SECRET_KEY_RE.test(k)) return path;
        const nested = FindSecretKeyInConfigJSON(v, path);
        if (nested) return nested;
    }
    return null;
}

/** Label formats natively supported by each shipping carrier driver (F-11). */
export function SupportedLabelFormatsForCarrier(providerCode: string | null | undefined): readonly ('PDF' | 'PNG' | 'ZPL')[] {
    switch ((providerCode ?? '').trim().toLowerCase()) {
        case 'ups':
            return ['PNG', 'ZPL'];
        case 'usps':
            return ['PDF', 'ZPL'];
        default:
            return ['PDF', 'PNG', 'ZPL'];
    }
}

/** Carrier-appropriate default label format when an account does not explicitly set one (F-11). */
export function DefaultLabelFormatForCarrier(providerCode: string | null | undefined): 'PDF' | 'PNG' | 'ZPL' {
    return SupportedLabelFormatsForCarrier(providerCode)[0];
}

/**
 * Builds the dialect-safe atomic conditional lease-claim SQL for `OrderShipment` (F-1):
 * - SQL Server: uses `OUTPUT INSERTED.ID INTO @claimed` + `SELECT ID FROM @claimed` because
 *   `OrderShipment` has an enabled `AFTER UPDATE` trigger (`trgUpdateOrderShipment`), where bare
 *   `OUTPUT` without `INTO` fails with SQL Server error 334.
 * - PostgreSQL: uses quoted identifiers, `COALESCE`, and `RETURNING "ID"`.
 */
export function BuildClaimLabelLeaseSQL(params: {
    PlatformKey: 'sqlserver' | 'postgresql';
    SchemaName: string;
    TableName: string;
}): { Sql: string; ParameterOrder: readonly ['leaseUntil', 'now', 'id'] } {
    if (params.PlatformKey === 'postgresql') {
        const table = `${params.SchemaName}."${params.TableName}"`;
        return {
            Sql:
                `UPDATE ${table} ` +
                `SET "Status" = 'LabelRequested', ` +
                `"LeaseUntil" = $1, ` +
                `"LastAttemptAt" = $2, ` +
                `"Attempts" = COALESCE("Attempts", 0) + 1 ` +
                `WHERE "ID" = $3 ` +
                `AND "Status" IN ('Pending', 'LabelFailed') ` +
                `AND ("LeaseUntil" IS NULL OR "LeaseUntil" < $2) ` +
                `RETURNING "ID";`,
            ParameterOrder: ['leaseUntil', 'now', 'id'],
        };
    }

    const table = `[${params.SchemaName}].[${params.TableName}]`;
    return {
        Sql:
            `DECLARE @claimed TABLE (ID UNIQUEIDENTIFIER); ` +
            `UPDATE ${table} ` +
            `SET [Status] = 'LabelRequested', ` +
            `[LeaseUntil] = @p0, ` +
            `[LastAttemptAt] = @p1, ` +
            `[Attempts] = ISNULL([Attempts], 0) + 1 ` +
            `OUTPUT INSERTED.ID INTO @claimed ` +
            `WHERE [ID] = @p2 ` +
            `AND [Status] IN ('Pending', 'LabelFailed') ` +
            `AND ([LeaseUntil] IS NULL OR [LeaseUntil] < @p1); ` +
            `SELECT ID FROM @claimed;`,
        ParameterOrder: ['leaseUntil', 'now', 'id'],
    };
}
