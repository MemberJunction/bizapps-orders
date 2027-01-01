/**
 * @fileoverview ManualShippingProvider — no-carrier manual tracking driver (`Code = 'Manual'`).
 *
 * - Requires no MJ Credential.
 * - `CreateLabel` refuses unless `ManualTrackingNumber` is provided; returns it with no label file.
 * - `CancelLabel` always returns `Outcome: 'Voided'`.
 * - `GetTracking` returns an empty event list (tracking milestones are entered via `Orders.RecordShipmentEvent`,
 *   or tracked optionally via an EasyPost Tracker).
 * - `VerifyAndParseWebhook` throws (Manual accounts have no inbound carrier webhook).
 * - `ValidateAddress` returns `IsValid: true` with message `"Manual shipment — not validated by carrier."`.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { RegisterClass } from '@memberjunction/global';
import type { OrderAddressSnapshot } from '@mj-biz-apps/orders-entities';
import {
    BaseShippingProvider,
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
} from './BaseShippingProvider.js';

const CANONICAL_CODES: ReadonlySet<string> = new Set([
    'LabelCreated',
    'DroppedOff',
    'InTransit',
    'OutForDelivery',
    'Delivered',
    'Exception',
    'Cancelled',
    'Returned',
]);

@RegisterClass(BaseShippingProvider, 'Manual')
export class ManualShippingProvider extends BaseShippingProvider {
    public get Capabilities(): ShippingDriverCapabilities {
        return {
            CreatesLabels: true,
            CancelsLabels: true,
            Tracks: false,
            ReceivesWebhooks: false,
            ValidatesAddresses: false,
        };
    }

    public async CreateLabel(req: CreateLabelRequest): Promise<CreateLabelResult> {
        const tracking = (req.ManualTrackingNumber ?? '').trim();
        if (!tracking) {
            return {
                Success: false,
                ErrorCode: 'MissingTrackingNumber',
                Reason: 'Manual shipping requires ManualTrackingNumber to be entered.',
            };
        }
        return {
            Success: true,
            TrackingNumber: tracking,
            CarrierShipmentRef: tracking,
            CarrierCode: req.CarrierCode ?? 'Manual',
        };
    }

    public async CancelLabel(_req: CancelLabelRequest): Promise<CancelLabelResult> {
        return { Success: true, Outcome: 'Voided' };
    }

    public async GetTracking(_trackingNumber: string): Promise<TrackingResult> {
        return { Success: true, CarrierCode: 'Manual', Events: [] };
    }

    public async VerifyAndParseWebhook(): Promise<ParsedShippingWebhook | null> {
        throw new Error('Manual shipping provider does not accept carrier webhooks.');
    }

    public async ValidateAddress(_address: OrderAddressSnapshot): Promise<AddressValidationResult> {
        return {
            Success: true,
            IsValid: true,
            Messages: ['Manual shipment — address not validated by carrier.'],
        };
    }

    public MapCarrierEventToStandardType(event: CarrierTrackingEvent): CanonicalShipmentEventCode | null {
        if (CANONICAL_CODES.has(event.CarrierEventCode)) {
            return event.CarrierEventCode as CanonicalShipmentEventCode;
        }
        return null;
    }
}

export function LoadManualShippingProvider(): void {
    // tree-shaking anchor
}
