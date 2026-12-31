/**
 * Custom form components and overrides for BizApps Orders.
 * Components declared here are loaded AFTER the generated forms module so their
 * @RegisterClass decorators win priority over the generated forms in ClassFactory.
 */
import { NgModule } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { DragDropModule } from '@angular/cdk/drag-drop';

// MemberJunction Form Primitives
import { BaseFormsModule } from '@memberjunction/ng-base-forms';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { ExportServiceModule } from '@memberjunction/ng-export-service';
import { LinkDirectivesModule } from '@memberjunction/ng-link-directives';


import { MJButtonDirective, MJDatepickerComponent, MJEmptyStateComponent, MJTabNavComponent } from '@memberjunction/ng-ui-components';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { FilterBuilderModule } from '@memberjunction/ng-filter-builder';
import { DeferredRevenueWaterfallModule, GlResolutionPreviewComponent } from '@mj-biz-apps/accounting-ng';
import { PartyFieldComponent, SellingCompanyFieldComponent } from '@mj-biz-apps/common-ng';

// Custom Form Components
import { BizAppsProductSaveGuardFormComponent, LoadProductSaveGuardFormComponent } from './Product/product-save-guard-form.component';
import { BizAppsProductPricingWidgetComponent } from './Product/widgets/product-pricing-widget.component';
import { MJOCurrencyInputDirective } from './currency-input.directive';
import { BizAppsProductPromotionsWidgetComponent } from './Product/widgets/product-promotions-widget.component';
import { BizAppsProductAccountingWidgetComponent } from './Product/widgets/product-accounting-widget.component';
import { BizAppsProductGLLinksComponent } from './Product/widgets/product-gl-links.component';
import { BizAppsProductEffectiveGLAccountsComponent } from './Product/widgets/product-effective-gl-accounts.component';
import { BizAppsProductFulfillmentWidgetComponent } from './Product/widgets/product-fulfillment-widget.component';
import { BizAppsProductSubscriptionWidgetComponent } from './Product/widgets/product-subscription-widget.component';
import { BizAppsOrderHeaderFormComponent, LoadOrderHeaderFormComponent } from './OrderHeader/order-header-form.component';
import { MJOConcessionRequestDialogComponent } from './OrderHeader/concession-request-dialog.component';
import { MJOOrderConcessionsPanelComponent } from './OrderHeader/order-concessions-panel.component';
import { MJOOrderLinesEditorComponent } from './OrderHeader/order-lines-editor.component';
import { MJOPartyAddressPickerComponent } from './OrderHeader/party-address-picker.component';
import { MJOPaymentScheduleEditorComponent } from './OrderHeader/payment-schedule-editor.component';
import { BizAppsOrderConcessionFormComponent, LoadOrderConcessionFormComponent } from './OrderConcession/order-concession-form.component';
import { BizAppsPaymentHeaderFormComponent, LoadPaymentHeaderFormComponent } from './PaymentHeader/payment-header-form.component';
import { MJOChangePaymentDateComponent } from './PaymentHeader/change-payment-date.component';
import { MJOOrderPaymentDatesComponent } from './PaymentHeader/order-payment-dates.component';
import { BizAppsEventOrderLineFormComponent, LoadEventOrderLineFormComponent } from './EventOrderLine/event-order-line-form.component';
import { BizAppsCheckoutSessionStepFormComponent, LoadCheckoutSessionStepFormComponent } from './CheckoutSessionStep/checkout-session-step-form.component';
import { BizAppsDimensionDefaultsComponent, LoadDimensionDefaultsComponent } from './DimensionDefaults/dimension-defaults.component';
import { ProductCategoryDimensionDefaultsPanel } from './ProductCategory/product-category-dimension-defaults.panel';
import { ProductTypeDimensionDefaultsPanel } from './ProductType/product-type-dimension-defaults.panel';

@NgModule({
    declarations: [
        MJOCurrencyInputDirective,
        BizAppsProductSaveGuardFormComponent,
        BizAppsProductPricingWidgetComponent,
        BizAppsProductPromotionsWidgetComponent,
        BizAppsProductAccountingWidgetComponent,
        BizAppsProductGLLinksComponent,
        BizAppsProductEffectiveGLAccountsComponent,
        BizAppsProductFulfillmentWidgetComponent,
        BizAppsProductSubscriptionWidgetComponent,
        BizAppsOrderHeaderFormComponent,
        BizAppsOrderConcessionFormComponent,
        BizAppsPaymentHeaderFormComponent,
        BizAppsEventOrderLineFormComponent,
        BizAppsCheckoutSessionStepFormComponent,
        BizAppsDimensionDefaultsComponent,
        ProductCategoryDimensionDefaultsPanel,
        ProductTypeDimensionDefaultsPanel,
    ],
    imports: [
        CommonModule,
        FormsModule,
        DragDropModule,
        BaseFormsModule,
        EntityViewerModule,
        ExportServiceModule,
        LinkDirectivesModule,
        MJButtonDirective,
        MJDatepickerComponent,
        MJTabNavComponent,
        MJEmptyStateComponent,
        SharedGenericModule,
        FilterBuilderModule,
        MJOOrderLinesEditorComponent,
        MJOConcessionRequestDialogComponent,
        MJOOrderConcessionsPanelComponent,
        MJOPartyAddressPickerComponent,
        MJOPaymentScheduleEditorComponent,
        MJOChangePaymentDateComponent,
        MJOOrderPaymentDatesComponent,
        DeferredRevenueWaterfallModule,
        GlResolutionPreviewComponent,
        SellingCompanyFieldComponent,
        PartyFieldComponent,
    ],
    exports: [
        MJOCurrencyInputDirective,
        BizAppsProductSaveGuardFormComponent,
        BizAppsProductPricingWidgetComponent,
        BizAppsProductPromotionsWidgetComponent,
        BizAppsProductAccountingWidgetComponent,
        BizAppsProductGLLinksComponent,
        BizAppsProductEffectiveGLAccountsComponent,
        BizAppsProductFulfillmentWidgetComponent,
        BizAppsProductSubscriptionWidgetComponent,
        BizAppsOrderHeaderFormComponent,
        BizAppsOrderConcessionFormComponent,
        BizAppsPaymentHeaderFormComponent,
        BizAppsEventOrderLineFormComponent,
        BizAppsCheckoutSessionStepFormComponent,
        BizAppsDimensionDefaultsComponent,
        ProductCategoryDimensionDefaultsPanel,
        ProductTypeDimensionDefaultsPanel,
    ],
})
export class CustomFormsModule {}

/** Tree-shaking prevention anchor function */
export function LoadCustomForms(): void {
    LoadProductSaveGuardFormComponent();
    LoadOrderHeaderFormComponent();
    LoadOrderConcessionFormComponent();
    LoadPaymentHeaderFormComponent();
    LoadEventOrderLineFormComponent();
    LoadCheckoutSessionStepFormComponent();
    LoadDimensionDefaultsComponent();
    void ProductCategoryDimensionDefaultsPanel;
    void ProductTypeDimensionDefaultsPanel;
}
