export interface PlannedShipmentLineInput {
    OrderLineID: string;
    Quantity: number;
}

export interface PlannedShipmentBoxInput {
    OrderShipmentID?: string | null;
    ShippingProviderAccountID?: string | null;
    CarrierCode?: string | null;
    ServiceLevel?: string | null;
    WeightValue?: number | null;
    WeightUnit?: 'LB' | 'KG' | null;
    DimensionsJSON?: string | null;
    Notes?: string | null;
    Lines: PlannedShipmentLineInput[];
}

export interface OrdersPlanShipmentsInput {
    OrderHeaderID: string;
    Boxes: PlannedShipmentBoxInput[];
}
