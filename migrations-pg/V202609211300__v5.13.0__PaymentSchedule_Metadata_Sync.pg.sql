-- =============================================================================
-- PostgreSQL counterpart of V202609211300__v5.13.0__PaymentSchedule_Metadata_Sync.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 3 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== Data (INSERT/UPDATE/DELETE) =====================

-- =============================================================================================
-- BizApps Orders v5.13.x -- payment-schedule metadata (AIDP-24 / golive #239)
-- =============================================================================================
-- Ships the declarative metadata this feature adds under metadata/, so it reaches a host:
--   * MJ: Remote Operations  -- Orders.GetBillingWorklist, Orders.IssueInstalmentInvoice
--   * MJ: Action Params      -- PaymentScheduleID on Orders.GenerateInvoice
--
-- WHY THIS FILE EXISTS. metadata/ is a dev-time source the install engine never reads; a remote
-- operation with no row in MJ: Remote Operations cannot be executed on any host but the
-- developer's own, and scripts/check-release-seed-coverage.mjs blocks the release until every
-- metadata primary key appears in a migration. Same shape and same reasoning as
-- V202609041700__v5.7.0__PriceOverride_Authorizations_Metadata_Sync.sql.
--
-- The two remote-operation blocks are the exact statements `mj sync push` emitted for these rows
-- (metadata/sql_logging, 2026-09-19), with `[__mj]` -> `[__mj]` and an ID-or-OperationKey
-- guard so the file is a no-op on a host that already has the row under any ID. The category ID
-- is the literal `Receivables` category this app's v5.3.x Metadata_Sync created. If the build
-- engineer's consolidated release Metadata_Sync carries these rows too, both are idempotent.
-- =============================================================================================

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_7fbac177 UUID;
  p_Name_7fbac177 VARCHAR(255);
  p_OperationKey_7fbac177 VARCHAR(255);
  p_CategoryID_7fbac177 UUID;
  p_Description_7fbac177 TEXT;
  p_InputTypeName_7fbac177 VARCHAR(255);
  p_InputTypeDefinition_7fbac177 TEXT;
  p_InputTypeIsArray_7fbac177 BOOLEAN;
  p_OutputTypeName_7fbac177 VARCHAR(255);
  p_OutputTypeDefinition_7fbac177 TEXT;
  p_OutputTypeIsArray_7fbac177 BOOLEAN;
  p_ExecutionMode_7fbac177 VARCHAR(20);
  p_RequiredScope_7fbac177 VARCHAR(255);
  p_RequiresSystemUser_7fbac177 BOOLEAN;
  p_GenerationType_7fbac177 VARCHAR(20);
  p_Code_7fbac177 TEXT;
  p_CodeApprovalStatus_7fbac177 VARCHAR(20);
  p_CodeApprovedByUserID_7fbac177 UUID;
  p_CodeApprovedAt_7fbac177 TIMESTAMPTZ;
  p_ContractFingerprint_7fbac177 VARCHAR(100);
  p_Status_7fbac177 VARCHAR(20);
  p_CacheTTLSeconds_7fbac177 INTEGER;
  p_TimeoutMS_7fbac177 INTEGER;
  p_MaxConcurrency_7fbac177 INTEGER;
  p_CodeLocked_7fbac177 BOOLEAN;
  p_CodeComments_7fbac177 TEXT;
  p_Libraries_7fbac177 TEXT;
BEGIN
  p_ID_7fbac177 := 'C2D5F3B1-7E4A-4B29-8F63-1D2E6B92C430';
  p_Name_7fbac177 := 'Get Billing Worklist';
  p_OperationKey_7fbac177 := 'Orders.GetBillingWorklist';
  p_CategoryID_7fbac177 := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B305';
  p_Description_7fbac177 := 'The due-with-no-invoice control: every Scheduled instalment whose due date falls inside the billing window, earliest first. An instalment that has entered its window and has no invoice behind it must surface on its own — no tracker, no diary note, nobody remembering in December 2028. Computed at read time from the schedule rows because the window moves with the calendar, not with a write.';
  p_InputTypeName_7fbac177 := 'OrdersGetBillingWorklistInput';
  p_InputTypeDefinition_7fbac177 := '/**
 * Input for `Orders.GetBillingWorklist`.
 *
 * The due-with-no-invoice control: instalments still `Scheduled` whose due date falls inside
 * the billing window. Computed at read time from the schedule rows, because "inside the window"
 * moves with the calendar rather than with a write — the same reason the overdue worklist is an
 * operation and not a stored flag.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersGetBillingWorklistInput {
    /** Treat this as "today", `YYYY-MM-DD`. Defaults to today. */
    AsOfDate?: string;
    /** How far ahead to look, in days. Defaults to 30. Zero means "due today or earlier". */
    WindowDays?: number;
    /** Restrict to instalments billed by these companies. Omit for everything in scope. */
    CompanyIDs?: string[];
    /** Cap the result. Defaults to 500. */
    MaxCount?: number;
}
';
  p_InputTypeIsArray_7fbac177 := FALSE;
  p_OutputTypeName_7fbac177 := 'OrdersGetBillingWorklistOutput';
  p_OutputTypeDefinition_7fbac177 := '/**
 * Output for `Orders.GetBillingWorklist`.
 *
 * One row per `Scheduled` instalment due inside the window, earliest first — the order a
 * person should issue them in. Each row carries enough to decide and to act (the schedule row
 * id is what `Orders.IssueInstalmentInvoice` takes) without a second round trip.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface BillingWorklistRow {
    OrderHeaderPaymentScheduleID: string;
    OrderHeaderID: string;
    OrderNumber: string;
    /** 1-based, within the order and company. */
    InstallmentNumber: number;
    /** How many non-cancelled instalments the order has for this company. */
    InstallmentCount: number;
    DueDate: string;
    /** Negative once past due. */
    DaysUntilDue: number;
    Amount: number;
    CompanyID: string;
    CompanyName: string;
    /** Whichever party the order bills — organization wins, else the person. */
    CustomerName: string;
    BillToOrganizationID?: string | null;
    BillToPersonID?: string | null;
    Description?: string | null;
    /** The order''s status. A Draft order''s instalments are listed but cannot be issued. */
    OrderStatus: string;
}

export interface OrdersGetBillingWorklistOutput {
    Success: boolean;
    Message?: string;
    Rows: BillingWorklistRow[];
    /** Sum of Amount over the returned rows. */
    TotalDue: number;
    RowCount: number;
    /** True when `MaxCount` clipped the result. */
    Truncated: boolean;
    /** The window the rows were selected in, echoed so the UI can say what it is showing. */
    AsOfDate: string;
    WindowEnd: string;
}
';
  p_OutputTypeIsArray_7fbac177 := FALSE;
  p_ExecutionMode_7fbac177 := 'Sync';
  p_RequiredScope_7fbac177 := 'orders:read';
  p_RequiresSystemUser_7fbac177 := FALSE;
  p_GenerationType_7fbac177 := 'Manual';
  p_CodeApprovalStatus_7fbac177 := 'Approved';
  p_Status_7fbac177 := 'Active';
  p_CodeLocked_7fbac177 := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_7fbac177
                  OR ("OperationKey" = p_OperationKey_7fbac177)
              ) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_7fbac177,
    'Name', p_Name_7fbac177,
    'OperationKey', p_OperationKey_7fbac177,
    'CategoryID', p_CategoryID_7fbac177,
    'Description', p_Description_7fbac177,
    'InputTypeName', p_InputTypeName_7fbac177,
    'InputTypeDefinition', p_InputTypeDefinition_7fbac177,
    'InputTypeIsArray', p_InputTypeIsArray_7fbac177,
    'OutputTypeName', p_OutputTypeName_7fbac177,
    'OutputTypeDefinition', p_OutputTypeDefinition_7fbac177,
    'OutputTypeIsArray', p_OutputTypeIsArray_7fbac177,
    'ExecutionMode', p_ExecutionMode_7fbac177,
    'RequiredScope', p_RequiredScope_7fbac177,
    'RequiresSystemUser', p_RequiresSystemUser_7fbac177,
    'GenerationType', p_GenerationType_7fbac177,
    'Code', p_Code_7fbac177,
    'CodeApprovalStatus', p_CodeApprovalStatus_7fbac177,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_7fbac177,
    'CodeApprovedAt', p_CodeApprovedAt_7fbac177,
    'ContractFingerprint', p_ContractFingerprint_7fbac177,
    'Status', p_Status_7fbac177,
    'CacheTTLSeconds', p_CacheTTLSeconds_7fbac177,
    'TimeoutMS', p_TimeoutMS_7fbac177,
    'MaxConcurrency', p_MaxConcurrency_7fbac177,
    'CodeLocked', p_CodeLocked_7fbac177,
    'CodeComments', p_CodeComments_7fbac177,
    'Libraries', p_Libraries_7fbac177
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_7fbac177, p_Name := p_Name_7fbac177, p_OperationKey := p_OperationKey_7fbac177, p_CategoryID := p_CategoryID_7fbac177, p_Description := p_Description_7fbac177, p_InputTypeName := p_InputTypeName_7fbac177, p_InputTypeDefinition := p_InputTypeDefinition_7fbac177, p_InputTypeIsArray := p_InputTypeIsArray_7fbac177, p_OutputTypeName := p_OutputTypeName_7fbac177, p_OutputTypeDefinition := p_OutputTypeDefinition_7fbac177, p_OutputTypeIsArray := p_OutputTypeIsArray_7fbac177, p_ExecutionMode := p_ExecutionMode_7fbac177, p_RequiredScope := p_RequiredScope_7fbac177, p_RequiresSystemUser := p_RequiresSystemUser_7fbac177, p_GenerationType := p_GenerationType_7fbac177, p_Code := p_Code_7fbac177, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_7fbac177, p_CodeApprovedByUserID := p_CodeApprovedByUserID_7fbac177, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_7fbac177, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_7fbac177, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_7fbac177, p_CacheTTLSeconds := p_CacheTTLSeconds_7fbac177, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_7fbac177, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_7fbac177, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_7fbac177, p_CodeComments := p_CodeComments_7fbac177, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_7fbac177, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_c09b026d UUID;
  p_Name_c09b026d VARCHAR(255);
  p_OperationKey_c09b026d VARCHAR(255);
  p_CategoryID_c09b026d UUID;
  p_Description_c09b026d TEXT;
  p_InputTypeName_c09b026d VARCHAR(255);
  p_InputTypeDefinition_c09b026d TEXT;
  p_InputTypeIsArray_c09b026d BOOLEAN;
  p_OutputTypeName_c09b026d VARCHAR(255);
  p_OutputTypeDefinition_c09b026d TEXT;
  p_OutputTypeIsArray_c09b026d BOOLEAN;
  p_ExecutionMode_c09b026d VARCHAR(20);
  p_RequiredScope_c09b026d VARCHAR(255);
  p_RequiresSystemUser_c09b026d BOOLEAN;
  p_GenerationType_c09b026d VARCHAR(20);
  p_Code_c09b026d TEXT;
  p_CodeApprovalStatus_c09b026d VARCHAR(20);
  p_CodeApprovedByUserID_c09b026d UUID;
  p_CodeApprovedAt_c09b026d TIMESTAMPTZ;
  p_ContractFingerprint_c09b026d VARCHAR(100);
  p_Status_c09b026d VARCHAR(20);
  p_CacheTTLSeconds_c09b026d INTEGER;
  p_TimeoutMS_c09b026d INTEGER;
  p_MaxConcurrency_c09b026d INTEGER;
  p_CodeLocked_c09b026d BOOLEAN;
  p_CodeComments_c09b026d TEXT;
  p_Libraries_c09b026d TEXT;
BEGIN
  p_ID_c09b026d := 'C2D5F3B1-7E4A-4B29-8F63-1D2E6B92C431';
  p_Name_c09b026d := 'Issue Instalment Invoice';
  p_OperationKey_c09b026d := 'Orders.IssueInstalmentInvoice';
  p_CategoryID_c09b026d := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B305';
  p_Description_c09b026d := 'Issue one Scheduled instalment: freeze its document number (D87), stamp InvoicedAt and who did it, and advance it to Invoiced. Refuses when the order is not Confirmed or its schedule does not tie to the order''s lines. Idempotent — issuing an instalment already Invoiced returns its number and changes nothing. Calls the AR reclass seam (Unbilled -> AR), which is a documented no-op until AIDP-25 fills it.';
  p_InputTypeName_c09b026d := 'OrdersIssueInstalmentInvoiceInput';
  p_InputTypeDefinition_c09b026d := '/**
 * Input for `Orders.IssueInstalmentInvoice`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersIssueInstalmentInvoiceInput {
    /** The `Scheduled` instalment to issue. */
    OrderHeaderPaymentScheduleID: string;
}
';
  p_InputTypeIsArray_c09b026d := FALSE;
  p_OutputTypeName_c09b026d := 'OrdersIssueInstalmentInvoiceOutput';
  p_OutputTypeDefinition_c09b026d := '/**
 * Output for `Orders.IssueInstalmentInvoice`.
 *
 * Issuing freezes the document number on the row, stamps InvoicedAt and who did it, and
 * advances the row to Invoiced. It is idempotent: issuing an instalment that is already
 * Invoiced returns its existing number with `AlreadyInvoiced: true` and changes nothing.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersIssueInstalmentInvoiceOutput {
    Success: boolean;
    Message?: string;
    OrderHeaderPaymentScheduleID?: string | null;
    OrderHeaderID?: string | null;
    OrderNumber?: string | null;
    InstallmentNumber?: number | null;
    /** The frozen invoice number, e.g. `ORD-1234-2`. */
    DocumentNumber?: string | null;
    InvoicedAt?: string | null;
    Amount?: number | null;
    DueDate?: string | null;
    /** True when the row was already Invoiced and this call changed nothing. */
    AlreadyInvoiced: boolean;
    /**
     * The AR reclass journal entry (Unbilled -> AR). Null until AIDP-25 (#240) fills the
     * `EmitInstalmentReclassEntry` seam; the number, the stamp and the status advance regardless.
     */
    JournalEntryID?: string | null;
}
';
  p_OutputTypeIsArray_c09b026d := FALSE;
  p_ExecutionMode_c09b026d := 'Sync';
  p_RequiredScope_c09b026d := 'orders:write';
  p_RequiresSystemUser_c09b026d := FALSE;
  p_GenerationType_c09b026d := 'Manual';
  p_CodeApprovalStatus_c09b026d := 'Approved';
  p_Status_c09b026d := 'Active';
  p_CodeLocked_c09b026d := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_c09b026d
                  OR ("OperationKey" = p_OperationKey_c09b026d)
              ) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_c09b026d,
    'Name', p_Name_c09b026d,
    'OperationKey', p_OperationKey_c09b026d,
    'CategoryID', p_CategoryID_c09b026d,
    'Description', p_Description_c09b026d,
    'InputTypeName', p_InputTypeName_c09b026d,
    'InputTypeDefinition', p_InputTypeDefinition_c09b026d,
    'InputTypeIsArray', p_InputTypeIsArray_c09b026d,
    'OutputTypeName', p_OutputTypeName_c09b026d,
    'OutputTypeDefinition', p_OutputTypeDefinition_c09b026d,
    'OutputTypeIsArray', p_OutputTypeIsArray_c09b026d,
    'ExecutionMode', p_ExecutionMode_c09b026d,
    'RequiredScope', p_RequiredScope_c09b026d,
    'RequiresSystemUser', p_RequiresSystemUser_c09b026d,
    'GenerationType', p_GenerationType_c09b026d,
    'Code', p_Code_c09b026d,
    'CodeApprovalStatus', p_CodeApprovalStatus_c09b026d,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_c09b026d,
    'CodeApprovedAt', p_CodeApprovedAt_c09b026d,
    'ContractFingerprint', p_ContractFingerprint_c09b026d,
    'Status', p_Status_c09b026d,
    'CacheTTLSeconds', p_CacheTTLSeconds_c09b026d,
    'TimeoutMS', p_TimeoutMS_c09b026d,
    'MaxConcurrency', p_MaxConcurrency_c09b026d,
    'CodeLocked', p_CodeLocked_c09b026d,
    'CodeComments', p_CodeComments_c09b026d,
    'Libraries', p_Libraries_c09b026d
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_c09b026d, p_Name := p_Name_c09b026d, p_OperationKey := p_OperationKey_c09b026d, p_CategoryID := p_CategoryID_c09b026d, p_Description := p_Description_c09b026d, p_InputTypeName := p_InputTypeName_c09b026d, p_InputTypeDefinition := p_InputTypeDefinition_c09b026d, p_InputTypeIsArray := p_InputTypeIsArray_c09b026d, p_OutputTypeName := p_OutputTypeName_c09b026d, p_OutputTypeDefinition := p_OutputTypeDefinition_c09b026d, p_OutputTypeIsArray := p_OutputTypeIsArray_c09b026d, p_ExecutionMode := p_ExecutionMode_c09b026d, p_RequiredScope := p_RequiredScope_c09b026d, p_RequiresSystemUser := p_RequiresSystemUser_c09b026d, p_GenerationType := p_GenerationType_c09b026d, p_Code := p_Code_c09b026d, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_c09b026d, p_CodeApprovedByUserID := p_CodeApprovedByUserID_c09b026d, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_c09b026d, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_c09b026d, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_c09b026d, p_CacheTTLSeconds := p_CacheTTLSeconds_c09b026d, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_c09b026d, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_c09b026d, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_c09b026d, p_CodeComments := p_CodeComments_c09b026d, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_c09b026d, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only) -- PaymentScheduleID on Orders.GenerateInvoice
DO $mj$
DECLARE
  p_ID_ps1 UUID;
  p_ActionID_ps1 UUID;
  p_Name_ps1 VARCHAR(255);
  p_DefaultValue_ps1 TEXT;
  p_Type_ps1 CHAR(10);
  p_ValueType_ps1 VARCHAR(30);
  p_IsArray_ps1 BOOLEAN;
  p_Description_ps1 TEXT;
  p_IsRequired_ps1 BOOLEAN;
  p_MediaModality_ps1 VARCHAR(20);
  p_LogValue_ps1 BOOLEAN;
BEGIN
  p_ID_ps1 := 'C2D5F3B1-7E4A-4B29-8F63-1D2E6B92C432';
  p_ActionID_ps1 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.GenerateInvoice' LIMIT 1);
  p_Name_ps1 := 'PaymentScheduleID';
  p_Type_ps1 := 'Input';
  p_ValueType_ps1 := 'Scalar';
  p_IsArray_ps1 := FALSE;
  p_Description_ps1 := 'Render ONE instalment of the order''s payment schedule: that row''s frozen document number, due date and balance, for its company only. Omit for the whole order, which is the implicit single instalment every order without a schedule bills.';
  p_IsRequired_ps1 := FALSE;
  p_LogValue_ps1 := TRUE;
  IF p_ActionID_ps1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_ps1
                  OR ("Name" = p_Name_ps1 AND "ActionID" = p_ActionID_ps1)
              ) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_ps1,
    'ActionID', p_ActionID_ps1,
    'Name', p_Name_ps1,
    'DefaultValue', p_DefaultValue_ps1,
    'Type', p_Type_ps1,
    'ValueType', p_ValueType_ps1,
    'IsArray', p_IsArray_ps1,
    'Description', p_Description_ps1,
    'IsRequired', p_IsRequired_ps1,
    'MediaModality', p_MediaModality_ps1,
    'LogValue', p_LogValue_ps1
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_ps1, p_ActionID := p_ActionID_ps1, p_Name := p_Name_ps1, p_DefaultValue := p_DefaultValue_ps1, p_DefaultValue_Clear := TRUE, p_Type := p_Type_ps1, p_ValueType := p_ValueType_ps1, p_IsArray := p_IsArray_ps1, p_Description := p_Description_ps1, p_IsRequired := p_IsRequired_ps1, p_MediaModality := p_MediaModality_ps1, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_ps1);
  END IF;
  END IF;
END $mj$;
