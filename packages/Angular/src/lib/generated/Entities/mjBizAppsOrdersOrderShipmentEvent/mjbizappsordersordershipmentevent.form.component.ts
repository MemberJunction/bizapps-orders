import { Component } from '@angular/core';
import { mjBizAppsOrdersOrderShipmentEventEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Shipment Events') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersordershipmentevent-form',
    templateUrl: './mjbizappsordersordershipmentevent.form.component.html'
})
export class mjBizAppsOrdersOrderShipmentEventFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersOrderShipmentEventEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'eventShipmentDetails', sectionName: 'Event & Shipment Details', isExpanded: true },
            { sectionKey: 'carrierTrackingInformation', sectionName: 'Carrier Tracking Information', isExpanded: true },
            { sectionKey: 'scanLocation', sectionName: 'Scan Location', isExpanded: true },
            { sectionKey: 'deliveryDetails', sectionName: 'Delivery Details', isExpanded: true },
            { sectionKey: 'technicalData', sectionName: 'Technical Data', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

