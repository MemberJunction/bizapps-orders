export interface OrdersPollShipmentTrackingOutput {
    Success: boolean;
    Message?: string;
    Preview: boolean;
    Polled: number;
    EventsRecorded: number;
    StatusChanges: number;
    Errors: Array<{ OrderShipmentID: string; Error: string }>;
}
