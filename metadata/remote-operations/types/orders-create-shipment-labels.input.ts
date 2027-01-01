export interface OrdersCreateShipmentLabelsInput {
    OrderShipmentIDs: string[];
    Preview?: boolean;
    /** Manual driver only: tracking number keyed by OrderShipmentID. */
    ManualTrackingNumbers?: Record<string, string>;
    /**
     * Explicit operator attestation that they verified in the carrier portal that no label was
     * created for a `ManualReviewRequired` shipment before authorizing a fresh purchase.
     */
    ConfirmNoExistingLabel?: boolean;
    /** Optional operator audit note recorded when `ConfirmNoExistingLabel` is true. */
    OperatorConfirmationNote?: string | null;
}
