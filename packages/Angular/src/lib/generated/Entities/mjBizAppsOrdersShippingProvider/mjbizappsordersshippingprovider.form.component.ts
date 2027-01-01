import { Component } from '@angular/core';
import { mjBizAppsOrdersShippingProviderEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Shipping Providers') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersshippingprovider-form',
    templateUrl: './mjbizappsordersshippingprovider.form.component.html'
})
export class mjBizAppsOrdersShippingProviderFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersShippingProviderEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'providerConfiguration', sectionName: 'Provider Configuration', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsOrdersShippingProviderAccounts', sectionName: 'Shipping Provider Accounts', isExpanded: false }
        ]);
    }
}

