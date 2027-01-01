export interface OrdersResolveStandingOrderHoldInput {
    StandingOrderFulfillmentIDs: string[];
    Action: 'Retry' | 'Skip' | 'Cancel';
    NewCustomerPaymentMethodID?: string | null;
    Notes?: string | null;
    /** Explicit operator confirmation that the payment gateway was checked and no charge exists for a PaymentOutcomeUnknown hold before Retry, Skip, or Cancel. */
    ConfirmNoExistingCharge?: boolean;
    /** Required or optional operator note recorded alongside ConfirmNoExistingCharge. */
    OperatorConfirmationNote?: string | null;
}
