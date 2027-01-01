/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Order Shipments`.
 *
 * Wraps `<orders-shipment-tracking-timeline>` inside `<mj-record-form-container>` so opening
 * any Order Shipment record in MJ Explorer shows the interactive carrier tracking milestone
 * stepper, Box Contents rollup, Zero Accounting Journal Entries (D15) badge, OutboundEvent
 * count, and chronological carrier event log.
 */
import { ChangeDetectionStrategy, Component } from '@angular/core';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import { RegisterClass } from '@memberjunction/global';
import type { mjBizAppsOrdersOrderShipmentEntity } from '@mj-biz-apps/orders-entities';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Shipments', 2)
@Component({
    standalone: false,
    selector: 'bizapps-order-shipment-form',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        @if (record) {
            <mj-record-form-container
                [Record]="record"
                [FormComponent]="this"
                (Navigate)="OnFormNavigate($event)"
                (DeleteRequested)="OnDeleteRequested()"
                (FavoriteToggled)="OnFavoriteToggled()"
                (HistoryRequested)="OnHistoryRequested()"
                (ListManagementRequested)="OnListManagementRequested()">
                <div class="mjo-os-form" data-testid="order-shipment-form">
                    @if (record.IsSaved) {
                        <orders-shipment-tracking-timeline
                            [ShipmentID]="record.ID">
                        </orders-shipment-tracking-timeline>
                    }
                    <div class="mjo-os-fields">
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="OrderHeaderID" Type="textbox" [EditMode]="EditMode" [FormContext]="formContext" LinkType="Record" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="ShippingProviderAccountID" Type="textbox" [EditMode]="EditMode" [FormContext]="formContext" LinkType="Record" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="Status" Type="select" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="CarrierCode" Type="textbox" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="ServiceLevel" Type="textbox" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="TrackingNumber" Type="textbox" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="PackageSequence" Type="number" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                        <mj-form-field [Record]="record" [ShowLabel]="true" FieldName="CarrierChargeAmount" Type="number" [EditMode]="EditMode" [FormContext]="formContext" (Navigate)="OnFormNavigate($event)"></mj-form-field>
                    </div>
                </div>
            </mj-record-form-container>
        }
    `,
    styles: [
        `
            .mjo-os-form {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                padding: var(--mj-space-4, 16px) var(--mj-space-5, 20px);
                color: var(--mj-text-primary);
            }
            .mjo-os-fields {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
                gap: var(--mj-space-3, 12px);
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md, 8px);
                padding: var(--mj-space-4, 16px);
            }
        `,
    ],
})
export class BizAppsOrderShipmentFormComponent extends BaseFormComponent {
    declare public record: mjBizAppsOrdersOrderShipmentEntity;
}

export function LoadOrderShipmentFormComponent(): void {
    void BizAppsOrderShipmentFormComponent;
}
