export interface OrdersRecordShipmentEventInput {
    OrderShipmentID: string;
    EventCode: 'LabelCreated' | 'DroppedOff' | 'InTransit' | 'OutForDelivery' | 'Delivered' | 'Exception' | 'Cancelled' | 'Returned';
    EventAt?: string | null;
    Description?: string | null;
    LocationCity?: string | null;
    LocationStateProvince?: string | null;
    LocationPostalCode?: string | null;
    LocationCountry?: string | null;
    SignedBy?: string | null;
}
