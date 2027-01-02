import { Component } from '@angular/core';
import { mjBizAppsOrdersShipmentEventTypeEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Shipment Event Types') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersshipmenteventtype-form',
    templateUrl: './mjbizappsordersshipmenteventtype.form.component.html'
})
export class mjBizAppsOrdersShipmentEventTypeFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersShipmentEventTypeEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'eventTypeDefinition', sectionName: 'Event Type Definition', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOrderShipmentEvents', sectionName: 'Order Shipment Events', isExpanded: false }
        ]);
    }
}

