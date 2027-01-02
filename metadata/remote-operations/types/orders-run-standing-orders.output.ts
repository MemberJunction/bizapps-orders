export interface ProposedStandingOrderLine {
    StandingOrderID: string;
    StandingOrderLineID: string;
    ProductID: string;
    EditionNumber?: number | null;
    Quantity: number;
    UnitPrice: number;
    CapExceeded: boolean;
}

export interface ProposedStandingOrderSkipped {
    StandingOrderLineID: string;
    ProductID: string;
    Reason: string;
}

export interface ProposedStandingOrderGroup {
    GroupKey: string;
    CompanyID: string;
    BillToPersonID?: string | null;
    BillToOrganizationID?: string | null;
    ShipToAddressID: string;
    PaymentMode: 'Free' | 'SavedCard' | 'InvoiceTerms';
    IsFreeOrder: boolean;
    Lines: ProposedStandingOrderLine[];
    Skipped: ProposedStandingOrderSkipped[];
    EstimatedTotal: number;
}

export interface PlacedStandingOrderResult {
    OrderHeaderID: string;
    OrderNumber: string;
    Status: 'Confirmed' | 'Draft';
    Charged: boolean;
    PaymentMode: 'Free' | 'SavedCard' | 'InvoiceTerms';
}

export interface HeldStandingOrderResult {
    StandingOrderID: string;
    StandingOrderLineID?: string | null;
    OrderHeaderID?: string | null;
    Reason: string;
    TaskID?: string | null;
}

export interface OrdersRunStandingOrdersOutput {
    Success: boolean;
    Message: string;
    IntervalSkipped?: boolean;
    ProposedOrders: ProposedStandingOrderGroup[];
    Placed: PlacedStandingOrderResult[];
    Held: HeldStandingOrderResult[];
    Failures: Array<{ StandingOrderID: string; Error: string }>;
}
