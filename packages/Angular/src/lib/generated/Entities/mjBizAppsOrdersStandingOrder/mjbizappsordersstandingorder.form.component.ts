import { Component } from '@angular/core';
import { mjBizAppsOrdersStandingOrderEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Standing Orders') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersstandingorder-form',
    templateUrl: './mjbizappsordersstandingorder.form.component.html'
})
export class mjBizAppsOrdersStandingOrderFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersStandingOrderEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'standingOrderDetails', sectionName: 'Standing Order Details', isExpanded: true },
            { sectionKey: 'relationships', sectionName: 'Relationships', isExpanded: true },
            { sectionKey: 'billingInformation', sectionName: 'Billing Information', isExpanded: true },
            { sectionKey: 'shippingInformation', sectionName: 'Shipping Information', isExpanded: true },
            { sectionKey: 'paymentAndTerms', sectionName: 'Payment and Terms', isExpanded: true },
            { sectionKey: 'scheduleAndLifecycle', sectionName: 'Schedule and Lifecycle', isExpanded: true },
            { sectionKey: 'ownershipAndNotes', sectionName: 'Ownership and Notes', isExpanded: true },
            { sectionKey: 'giftNote', sectionName: 'Gift Note', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersStandingOrderLines', sectionName: 'Standing Order Lines', isExpanded: false }
        ]);
    }
}

