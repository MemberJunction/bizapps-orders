import { Component } from '@angular/core';
import { mjBizAppsOrdersInstalmentLineAllocationEntity } from '@mj-biz-apps/orders-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Instalment Line Allocations') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappsordersinstalmentlineallocation-form',
    templateUrl: './mjbizappsordersinstalmentlineallocation.form.component.html'
})
export class mjBizAppsOrdersInstalmentLineAllocationFormComponent extends BaseFormComponent {
    public record!: mjBizAppsOrdersInstalmentLineAllocationEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'instalment', sectionName: 'Instalment', isExpanded: true },
            { sectionKey: 'allocatedAmount', sectionName: 'Allocated Amount', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

