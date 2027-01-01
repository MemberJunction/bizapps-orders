/**
 * @fileoverview FedExShippingProvider — direct FedEx Ship, Track, Address Validation, and
 * Advanced Integrated Visibility HMAC-SHA256 webhook driver (`Code = 'FedEx'`).
 *
 * - OAuth2 client credentials cached in memory per `CredentialID` (60s early expiry, never persisted).
 * - Ship API (`POST /ship/v1/shipments`), cancel (`PUT /ship/v1/shipments/cancel`).
 * - Track API (`POST /track/v1/trackingnumbers`, up to 30 numbers) + reference lookup by
 *   `IdempotencyKey` (`POST /track/v1/referencenumbers`) for C-2 orphan-label mitigation.
 * - HMAC-SHA256 webhook verification using `webhookSecurityToken`.
 * - Address Validation API (`POST /address/v1/addresses/resolve`).
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { RegisterClass } from '@memberjunction/global';
import type { OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';
import {
    BaseShippingProvider,
    GetCachedCarrierToken,
    SetCachedCarrierToken,
    ShippingFetch,
    type AddressValidationResult,
    type CancelLabelRequest,
    type CancelLabelResult,
    type CanonicalShipmentEventCode,
    type CarrierTrackingEvent,
    type CreateLabelRequest,
    type CreateLabelResult,
    type FedExCredentialValues,
    type ParsedShippingWebhook,
    type ReferenceLookupResult,
    type ShippingDriverCapabilities,
    type TrackingResult,
} from './BaseShippingProvider.js';
import { DeterministicEventKey, ParseCarrierEventTimestamp, VerifyHmacSha256 } from './ShippingBehavior.js';

const FEDEX_SANDBOX_BASE = 'https://apis-sandbox.fedex.com';
const FEDEX_PROD_BASE = 'https://apis.fedex.com';

const FEDEX_EVENT_MAP: Readonly<Record<string, CanonicalShipmentEventCode>> = {
    OC: 'LabelCreated',
    PU: 'DroppedOff',
    PX: 'DroppedOff',
    AR: 'InTransit',
    IT: 'InTransit',
    DP: 'InTransit',
    AF: 'InTransit',
    OD: 'OutForDelivery',
    DL: 'Delivered',
    DE: 'Exception',
    CA: 'Cancelled',
    SE: 'Exception',
    RS: 'Returned',
    RTO: 'Returned',
};

function asFedExCreds(raw: unknown): FedExCredentialValues {
    return raw as FedExCredentialValues;
}

function splitStreetLines(addr: OrderAddressSnapshot): string[] {
    return [addr.Line1, addr.Line2].filter((s): s is string => typeof s === 'string' && s.trim().length > 0);
}

@RegisterClass(BaseShippingProvider, 'FedEx')
export class FedExShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: true,
            ReceivesWebhooks: true,
            ValidatesAddresses: true,
            SupportsReferenceLookup: true,
        };
    }

    private get baseUrl(): string {
        return this.Account.IsLiveMode ? FEDEX_PROD_BASE : FEDEX_SANDBOX_BASE;
    }

    private async getAccessToken(): Promise<string> {
        const creds = asFedExCreds(this.Credentials);
        const cacheKey = `fedex:${this.Account.CredentialID ?? this.Account.AccountID}:${this.Account.IsLiveMode ? 'prod' : 'sandbox'}`;
        const cached = GetCachedCarrierToken(cacheKey);
        if (cached) return cached;

        const body = new URLSearchParams({
            grant_type: creds.childKey && creds.childSecret ? 'csp_credentials' : 'client_credentials',
            client_id: creds.clientId,
            client_secret: creds.clientSecret,
        });
        if (creds.childKey && creds.childSecret) {
            body.set('child_key', creds.childKey);
            body.set('child_secret', creds.childSecret);
        }

        const resp = await ShippingFetch(`${this.baseUrl}/oauth/token`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
            body: body.toString(),
        });
        if (!resp.ok) {
            throw new Error(`FedEx OAuth token request failed with HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as { access_token?: string; expires_in?: number };
        if (!json.access_token) {
            throw new Error('FedEx OAuth response did not include access_token.');
        }
        SetCachedCarrierToken(cacheKey, json.access_token, Number(json.expires_in ?? 3600));
        return json.access_token;
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const token = await this.getAccessToken();
        const format = req.LabelFormat ?? this.Account.LabelFormat ?? 'PDF';
        const imageType = format === 'ZPL' ? 'ZPLII' : format;

        const payload = {
            labelResponseOptions: 'LABEL',
            accountNumber: { value: this.Account.CarrierAccountNumber ?? '' },
            requestedShipment: {
                shipper: {
                    contact: {
                        personName: req.ShipFrom.RecipientName ?? this.Account.Name,
                        phoneNumber: req.ShipFrom.Phone ?? '0000000000',
                    },
                    address: {
                        streetLines: splitStreetLines(req.ShipFrom),
                        city: req.ShipFrom.City ?? '',
                        stateOrProvinceCode: req.ShipFrom.StateProvince ?? '',
                        postalCode: req.ShipFrom.PostalCode ?? '',
                        countryCode: req.ShipFrom.Country ?? 'US',
                    },
                },
                recipients: [
                    {
                        contact: {
                            personName: req.ShipTo.RecipientName,
                            phoneNumber: req.ShipTo.Phone ?? '0000000000',
                        },
                        address: {
                            streetLines: splitStreetLines(req.ShipTo),
                            city: req.ShipTo.City ?? '',
                            stateOrProvinceCode: req.ShipTo.StateProvince ?? '',
                            postalCode: req.ShipTo.PostalCode ?? '',
                            countryCode: req.ShipTo.Country ?? 'US',
                        },
                    },
                ],
                pickupType: 'USE_SCHEDULED_PICKUP',
                serviceType: req.ServiceLevel || this.Account.DefaultServiceLevel || 'FEDEX_GROUND',
                packagingType: 'YOUR_PACKAGING',
                shippingChargesPayment: { paymentType: 'SENDER' },
                labelSpecification: { imageType, labelStockType: format === 'ZPL' ? 'STOCK_4X6' : 'PAPER_85X11_TOP_HALF_LABEL' },
                requestedPackageLineItems: [
                    {
                        weight: { units: req.Package.WeightUnit, value: req.Package.WeightValue },
                        ...(req.Package.Dimensions
                            ? {
                                  dimensions: {
                                      length: req.Package.Dimensions.L,
                                      width: req.Package.Dimensions.W,
                                      height: req.Package.Dimensions.H,
                                      units: req.Package.Dimensions.Unit,
                                  },
                              }
                            : {}),
                        customerReferences: [
                            { customerReferenceType: 'CUSTOMER_REFERENCE', value: req.IdempotencyKey },
                            { customerReferenceType: 'INVOICE_NUMBER', value: `${req.Reference.OrderNumber}-${req.Reference.PackageSequence}` },
                        ],
                    },
                ],
            },
        };

        const resp = await ShippingFetch(`${this.baseUrl}/ship/v1/shipments`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
                'x-customer-transaction-id': req.IdempotencyKey,
            },
            body: JSON.stringify(payload),
        });

        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`FedEx Ship API transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            errors?: Array<{ code?: string; message?: string }>;
            output?: {
                transactionShipments?: Array<{
                    masterTrackingNumber?: string;
                    pieceResponses?: Array<{
                        trackingNumber?: string;
                        packageDocuments?: Array<{ encodedLabel?: string; url?: string }>;
                    }>;
                    shipmentRating?: { shipmentRateDetails?: Array<{ totalNetCharge?: number }> };
                }>;
            };
        };

        if (!resp.ok || (json.errors && json.errors.length > 0)) {
            const first = json.errors?.[0];
            const code = first?.code ?? '';
            const isAddr = /ADDRESS|POSTAL|CITY|STATE/i.test(code);
            return {
                Success: false,
                ErrorCode: isAddr ? 'AddressInvalid' : 'CarrierRefused',
                Reason: first?.message ?? `FedEx refused shipment creation (HTTP ${resp.status}).`,
            };
        }

        const shipment = json.output?.transactionShipments?.[0];
        const piece = shipment?.pieceResponses?.[0];
        const trackingNumber = piece?.trackingNumber ?? shipment?.masterTrackingNumber;
        if (!trackingNumber) {
            throw new Error('FedEx Ship API succeeded without returning a tracking number.');
        }
        const doc = piece?.packageDocuments?.[0];
        const charge = shipment?.shipmentRating?.shipmentRateDetails?.[0]?.totalNetCharge;

        return {
            Success: true,
            TrackingNumber: trackingNumber,
            MasterTrackingNumber: shipment?.masterTrackingNumber ?? trackingNumber,
            CarrierShipmentRef: trackingNumber,
            CarrierCode: 'FedEx',
            Label: {
                Format: format,
                Base64: doc?.encodedLabel,
                Url: doc?.url,
            },
            CarrierChargeAmount: charge != null ? Number(charge) : undefined,
        };
    }

    public async CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult> {
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/ship/v1/shipments/cancel`, {
            method: 'PUT',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
                'x-customer-transaction-id': req.IdempotencyKey,
            },
            body: JSON.stringify({
                accountNumber: { value: this.Account.CarrierAccountNumber ?? '' },
                trackingNumber: req.TrackingNumber,
                deletionControl: 'DELETE_ALL_PACKAGES',
            }),
        });

        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`FedEx Cancel API transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            errors?: Array<{ code?: string; message?: string }>;
            output?: { cancelledShipment?: boolean };
        };
        if (!resp.ok || (json.errors && json.errors.length > 0)) {
            const first = json.errors?.[0];
            const msg = first?.message ?? '';
            const code = first?.code ?? '';
            if (/ALREADY.*CANCEL|ALREADY.*VOID/i.test(`${code} ${msg}`)) {
                return { Success: true, Outcome: 'AlreadyVoided', Reason: msg };
            }
            if (/TENDER|PICKED|TRANSIT|DELIVER|CANNOT.*CANCEL/i.test(`${code} ${msg}`)) {
                return { Success: false, Outcome: 'AlreadyTendered', Reason: msg || 'Package already tendered to FedEx.' };
            }
            return { Success: false, Reason: msg || `FedEx cancel failed (HTTP ${resp.status}).` };
        }
        return { Success: true, Outcome: 'Voided' };
    }

    public async GetTracking(trackingNumber: string): Promise<TrackingResult> {
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/track/v1/trackingnumbers`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                includeDetailedScans: true,
                trackingInfo: [{ trackingNumberInfo: { trackingNumber } }],
            }),
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`FedEx Track API transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: false, Reason: `FedEx Track API returned HTTP ${resp.status}.`, Events: [] };
        }
        const json = (await resp.json()) as {
            output?: {
                completeTrackResults?: Array<{
                    trackResults?: Array<{
                        error?: { code?: string; message?: string };
                        deliveryDetails?: { receivedByName?: string };
                        estimatedDeliveryTimeWindow?: { window?: { ends?: string } };
                        scanEvents?: Array<{
                            date?: string;
                            eventType?: string;
                            eventDescription?: string;
                            derivedStatusCode?: string;
                            scanLocation?: {
                                city?: string;
                                stateOrProvinceCode?: string;
                                postalCode?: string;
                                countryCode?: string;
                                locationId?: string;
                            };
                        }>;
                    }>;
                }>;
            };
        };

        const tr = json.output?.completeTrackResults?.[0]?.trackResults?.[0];
        if (!tr || tr.error) {
            return {
                Success: true,
                NotFound: true,
                Reason: tr?.error?.message,
                Events: [],
            };
        }

        const events: CarrierTrackingEvent[] = (tr.scanEvents ?? []).map((s) => {
            const parsedAt = ParseCarrierEventTimestamp(s.date);
            const code = (s.eventType ?? s.derivedStatusCode ?? '').toUpperCase();
            const loc = s.scanLocation;
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    parsedAt ? parsedAt.toISOString() : '',
                    loc?.locationId ?? loc?.postalCode ?? loc?.city ?? '',
                ]),
                CarrierEventCode: code,
                Description: s.eventDescription,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: loc?.city,
                StateProvince: loc?.stateOrProvinceCode,
                PostalCode: loc?.postalCode,
                Country: loc?.countryCode,
                SignedBy: code === 'DL' ? tr.deliveryDetails?.receivedByName : undefined,
                IsCarrierException: code === 'DE' || code === 'SE',
                Raw: s,
            };
        });

        const est = tr.estimatedDeliveryTimeWindow?.window?.ends;
        return {
            Success: true,
            CarrierCode: 'FedEx',
            Events: events,
            EstimatedDeliveryAt: est ? new Date(est) : undefined,
        };
    }

    public override async LookupByReference(idempotencyKey: string): Promise<ReferenceLookupResult> {
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/track/v1/referencenumbers`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                referencesInformation: {
                    type: 'CUSTOMER_REFERENCE',
                    value: idempotencyKey,
                    accountNumber: this.Account.CarrierAccountNumber ?? '',
                },
            }),
        });
        if (!resp.ok) {
            const errText = await resp.text().catch(() => '');
            throw new Error(`FedEx LookupByReference failed (HTTP ${resp.status}): ${errText.slice(0, 300)}`);
        }
        const json = (await resp.json()) as {
            output?: {
                cstrackResults?: Array<{
                    trackingNumberInfo?: { trackingNumber?: string };
                }>;
            };
        };
        const tn = json.output?.cstrackResults?.[0]?.trackingNumberInfo?.trackingNumber;
        if (!tn) return { Found: false };
        return { Found: true, TrackingNumber: tn, CarrierShipmentRef: tn, CarrierCode: 'FedEx' };
    }

    public async VerifyAndParseWebhook(
        rawBody: string,
        headers: Record<string, string | undefined>,
    ): Promise<ParsedShippingWebhook | null> {
        const creds = asFedExCreds(this.Credentials);
        const secret = creds.webhookSecurityToken ?? '';
        const sig =
            headers['x-fedex-signature'] ??
            headers['X-FedEx-Signature'] ??
            headers['x-signature'] ??
            '';
        if (!(await VerifyHmacSha256(secret, rawBody, sig))) {
            throw new Error('Invalid FedEx webhook HMAC-SHA256 signature.');
        }

        const body = JSON.parse(rawBody) as {
            eventId?: string;
            trackingNumber?: string;
            eventType?: string;
            eventDescription?: string;
            eventTimestamp?: string;
            location?: { city?: string; stateOrProvinceCode?: string; postalCode?: string; countryCode?: string; locationId?: string };
            signedBy?: string;
        };
        const trackingNumber = body.trackingNumber?.trim();
        if (!trackingNumber) return null;

        const parsedAt = ParseCarrierEventTimestamp(body.eventTimestamp);
        const code = (body.eventType ?? '').toUpperCase();
        const loc = body.location;

        return {
            DeliveryID: body.eventId ?? null,
            TrackingNumber: trackingNumber,
            CarrierCode: 'FedEx',
            Events: [
                {
                    CarrierEventKey:
                        body.eventId ??
                        DeterministicEventKey([
                            trackingNumber,
                            code,
                            parsedAt ? parsedAt.toISOString() : '',
                            loc?.locationId ?? loc?.postalCode ?? '',
                        ]),
                    CarrierEventCode: code,
                    Description: body.eventDescription,
                    EventAt: parsedAt ?? new Date(Date.now()),
                    City: loc?.city,
                    StateProvince: loc?.stateOrProvinceCode,
                    PostalCode: loc?.postalCode,
                    Country: loc?.countryCode,
                    SignedBy: body.signedBy,
                    IsCarrierException: code === 'DE' || code === 'SE',
                    Raw: body,
                },
            ],
        };
    }

    public async ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/address/v1/addresses/resolve`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                addressesToValidate: [
                    {
                        address: {
                            streetLines: splitStreetLines(address),
                            city: address.City ?? '',
                            stateOrProvinceCode: address.StateProvince ?? '',
                            postalCode: address.PostalCode ?? '',
                            countryCode: address.Country ?? 'US',
                        },
                    },
                ],
            }),
        });
        if (resp.status >= 500) {
            throw new Error(`FedEx Address Validation transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: false, IsValid: false, Reason: `HTTP ${resp.status}`, Messages: [] };
        }
        const json = (await resp.json()) as {
            output?: {
                resolvedAddresses?: Array<{
                    classification?: string;
                    streetLinesToken?: string[];
                    city?: string;
                    stateOrProvinceCode?: string;
                    postalCode?: string;
                    countryCode?: string;
                    attributes?: { Matched?: string; Resolved?: string };
                    customerMessages?: Array<{ message?: string }>;
                }>;
            };
        };
        const resolved = json.output?.resolvedAddresses?.[0];
        if (!resolved) {
            return { Success: true, IsValid: false, Messages: ['No resolved address returned by FedEx.'] };
        }
        const isValid = resolved.attributes?.Matched === 'true' || resolved.attributes?.Resolved === 'true';
        return {
            Success: true,
            IsValid: isValid,
            IsResidential: resolved.classification === 'RESIDENTIAL',
            Suggested: {
                AddressID: address.AddressID ?? '',
                Line1: resolved.streetLinesToken?.[0] ?? address.Line1 ?? null,
                Line2: resolved.streetLinesToken?.[1] ?? address.Line2 ?? null,
                Line3: address.Line3 ?? null,
                City: resolved.city ?? address.City ?? null,
                StateProvince: resolved.stateOrProvinceCode ?? address.StateProvince ?? null,
                PostalCode: resolved.postalCode ?? address.PostalCode ?? null,
                Country: resolved.countryCode ?? address.Country ?? null,
            },
            Messages: (resolved.customerMessages ?? []).map((m) => m.message ?? '').filter(Boolean),
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        const mapped = FEDEX_EVENT_MAP[(event.CarrierEventCode ?? '').toUpperCase()];
        if (mapped) return mapped;
        return event.IsCarrierException ? 'Exception' : null;
    }
}

export function LoadFedExShippingProvider(): void {
    // tree-shaking anchor
}
