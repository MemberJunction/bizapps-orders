import { Component } from '@angular/core';
import { mjBizAppsOrdersStandingOrderFulfillmentEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Standing Order Fulfillments') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersstandingorderfulfillment-form',
    templateUrl: './mjbizappsordersstandingorderfulfillment.form.component.html'
})
export class mjBizAppsOrdersStandingOrderFulfillmentFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersStandingOrderFulfillmentEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'fulfillmentDecisions', sectionName: 'Fulfillment Decisions', isExpanded: true },
            { sectionKey: 'orderReferences', sectionName: 'Order References', isExpanded: true },
            { sectionKey: 'timelineAndResolution', sectionName: 'Timeline and Resolution', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

