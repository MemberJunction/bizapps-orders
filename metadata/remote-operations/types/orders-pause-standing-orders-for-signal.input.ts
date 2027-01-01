export interface OrdersPauseStandingOrdersForSignalInput {
    OrganizationID?: string | null;
    PersonID?: string | null;
    SignalType: string;
    Reason: string;
    EvidenceURL?: string | null;
    SignalID: string;
    SourceEntityID?: string | null;
    SourceRecordID?: string | null;
}
