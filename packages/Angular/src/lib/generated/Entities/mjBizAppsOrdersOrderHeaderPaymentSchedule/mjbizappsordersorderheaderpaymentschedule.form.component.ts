import { Component } from '@angular/core';
import { mjBizAppsOrdersOrderHeaderPaymentScheduleEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Header Payment Schedules') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersorderheaderpaymentschedule-form',
    templateUrl: './mjbizappsordersorderheaderpaymentschedule.form.component.html'
})
export class mjBizAppsOrdersOrderHeaderPaymentScheduleFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'details', sectionName: 'Details', isExpanded: true },
            { sectionKey: 'instalment', sectionName: 'Instalment', isExpanded: true },
            { sectionKey: 'invoicing', sectionName: 'Invoicing', isExpanded: true },
            { sectionKey: 'paymentStatus', sectionName: 'Payment Status', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersPaymentLines', sectionName: 'Payment Lines', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersExternalInvoices', sectionName: 'External Invoices', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOrderConcessions', sectionName: 'Order Concessions', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersInstalmentLineBillings', sectionName: 'Instalment Line Billings', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersInstalmentLineAllocations', sectionName: 'Instalment Line Allocations', isExpanded: false }
        ]);
    }
}

