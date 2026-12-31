export interface OrdersCreateShipmentLabelsInput {
    OrderShipmentIDs: string[];
    Preview?: boolean;
    /** Manual driver only: tracking number keyed by OrderShipmentID. */
    ManualTrackingNumbers?: Record<string, string>;
}
