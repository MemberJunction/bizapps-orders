/**
 * @fileoverview BaseShippingProvider plugin contract and carrier credential shapes.
 *
 * Mirrors `BasePaymentProvider`'s contract:
 *   - Carrier refusals (invalid address, unsupported service, label already tendered) return
 *     structured data `{ Success: false, Reason, ErrorCode }`.
 *   - Infrastructure failures (timeouts, 5xx responses, auth failures) THROW so callers can apply
 *     backoff retry and raise operational alerts.
 *   - Drivers NEVER write Orders tables directly (`OrderShipment`, `OrderShipmentEvent`,
 *     `OrderLine`). `ShipmentService` owns all state transitions and `Orders.FulfillOrderLines`.
 *   - Carrier OAuth tokens are cached in memory ONLY (keyed by `CredentialID`, expiring 60 s
 *     early) and are NEVER persisted or written into `LastError` or `RawPayloadJSON`.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import type { OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';

export type ShippingLabelFormat = 'PDF' | 'PNG' | 'ZPL';
export type ShippingWeightUnit = 'LB' | 'KG';
export type ShippingEnvironment = 'sandbox' | 'production';

export type CanonicalShipmentEventCode =
    | 'LabelCreated'
    | 'DroppedOff'
    | 'InTransit'
    | 'OutForDelivery'
    | 'Delivered'
    | 'Exception'
    | 'Cancelled'
    | 'Returned';

export type ShippingErrorCode =
    | 'AddressInvalid'
    | 'ServiceUnavailable'
    | 'InvalidPackage'
    | 'MissingTrackingNumber'
    | 'AlreadyTendered'
    | 'AuthFailed'
    | 'CredentialExpired'
    | 'EnvironmentMismatch'
    | 'RateNotFound'
    | 'UnsupportedLabelFormat'
    | 'CarrierRefused'
    | 'CarrierUnavailable'
    | 'FulfillRefused';

/** Non-secret configuration from ShippingProviderAccount + ShippingProvider. */
export interface ShippingProviderAccountConfig {
    AccountID: string;
    ShippingProviderID: string;
    ProviderCode: string;
    CompanyID: string;
    Name: string;
    CredentialID: string | null;
    CarrierAccountNumber: string | null;
    IsLiveMode: boolean;
    DefaultServiceLevel: string | null;
    LabelFormat: ShippingLabelFormat;
    TrackingUrlTemplate: string | null;
    ShipFrom: (OrderAddressSnapshot & { RecipientName?: string | null; Phone?: string | null }) | null;
    Config: Record<string, unknown>;
}

/** Decrypted credential schemas matching metadata/credential-types/schemas/*.schema.json. */
export interface FedExCredentialValues {
    clientId: string;
    clientSecret: string;
    childKey?: string;
    childSecret?: string;
    webhookSecurityToken?: string;
    environment: ShippingEnvironment;
}

export interface UPSCredentialValues {
    clientId: string;
    clientSecret: string;
    trackAlertCredential?: string;
    environment: ShippingEnvironment;
}

export interface USPSCredentialValues {
    consumerKey: string;
    consumerSecret: string;
    crid: string;
    mid: string;
    manifestMid: string;
    accountType: 'EPS' | 'PERMIT';
    accountNumber: string;
    environment: ShippingEnvironment;
}

export interface DHLExpressCredentialValues {
    apiKey: string;
    apiSecret: string;
    trackingApiKey: string;
    environment: ShippingEnvironment;
}

export interface EasyPostCredentialValues {
    apiKey: string;
    webhookSecret?: string;
    environment: ShippingEnvironment;
}

export type ShippingCredentialValues =
    | FedExCredentialValues
    | UPSCredentialValues
    | USPSCredentialValues
    | DHLExpressCredentialValues
    | EasyPostCredentialValues
    | Record<string, string>;

export interface ShipmentPackage {
    WeightValue: number;
    WeightUnit: ShippingWeightUnit;
    Dimensions?: {
        L: number;
        W: number;
        H: number;
        Unit: 'IN' | 'CM';
    };
}

export interface CreateLabelRequest {
    /** `OrderShipment.IdempotencyKey` (`shp:<ID>:<LabelAttempt>`). */
    IdempotencyKey: string;
    ServiceLevel: string;
    LabelFormat?: ShippingLabelFormat;
    /** Optional specific carrier for aggregators (e.g., 'CanadaPost', 'USPS', 'FedEx'). */
    CarrierCode?: string | null;
    ShipTo: OrderAddressSnapshot & { RecipientName: string; Phone?: string | null; Email?: string | null };
    ShipFrom: OrderAddressSnapshot & { RecipientName?: string | null; Phone?: string | null };
    Package: ShipmentPackage;
    Reference: {
        OrderNumber: string;
        PackageSequence: number;
    };
    /** Manual driver only. */
    ManualTrackingNumber?: string | null;
}

export interface CreateLabelResult {
    Success: boolean;
    Reason?: string;
    ErrorCode?: ShippingErrorCode;
    TrackingNumber?: string;
    MasterTrackingNumber?: string;
    CarrierShipmentRef?: string;
    /** Actual physical carrier that moves the box (important for EasyPost aggregator). */
    CarrierCode?: string;
    Label?: {
        Format: ShippingLabelFormat;
        Base64?: string;
        Url?: string;
    };
    /** Carrier-quoted postage; informational only — never booked to GL (D15). */
    CarrierChargeAmount?: number;
    EstimatedDeliveryAt?: Date;
}

export interface CancelLabelRequest {
    TrackingNumber: string;
    CarrierShipmentRef?: string | null;
    IdempotencyKey: string;
}

export interface CancelLabelResult {
    Success: boolean;
    Reason?: string;
    Outcome?: 'Voided' | 'AlreadyVoided' | 'AlreadyTendered';
}

export interface CarrierTrackingEvent {
    CarrierEventKey: string;
    CarrierEventCode: string;
    Description?: string;
    EventAt: Date;
    City?: string;
    StateProvince?: string;
    PostalCode?: string;
    Country?: string;
    SignedBy?: string;
    /** True when the carrier marks this raw event as an exception even if code is unfamiliar. */
    IsCarrierException?: boolean;
    Raw: unknown;
}

export interface TrackingResult {
    Success: boolean;
    Reason?: string;
    NotFound?: boolean;
    CarrierCode?: string;
    Events: CarrierTrackingEvent[];
    EstimatedDeliveryAt?: Date;
}

export interface ReferenceLookupResult {
    Found: boolean;
    TrackingNumber?: string;
    MasterTrackingNumber?: string;
    CarrierShipmentRef?: string;
    CarrierCode?: string;
}

export interface ParsedShippingWebhook {
    DeliveryID: string | null;
    TrackingNumber: string;
    CarrierCode?: string | null;
    /**
     * When true (e.g., UPS Track Alert shared-header push), the handler must re-confirm terminal
     * transitions via `GetTracking` before advancing the shipment to a terminal status.
     */
    RequiresPollConfirmation?: boolean;
    Events: CarrierTrackingEvent[];
}

export interface AddressValidationResult {
    Success: boolean;
    Reason?: string;
    IsValid: boolean;
    IsResidential?: boolean;
    Suggested?: OrderAddressSnapshot;
    Messages: string[];
}

export interface ShippingDriverCapabilities {
    CreatesLabels: boolean;
    CancelsLabels: boolean;
    Tracks: boolean;
    ReceivesWebhooks: boolean;
    ValidatesAddresses: boolean;
    IsAggregator?: boolean;
    /** True when the carrier supports querying an already-purchased label by IdempotencyKey (C-2). */
    SupportsReferenceLookup?: boolean;
}

/** Injectable HTTP transport seam so all 6 carrier drivers can be tested offline against recorded fixtures. */
export type ShippingHttpFetch = (input: string, init?: RequestInit) => Promise<Response>;

let customShippingFetch: ShippingHttpFetch | null = null;

/** Override `fetch` for shipping driver unit tests. Pass `null` to restore global `fetch`. */
export function UseShippingHttpFetch(fn: ShippingHttpFetch | null): void {
    customShippingFetch = fn;
}

export function ShippingFetch(url: string, init?: RequestInit): Promise<Response> {
    return (customShippingFetch ?? fetch)(url, init);
}

/**
 * In-memory-only OAuth / Payment-Authorization token cache keyed by `CredentialID` (or composite key).
 * Tokens expire 60 seconds before carrier-reported expiry and are NEVER persisted to disk or DB.
 */
interface CachedTokenEntry {
    Token: string;
    ExpiresAtMs: number;
}

const TOKEN_EARLY_EXPIRY_MS = 60_000;
const oauthTokenCache = new Map<string, CachedTokenEntry>();

export function GetCachedCarrierToken(cacheKey: string, nowMs = Date.now()): string | null {
    const entry = oauthTokenCache.get(cacheKey);
    if (!entry) return null;
    if (nowMs >= entry.ExpiresAtMs) {
        oauthTokenCache.delete(cacheKey);
        return null;
    }
    return entry.Token;
}

export function SetCachedCarrierToken(cacheKey: string, token: string, expiresInSeconds: number, nowMs = Date.now()): void {
    const ttlMs = Math.max(0, expiresInSeconds * 1000 - TOKEN_EARLY_EXPIRY_MS);
    if (ttlMs <= 0) return;
    oauthTokenCache.set(cacheKey, { Token: token, ExpiresAtMs: nowMs + ttlMs });
}

export function ClearCarrierTokenCache(): void {
    oauthTokenCache.clear();
}

/**
 * Base class for every shipping carrier / aggregator driver.
 * Register concrete subclasses with `@RegisterClass(BaseShippingProvider, '<ShippingProvider.Code>')`.
 */
export abstract class BaseShippingProvider {
    public Account!: ShippingProviderAccountConfig;
    public Credentials!: ShippingCredentialValues;

    /** Called by `ShippingProviderResolver` for each invocation; secrets live only on this instance. */
    public Configure(account: ShippingProviderAccountConfig, credentials: ShippingCredentialValues): void {
        this.Account = account;
        this.Credentials = credentials;
    }

    public abstract get Capabilities(): ShippingDriverCapabilities;

    public abstract CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult>;

    public abstract CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult>;

    public abstract GetTracking(trackingNumber: string): Promise<TrackingResult>;

    /**
     * Optional carrier reference lookup used by `RetryShipmentLabels` when a `LabelRequested` lease
     * expires with unknown outcome (C-2 orphan-label mitigation).
     */
    public async LookupByReference(_idempotencyKey: string): Promise<ReferenceLookupResult> {
        return { Found: false };
    }

    /**
     * Verify signature over RAW webhook bytes and parse events.
     * Throws on invalid signature; returns `null` for a verified event type Orders ignores.
     */
    public abstract VerifyAndParseWebhook(
        rawBody: string,
        headers: Record<string, string | undefined>,
        remoteIp?: string | null,
    ): Promise<ParsedShippingWebhook | null>;

    public abstract ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult>;

    /** Pure carrier scan code -> canonical shipment event code. Unknown codes return `null`. */
    public abstract MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null;
}
