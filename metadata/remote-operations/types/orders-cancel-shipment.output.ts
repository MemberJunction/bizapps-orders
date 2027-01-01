export interface OrdersCancelShipmentOutput {
    Success: boolean;
    Message?: string;
    OrderShipmentID: string;
    Status: string;
    Outcome: 'Cancelled' | 'Voided' | 'AlreadyVoided' | 'AlreadyTendered' | 'Refused';
    ExceptionTaskID?: string | null;
}
