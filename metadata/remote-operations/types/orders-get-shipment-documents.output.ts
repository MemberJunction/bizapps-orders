export interface ShipmentDocumentItem {
    OrderShipmentID: string;
    Format: 'PDF' | 'PNG' | 'ZPL';
    LabelFileID?: string | null;
    LabelURL?: string | null;
    LabelContentBase64?: string | null;
    LabelContentType?: string | null;
    PackingSlipFileID?: string | null;
    RawZPL?: string | null;
    PackingSlipHTML?: string | null;
}

export interface ShipmentDocumentFailure {
    OrderShipmentID?: string | null;
    Error: string;
}

export interface OrdersGetShipmentDocumentsOutput {
    Success: boolean;
    Message?: string;
    MergedFileID?: string | null;
    Documents: ShipmentDocumentItem[];
    Failures?: ShipmentDocumentFailure[];
}
