import { Component } from '@angular/core';
import { mjBizAppsOrdersOrderShipmentEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Shipments') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersordershipment-form',
    templateUrl: './mjbizappsordersordershipment.form.component.html'
})
export class mjBizAppsOrdersOrderShipmentFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersOrderShipmentEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'orderAndProviderDetails', sectionName: 'Order and Provider Details', isExpanded: true },
            { sectionKey: 'trackingAndLifecycle', sectionName: 'Tracking and Lifecycle', isExpanded: true },
            { sectionKey: 'documentsAndLabels', sectionName: 'Documents and Labels', isExpanded: true },
            { sectionKey: 'packageAndPricing', sectionName: 'Package and Pricing', isExpanded: true },
            { sectionKey: 'destinationInformation', sectionName: 'Destination Information', isExpanded: true },
            { sectionKey: 'datesAndTimeline', sectionName: 'Dates and Timeline', isExpanded: true },
            { sectionKey: 'trackingAndDiagnostics', sectionName: 'Tracking and Diagnostics', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOutboundEvents', sectionName: 'Outbound Events', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOrderShipmentLines', sectionName: 'Order Shipment Lines', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOrderShipmentEvents', sectionName: 'Order Shipment Events', isExpanded: false }
        ]);
    }
}

