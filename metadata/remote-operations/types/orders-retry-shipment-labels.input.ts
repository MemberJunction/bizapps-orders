export interface OrdersRetryShipmentLabelsInput {
    OrderShipmentIDs?: string[];
    MaxCount?: number;
    Preview?: boolean;
    /**
     * Explicit operator attestation that they verified in the carrier portal that no label exists
     * for an explicitly-named `ManualReviewRequired` shipment before retrying or finishing cancel.
     */
    ConfirmNoExistingLabel?: boolean;
    /** Optional operator audit note recorded when `ConfirmNoExistingLabel` is true. */
    OperatorConfirmationNote?: string | null;
}
