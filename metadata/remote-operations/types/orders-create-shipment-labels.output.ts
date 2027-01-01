export interface CreatedShipmentLabelEntry {
    OrderShipmentID: string;
    Status: string;
    TrackingNumber?: string | null;
    CarrierCode?: string | null;
    LabelFileID?: string | null;
    LabelURL?: string | null;
    ErrorCode?: string | null;
    Error?: string | null;
}

export interface ThrottledShipmentEntry {
    OrderShipmentID: string;
    ShippingProviderAccountID: string;
    WeeklyLimit: number;
    UsedThisWeek: number;
}

export interface OrdersCreateShipmentLabelsOutput {
    Success: boolean;
    Message?: string;
    Preview: boolean;
    Created: CreatedShipmentLabelEntry[];
    Failed: CreatedShipmentLabelEntry[];
    Throttled: ThrottledShipmentEntry[];
    RemainingWeeklyQuota?: number | null;
}
