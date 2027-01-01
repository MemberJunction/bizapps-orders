import { Component } from '@angular/core';
import { mjBizAppsOrdersShippingProviderAccountEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Shipping Provider Accounts') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersshippingprovideraccount-form',
    templateUrl: './mjbizappsordersshippingprovideraccount.form.component.html'
})
export class mjBizAppsOrdersShippingProviderAccountFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersShippingProviderAccountEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'accountConfiguration', sectionName: 'Account Configuration', isExpanded: true },
            { sectionKey: 'securityAndCredentials', sectionName: 'Security and Credentials', isExpanded: true },
            { sectionKey: 'routingAndThrottling', sectionName: 'Routing and Throttling', isExpanded: true },
            { sectionKey: 'shippingPreferences', sectionName: 'Shipping Preferences', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersOrderShipments', sectionName: 'Order Shipments', isExpanded: false }
        ]);
    }
}

