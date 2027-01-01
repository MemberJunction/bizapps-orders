import { NgModule } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { BaseFormsModule } from '@memberjunction/ng-base-forms';
import { MJAlertComponent, MJButtonDirective, MJComboboxComponent, MJEmptyStateComponent } from '@memberjunction/ng-ui-components';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJMetricComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowTrailingDirective,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import { DeferredRevenueWaterfallModule } from '@mj-biz-apps/accounting-ng';
import { RelatedChipsComponent } from '@mj-biz-apps/common-ng';
import { CustomFormsModule } from '../custom/custom-forms.module';
import { BizAppsProductEditionChainComponent } from '../panels/product-edition-chain.component';
import { ExternalInvoicesPanel } from './external-invoices.panel';
import { ChargeExceptionOrderPanel } from './charge-exception-order.panel';
import { PaymentHeaderPanel } from './payment-header.panel';
import { PaymentJournalsPanel } from './payment-journals.panel';
import { SubscriptionHeaderPanel } from './subscription-header.panel';
import { MJOSubscriptionCancelComponent } from './subscription-cancel.component';
import { MJOMoneyPipe } from '../panels/money-format';
import { SubscriptionTermsPanel } from './subscription-terms.panel';
import { SubscriptionRevRecPanel } from './subscription-revrec.panel';
import { SubscriptionTermHeaderPanel } from './subscription-term-header.panel';
import { SubscriptionTermRevRecPanel } from './subscription-term-revrec.panel';
import { OrderAccessOverridesPanel } from './order-access-overrides.panel';
import { PaymentRefundRequestsPanel } from './payment-refund-requests.panel';
import { ProductHeaderPanel } from './product-header.panel';
import { ProductCategoryDimensionsPanel, ProductDimensionsPanel } from './product-dimensions.panel';
import { MJOProductRevRecFieldComponent } from './product-rev-rec-field.component';
import {
    ProductAccountingPanel,
    ProductFulfillmentPanel,
    ProductDetailsPanel,
    ProductPricingPanel,
    ProductPromosPanel,
    ProductSubscriptionsPanel,
} from './product-widget.panels';
import { PriceListHeaderPanel } from './price-list-header.panel';
import { PriceListSimulatorPanel } from './price-list-simulator.panel';
import { PromotionHeaderPanel } from './promotion-header.panel';
import { MJODocHeroComponent } from './document-hero.component';
import { MJOOverviewCardsComponent } from './overview-cards.component';
import {
    ChargeTypeHeaderPanel,
    PaymentProviderHeaderPanel,
    PaymentTypeHeaderPanel,
    ProductCategoryHeaderPanel,
    ProductTypeHeaderPanel,
    RevRecTypeHeaderPanel,
    SalesAuthorityHeaderPanel,
    StoredValueHeaderPanel,
    SubscriptionTypeHeaderPanel,
} from './lookup-headers.panels';
import {
    ProductCategoryOverviewPanel,
    ProductOverviewPanel,
    ProductTypeOverviewPanel,
    RevRecTypeOverviewPanel,
    SubscriptionTypeOverviewPanel,
} from './catalog-overviews.panels';
import {
    ChargeTypeOverviewPanel,
    PriceListOverviewPanel,
    PromotionOverviewPanel,
    SalesAuthorityOverviewPanel,
} from './commercial-overviews.panels';
import {
    PaymentOverviewPanel,
    PaymentProviderOverviewPanel,
    PaymentTypeOverviewPanel,
    StoredValueOverviewPanel,
    SubscriptionOverviewPanel,
    SubscriptionTermOverviewPanel,
} from './document-overviews.panels';

const PANELS = [
    MJODocHeroComponent,
    MJOOverviewCardsComponent,
    PaymentHeaderPanel,
    PaymentJournalsPanel,
    SubscriptionHeaderPanel,
    MJOSubscriptionCancelComponent,
    SubscriptionTermsPanel,
    SubscriptionRevRecPanel,
    SubscriptionTermHeaderPanel,
    SubscriptionTermRevRecPanel,
    OrderAccessOverridesPanel,
    PaymentRefundRequestsPanel,
    ProductHeaderPanel,
    ProductDimensionsPanel,
    ProductCategoryDimensionsPanel,
    MJOProductRevRecFieldComponent,
    ProductPricingPanel,
    ProductPromosPanel,
    ProductAccountingPanel,
    ProductFulfillmentPanel,
    ProductDetailsPanel,
    ProductSubscriptionsPanel,
    PriceListHeaderPanel,
    PriceListSimulatorPanel,
    PromotionHeaderPanel,
    ProductTypeHeaderPanel,
    ProductCategoryHeaderPanel,
    SubscriptionTypeHeaderPanel,
    RevRecTypeHeaderPanel,
    ChargeTypeHeaderPanel,
    SalesAuthorityHeaderPanel,
    StoredValueHeaderPanel,
    PaymentProviderHeaderPanel,
    PaymentTypeHeaderPanel,
    ProductTypeOverviewPanel,
    ProductCategoryOverviewPanel,
    ProductOverviewPanel,
    SubscriptionTypeOverviewPanel,
    RevRecTypeOverviewPanel,
    PriceListOverviewPanel,
    PromotionOverviewPanel,
    ChargeTypeOverviewPanel,
    SalesAuthorityOverviewPanel,
    PaymentOverviewPanel,
    SubscriptionOverviewPanel,
    SubscriptionTermOverviewPanel,
    StoredValueOverviewPanel,
    PaymentProviderOverviewPanel,
    PaymentTypeOverviewPanel,
    ExternalInvoicesPanel,
    ChargeExceptionOrderPanel,
];

/**
 * Payment / Subscription form contributions. Importing this module fires
 * @RegisterClassEx so generated forms pick up the widgets.
 */
@NgModule({
    declarations: [...PANELS],
    imports: [
        CommonModule,
        FormsModule,
        BaseFormsModule,
        MJAlertComponent,
        MJButtonDirective,
        MJOMoneyPipe,
        MJComboboxComponent,
        MJEmptyStateComponent,
        MJSurfaceComponent,
        MJSurfaceBodyDirective,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJMetricComponent,
        MJBadgeComponent,
        MJRowComponent,
        MJRowContentDirective,
        MJRowTrailingDirective,
        RelatedChipsComponent,
        DeferredRevenueWaterfallModule,
        CustomFormsModule,
        BizAppsProductEditionChainComponent,
    ],
    exports: [...PANELS],
})
export class OrdersDocumentFormsModule {}
