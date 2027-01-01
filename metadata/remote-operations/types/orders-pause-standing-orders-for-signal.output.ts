export interface OrdersPauseStandingOrdersForSignalOutput {
    Success: boolean;
    Message?: string;
    PausedStandingOrderIDs: string[];
    AlreadyPausedStandingOrderIDs: string[];
    TaskIDs: string[];
}
