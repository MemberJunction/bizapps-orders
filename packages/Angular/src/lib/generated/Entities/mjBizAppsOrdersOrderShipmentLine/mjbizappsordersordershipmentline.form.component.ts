import { Component } from '@angular/core';
import { mjBizAppsOrdersOrderShipmentLineEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Shipment Lines') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersordershipmentline-form',
    templateUrl: './mjbizappsordersordershipmentline.form.component.html'
})
export class mjBizAppsOrdersOrderShipmentLineFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersOrderShipmentLineEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'shipmentLineDetails', sectionName: 'Shipment Line Details', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

