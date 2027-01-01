export interface OrdersRetryShipmentLabelsOutput {
    Success: boolean;
    Message?: string;
    Preview: boolean;
    Attempted: number;
    Succeeded: number;
    Adopted: number;
    Failed: number;
    Throttled: number;
}
