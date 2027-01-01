export interface OrdersRecordShipmentEventOutput {
    Success: boolean;
    Message?: string;
    OrderShipmentEventID?: string | null;
    NewStatus?: string | null;
    FulfilledOrderLineIDs: string[];
}
