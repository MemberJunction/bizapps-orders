export interface ResolvedStandingOrderHoldEntry {
    StandingOrderFulfillmentID: string;
    NewStatus: string;
    OrderHeaderID?: string | null;
    Message?: string | null;
}

export interface OrdersResolveStandingOrderHoldOutput {
    Success: boolean;
    Message?: string;
    Resolved: ResolvedStandingOrderHoldEntry[];
    Failures: Array<{ StandingOrderFulfillmentID: string; Error: string }>;
}
