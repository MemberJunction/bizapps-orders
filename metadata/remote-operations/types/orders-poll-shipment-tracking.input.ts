export interface OrdersPollShipmentTrackingInput {
    ShippingProviderAccountID?: string | null;
    OrderShipmentIDs?: string[];
    MaxCount?: number;
    Preview?: boolean;
}
