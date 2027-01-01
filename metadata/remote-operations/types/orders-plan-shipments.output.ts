export interface PlannedShipmentSummary {
    OrderShipmentID: string;
    PackageSequence: number;
    Status: string;
    ShippingProviderAccountID: string;
    LineCount: number;
}

export interface OrdersPlanShipmentsOutput {
    Success: boolean;
    Message?: string;
    Shipments: PlannedShipmentSummary[];
}
