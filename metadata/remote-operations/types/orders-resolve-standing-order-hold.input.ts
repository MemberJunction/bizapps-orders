export interface OrdersResolveStandingOrderHoldInput {
    StandingOrderFulfillmentIDs: string[];
    Action: 'Retry' | 'Skip' | 'Cancel';
    NewCustomerPaymentMethodID?: string | null;
    Notes?: string | null;
}
