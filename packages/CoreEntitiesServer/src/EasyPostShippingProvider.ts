/**
 * @fileoverview EasyPostShippingProvider — multi-carrier aggregator driver (`Code = 'EasyPost'`).
 *
 * Gives Orders 100+ carriers (Canada Post, OnTrac, Purolator, LSO, Australia Post, etc.) using
 * the customer's own negotiated BYO carrier accounts, plus universal Trackers for ANY tracking
 * number (including Manual shipments):
 *   - API key Basic Auth (`apiKey:`).
 *   - Shipment create + buy rate (`POST /v2/shipments` with `reference: req.IdempotencyKey` for
 *     idempotency) returning the actual physical `CarrierCode` (e.g., `'CanadaPost'`).
 *   - `CancelLabel` invokes `POST /v2/shipments/{id}/refund`.
 *   - `GetTracking` uses EasyPost Trackers (`GET /v2/trackers?tracking_code=...`).
 *   - Webhooks verified with HMAC-SHA256 (`x-hmac-signature`).
 *   - Address verification (`POST /v2/addresses` with `verify: ['delivery']`).
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { RegisterClass } from '@memberjunction/global';
import type { OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';
import {
    BaseShippingProvider,
    ShippingFetch,
    type AddressValidationResult,
    type CancelLabelRequest,
    type CancelLabelResult,
    type CanonicalShipmentEventCode,
    type CarrierTrackingEvent,
    type CreateLabelRequest,
    type CreateLabelResult,
    type EasyPostCredentialValues,
    type ParsedShippingWebhook,
    type ReferenceLookupResult,
    type ShippingDriverCapabilities,
    type TrackingResult,
} from './BaseShippingProvider.js';
import { Base64EncodeUtf8, DeterministicEventKey, ParseCarrierEventTimestamp, VerifyHmacSha256 } from './ShippingBehavior.js';

const EASYPOST_BASE = 'https://api.easypost.com/v2';

const EASYPOST_STATUS_MAP: Readonly<Record<string, CanonicalShipmentEventCode>> = {
    PRE_TRANSIT: 'LabelCreated',
    IN_TRANSIT: 'InTransit',
    OUT_FOR_DELIVERY: 'OutForDelivery',
    DELIVERED: 'Delivered',
    AVAILABLE_FOR_PICKUP: 'OutForDelivery',
    RETURN_TO_SENDER: 'Returned',
    FAILURE: 'Exception',
    ERROR: 'Exception',
    CANCELLED: 'Cancelled',
};

function asEasyPostCreds(raw: unknown): EasyPostCredentialValues {
    return raw as EasyPostCredentialValues;
}

@RegisterClass(BaseShippingProvider, 'EasyPost')
export class EasyPostShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: true,
            ReceivesWebhooks: true,
            ValidatesAddresses: true,
            IsAggregator: true,
            SupportsReferenceLookup: true,
        };
    }

    private authHeader(): string {
        const creds = asEasyPostCreds(this.Credentials);
        return `Basic ${Base64EncodeUtf8(`${creds.apiKey}:`)}`;
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const format = req.LabelFormat ?? this.Account.LabelFormat ?? 'PDF';
        const weightOz =
            req.Package.WeightUnit === 'KG' ? req.Package.WeightValue * 35.274 : req.Package.WeightValue * 16;

        const carrierAccounts = Array.isArray(this.Account.Config.CarrierAccountIDs)
            ? (this.Account.Config.CarrierAccountIDs as string[])
            : undefined;

        const createResp = await ShippingFetch(`${EASYPOST_BASE}/shipments`, {
            method: 'POST',
            headers: {
                Authorization: this.authHeader(),
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                shipment: {
                    reference: req.IdempotencyKey,
                    to_address: {
                        name: req.ShipTo.RecipientName,
                        street1: req.ShipTo.Line1 ?? '',
                        street2: req.ShipTo.Line2 ?? undefined,
                        city: req.ShipTo.City ?? '',
                        state: req.ShipTo.StateProvince ?? '',
                        zip: req.ShipTo.PostalCode ?? '',
                        country: req.ShipTo.Country ?? 'US',
                        phone: req.ShipTo.Phone ?? undefined,
                    },
                    from_address: {
                        name: req.ShipFrom.RecipientName ?? this.Account.Name,
                        street1: req.ShipFrom.Line1 ?? '',
                        street2: req.ShipFrom.Line2 ?? undefined,
                        city: req.ShipFrom.City ?? '',
                        state: req.ShipFrom.StateProvince ?? '',
                        zip: req.ShipFrom.PostalCode ?? '',
                        country: req.ShipFrom.Country ?? 'US',
                        phone: req.ShipFrom.Phone ?? undefined,
                    },
                    parcel: {
                        weight: Number(Math.max(0.1, weightOz).toFixed(2)),
                        ...(req.Package.Dimensions
                            ? {
                                  length: req.Package.Dimensions.L,
                                  width: req.Package.Dimensions.W,
                                  height: req.Package.Dimensions.H,
                              }
                            : {}),
                    },
                    options: { label_format: format },
                    ...(carrierAccounts ? { carrier_accounts: carrierAccounts } : {}),
                },
            }),
        });

        if (createResp.status >= 500 || createResp.status === 429) {
            throw new Error(`EasyPost create shipment transient HTTP ${createResp.status}.`);
        }
        const created = (await createResp.json()) as {
            id?: string;
            error?: { code?: string; message?: string };
            rates?: Array<{ id: string; carrier: string; service: string; rate: string }>;
        };
        if (!createResp.ok || created.error || !created.id) {
            const msg = created.error?.message ?? `EasyPost refused shipment creation (HTTP ${createResp.status}).`;
            const isAddr = /ADDRESS|POSTAL|ZIP|CITY|STATE/i.test(msg);
            return { Success: false, ErrorCode: isAddr ? 'AddressInvalid' : 'CarrierRefused', Reason: msg };
        }

        const rates = created.rates ?? [];
        const desiredService = (req.ServiceLevel || this.Account.DefaultServiceLevel || '').trim().toLowerCase();
        const desiredCarrier = (req.CarrierCode ?? '').trim().toLowerCase();

        const matching = rates.filter((r) => {
            if (desiredCarrier && r.carrier.toLowerCase() !== desiredCarrier) return false;
            if (desiredService && r.service.toLowerCase() !== desiredService) return false;
            return true;
        });

        // F-6: Never silently fall back to an arbitrary carrier/service when one was explicitly requested!
        if ((desiredCarrier || desiredService) && matching.length === 0) {
            const available = rates.map((r) => `${r.carrier}:${r.service} ($${r.rate})`).join(', ') || 'none';
            return {
                Success: false,
                ErrorCode: 'RateNotFound',
                Reason: `EasyPost returned no rate matching carrier='${desiredCarrier || '*'}' service='${desiredService || '*'}'. Available rates: ${available}.`,
            };
        }

        const pool = desiredCarrier || desiredService ? matching : rates;
        const chosen = [...pool].sort((a, b) => Number(a.rate) - Number(b.rate))[0] ?? null;

        if (!chosen) {
            return {
                Success: false,
                ErrorCode: 'RateNotFound',
                Reason: `EasyPost returned no eligible rate for shipment ${created.id}.`,
            };
        }

        const buyResp = await ShippingFetch(`${EASYPOST_BASE}/shipments/${encodeURIComponent(created.id)}/buy`, {
            method: 'POST',
            headers: {
                Authorization: this.authHeader(),
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({ rate: { id: chosen.id } }),
        });
        if (buyResp.status >= 500 || buyResp.status === 429) {
            throw new Error(`EasyPost buy rate transient HTTP ${buyResp.status}.`);
        }
        const bought = (await buyResp.json()) as {
            id?: string;
            tracking_code?: string;
            selected_rate?: { carrier?: string; rate?: string; est_delivery_days?: number };
            postage_label?: { label_url?: string; label_pdf_url?: string; label_zpl_url?: string };
            error?: { message?: string };
        };
        if (!buyResp.ok || bought.error || !bought.tracking_code) {
            return {
                Success: false,
                ErrorCode: 'CarrierRefused',
                Reason: bought.error?.message ?? `EasyPost buy failed (HTTP ${buyResp.status}).`,
            };
        }

        const labelUrl =
            format === 'ZPL'
                ? bought.postage_label?.label_zpl_url ?? bought.postage_label?.label_url
                : format === 'PDF'
                ? bought.postage_label?.label_pdf_url ?? bought.postage_label?.label_url
                : bought.postage_label?.label_url;

        return {
            Success: true,
            TrackingNumber: bought.tracking_code,
            CarrierShipmentRef: bought.id ?? created.id,
            CarrierCode: bought.selected_rate?.carrier ?? chosen.carrier,
            Label: {
                Format: format,
                Url: labelUrl,
            },
            CarrierChargeAmount: bought.selected_rate?.rate != null ? Number(bought.selected_rate.rate) : Number(chosen.rate),
        };
    }

    public async CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult> {
        const shipmentId = req.CarrierShipmentRef || req.TrackingNumber;
        const resp = await ShippingFetch(`${EASYPOST_BASE}/shipments/${encodeURIComponent(shipmentId)}/refund`, {
            method: 'POST',
            headers: { Authorization: this.authHeader() },
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`EasyPost refund transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json().catch(() => ({}))) as {
            refund_status?: string;
            error?: { message?: string };
        };
        if (!resp.ok || json.error) {
            const msg = json.error?.message ?? `EasyPost refund failed (HTTP ${resp.status}).`;
            if (/ALREADY.*REFUND/i.test(msg)) {
                return { Success: true, Outcome: 'AlreadyVoided', Reason: msg };
            }
            if (/TENDER|TRANSIT|DELIVER|REJECTED|INELIGIBLE/i.test(msg)) {
                return { Success: false, Outcome: 'AlreadyTendered', Reason: msg };
            }
            return { Success: false, Reason: msg };
        }
        if (json.refund_status === 'rejected') {
            return { Success: false, Outcome: 'AlreadyTendered', Reason: 'EasyPost rejected the label refund (likely tendered).' };
        }
        return { Success: true, Outcome: 'Voided' };
    }

    public async GetTracking(trackingNumber: string): Promise<TrackingResult> {
        const resp = await ShippingFetch(
            `${EASYPOST_BASE}/trackers?tracking_code=${encodeURIComponent(trackingNumber)}`,
            {
                method: 'GET',
                headers: { Authorization: this.authHeader() },
            },
        );
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`EasyPost Trackers transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: false, Reason: `EasyPost Trackers returned HTTP ${resp.status}.`, Events: [] };
        }
        const json = (await resp.json()) as {
            trackers?: Array<{
                carrier?: string;
                est_delivery_date?: string;
                signed_by?: string;
                tracking_details?: Array<{
                    datetime?: string;
                    status?: string;
                    message?: string;
                    tracking_location?: { city?: string; state?: string; zip?: string; country?: string };
                }>;
            }>;
        };
        const tracker = json.trackers?.[0];
        if (!tracker) return { Success: true, NotFound: true, Events: [] };

        const events: CarrierTrackingEvent[] = (tracker.tracking_details ?? []).map((d) => {
            const parsedAt = ParseCarrierEventTimestamp(d.datetime);
            const code = (d.status ?? '').toUpperCase();
            const loc = d.tracking_location;
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    parsedAt ? parsedAt.toISOString() : '',
                    loc?.zip ?? loc?.city ?? '',
                    d.message ?? '',
                ]),
                CarrierEventCode: code,
                Description: d.message,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: loc?.city,
                StateProvince: loc?.state,
                PostalCode: loc?.zip,
                Country: loc?.country,
                SignedBy: code === 'DELIVERED' ? tracker.signed_by : undefined,
                IsCarrierException: code === 'FAILURE' || code === 'ERROR',
                Raw: d,
            };
        });

        return {
            Success: true,
            CarrierCode: tracker.carrier,
            Events: events,
            EstimatedDeliveryAt: tracker.est_delivery_date ? new Date(tracker.est_delivery_date) : undefined,
        };
    }

    public override async LookupByReference(idempotencyKey: string): Promise<ReferenceLookupResult> {
        let beforeId: string | null = null;
        const maxPages = 5;
        for (let page = 0; page < maxPages; page++) {
            const url = beforeId
                ? `${EASYPOST_BASE}/shipments?page_size=25&before_id=${encodeURIComponent(beforeId)}`
                : `${EASYPOST_BASE}/shipments?page_size=25`;
            const resp = await ShippingFetch(url, {
                method: 'GET',
                headers: { Authorization: this.authHeader() },
            });
            if (!resp.ok) {
                const errText = await resp.text().catch(() => '');
                throw new Error(`EasyPost LookupByReference failed (HTTP ${resp.status}): ${errText.slice(0, 300)}`);
            }
            const json = (await resp.json()) as {
                has_more?: boolean;
                shipments?: Array<{
                    id?: string;
                    reference?: string;
                    tracking_code?: string;
                    selected_rate?: { carrier?: string };
                }>;
            };
            const list = json.shipments ?? [];
            const match = list.find((s) => s.reference === idempotencyKey && s.tracking_code);
            if (match) {
                return {
                    Found: true,
                    TrackingNumber: match.tracking_code,
                    CarrierShipmentRef: match.id,
                    CarrierCode: match.selected_rate?.carrier,
                };
            }
            if (!json.has_more || list.length === 0) {
                return { Found: false };
            }
            const lastId = list[list.length - 1]?.id;
            if (!lastId || lastId === beforeId) {
                throw new Error('EasyPost LookupByReference pagination stalled with has_more=true; cannot confirm absence of label.');
            }
            beforeId = lastId;
        }
        // F-1: Never treat an exhausted pagination window with has_more=true as "confirmed not created"!
        throw new Error(
            `EasyPost LookupByReference exhausted ${maxPages} pages with has_more=true; cannot confirm whether '${idempotencyKey}' was already purchased.`,
        );
    }

    public async VerifyAndParseWebhook(
        rawBody: string,
        headers: Record<string, string | undefined>,
    ): Promise<ParsedShippingWebhook | null> {
        const creds = asEasyPostCreds(this.Credentials);
        const secret = creds.webhookSecret ?? '';
        const sig = headers['x-hmac-signature'] ?? headers['X-Hmac-Signature'] ?? '';
        if (!(await VerifyHmacSha256(secret, rawBody, sig))) {
            throw new Error('Invalid EasyPost webhook HMAC-SHA256 signature.');
        }

        const body = JSON.parse(rawBody) as {
            id?: string;
            description?: string;
            result?: {
                tracking_code?: string;
                carrier?: string;
                signed_by?: string;
                tracking_details?: Array<{
                    datetime?: string;
                    status?: string;
                    message?: string;
                    tracking_location?: { city?: string; state?: string; zip?: string; country?: string };
                }>;
            };
        };
        if (body.description && !body.description.startsWith('tracker.')) {
            return null;
        }
        const trackingNumber = body.result?.tracking_code?.trim();
        if (!trackingNumber) return null;

        const details = body.result?.tracking_details ?? [];
        const events: CarrierTrackingEvent[] = details.map((d) => {
            const parsedAt = ParseCarrierEventTimestamp(d.datetime);
            const code = (d.status ?? '').toUpperCase();
            const loc = d.tracking_location;
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    parsedAt ? parsedAt.toISOString() : '',
                    loc?.zip ?? loc?.city ?? '',
                    d.message ?? '',
                ]),
                CarrierEventCode: code,
                Description: d.message,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: loc?.city,
                StateProvince: loc?.state,
                PostalCode: loc?.zip,
                Country: loc?.country,
                SignedBy: code === 'DELIVERED' ? body.result?.signed_by : undefined,
                IsCarrierException: code === 'FAILURE' || code === 'ERROR',
                Raw: d,
            };
        });

        return {
            DeliveryID: body.id ?? null,
            TrackingNumber: trackingNumber,
            CarrierCode: body.result?.carrier ?? null,
            Events: events,
        };
    }

    public async ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        const resp = await ShippingFetch(`${EASYPOST_BASE}/addresses`, {
            method: 'POST',
            headers: {
                Authorization: this.authHeader(),
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                verify: ['delivery'],
                address: {
                    street1: address.Line1 ?? '',
                    street2: address.Line2 ?? undefined,
                    city: address.City ?? '',
                    state: address.StateProvince ?? '',
                    zip: address.PostalCode ?? '',
                    country: address.Country ?? 'US',
                },
            }),
        });
        if (resp.status >= 500) {
            throw new Error(`EasyPost Address Verification transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: false, IsValid: false, Reason: `HTTP ${resp.status}`, Messages: [] };
        }
        const json = (await resp.json()) as {
            street1?: string;
            street2?: string | null;
            city?: string;
            state?: string;
            zip?: string;
            country?: string;
            residential?: boolean;
            verifications?: {
                delivery?: {
                    success?: boolean;
                    errors?: Array<{ message?: string }>;
                };
            };
        };
        const delivery = json.verifications?.delivery;
        const isValid = Boolean(delivery?.success);
        return {
            Success: true,
            IsValid: isValid,
            IsResidential: json.residential,
            Suggested: {
                AddressID: address.AddressID ?? '',
                Line1: json.street1 ?? address.Line1 ?? null,
                Line2: json.street2 ?? address.Line2 ?? null,
                Line3: address.Line3 ?? null,
                City: json.city ?? address.City ?? null,
                StateProvince: json.state ?? address.StateProvince ?? null,
                PostalCode: json.zip ?? address.PostalCode ?? null,
                Country: json.country ?? address.Country ?? null,
            },
            Messages: (delivery?.errors ?? []).map((e) => e.message ?? '').filter(Boolean),
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        const mapped = EASYPOST_STATUS_MAP[(event.CarrierEventCode ?? '').toUpperCase()];
        if (mapped) return mapped;
        return event.IsCarrierException ? 'Exception' : null;
    }
}

export function LoadEasyPostShippingProvider(): void {
    // tree-shaking anchor
}
