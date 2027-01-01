export interface OrdersCancelShipmentInput {
    OrderShipmentID: string;
    Reason?: string | null;
    /** Explicit operator confirmation that the carrier portal was checked and no active label exists before closing a ManualReviewRequired / CancelRequested shipment. */
    ConfirmNoExistingLabel?: boolean;
    /** Optional operator audit note recorded alongside ConfirmNoExistingLabel. */
    OperatorConfirmationNote?: string | null;
}
