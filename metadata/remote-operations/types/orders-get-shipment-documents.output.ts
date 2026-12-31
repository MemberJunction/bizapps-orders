export interface ShipmentDocumentItem {
    OrderShipmentID: string;
    Format: 'PDF' | 'PNG' | 'ZPL';
    LabelFileID?: string | null;
    PackingSlipFileID?: string | null;
    RawZPL?: string | null;
    PackingSlipHTML?: string | null;
}

export interface OrdersGetShipmentDocumentsOutput {
    Success: boolean;
    Message?: string;
    MergedFileID?: string | null;
    Documents: ShipmentDocumentItem[];
}
