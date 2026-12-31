/**
 * @fileoverview USPSShippingProvider — USPS v3 REST APIs driver (`Code = 'USPS'`).
 *
 * - OAuth2 token + USPS Payment Authorization token (`X-Payment-Authorization-Token`, CRID/MID/EPS)
 *   on every Labels v3 call; both cached in memory only (60s early expiry).
 * - Labels v3 (`POST /labels/v3/label`), async refund/void (`DELETE /labels/v3/label/{trackingNumber}`).
 * - Tracking v3 (`GET /tracking/v3/tracking/{trackingNumber}`).
 * - Addresses v3 (`GET /addresses/v3/address`) standardising + ZIP+4.
 * - v1 polls; Subscriptions-Tracking push stays gated behind `Config.EnablePushWebhooks === true`.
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
    type USPSCredentialValues,
} from './BaseShippingProvider.js';
import { DeterministicEventKey, ParseCarrierEventTimestamp } from './ShippingBehavior.js';

const USPS_SANDBOX_BASE = 'https://apis-tem.usps.com';
const USPS_PROD_BASE = 'https://apis.usps.com';

const USPS_EVENT_MAP: Readonly<Record<string, CanonicalShipmentEventCode>> = {
    MA: 'LabelCreated',
    GX: 'LabelCreated',
    '03': 'DroppedOff',
    OA: 'DroppedOff',
    '10': 'InTransit',
    IT: 'InTransit',
    OF: 'OutForDelivery',
    '07': 'OutForDelivery',
    '01': 'Delivered',
    DL: 'Delivered',
    '02': 'Exception',
    '04': 'Exception',
    '05': 'Returned',
    RT: 'Returned',
    VOID: 'Cancelled',
};

function asUspsCreds(raw: unknown): USPSCredentialValues {
    return raw as USPSCredentialValues;
}

@RegisterClass(BaseShippingProvider, 'USPS')
export class USPSShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: true,
            ReceivesWebhooks: Boolean(this.Account?.Config?.EnablePushWebhooks === true),
            ValidatesAddresses: true,
        };
    }

    private get baseUrl(): string {
        return this.Account.IsLiveMode ? USPS_PROD_BASE : USPS_SANDBOX_BASE;
    }

    private async getOAuthToken(): Promise<string> {
        const creds = asUspsCreds(this.Credentials);
        const cacheKey = `usps:oauth:${this.Account.CredentialID ?? this.Account.AccountID}:${this.Account.IsLiveMode ? 'prod' : 'sandbox'}`;
        const cached = GetCachedCarrierToken(cacheKey);
        if (cached) return cached;

        const resp = await ShippingFetch(`${this.baseUrl}/oauth2/v3/token`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                client_id: creds.consumerKey,
                client_secret: creds.consumerSecret,
                grant_type: 'client_credentials',
            }),
        });
        if (!resp.ok) {
            throw new Error(`USPS OAuth token request failed with HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as { access_token?: string; expires_in?: number };
        if (!json.access_token) {
            throw new Error('USPS OAuth response did not include access_token.');
        }
        SetCachedCarrierToken(cacheKey, json.access_token, Number(json.expires_in ?? 3600));
        return json.access_token;
    }

    private async getPaymentAuthorizationToken(oauthToken: string): Promise<string> {
        const creds = asUspsCreds(this.Credentials);
        const cacheKey = `usps:payauth:${this.Account.CredentialID ?? this.Account.AccountID}:${this.Account.IsLiveMode ? 'prod' : 'sandbox'}`;
        const cached = GetCachedCarrierToken(cacheKey);
        if (cached) return cached;

        const resp = await ShippingFetch(`${this.baseUrl}/payments/v3/payment-authorization`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${oauthToken}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                roles: [
                    {
                        roleName: 'PAYER',
                        CRID: creds.crid,
                        MID: creds.mid,
                        manifestMID: creds.manifestMid,
                        accountType: creds.accountType,
                        accountNumber: creds.accountNumber,
                    },
                    {
                        roleName: 'LABEL_OWNER',
                        CRID: creds.crid,
                        MID: creds.mid,
                        manifestMID: creds.manifestMid,
                        accountType: creds.accountType,
                        accountNumber: creds.accountNumber,
                    },
                ],
            }),
        });
        if (!resp.ok) {
            throw new Error(`USPS Payment Authorization request failed with HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as { paymentAuthorizationToken?: string };
        if (!json.paymentAuthorizationToken) {
            throw new Error('USPS Payment Authorization response did not include paymentAuthorizationToken.');
        }
        // USPS payment auth tokens are valid up to 8 hours; cache 7h59m in memory only
        SetCachedCarrierToken(cacheKey, json.paymentAuthorizationToken, 8 * 3600);
        return json.paymentAuthorizationToken;
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const format = req.LabelFormat ?? this.Account.LabelFormat ?? 'PDF';
        // F-30: USPS Labels v3 supports PDF and ZPL (not PNG); refuse unsupported formats honestly.
        if (format !== 'PDF' && format !== 'ZPL') {
            return {
                Success: false,
                ErrorCode: 'UnsupportedLabelFormat',
                Reason: `USPS Labels v3 supports PDF and ZPL label formats (requested '${format}'). Configure LabelFormat as PDF or ZPL.`,
            };
        }
        const oauthToken = await this.getOAuthToken();
        const paymentToken = await this.getPaymentAuthorizationToken(oauthToken);
        const weightLb = req.Package.WeightUnit === 'KG' ? req.Package.WeightValue * 2.20462 : req.Package.WeightValue;

        const payload = {
            imageInfo: {
                imageType: format === 'ZPL' ? 'ZPL203DPI' : 'PDF',
                labelType: '4X6LABEL',
            },
            toAddress: {
                firstName: req.ShipTo.RecipientName,
                streetAddress: req.ShipTo.Line1 ?? '',
                secondaryAddress: req.ShipTo.Line2 ?? undefined,
                city: req.ShipTo.City ?? '',
                state: req.ShipTo.StateProvince ?? '',
                ZIPCode: req.ShipTo.PostalCode ?? '',
            },
            fromAddress: {
                firstName: req.ShipFrom.RecipientName ?? this.Account.Name,
                streetAddress: req.ShipFrom.Line1 ?? '',
                secondaryAddress: req.ShipFrom.Line2 ?? undefined,
                city: req.ShipFrom.City ?? '',
                state: req.ShipFrom.StateProvince ?? '',
                ZIPCode: req.ShipFrom.PostalCode ?? '',
            },
            packageDescription: {
                mailClass: req.ServiceLevel || this.Account.DefaultServiceLevel || 'USPS_GROUND_ADVANTAGE',
                rateIndicator: 'SP',
                weight: Number(weightLb.toFixed(3)),
                processingCategory: 'MACHINABLE',
                destinationEntryFacilityType: 'NONE',
                customerReference: [{ referenceNumber: req.IdempotencyKey }],
                ...(req.Package.Dimensions
                    ? {
                          length: req.Package.Dimensions.L,
                          width: req.Package.Dimensions.W,
                          height: req.Package.Dimensions.H,
                      }
                    : {}),
            },
        };

        const resp = await ShippingFetch(`${this.baseUrl}/labels/v3/label`, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${oauthToken}`,
                'X-Payment-Authorization-Token': paymentToken,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(payload),
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`USPS Labels v3 transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            error?: { message?: string; code?: string };
            labelMetadata?: { trackingNumber?: string; postage?: number; SKU?: string };
            labelImage?: string;
        };
        if (!resp.ok || json.error) {
            const msg = json.error?.message ?? `USPS Labels v3 refused request (HTTP ${resp.status}).`;
            const isAddr = /ADDRESS|ZIP|STATE|CITY/i.test(msg);
            return { Success: false, ErrorCode: isAddr ? 'AddressInvalid' : 'CarrierRefused', Reason: msg };
        }
        const trackingNumber = json.labelMetadata?.trackingNumber;
        if (!trackingNumber) {
            throw new Error('USPS Labels v3 succeeded without returning a trackingNumber.');
        }

        return {
            Success: true,
            TrackingNumber: trackingNumber,
            CarrierShipmentRef: trackingNumber,
            CarrierCode: 'USPS',
            Label: {
                Format: format,
                Base64: json.labelImage,
            },
            CarrierChargeAmount: json.labelMetadata?.postage != null ? Number(json.labelMetadata.postage) : undefined,
        };
    }

    public async CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult> {
        const oauthToken = await this.getOAuthToken();
        const paymentToken = await this.getPaymentAuthorizationToken(oauthToken);
        const resp = await ShippingFetch(`${this.baseUrl}/labels/v3/label/${encodeURIComponent(req.TrackingNumber)}`, {
            method: 'DELETE',
            headers: {
                Authorization: `Bearer ${oauthToken}`,
                'X-Payment-Authorization-Token': paymentToken,
            },
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`USPS Label refund transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json().catch(() => ({}))) as {
            error?: { message?: string };
            status?: string;
        };
        if (!resp.ok || json.error) {
            const msg = json.error?.message ?? `USPS label refund failed (HTTP ${resp.status}).`;
            if (/ALREADY.*REFUND|ALREADY.*CANCEL/i.test(msg)) {
                return { Success: true, Outcome: 'AlreadyVoided', Reason: msg };
            }
            if (/INSTRUCT|TENDER|ACCEPT|WINDOW|SCAN|DELIVER/i.test(msg)) {
                return { Success: false, Outcome: 'AlreadyTendered', Reason: msg };
            }
            return { Success: false, Reason: msg };
        }
        return { Success: true, Outcome: 'Voided', Reason: json.status };
    }

    public async GetTracking(trackingNumber: string): Promise<TrackingResult> {
        const oauthToken = await this.getOAuthToken();
        const resp = await ShippingFetch(
            `${this.baseUrl}/tracking/v3/tracking/${encodeURIComponent(trackingNumber)}?expand=DETAIL`,
            {
                method: 'GET',
                headers: { Authorization: `Bearer ${oauthToken}` },
            },
        );
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`USPS Tracking v3 transient HTTP ${resp.status}.`);
        }
        if (resp.status === 404) {
            return { Success: true, NotFound: true, Events: [] };
        }
        if (!resp.ok) {
            return { Success: false, Reason: `USPS Tracking v3 returned HTTP ${resp.status}.`, Events: [] };
        }
        const json = (await resp.json()) as {
            expectedDeliveryDate?: string;
            trackingEvents?: Array<{
                eventType?: string;
                eventTimestamp?: string;
                eventCode?: string;
                eventCity?: string;
                eventState?: string;
                eventZIP?: string;
                eventCountry?: string;
            }>;
        };
        const events: CarrierTrackingEvent[] = (json.trackingEvents ?? []).map((ev) => {
            const parsedAt = ParseCarrierEventTimestamp(ev.eventTimestamp);
            const code = (ev.eventCode ?? '').toUpperCase();
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    parsedAt ? parsedAt.toISOString() : '',
                    ev.eventZIP ?? ev.eventCity ?? '',
                ]),
                CarrierEventCode: code,
                Description: ev.eventType,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: ev.eventCity,
                StateProvince: ev.eventState,
                PostalCode: ev.eventZIP,
                Country: ev.eventCountry ?? 'US',
                IsCarrierException: code === '02' || code === '04',
                Raw: ev,
            };
        });
        return {
            Success: true,
            CarrierCode: 'USPS',
            Events: events,
            EstimatedDeliveryAt: json.expectedDeliveryDate ? new Date(json.expectedDeliveryDate) : undefined,
        };
    }

    public async VerifyAndParseWebhook(): Promise<ParsedShippingWebhook | null> {
        // v1 polls USPS Tracking v3; push stays behind Config.EnablePushWebhooks flag until signature verification is certified in sandbox.
        throw new Error('USPS push webhooks are disabled in v1; use Orders.PollShipmentTracking.');
    }

    public async ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        const oauthToken = await this.getOAuthToken();
        const params = new URLSearchParams({
            streetAddress: address.Line1 ?? '',
            city: address.City ?? '',
            state: address.StateProvince ?? '',
            ZIPCode: address.PostalCode ?? '',
        });
        if (address.Line2) params.set('secondaryAddress', address.Line2);

        const resp = await ShippingFetch(`${this.baseUrl}/addresses/v3/address?${params.toString()}`, {
            method: 'GET',
            headers: { Authorization: `Bearer ${oauthToken}` },
        });
        if (resp.status >= 500) {
            throw new Error(`USPS Addresses v3 transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return { Success: true, IsValid: false, Messages: [`USPS Addresses v3 rejected address (HTTP ${resp.status}).`] };
        }
        const json = (await resp.json()) as {
            address?: {
                streetAddress?: string;
                secondaryAddress?: string;
                city?: string;
                state?: string;
                ZIPCode?: string;
                ZIPPlus4?: string;
            };
            additionalInfo?: { DPVConfirmation?: string; business?: string };
        };
        const a = json.address;
        const zip = a?.ZIPCode ? (a.ZIPPlus4 ? `${a.ZIPCode}-${a.ZIPPlus4}` : a.ZIPCode) : address.PostalCode ?? null;
        const dpv = json.additionalInfo?.DPVConfirmation;
        const isValid = dpv === 'Y' || dpv === 'D' || dpv === 'S' || Boolean(a?.streetAddress);
        return {
            Success: true,
            IsValid: isValid,
            IsResidential: json.additionalInfo?.business === 'N',
            Suggested: a
                ? {
                      AddressID: address.AddressID ?? '',
                      Line1: a.streetAddress ?? address.Line1 ?? null,
                      Line2: a.secondaryAddress ?? address.Line2 ?? null,
                      Line3: address.Line3 ?? null,
                      City: a.city ?? address.City ?? null,
                      StateProvince: a.state ?? address.StateProvince ?? null,
                      PostalCode: zip,
                      Country: 'US',
                  }
                : undefined,
            Messages: isValid ? [] : ['USPS DPV did not confirm the address.'],
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        const mapped = USPS_EVENT_MAP[(event.CarrierEventCode ?? '').toUpperCase()];
        if (mapped) return mapped;
        return event.IsCarrierException ? 'Exception' : null;
    }
}

export function LoadUSPSShippingProvider(): void {
    // tree-shaking anchor
}
