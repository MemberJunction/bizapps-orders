import { Component } from '@angular/core';
import { mjBizAppsOrdersStandingOrderLineEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Standing Order Lines') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersstandingorderline-form',
    templateUrl: './mjbizappsordersstandingorderline.form.component.html'
})
export class mjBizAppsOrdersStandingOrderLineFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersStandingOrderLineEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'standingOrderDetails', sectionName: 'Standing Order Details', isExpanded: true },
            { sectionKey: 'productEditionSettings', sectionName: 'Product & Edition Settings', isExpanded: true },
            { sectionKey: 'quantityPricingLimits', sectionName: 'Quantity & Pricing Limits', isExpanded: true },
            { sectionKey: 'statusLifecycle', sectionName: 'Status & Lifecycle', isExpanded: true },
            { sectionKey: 'scheduleTimeline', sectionName: 'Schedule & Timeline', isExpanded: true },
            { sectionKey: 'notesMessaging', sectionName: 'Notes & Messaging', isExpanded: true },
            { sectionKey: 'giftNote', sectionName: 'Gift Note', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersStandingOrderFulfillments', sectionName: 'Standing Order Fulfillments', isExpanded: false }
        ]);
    }
}

