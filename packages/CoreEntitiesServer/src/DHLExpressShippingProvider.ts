/**
 * @fileoverview DHLExpressShippingProvider — MyDHL Express REST API + Unified Shipment Tracking
 * driver (`Code = 'DHLExpress'`).
 *
 * - Basic Auth (`apiKey:apiSecret`) for MyDHL Express shipments and address serviceability.
 * - No carrier void API: untendered DHL shipments are not billed, so `CancelLabel` returns
 *   `Outcome: 'Voided'` locally (and cancels any booked pickup if `CarrierShipmentRef` carries a
 *   `pickup:` ref).
 * - Separate `trackingApiKey` (`DHL-API-Key` header) for the DHL Unified Shipment Tracking API.
 * - Poll only (no inbound webhook).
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
    type DHLExpressCredentialValues,
    type ParsedShippingWebhook,
    type ShippingDriverCapabilities,
    type TrackingResult,
} from './BaseShippingProvider.js';
import { Base64EncodeUtf8, DeterministicEventKey, ParseCarrierEventTimestamp } from './ShippingBehavior.js';

const MYDHL_SANDBOX_BASE = 'https://express.api.dhl.com/mydhlapi/test';
const MYDHL_PROD_BASE = 'https://express.api.dhl.com/mydhlapi';
const DHL_UNIFIED_TRACK_BASE = 'https://api-eu.dhl.com/track/shipments';

const DHL_EVENT_MAP: Readonly<Record<string, CanonicalShipmentEventCode>> = {
    'PRE-TRANSIT': 'LabelCreated',
    PU: 'DroppedOff',
    TRANSIT: 'InTransit',
    WC: 'OutForDelivery',
    DELIVERED: 'Delivered',
    OK: 'Delivered',
    FAILURE: 'Exception',
    EXCEPTION: 'Exception',
    RT: 'Returned',
    RETURNED: 'Returned',
};

function asDhlCreds(raw: unknown): DHLExpressCredentialValues {
    return raw as DHLExpressCredentialValues;
}

@RegisterClass(BaseShippingProvider, 'DHLExpress')
export class DHLExpressShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: true,
            ReceivesWebhooks: false,
            ValidatesAddresses: true,
        };
    }

    private get myDhlBase(): string {
        return this.Account.IsLiveMode ? MYDHL_PROD_BASE : MYDHL_SANDBOX_BASE;
    }

    private basicAuthHeader(): string {
        const creds = asDhlCreds(this.Credentials);
        return `Basic ${Base64EncodeUtf8(`${creds.apiKey}:${creds.apiSecret}`)}`;
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const format = req.LabelFormat ?? this.Account.LabelFormat ?? 'PDF';
        const weightKg = req.Package.WeightUnit === 'LB' ? req.Package.WeightValue * 0.453592 : req.Package.WeightValue;

        const payload = {
            plannedShippingDateAndTime: new Date().toISOString().replace(/\.\d+Z$/, ' GMT+00:00'),
            pickup: { isRequested: false },
            productCode: req.ServiceLevel || this.Account.DefaultServiceLevel || 'P',
            accounts: [{ typeCode: 'shipper', number: this.Account.CarrierAccountNumber ?? '' }],
            customerReferences: [{ value: req.IdempotencyKey, typeCode: 'CU' }],
            outputImageProperties: {
                encodingFormat: format === 'ZPL' ? 'zpl' : format === 'PNG' ? 'png' : 'pdf',
            },
            customerDetails: {
                shipperDetails: {
                    postalAddress: {
                        addressLine1: req.ShipFrom.Line1 ?? '',
                        addressLine2: req.ShipFrom.Line2 ?? undefined,
                        cityName: req.ShipFrom.City ?? '',
                        provinceCode: req.ShipFrom.StateProvince ?? undefined,
                        postalCode: req.ShipFrom.PostalCode ?? '',
                        countryCode: req.ShipFrom.Country ?? 'US',
                    },
                    contactInformation: {
                        fullName: req.ShipFrom.RecipientName ?? this.Account.Name,
                        companyName: this.Account.Name,
                        phone: req.ShipFrom.Phone ?? '+10000000000',
                    },
                },
                receiverDetails: {
                    postalAddress: {
                        addressLine1: req.ShipTo.Line1 ?? '',
                        addressLine2: req.ShipTo.Line2 ?? undefined,
                        cityName: req.ShipTo.City ?? '',
                        provinceCode: req.ShipTo.StateProvince ?? undefined,
                        postalCode: req.ShipTo.PostalCode ?? '',
                        countryCode: req.ShipTo.Country ?? 'US',
                    },
                    contactInformation: {
                        fullName: req.ShipTo.RecipientName,
                        companyName: req.ShipTo.RecipientName,
                        phone: req.ShipTo.Phone ?? '+10000000000',
                    },
                },
            },
            content: {
                isCustomsDeclarable: (req.ShipFrom.Country ?? 'US') !== (req.ShipTo.Country ?? 'US'),
                description: `Order ${req.Reference.OrderNumber} Box ${req.Reference.PackageSequence}`,
                unitOfMeasurement: 'metric',
                packages: [
                    {
                        weight: Number(Math.max(0.1, weightKg).toFixed(3)),
                        dimensions: req.Package.Dimensions
                            ? {
                                  length: req.Package.Dimensions.L,
                                  width: req.Package.Dimensions.W,
                                  height: req.Package.Dimensions.H,
                              }
                            : { length: 20, width: 15, height: 10 },
                    },
                ],
            },
        };

        const resp = await ShippingFetch(`${this.myDhlBase}/shipments`, {
            method: 'POST',
            headers: {
                Authorization: this.basicAuthHeader(),
                'Content-Type': 'application/json',
                'Message-Reference': req.IdempotencyKey,
            },
            body: JSON.stringify(payload),
        });
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`MyDHL Ship API transient HTTP ${resp.status}.`);
        }
        const json = (await resp.json()) as {
            detail?: string;
            title?: string;
            shipmentTrackingNumber?: string;
            dispatchConfirmationNumber?: string;
            documents?: Array<{ content?: string; imageFormat?: string; typeCode?: string }>;
            shipmentCharges?: Array<{ price?: number }>;
        };
        if (!resp.ok || !json.shipmentTrackingNumber) {
            const msg = json.detail ?? json.title ?? `MyDHL refused shipment creation (HTTP ${resp.status}).`;
            const isAddr = /ADDRESS|POSTAL|CITY|COUNTRY/i.test(msg);
            return { Success: false, ErrorCode: isAddr ? 'AddressInvalid' : 'CarrierRefused', Reason: msg };
        }
        const labelDoc = json.documents?.find((d) => d.typeCode === 'label') ?? json.documents?.[0];
        return {
            Success: true,
            TrackingNumber: json.shipmentTrackingNumber,
            CarrierShipmentRef: json.dispatchConfirmationNumber
                ? `pickup:${json.dispatchConfirmationNumber}`
                : json.shipmentTrackingNumber,
            CarrierCode: 'DHLExpress',
            Label: {
                Format: format,
                Base64: labelDoc?.content,
            },
            CarrierChargeAmount: json.shipmentCharges?.[0]?.price != null ? Number(json.shipmentCharges[0].price) : undefined,
        };
    }

    public async CancelLabel(req: CancelLabelRequest): Promise<CancelLabelResult> {
        // MyDHL Express has no label-void endpoint (untendered labels are not billed).
        // If a pickup dispatch confirmation was booked, cancel the pickup; otherwise void locally.
        if (req.CarrierShipmentRef?.startsWith('pickup:')) {
            const dispatchId = encodeURIComponent(req.CarrierShipmentRef.slice('pickup:'.length));
            const resp = await ShippingFetch(`${this.myDhlBase}/pickups/${dispatchId}`, {
                method: 'DELETE',
                headers: { Authorization: this.basicAuthHeader() },
            });
            if (resp.status >= 500 || resp.status === 429) {
                throw new Error(`MyDHL Pickup Cancel transient HTTP ${resp.status}.`);
            }
            if (!resp.ok && resp.status !== 404) {
                return {
                    Success: false,
                    Outcome: 'AlreadyTendered',
                    Reason: `MyDHL pickup ${dispatchId} could not be cancelled (HTTP ${resp.status}).`,
                };
            }
        }
        return {
            Success: true,
            Outcome: 'Voided',
            Reason: 'DHL Express does not bill untendered labels; shipment voided locally.',
        };
    }

    public async GetTracking(trackingNumber: string): Promise<TrackingResult> {
        const creds = asDhlCreds(this.Credentials);
        const resp = await ShippingFetch(
            `${DHL_UNIFIED_TRACK_BASE}?trackingNumber=${encodeURIComponent(trackingNumber)}`,
            {
                method: 'GET',
                headers: {
                    'DHL-API-Key': creds.trackingApiKey,
                    Accept: 'application/json',
                },
            },
        );
        if (resp.status >= 500 || resp.status === 429) {
            throw new Error(`DHL Unified Tracking API transient HTTP ${resp.status}.`);
        }
        if (resp.status === 404) {
            return { Success: true, NotFound: true, Events: [] };
        }
        if (!resp.ok) {
            return { Success: false, Reason: `DHL Unified Tracking returned HTTP ${resp.status}.`, Events: [] };
        }
        const json = (await resp.json()) as {
            shipments?: Array<{
                estimatedTimeOfDelivery?: string;
                details?: { proofOfDelivery?: { signed?: { name?: string } } };
                events?: Array<{
                    timestamp?: string;
                    statusCode?: string;
                    description?: string;
                    location?: { address?: { addressLocality?: string; postalCode?: string; countryCode?: string } };
                }>;
            }>;
        };
        const shipment = json.shipments?.[0];
        if (!shipment) return { Success: true, NotFound: true, Events: [] };

        const events: CarrierTrackingEvent[] = (shipment.events ?? []).map((ev) => {
            const parsedAt = ParseCarrierEventTimestamp(ev.timestamp);
            const code = (ev.statusCode ?? '').toUpperCase();
            const loc = ev.location?.address;
            return {
                CarrierEventKey: DeterministicEventKey([
                    trackingNumber,
                    code,
                    parsedAt ? parsedAt.toISOString() : '',
                    loc?.postalCode ?? loc?.addressLocality ?? '',
                ]),
                CarrierEventCode: code,
                Description: ev.description,
                EventAt: parsedAt ?? new Date(Date.now()),
                City: loc?.addressLocality,
                PostalCode: loc?.postalCode,
                Country: loc?.countryCode,
                SignedBy: code === 'DELIVERED' || code === 'OK' ? shipment.details?.proofOfDelivery?.signed?.name : undefined,
                IsCarrierException: code === 'FAILURE' || code === 'EXCEPTION',
                Raw: ev,
            };
        });

        return {
            Success: true,
            CarrierCode: 'DHLExpress',
            Events: events,
            EstimatedDeliveryAt: shipment.estimatedTimeOfDelivery ? new Date(shipment.estimatedTimeOfDelivery) : undefined,
        };
    }

    public async VerifyAndParseWebhook(): Promise<ParsedShippingWebhook | null> {
        throw new Error('DHL Express driver is poll-only; inbound webhooks are not supported.');
    }

    public async ValidateAddress(address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        const params = new URLSearchParams({
            type: 'delivery',
            countryCode: address.Country ?? 'US',
            postalCode: address.PostalCode ?? '',
            cityName: address.City ?? '',
        });
        const resp = await ShippingFetch(`${this.myDhlBase}/address-validate?${params.toString()}`, {
            method: 'GET',
            headers: { Authorization: this.basicAuthHeader() },
        });
        if (resp.status >= 500) {
            throw new Error(`MyDHL Address Serviceability transient HTTP ${resp.status}.`);
        }
        if (!resp.ok) {
            return {
                Success: true,
                IsValid: false,
                Messages: [`DHL Express destination is not serviceable (HTTP ${resp.status}).`],
            };
        }
        const json = (await resp.json()) as {
            address?: Array<{ cityName?: string; postalCode?: string; countryCode?: string }>;
        };
        const hit = json.address?.[0];
        return {
            Success: true,
            IsValid: Boolean(hit),
            Suggested: hit
                ? {
                      AddressID: address.AddressID ?? '',
                      Line1: address.Line1 ?? null,
                      Line2: address.Line2 ?? null,
                      Line3: address.Line3 ?? null,
                      City: hit.cityName ?? address.City ?? null,
                      StateProvince: address.StateProvince ?? null,
                      PostalCode: hit.postalCode ?? address.PostalCode ?? null,
                      Country: hit.countryCode ?? address.Country ?? null,
                  }
                : undefined,
            Messages: hit
                ? ['MyDHL validated destination serviceability (street line not verified by DHL).']
                : ['No serviceable DHL Express destination matched.'],
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        const mapped = DHL_EVENT_MAP[(event.CarrierEventCode ?? '').toUpperCase()];
        if (mapped) return mapped;
        return event.IsCarrierException ? 'Exception' : null;
    }
}

export function LoadDHLExpressShippingProvider(): void {
    // tree-shaking anchor
}
