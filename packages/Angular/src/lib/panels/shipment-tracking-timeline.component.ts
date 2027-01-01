/**
 * @fileoverview `orders-shipment-tracking-timeline` — L2 standalone component showing:
 *   - Canonical 5-stage tracking timeline (`LabelCreated` -> `DroppedOff` -> `InTransit` -> `OutForDelivery` -> `Delivered`)
 *   - Explicit **Zero Accounting Journal Entries (D15)** operational badge
 *   - `OutboundEvent` (`ShipmentStatusChanged`) indicator & multi-box `OrderShipmentLine` fulfillment summary
 *   - Append-only `OrderShipmentEvent` log with `CarrierEventKey` deduplication keys
 *
 * Follows `docs/ui-architecture.md` & Rule 3: batched `RunView.FromMetadataProvider(provider).RunViews([...])`.
 */
import { ChangeDetectionStrategy, ChangeDetectorRef, Component, Input, OnChanges, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { Metadata, RunView, type IMetadataProvider } from '@memberjunction/core';
import {
    RequireUUID,
    type mjBizAppsOrdersOrderShipmentEntity,
    type mjBizAppsOrdersOrderShipmentEventEntity,
    type mjBizAppsOrdersOrderShipmentLineEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';

export const CANONICAL_TRACKING_STAGES = [
    { Code: 'LabelCreated', Label: 'Label Created', Icon: 'fa-solid fa-barcode' },
    { Code: 'DroppedOff', Label: 'Dropped Off', Icon: 'fa-solid fa-box-archive' },
    { Code: 'InTransit', Label: 'In Transit', Icon: 'fa-solid fa-truck-fast' },
    { Code: 'OutForDelivery', Label: 'Out for Delivery', Icon: 'fa-solid fa-route' },
    { Code: 'Delivered', Label: 'Delivered', Icon: 'fa-solid fa-circle-check' },
] as const;

export interface TrackingMilestoneVM {
    Code: string;
    Label: string;
    Icon: string;
    State: 'completed' | 'current' | 'upcoming';
    OccurredAt: Date | string | null;
    Location: string | null;
    Description: string | null;
}

export interface ShipmentTrackingEventVM {
    ID: string;
    EventCode: string;
    EventLabel: string;
    OccurredAt: Date | string | null;
    Location: string | null;
    Description: string | null;
    CarrierEventKey: string | null;
}

export interface ShipmentTrackingLineVM {
    ID: string;
    ProductName: string;
    Quantity: number;
    OrderLineQuantity: number;
    FulfillmentStatus: string;
}

export function BuildTrackingMilestones(
    currentStatus: string,
    events: readonly ShipmentTrackingEventVM[],
): TrackingMilestoneVM[] {
    const byCode = new Map<string, ShipmentTrackingEventVM>();
    for (const ev of events) {
        byCode.set(ev.EventCode, ev);
    }
    const order = CANONICAL_TRACKING_STAGES.map((s) => s.Code) as readonly string[];
    const currentIdx = order.indexOf(currentStatus);

    return CANONICAL_TRACKING_STAGES.map((stage, idx) => {
        const match = byCode.get(stage.Code);
        let state: TrackingMilestoneVM['State'] = 'upcoming';
        if (currentIdx >= 0) {
            if (idx < currentIdx || (stage.Code === 'Delivered' && currentStatus === 'Delivered')) {
                state = 'completed';
            } else if (idx === currentIdx) {
                state = 'current';
            }
        } else if (match) {
            state = 'completed';
        }
        return {
            Code: stage.Code,
            Label: stage.Label,
            Icon: stage.Icon,
            State: state,
            OccurredAt: match?.OccurredAt ?? null,
            Location: match?.Location ?? null,
            Description: match?.Description ?? null,
        };
    });
}

@Component({
    selector: 'orders-shipment-tracking-timeline',
    standalone: true,
    imports: [CommonModule],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <section class="mjo-tl-card" data-testid="shipment-tracking-timeline">
            <header class="mjo-tl-head">
                <div class="mjo-tl-ident">
                    <span class="mjo-tl-icon"><i class="fa-solid fa-truck-fast"></i></span>
                    <div>
                        <div class="mjo-tl-title-row">
                            <h2 class="mjo-tl-title">
                                {{ Shipment?.OrderHeader || Shipment?.OrderHeaderID || 'Shipment' }} · Box #{{ Shipment?.PackageSequence ?? 1 }}
                            </h2>
                            <span class="mjo-tl-pill mjo-tl-pill--ok" data-testid="tracking-status-badge">
                                {{ Shipment?.Status || 'Pending' }}
                            </span>
                            <span class="mjo-tl-pill mjo-tl-pill--d15" data-testid="tracking-zero-je-badge">
                                <i class="fa-solid fa-shield-halved"></i> Zero Accounting Journal Entries (D15)
                            </span>
                        </div>
                        <div class="mjo-tl-sub">
                            {{ Shipment?.CarrierCode || 'Carrier' }} · {{ Shipment?.ServiceLevel || 'Standard' }} ·
                            Tracking <code>{{ Shipment?.TrackingNumber || '—' }}</code>
                            @if (Shipment?.CarrierChargeAmount != null) {
                                · Est. Carrier Charge {{ FormatMoney(Shipment!.CarrierChargeAmount!) }} (informational only)
                            }
                        </div>
                    </div>
                </div>
                <div class="mjo-tl-meta">
                    <span class="mjo-tl-pill mjo-tl-pill--info" data-testid="tracking-outbound-badge">
                        <i class="fa-solid fa-tower-broadcast"></i>
                        {{ OutboundEventsCount }} OutboundEvent(s) · ShipmentStatusChanged
                    </span>
                </div>
            </header>

            <ol class="mjo-tl-stepper" data-testid="tracking-milestone-stepper">
                @for (m of Milestones; track m.Code) {
                    <li class="mjo-tl-step" [attr.data-state]="m.State" [attr.data-stage]="m.Code">
                        <div class="mjo-tl-node">
                            <i [class]="m.Icon"></i>
                        </div>
                        <div class="mjo-tl-step-label">{{ m.Label }}</div>
                        <div class="mjo-tl-step-time">{{ FormatDateTime(m.OccurredAt) }}</div>
                        @if (m.Location) {
                            <div class="mjo-tl-step-loc">{{ m.Location }}</div>
                        }
                    </li>
                }
            </ol>

            @if (Lines.length > 0) {
                <div class="mjo-tl-section" data-testid="tracking-shipment-lines">
                    <h3 class="mjo-tl-sec-title">Box Contents &amp; Carrier-Pickup Fulfillment Rollup</h3>
                    <div class="mjo-tl-lines">
                        @for (line of Lines; track line.ID) {
                            <div class="mjo-tl-line-row">
                                <div>
                                    <strong>{{ line.ProductName }}</strong>
                                    <span class="mjo-tl-muted"> · Box qty {{ line.Quantity }} of {{ line.OrderLineQuantity }}</span>
                                </div>
                                <span class="mjo-tl-pill mjo-tl-pill--ok">{{ line.FulfillmentStatus }}</span>
                            </div>
                        }
                    </div>
                </div>
            }

            <div class="mjo-tl-section" data-testid="tracking-events-log">
                <h3 class="mjo-tl-sec-title">
                    Append-Only Tracking Events ({{ Events.length }}) · Deduplicated by <code>(OrderShipmentID, CarrierEventKey)</code>
                </h3>
                <table class="mjo-tl-table">
                    <thead>
                        <tr>
                            <th>Timestamp (UTC)</th>
                            <th>Event</th>
                            <th>Location</th>
                            <th>Description</th>
                            <th>CarrierEventKey</th>
                        </tr>
                    </thead>
                    <tbody>
                        @for (ev of Events; track ev.ID) {
                            <tr data-testid="tracking-event-row">
                                <td class="mjo-tl-mono">{{ FormatDateTime(ev.OccurredAt) }}</td>
                                <td><span class="mjo-tl-pill mjo-tl-pill--info">{{ ev.EventLabel }}</span></td>
                                <td>{{ ev.Location || '—' }}</td>
                                <td>{{ ev.Description || '—' }}</td>
                                <td class="mjo-tl-mono">{{ ev.CarrierEventKey || '—' }}</td>
                            </tr>
                        }
                    </tbody>
                </table>
            </div>
        </section>
    `,
    styles: [
        `
            .mjo-tl-card {
                background: var(--mj-bg-surface-card, var(--mj-bg-surface));
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-lg, 12px);
                padding: var(--mj-space-4, 16px) var(--mj-space-5, 20px);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                color: var(--mj-text-primary);
            }
            .mjo-tl-head {
                display: flex;
                justify-content: space-between;
                align-items: flex-start;
                gap: 12px;
                flex-wrap: wrap;
                border-bottom: 1px solid var(--mj-border-subtle);
                padding-bottom: 12px;
            }
            .mjo-tl-ident {
                display: flex;
                gap: 12px;
                align-items: flex-start;
            }
            .mjo-tl-icon {
                width: 40px;
                height: 40px;
                border-radius: var(--mj-radius-md, 8px);
                background: var(--mj-status-info-bg, #eff6ff);
                color: var(--mj-brand-primary, #1d4ed8);
                display: grid;
                place-items: center;
                font-size: 16px;
                flex: 0 0 auto;
            }
            .mjo-tl-title-row {
                display: flex;
                align-items: center;
                gap: 8px;
                flex-wrap: wrap;
            }
            .mjo-tl-title {
                margin: 0;
                font-size: var(--mj-text-lg, 18px);
                font-weight: 700;
            }
            .mjo-tl-sub {
                margin-top: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
            }
            .mjo-tl-pill {
                display: inline-flex;
                align-items: center;
                gap: 5px;
                padding: 3px 10px;
                border-radius: 999px;
                font-size: 11px;
                font-weight: 600;
                white-space: nowrap;
            }
            .mjo-tl-pill--ok {
                background: var(--mj-status-success-bg, #ecfdf5);
                color: var(--mj-status-success-text, #047857);
                border: 1px solid var(--mj-status-success-border, #a7f3d0);
            }
            .mjo-tl-pill--info {
                background: var(--mj-status-info-bg, #eff6ff);
                color: var(--mj-status-info-text, #1d4ed8);
                border: 1px solid var(--mj-status-info-border, #bfdbfe);
            }
            .mjo-tl-pill--d15 {
                background: #f5f3ff;
                color: #5b21b6;
                border: 1px solid #ddd6fe;
            }
            .mjo-tl-stepper {
                list-style: none;
                margin: 0;
                padding: 12px 0;
                display: grid;
                grid-template-columns: repeat(5, minmax(0, 1fr));
                gap: 8px;
                position: relative;
            }
            .mjo-tl-step {
                display: flex;
                flex-direction: column;
                align-items: center;
                text-align: center;
                position: relative;
                gap: 4px;
            }
            .mjo-tl-step:not(:last-child)::after {
                content: '';
                position: absolute;
                top: 18px;
                left: calc(50% + 22px);
                right: calc(-50% + 22px);
                height: 2px;
                background: var(--mj-border-default);
            }
            .mjo-tl-step[data-state='completed']:not(:last-child)::after {
                background: var(--mj-status-success, #059669);
            }
            .mjo-tl-node {
                width: 36px;
                height: 36px;
                border-radius: 999px;
                display: grid;
                place-items: center;
                font-size: 14px;
                border: 2px solid var(--mj-border-default);
                background: var(--mj-bg-surface);
                color: var(--mj-text-muted);
                z-index: 1;
            }
            .mjo-tl-step[data-state='completed'] .mjo-tl-node {
                background: var(--mj-status-success-bg, #ecfdf5);
                border-color: var(--mj-status-success, #059669);
                color: var(--mj-status-success, #059669);
            }
            .mjo-tl-step[data-state='current'] .mjo-tl-node {
                background: var(--mj-brand-primary, #2563eb);
                border-color: var(--mj-brand-primary, #2563eb);
                color: #ffffff;
            }
            .mjo-tl-step-label {
                font-size: 12px;
                font-weight: 600;
            }
            .mjo-tl-step-time {
                font-size: 11px;
                color: var(--mj-text-muted);
                font-family: var(--mj-font-family-mono, monospace);
            }
            .mjo-tl-step-loc {
                font-size: 11px;
                color: var(--mj-text-secondary);
            }
            .mjo-tl-section {
                display: flex;
                flex-direction: column;
                gap: 8px;
            }
            .mjo-tl-sec-title {
                margin: 0;
                font-size: 12px;
                font-weight: 700;
                text-transform: uppercase;
                letter-spacing: 0.04em;
                color: var(--mj-text-secondary);
            }
            .mjo-tl-lines {
                display: flex;
                flex-direction: column;
                gap: 6px;
            }
            .mjo-tl-line-row {
                display: flex;
                justify-content: space-between;
                align-items: center;
                padding: 8px 12px;
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface-sunken);
                border: 1px solid var(--mj-border-subtle);
                font-size: 12px;
            }
            .mjo-tl-muted {
                color: var(--mj-text-muted);
            }
            .mjo-tl-table {
                width: 100%;
                border-collapse: collapse;
                font-size: 12px;
            }
            .mjo-tl-table th,
            .mjo-tl-table td {
                text-align: left;
                padding: 8px 10px;
                border-bottom: 1px solid var(--mj-border-subtle);
            }
            .mjo-tl-table thead th {
                font-size: 11px;
                text-transform: uppercase;
                letter-spacing: 0.05em;
                color: var(--mj-text-muted);
                background: var(--mj-bg-surface-sunken);
            }
            .mjo-tl-mono {
                font-family: var(--mj-font-family-mono, monospace);
                font-size: 11px;
            }
        `,
    ],
})
export class BizAppsShipmentTrackingTimelineComponent implements OnInit, OnChanges {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input() ShipmentID: string | null = null;
    @Input() Shipment: Partial<mjBizAppsOrdersOrderShipmentEntity> | null = null;
    @Input() Events: ShipmentTrackingEventVM[] = [];
    @Input() Lines: ShipmentTrackingLineVM[] = [];
    @Input() OutboundEventsCount = 0;
    @Input() Provider: IMetadataProvider | null = null;

    public Milestones: TrackingMilestoneVM[] = [];

    public async ngOnInit(): Promise<void> {
        if (this.ShipmentID && !this.Shipment) {
            await this.loadById(this.ShipmentID);
        }
        this.rebuild();
    }

    public ngOnChanges(): void {
        this.rebuild();
    }

    private async loadById(shipmentId: string): Promise<void> {
        const provider = this.Provider ?? Metadata.Provider;
        if (!provider) return;
        const cleanId = RequireUUID(shipmentId, 'ShipmentID');
        const rv = RunView.FromMetadataProvider(provider);
        const [shipRes, evtRes, lineRes, outRes] = await rv.RunViews(
            [
                {
                    EntityName: MJO_ENTITIES.OrderShipment,
                    ExtraFilter: `ID = '${cleanId}'`,
                    ResultType: 'simple',
                },
                {
                    EntityName: MJO_ENTITIES.OrderShipmentEvent,
                    ExtraFilter: `OrderShipmentID = '${cleanId}'`,
                    OrderBy: 'EventAt ASC',
                    ResultType: 'simple',
                },
                {
                    EntityName: MJO_ENTITIES.OrderShipmentLine,
                    ExtraFilter: `OrderShipmentID = '${cleanId}'`,
                    ResultType: 'simple',
                },
                {
                    EntityName: MJO_ENTITIES.OutboundEvent,
                    ExtraFilter: `OrderShipmentID = '${cleanId}' AND EventType = 'ShipmentStatusChanged'`,
                    ResultType: 'count_only',
                },
            ],
            provider.CurrentUser,
        );
        const shipRow = (shipRes?.Results?.[0] as Partial<mjBizAppsOrdersOrderShipmentEntity> | undefined) ?? null;
        if (shipRow) this.Shipment = shipRow;
        const evtRows = (evtRes?.Results as Array<Partial<mjBizAppsOrdersOrderShipmentEventEntity>> | undefined) ?? [];
        this.Events = evtRows.map((e) => {
            const locParts = [e.LocationCity, e.LocationStateProvince, e.LocationCountry].filter(Boolean);
            return {
                ID: String(e.ID ?? ''),
                EventCode: String(e.ShipmentEventType ?? 'InTransit'),
                EventLabel: String(e.ShipmentEventType ?? 'InTransit'),
                OccurredAt: e.EventAt ?? null,
                Location: locParts.length > 0 ? locParts.join(', ') : null,
                Description: e.CarrierDescription ?? null,
                CarrierEventKey: e.CarrierEventKey ?? null,
            };
        });
        const lineRows = (lineRes?.Results as Array<Partial<mjBizAppsOrdersOrderShipmentLineEntity>> | undefined) ?? [];
        const orderLineInfoById = new Map<string, { Product: string; Quantity: number; FulfillmentStatus: string }>();
        const orderLineIds = [...new Set(lineRows.map((l) => l.OrderLineID).filter((id): id is string => Boolean(id)))];
        if (orderLineIds.length > 0) {
            const safeIds = orderLineIds.map((id) => `'${RequireUUID(id, 'OrderLineID')}'`).join(',');
            const olRes = await rv.RunView<{ ID: string; Product?: string | null; Description?: string | null; Quantity?: number | null; FulfillmentStatus?: string | null }>(
                {
                    EntityName: MJO_ENTITIES.OrderLine,
                    ExtraFilter: `ID IN (${safeIds})`,
                    Fields: ['ID', 'Product', 'Description', 'Quantity', 'FulfillmentStatus'],
                    ResultType: 'simple',
                },
                provider.CurrentUser,
            );
            if (olRes.Success) {
                for (const ol of olRes.Results ?? []) {
                    orderLineInfoById.set(ol.ID.toLowerCase(), {
                        Product: ol.Product || ol.Description || ol.ID,
                        Quantity: Number(ol.Quantity ?? 0),
                        FulfillmentStatus: ol.FulfillmentStatus || (this.Shipment?.CarrierAcceptedAt ? 'Fulfilled' : 'Pending'),
                    });
                }
            }
        }
        this.Lines = lineRows.map((l) => {
            const meta = l.OrderLineID ? orderLineInfoById.get(l.OrderLineID.toLowerCase()) : undefined;
            return {
                ID: String(l.ID ?? ''),
                ProductName: meta?.Product ?? String(l.OrderLine ?? l.OrderLineID ?? ''),
                Quantity: Number(l.Quantity ?? 0),
                OrderLineQuantity: meta?.Quantity || Number(l.Quantity ?? 0),
                FulfillmentStatus: meta?.FulfillmentStatus ?? (this.Shipment?.CarrierAcceptedAt ? 'Fulfilled' : 'Pending'),
            };
        });
        this.OutboundEventsCount = outRes?.TotalRowCount ?? 0;
        this.cdr.detectChanges();
    }

    private rebuild(): void {
        this.Milestones = BuildTrackingMilestones(this.Shipment?.Status ?? 'Pending', this.Events);
        this.cdr.markForCheck();
    }

    public FormatMoney(amount: number): string {
        return `$${Number(amount).toFixed(2)}`;
    }

    public FormatDateTime(val: Date | string | null | undefined): string {
        if (!val) return '—';
        const d = val instanceof Date ? val : new Date(val);
        if (Number.isNaN(d.getTime())) return '—';
        return d.toISOString().replace('T', ' ').slice(0, 16) + ' UTC';
    }
}
