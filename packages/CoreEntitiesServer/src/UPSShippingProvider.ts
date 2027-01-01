/**
 * @fileoverview UPSShippingProvider — direct UPS Shipping, Track, Address Validation (US/PR),
 * and Track Alert push driver (`Code = 'UPS'`).
 *
 * - OAuth2 client credentials cached in memory per `CredentialID` (60s early expiry).
 * - Shipping API (`POST /api/shipments/v2403/ship`), Void (`DELETE /api/shipments/v2403/void/cancel/{shipmentId}`).
 * - Track API (`GET /api/track/v1/details/{trackingNumber}`).
 * - Track Alert push verified with shared credential header (`x-ups-track-alert-credential`) + optional
 *   IP allow-list (`Config.WebhookAllowedIPs`), and sets `RequiresPollConfirmation: true` so
 *   `ShipmentService` re-confirms terminal statuses by polling before committing them.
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
    type ParsedShippingWebhook,
    type ShippingDriverCapabilities,
    type TrackingResult,
    type UPSCredentialValues,
} from './BaseShippingProvider.js';
import { Base64EncodeUtf8, DeterministicEventKey, TimingSafeStringEqual } from './ShippingBehavior.js';

const UPS_SANDBOX_BASE = 'https://wwwcie.ups.com';
const UPS_PROD_BASE = 'https://onlinetools.ups.com';

const UPS_EVENT_MAP: Readonly<Record<string, CanonicalShipmentEventCode>> = {
    M: 'LabelCreated',
    MP: 'LabelCreated',
    P: 'DroppedOff',
    OR: 'DroppedOff',
    I: 'InTransit',
    DO: 'OutForDelivery',
    OT: 'OutForDelivery',
    D: 'Delivered',
    X: 'Exception',
    RS: 'Returned',
    MV: 'Cancelled',
};

function asUpsCreds(raw: unknown): UPSCredentialValues {
    return raw as UPSCredentialValues;
}

@RegisterClass(BaseShippingProvider, 'UPS')
export class UPSShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: true,
            ReceivesWebhooks: true,
            ValidatesAddresses: true,
        };
    }

    private get baseUrl(): string {
        return this.Account.IsLiveMode ? UPS_PROD_BASE : UPS_SANDBOX_BASE;
    }

    private async getAccessToken(): Promise<string> {
        const creds = asUpsCreds(this.Credentials);
        const cacheKey = `ups:${this.Account.CredentialID ?? this.Account.AccountID}:${this.Account.IsLiveMode ? 'prod' : 'sandbox'}`;
        const cached = GetCachedCarrierToken(cacheKey);
        if (cached) return cached;

        const basic = Base64EncodeUtf8(`${creds.clientId}:${creds.clientSecret}`);
        const resp = await ShippingFetch(`${this.baseUrl}/security/v1/oauth/token`, {
            method: 'POST',
            headers: {
                Authorization: `Basic ${basic}`,
                'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: 'grant_type=client_credentials',
        });
        if (!resp.ok) {
            throw new Error(`UPS OAuth token request failed with HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as { access_token?: string; expires_in?: string | number };
        if (!json.access_token) {
            throw new Error('UPS OAuth response did not include access_token.');
        }
        SetCachedCarrierToken(cacheKey, json.access_token, Number(json.expires_in ?? 3600));
        return json.access_token;
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const format = req.LabelFormat ?? this.Account.LabelFormat ?? 'PNG';
        // F-30: UPS Shipping API returns PNG or ZPL (not native PDF); refuse unsupported formats honestly.
        if (format !== 'PNG' && format !== 'ZPL') {
            return {
                Success: false,
                ErrorCode: 'UnsupportedLabelFormat',
                Reason: `UPS Shipping API supports PNG and ZPL label formats (requested '${format}'). Configure LabelFormat as PNG or ZPL.`,
            };
        }
        const token = await this.getAccessToken();
        const labelImageCode = format === 'ZPL' ? 'ZPL' : 'PNG';

        const payload = {
            ShipmentRequest: {
                Request: { TransactionReference: { CustomerContext: req.IdempotencyKey } },
                Shipment: {
                    Description: `Order ${req.Reference.OrderNumber} Box ${req.Reference.PackageSequence}`,
                    Shipper: {
                        Name: req.ShipFrom.RecipientName ?? this.Account.Name,
                        ShipperNumber: this.Account.CarrierAccountNumber ?? '',
                        Address: {
                            AddressLine: [req.ShipFrom.Line1, req.ShipFrom.Line2].filter(Boolean),
                            City: req.ShipFrom.City ?? '',
                            StateProvinceCode: req.ShipFrom.StateProvince ?? '',
                            PostalCode: req.ShipFrom.PostalCode ?? '',
                            CountryCode: req.ShipFrom.Country ?? 'US',
                        },
                    },
                    ShipTo: {
                        Name: req.ShipTo.RecipientName,
                        Address: {
                            AddressLine: [req.ShipTo.Line1, req.ShipTo.Line2].filter(Boolean),
                            City: req.ShipTo.City ?? '',
                            StateProvinceCode: req.ShipTo.StateProvince ?? '',
                            PostalCode: req.ShipTo.PostalCode ?? '',
                            CountryCode: req.ShipTo.Country ?? 'US',
                        },
                    },
                    Service: { Code: req.ServiceLevel || this.Account.DefaultServiceLevel || '03' },
                    PaymentInformation: {
                        ShipmentCharge: {
                            Type: '01',
                            BillShipper: { AccountNumber: this.Account.CarrierAccountNumber ?? '' },
                        },
                    },
                    Package: {
                        Packaging: { Code: '02' },
                        PackageWeight: {
                            UnitOfMeasurement: { Code: req.Package.WeightUnit === 'KG' ? 'KGS' : 'LBS' },
                            Weight: String(req.Package.WeightValue),
                        },
                        ReferenceNumber: [{ Code: 'IK', Value: req.IdempotencyKey.slice(0, 35) }],
                    },
                },
                LabelSpecification: {
                    LabelImageFormat: { Code: labelImageCode },
                },
            },
        };

        const resp = await ShippingFetch(`${this.baseUrl}/api/shipments/v2403/ship`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
                transId: req.IdempotencyKey,
                transactionSrc: 'MJOrders',
            },
            body: JSON.stringify(payload),
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`UPS Shipping API transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            response?: { errors?: Array<{ code?: string; message?: string }> };
            ShipmentResponse?: {
                ShipmentResults?: {
                    ShipmentIdentificationNumber?: string;
                    ShipmentCharges?: { TotalCharges?: { MonetaryValue?: string } };
                    PackageResults?: {
                        TrackingNumber?: string;
                        ShippingLabel?: { GraphicImage?: string };
                    };
                };
            };
        };

        if (!resp.ok || (json.response?.errors && json.response.errors.length > 0)) {
            const first = json.response?.errors?.[0];
            const isAddr = /ADDRESS|POSTAL|CITY|STATE/i.test(first?.message ?? '');
            return {
                Success: false,
                ErrorCode: isAddr ? 'AddressInvalid' : 'CarrierRefused',
                Reason: first?.message ?? `UPS refused shipment creation (HTTP ${resp.status}).`,
            };
        }

        const results = json.ShipmentResponse?.ShipmentResults;
        const trackingNumber = results?.PackageResults?.TrackingNumber ?? results?.ShipmentIdentificationNumber;
        if (!trackingNumber) {
            throw new Error('UPS Shipping API succeeded without returning a tracking number.');
        }
        const chargeStr = results?.ShipmentCharges?.TotalCharges?.MonetaryValue;

        return {
            Success: true,
            TrackingNumber: trackingNumber,
            MasterTrackingNumber: results?.ShipmentIdentificationNumber ?? trackingNumber,
            CarrierShipmentRef: results?.ShipmentIdentificationNumber ?? trackingNumber,
            CarrierCode: 'UPS',
            Label: {
                Format: format,
                Base64: results?.PackageResults?.ShippingLabel?.GraphicImage,
            },
            CarrierChargeAmount: chargeStr != null ? Number(chargeStr) : undefined,
        };
    }

    public async CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult> {
        const token = await this.getAccessToken();
        const shipmentId = encodeURIComponent(req.CarrierShipmentRef || req.TrackingNumber);
        const resp = await ShippingFetch(`${this.baseUrl}/api/shipments/v2403/void/cancel/${shipmentId}`, {
            method: 'DELETE',
            headers: {
                Authorization: `Bearer ${token}`,
                transId: req.IdempotencyKey,
                transactionSrc: 'MJOrders',
            },
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`UPS Void API transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            response?: { errors?: Array<{ code?: string; message?: string }> };
            VoidShipmentResponse?: { SummaryResult?: { Status?: { Code?: string; Description?: string } } };
        };
        if (!resp.ok || (json.response?.errors && json.response.errors.length > 0)) {
            const first = json.response?.errors?.[0];
            const text = `${first?.code ?? ''} ${first?.message ?? ''}`;
            if (/ALREADY.*VOID/i.test(text)) {
                return { Success: true, Outcome: 'AlreadyVoided', Reason: first?.message };
            }
            if (/PICKED|TRANSIT|TENDER|DELIVER|CANNOT.*VOID/i.test(text)) {
                return { Success: false, Outcome: 'AlreadyTendered', Reason: first?.message ?? 'Package already tendered to UPS.' };
            }
            return { Success: false, Reason: first?.message ?? `UPS void failed (HTTP ${resp.status}).` };
        }
        return { Success: true, Outcome: 'Voided' };
    }

    public async GetTracking(trackingNumber: string): Promise<TrackingResult> {
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/api/track/v1/details/${encodeURIComponent(trackingNumber)}`, {
            method: 'GET',
            headers: {
                Authorization: `Bearer ${token}`,
                transId: `trk-${trackingNumber}`,
                transactionSrc: 'MJOrders',
            },
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`UPS Track API transient HTTP ${resp.status}.`);
        }
        if (resp.status === 404) {
            return { Success: true, NotFound: true, Events: [] };
        }
        if (!resp.ok) {
            return { Success: false, Reason: `UPS Track API returned HTTP ${resp.status}.`, Events: [] };
        }
        const json = (await resp.json()) as {
            trackResponse?: {
                shipment?: Array<{
                    package?: Array<{
                        deliveryDate?: Array<{ date?: string }>;
                        activity?: Array<{
                            date?: string;
                            time?: string;
                            status?: { type?: string; code?: string; description?: string };
                            location?: { address?: { city?: string; stateProvince?: string; postalCode?: string; countryCode?: string } };
                        }>;
                    }>;
                }>;
            };
        };
        const pkg = json.trackResponse?.shipment?.[0]?.package?.[0];
        if (!pkg) return { Success: true, NotFound: true, Events: [] };

        const events: CarrierTrackingEvent[] = (pkg.activity ?? []).map((act) => {
            const parsedAt = parseUpsDateTime(act.date, act.time);
            const code = (act.status?.type ?? act.status?.code ?? '').toUpperCase();
            const addr = act.location?.address;
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    act.status?.code ?? '',
                    parsedAt ? parsedAt.toISOString() : '',
                    addr?.postalCode ?? addr?.city ?? '',
                ]),
                CarrierEventCode: code,
                Description: act.status?.description,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: addr?.city,
                StateProvince: addr?.stateProvince,
                PostalCode: addr?.postalCode,
                Country: addr?.countryCode,
                IsCarrierException: code === 'X',
                Raw: act,
            };
        });

        const estDate = pkg.deliveryDate?.[0]?.date;
        const parsedEst = estDate ? parseUpsDateTime(estDate, '170000') : null;
        return {
            Success: true,
            CarrierCode: 'UPS',
            Events: events,
            EstimatedDeliveryAt: parsedEst ?? undefined,
        };
    }

    public async VerifyAndParseWebhook(
        rawBody: string,
        headers: Record<string, string | undefined>,
        remoteIp?: string | null,
    ): Promise<ParsedShippingWebhook | null> {
        const creds = asUpsCreds(this.Credentials);
        const expected = creds.trackAlertCredential ?? '';
        const provided =
            headers['x-ups-track-alert-credential'] ??
            headers['X-UPS-Track-Alert-Credential'] ??
            headers['authorization']?.replace(/^Bearer\s+/i, '') ??
            '';
        if (!TimingSafeStringEqual(expected, provided)) {
            throw new Error('Invalid UPS Track Alert credential header.');
        }

        // Optional IP allow-list check from Account.Config.WebhookAllowedIPs
        const allowedIPs = this.Account.Config.WebhookAllowedIPs;
        if (Array.isArray(allowedIPs) && allowedIPs.length > 0 && remoteIp) {
            const normalizedIp = remoteIp.trim();
            if (!allowedIPs.map(String).includes(normalizedIp)) {
                throw new Error(`UPS Track Alert source IP '${normalizedIp}' is not in WebhookAllowedIPs.`);
            }
        }

        const body = JSON.parse(rawBody) as {
            trackingNumber?: string;
            alertId?: string;
            activityStatus?: { type?: string; code?: string; description?: string };
            gmtDate?: string;
            gmtTime?: string;
            activityLocation?: { city?: string; stateProvince?: string; postalCode?: string; countryCode?: string };
            signedForByName?: string;
        };
        const trackingNumber = body.trackingNumber?.trim();
        if (!trackingNumber) return null;

        const parsedAt = parseUpsDateTime(body.gmtDate, body.gmtTime);
        const code = (body.activityStatus?.type ?? body.activityStatus?.code ?? '').toUpperCase();
        const loc = body.activityLocation;

        return {
            DeliveryID: body.alertId ?? null,
            TrackingNumber: trackingNumber,
            CarrierCode: 'UPS',
            // Track Alert uses a shared credential header rather than HMAC; re-confirm terminal statuses via GetTracking!
            RequiresPollConfirmation: true,
            Events: [
                {
                    CarrierEventKey:
                        body.alertId ??
                        DeterministicEventKey([trackingNumber, code, parsedAt ? parsedAt.toISOString() : '', loc?.postalCode ?? '']),
                    CarrierEventCode: code,
                    Description: body.activityStatus?.description,
                    EventAt: parsedAt ?? new Date(Date.now()),
                    City: loc?.city,
                    StateProvince: loc?.stateProvince,
                    PostalCode: loc?.postalCode,
                    Country: loc?.countryCode,
                    SignedBy: body.signedForByName,
                    IsCarrierException: code === 'X',
                    Raw: body,
                },
            ],
        };
    }

    public async ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        const country = (address.Country ?? 'US').toUpperCase();
        if (country !== 'US' && country !== 'PR') {
            return {
                Success: true,
                IsValid: true,
                Messages: ['UPS street-level Address Validation applies to US/PR addresses only.'],
            };
        }
        const token = await this.getAccessToken();
        const resp = await ShippingFetch(`${this.baseUrl}/api/addressvalidation/v2/3`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                XAVRequest: {
                    AddressKeyFormat: {
                        AddressLine: [address.Line1, address.Line2].filter(Boolean),
                        PoliticalDivision2: address.City ?? '',
                        PoliticalDivision1: address.StateProvince ?? '',
                        PostcodePrimaryLow: address.PostalCode ?? '',
                        CountryCode: country,
                    },
                },
            }),
        });
        if (resp.status >= 500) {
            throw new Error(`UPS Address Validation transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: false, IsValid: false, Reason: `HTTP ${resp.status}`, Messages: [] };
        }
        const json = (await resp.json()) as {
            XAVResponse?: {
                ValidAddressIndicator?: string;
                NoCandidatesIndicator?: string;
                AddressClassification?: { Code?: string };
                Candidate?: Array<{
                    AddressKeyFormat?: {
                        AddressLine?: string[];
                        PoliticalDivision2?: string;
                        PoliticalDivision1?: string;
                        PostcodePrimaryLow?: string;
                        CountryCode?: string;
                    };
                }>;
            };
        };
        const xav = json.XAVResponse;
        const isValid = xav?.ValidAddressIndicator !== undefined && xav?.NoCandidatesIndicator === undefined;
        const cand = xav?.Candidate?.[0]?.AddressKeyFormat;
        return {
            Success: true,
            IsValid: isValid,
            IsResidential: xav?.AddressClassification?.Code === '2',
            Suggested: cand
                ? {
                      AddressID: address.AddressID ?? '',
                      Line1: cand.AddressLine?.[0] ?? address.Line1 ?? null,
                      Line2: cand.AddressLine?.[1] ?? address.Line2 ?? null,
                      Line3: address.Line3 ?? null,
                      City: cand.PoliticalDivision2 ?? address.City ?? null,
                      StateProvince: cand.PoliticalDivision1 ?? address.StateProvince ?? null,
                      PostalCode: cand.PostcodePrimaryLow ?? address.PostalCode ?? null,
                      Country: cand.CountryCode ?? country,
                  }
                : undefined,
            Messages: isValid ? [] : ['UPS could not validate the US/PR street address.'],
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        const mapped = UPS_EVENT_MAP[(event.CarrierEventCode ?? '').toUpperCase()];
        if (mapped) return mapped;
        return event.IsCarrierException ? 'Exception' : null;
    }
}

function parseUpsDateTime(dateStr?: string, timeStr?: string): Date | null {
    if (!dateStr || dateStr.length < 8) return null;
    const y = dateStr.slice(0, 4);
    const m = dateStr.slice(4, 6);
    const d = dateStr.slice(6, 8);
    const hh = timeStr && timeStr.length >= 2 ? timeStr.slice(0, 2) : '00';
    const mm = timeStr && timeStr.length >= 4 ? timeStr.slice(2, 4) : '00';
    const ss = timeStr && timeStr.length >= 6 ? timeStr.slice(4, 6) : '00';
    const parsed = new Date(`${y}-${m}-${d}T${hh}:${mm}:${ss}Z`);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
}

export function LoadUPSShippingProvider(): void {
    // tree-shaking anchor
}
