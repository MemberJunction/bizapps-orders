-- =============================================================================
-- PostgreSQL counterpart of V202609291003__v5.20.0__BillCom_Metadata_Sync.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 34 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== Data (INSERT/UPDATE/DELETE) =====================

-- =============================================================================================
-- BizApps Orders v5.20.x -- Bill.com integration metadata (golive #146 / #147 / #148 / #242)
-- =============================================================================================
-- Ships the declarative metadata this feature adds under metadata/, so it reaches a host:
--   * Payment Provider Types -- BillCom, the type a PaymentProvider row is created against
--   * MJ: Remote Operations  -- the six Orders.*ExternalInvoice* / *ExternalPayments* operations
--   * MJ: Actions            -- the two scheduler adapters, with their 23 params
--   * MJ: Scheduled Jobs     -- the half-hourly send and the hourly poll
--
-- WHY THIS FILE EXISTS. metadata/ is a dev-time source the install engine never reads
-- (`mj app install` runs migrations and nothing else), so a remote operation with no row in
-- MJ: Remote Operations cannot be executed on any host but the developer's own, an Action with
-- no row is a DriverClass the scheduler never dispatches, and a PaymentProvider row cannot be
-- created at all without its type. scripts/check-release-seed-coverage.mjs blocks the release
-- until every metadata primary key appears in a migration. Same shape and same reasoning as
-- V202609211300__v5.13.0__PaymentSchedule_Metadata_Sync.sql, which PR #220 shipped for the same
-- reason one release earlier.
--
-- HOW IT WAS GENERATED. These are the exact statements `mj sync push` emitted for these rows
-- against a database that did not yet have them (2026-09-28), so every one is an spCreate and
-- none is an spUpdate -- an update would overwrite host state, and the release generator refuses
-- them. `[__mj]` became `[__mj]` and `[__mj_BizAppsOrders]` became
-- `[__mj_BizAppsOrders]`; nothing else in the payloads was edited.
--
-- IDEMPOTENT, AND DELIBERATELY WIDER THAN THE ID. Each create is guarded on the primary key OR
-- the row's natural key -- Code for the provider type, OperationKey for an operation, DriverClass
-- for an Action, (Name, ActionID) for a param, Name for a job -- so a host that already has the
-- row under a different ID is left alone rather than given a duplicate. Two consequences follow
-- from that, both intentional:
--   * An ActionParam resolves its parent by DriverClass rather than trusting the literal ActionID,
--     because the Action guard may have left an existing row under another ID in place; the param
--     is skipped entirely if no such Action exists.
--   * A ScheduledJob resolves the 'Action' job type by name (falling back to MJ's seeded ID) and
--     is skipped if it cannot be found, rather than failing the migration on an FK.
--
-- BOTH JOBS SHIP Disabled AND IN Preview. Installing this file turns nothing on. Somebody enables
-- the job, reads one preview run, and only then sets Preview to false -- which is the whole reason
-- the webhook route checks the job's own state before it polls.
--
-- If the build engineer's consolidated release Metadata_Sync carries these rows too, both are
-- idempotent and the order they run in does not matter.
-- =============================================================================================

-- Save MJ_BizApps_Orders: Payment Provider Types (core SP call only)
DO $mj$
DECLARE
  p_ID_8f9c9514 UUID;
  p_Code_8f9c9514 VARCHAR(40);
  p_Name_8f9c9514 VARCHAR(200);
  p_Description_8f9c9514 TEXT;
  p_DriverClass_8f9c9514 VARCHAR(200);
  p_SupportsTokenization_8f9c9514 BOOLEAN;
  p_SupportsRefund_8f9c9514 BOOLEAN;
  p_SupportsWebhooks_8f9c9514 BOOLEAN;
  p_Sequence_8f9c9514 INTEGER;
  p_IsActive_8f9c9514 BOOLEAN;
BEGIN
  p_ID_8f9c9514 := '8B4C2E10-5D93-4A6F-B7C8-1E2F3A4B5C06';
  p_Code_8f9c9514 := 'BillCom';
  p_Name_8f9c9514 := 'Bill.com';
  p_Description_8f9c9514 := 'Bill.com accounts receivable. Invoices are created in Bill.com when a billing unit becomes invoiceable; cleared receivable payments are polled and captured once. Not a checkout rail — no intents, no card capture, no refunds through this type.';
  p_DriverClass_8f9c9514 := 'BillComPaymentProvider';
  p_SupportsTokenization_8f9c9514 := FALSE;
  p_SupportsRefund_8f9c9514 := FALSE;
  p_SupportsWebhooks_8f9c9514 := FALSE;
  p_Sequence_8f9c9514 := 50;
  p_IsActive_8f9c9514 := TRUE;
  IF NOT EXISTS (SELECT 1 FROM __mj_BizAppsOrders."PaymentProviderType"
               WHERE "ID" = p_ID_8f9c9514 OR "Code" = p_Code_8f9c9514) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj_bizappsorders' AND p.proname = 'spCreatePaymentProviderType'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM __mj_BizAppsOrders."spCreatePaymentProviderType"(p_data := jsonb_build_object(
    'ID', p_ID_8f9c9514,
    'Code', p_Code_8f9c9514,
    'Name', p_Name_8f9c9514,
    'Description', p_Description_8f9c9514,
    'DriverClass', p_DriverClass_8f9c9514,
    'SupportsTokenization', p_SupportsTokenization_8f9c9514,
    'SupportsRefund', p_SupportsRefund_8f9c9514,
    'SupportsWebhooks', p_SupportsWebhooks_8f9c9514,
    'Sequence', p_Sequence_8f9c9514,
    'IsActive', p_IsActive_8f9c9514
  ));
  ELSE
    PERFORM __mj_BizAppsOrders."spCreatePaymentProviderType"(p_ID := p_ID_8f9c9514, p_Code := p_Code_8f9c9514, p_Name := p_Name_8f9c9514, p_Description := p_Description_8f9c9514, p_DriverClass := p_DriverClass_8f9c9514, p_SupportsTokenization := p_SupportsTokenization_8f9c9514, p_SupportsRefund := p_SupportsRefund_8f9c9514, p_SupportsWebhooks := p_SupportsWebhooks_8f9c9514, p_Sequence := p_Sequence_8f9c9514, p_IsActive := p_IsActive_8f9c9514);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_651a0f94 UUID;
  p_Name_651a0f94 VARCHAR(255);
  p_OperationKey_651a0f94 VARCHAR(255);
  p_CategoryID_651a0f94 UUID;
  p_Description_651a0f94 TEXT;
  p_InputTypeName_651a0f94 VARCHAR(255);
  p_InputTypeDefinition_651a0f94 TEXT;
  p_InputTypeIsArray_651a0f94 BOOLEAN;
  p_OutputTypeName_651a0f94 VARCHAR(255);
  p_OutputTypeDefinition_651a0f94 TEXT;
  p_OutputTypeIsArray_651a0f94 BOOLEAN;
  p_ExecutionMode_651a0f94 VARCHAR(20);
  p_RequiredScope_651a0f94 VARCHAR(255);
  p_RequiresSystemUser_651a0f94 BOOLEAN;
  p_GenerationType_651a0f94 VARCHAR(20);
  p_Code_651a0f94 TEXT;
  p_CodeApprovalStatus_651a0f94 VARCHAR(20);
  p_CodeApprovedByUserID_651a0f94 UUID;
  p_CodeApprovedAt_651a0f94 TIMESTAMPTZ;
  p_ContractFingerprint_651a0f94 VARCHAR(100);
  p_Status_651a0f94 VARCHAR(20);
  p_CacheTTLSeconds_651a0f94 INTEGER;
  p_TimeoutMS_651a0f94 INTEGER;
  p_MaxConcurrency_651a0f94 INTEGER;
  p_CodeLocked_651a0f94 BOOLEAN;
  p_CodeComments_651a0f94 TEXT;
  p_Libraries_651a0f94 TEXT;
BEGIN
  p_ID_651a0f94 := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A04';
  p_Name_651a0f94 := 'Send External Invoices';
  p_OperationKey_651a0f94 := 'Orders.SendExternalInvoices';
  p_CategoryID_651a0f94 := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B303';
  p_Description_651a0f94 := 'The sweep: work the external invoicing worklist through Orders.IssueExternalInvoice, capped by MaxCount, with Preview listing what would be sent. Retries transient failures; never re-issues a cancelled unit. The scheduled caller for Bill.com invoicing.';
  p_InputTypeName_651a0f94 := 'OrdersSendExternalInvoicesInput';
  p_InputTypeDefinition_651a0f94 := '/**
 * Input for `Orders.SendExternalInvoices`.
 *
 * The sweep: read the external invoicing worklist and send each unit through
 * `Orders.IssueExternalInvoice`. Meant for a scheduled job (through the `Orders: Send External
 * Invoices` Action) and for the Bill.com queue page''s "Run now". Never re-issues a cancelled unit —
 * that is a person''s act (design D-B7).
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersSendExternalInvoicesInput {
    /** Restrict to these selling companies. Omit for every company with an active rail. */
    CompanyIDs?: string[];
    /**
     * Cap on units sent in one pass, and on the units a preview lists. The first-run safety valve:
     * a mis-configuration invoices this many customers, not the book. Default 25.
     */
    MaxCount?: number;
    /** List what WOULD be sent and send nothing. */
    Preview?: boolean;
    /** Also retry units whose last send failed for a transient reason (timeout, 5xx, session). Default true. */
    RetryTransientFailures?: boolean;
}
';
  p_InputTypeIsArray_651a0f94 := FALSE;
  p_OutputTypeName_651a0f94 := 'OrdersSendExternalInvoicesOutput';
  p_OutputTypeDefinition_651a0f94 := '/**
 * Output for `Orders.SendExternalInvoices`.
 *
 * `Results` lists every unit the pass considered with its outcome, so a preview run''s list is the
 * deliverable a person confirms before the job goes live, and a live run''s failures are named.
 * A live pass that left a unit unsent reports Success false.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface SendExternalInvoicesResult {
    OrderNumber: string;
    DocumentNumber: string;
    CompanyID: string;
    OrderHeaderPaymentScheduleID: string | null;
    Amount: number;
    ResultCode: string;
    Message?: string;
    ExternalInvoiceRef?: string | null;
}

export interface OrdersSendExternalInvoicesOutput {
    Success: boolean;
    Message?: string;
    Sent: number;
    Failed: number;
    /** Units in the worklist beyond MaxCount, or skipped as permanent failures. Not lost — still due next pass. */
    Skipped: number;
    PreviewedOnly: boolean;
    Results: SendExternalInvoicesResult[];
}
';
  p_OutputTypeIsArray_651a0f94 := FALSE;
  p_ExecutionMode_651a0f94 := 'LongRunning';
  p_RequiredScope_651a0f94 := 'orders:write';
  p_RequiresSystemUser_651a0f94 := FALSE;
  p_GenerationType_651a0f94 := 'Manual';
  p_CodeApprovalStatus_651a0f94 := 'Approved';
  p_Status_651a0f94 := 'Active';
  p_CodeLocked_651a0f94 := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_651a0f94 OR "OperationKey" = p_OperationKey_651a0f94) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_651a0f94,
    'Name', p_Name_651a0f94,
    'OperationKey', p_OperationKey_651a0f94,
    'CategoryID', p_CategoryID_651a0f94,
    'Description', p_Description_651a0f94,
    'InputTypeName', p_InputTypeName_651a0f94,
    'InputTypeDefinition', p_InputTypeDefinition_651a0f94,
    'InputTypeIsArray', p_InputTypeIsArray_651a0f94,
    'OutputTypeName', p_OutputTypeName_651a0f94,
    'OutputTypeDefinition', p_OutputTypeDefinition_651a0f94,
    'OutputTypeIsArray', p_OutputTypeIsArray_651a0f94,
    'ExecutionMode', p_ExecutionMode_651a0f94,
    'RequiredScope', p_RequiredScope_651a0f94,
    'RequiresSystemUser', p_RequiresSystemUser_651a0f94,
    'GenerationType', p_GenerationType_651a0f94,
    'Code', p_Code_651a0f94,
    'CodeApprovalStatus', p_CodeApprovalStatus_651a0f94,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_651a0f94,
    'CodeApprovedAt', p_CodeApprovedAt_651a0f94,
    'ContractFingerprint', p_ContractFingerprint_651a0f94,
    'Status', p_Status_651a0f94,
    'CacheTTLSeconds', p_CacheTTLSeconds_651a0f94,
    'TimeoutMS', p_TimeoutMS_651a0f94,
    'MaxConcurrency', p_MaxConcurrency_651a0f94,
    'CodeLocked', p_CodeLocked_651a0f94,
    'CodeComments', p_CodeComments_651a0f94,
    'Libraries', p_Libraries_651a0f94
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_651a0f94, p_Name := p_Name_651a0f94, p_OperationKey := p_OperationKey_651a0f94, p_CategoryID := p_CategoryID_651a0f94, p_Description := p_Description_651a0f94, p_InputTypeName := p_InputTypeName_651a0f94, p_InputTypeDefinition := p_InputTypeDefinition_651a0f94, p_InputTypeIsArray := p_InputTypeIsArray_651a0f94, p_OutputTypeName := p_OutputTypeName_651a0f94, p_OutputTypeDefinition := p_OutputTypeDefinition_651a0f94, p_OutputTypeIsArray := p_OutputTypeIsArray_651a0f94, p_ExecutionMode := p_ExecutionMode_651a0f94, p_RequiredScope := p_RequiredScope_651a0f94, p_RequiresSystemUser := p_RequiresSystemUser_651a0f94, p_GenerationType := p_GenerationType_651a0f94, p_Code := p_Code_651a0f94, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_651a0f94, p_CodeApprovedByUserID := p_CodeApprovedByUserID_651a0f94, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_651a0f94, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_651a0f94, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_651a0f94, p_CacheTTLSeconds := p_CacheTTLSeconds_651a0f94, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_651a0f94, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_651a0f94, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_651a0f94, p_CodeComments := p_CodeComments_651a0f94, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_651a0f94, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_7353c339 UUID;
  p_Name_7353c339 VARCHAR(255);
  p_OperationKey_7353c339 VARCHAR(255);
  p_CategoryID_7353c339 UUID;
  p_Description_7353c339 TEXT;
  p_InputTypeName_7353c339 VARCHAR(255);
  p_InputTypeDefinition_7353c339 TEXT;
  p_InputTypeIsArray_7353c339 BOOLEAN;
  p_OutputTypeName_7353c339 VARCHAR(255);
  p_OutputTypeDefinition_7353c339 TEXT;
  p_OutputTypeIsArray_7353c339 BOOLEAN;
  p_ExecutionMode_7353c339 VARCHAR(20);
  p_RequiredScope_7353c339 VARCHAR(255);
  p_RequiresSystemUser_7353c339 BOOLEAN;
  p_GenerationType_7353c339 VARCHAR(20);
  p_Code_7353c339 TEXT;
  p_CodeApprovalStatus_7353c339 VARCHAR(20);
  p_CodeApprovedByUserID_7353c339 UUID;
  p_CodeApprovedAt_7353c339 TIMESTAMPTZ;
  p_ContractFingerprint_7353c339 VARCHAR(100);
  p_Status_7353c339 VARCHAR(20);
  p_CacheTTLSeconds_7353c339 INTEGER;
  p_TimeoutMS_7353c339 INTEGER;
  p_MaxConcurrency_7353c339 INTEGER;
  p_CodeLocked_7353c339 BOOLEAN;
  p_CodeComments_7353c339 TEXT;
  p_Libraries_7353c339 TEXT;
BEGIN
  p_ID_7353c339 := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A05';
  p_Name_7353c339 := 'Poll External Payments';
  p_OperationKey_7353c339 := 'Orders.PollExternalPayments';
  p_CategoryID_7353c339 := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B303';
  p_Description_7353c339 := 'Read receivable payments from each company''s external AR rail (Bill.com) since the stored watermark and capture every cleared payment exactly once through Orders.CapturePayment, fanned out to the orders its invoices belong to. Unknown statuses are held, unmatched invoices capture nothing, and reversals are flagged for a person. Poll-authoritative: Bill.com publishes no payment-received webhook.';
  p_InputTypeName_7353c339 := 'OrdersPollExternalPaymentsInput';
  p_InputTypeDefinition_7353c339 := '/**
 * Input for `Orders.PollExternalPayments`.
 *
 * Read receivable payments from every company''s external AR rail (Bill.com) since the last
 * watermark, and capture each CLEARED payment exactly once through `Orders.CapturePayment`, applied
 * to the orders its invoices belong to. Poll-authoritative: Bill.com publishes no payment-received
 * webhook (golive #148). Meant for a scheduled job through the `Orders: Poll External Payments` Action.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersPollExternalPaymentsInput {
    /** Poll one provider row only. Omit for every active rail provider. */
    PaymentProviderID?: string | null;
    /** Decide everything, write nothing — no payments, no dispositions, no watermark. */
    Preview?: boolean;
    /** Cap on payments considered per provider in one pass. Default 100. The remainder is read next pass. */
    MaxCount?: number;
    /** Override the stored watermark (ISO). For a first run or a deliberate re-read; dedupe by payment id makes re-reading safe. */
    SinceWatermark?: string | null;
}
';
  p_InputTypeIsArray_7353c339 := FALSE;
  p_OutputTypeName_7353c339 := 'OrdersPollExternalPaymentsOutput';
  p_OutputTypeDefinition_7353c339 := '/**
 * Output for `Orders.PollExternalPayments`.
 *
 * One outcome per payment considered. `ATTENTION` means the pass completed but left Unmatched or
 * ReversalNeeded rows a person must look at — reported as Success false so a job that notifies only
 * on failure tells somebody.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ExternalPaymentOutcome {
    PaymentProviderID: string;
    ExternalPaymentRef: string;
    Amount: number;
    ExternalStatus: string | null;
    Disposition: ''Captured'' | ''Held'' | ''Unmatched'' | ''Refused'' | ''Ignored'' | ''Reapplied'' | ''ReversalNeeded'';
    Reason: string;
    PaymentNumber?: string | null;
    PaymentHeaderID?: string | null;
}

export interface OrdersPollExternalPaymentsOutput {
    Success: boolean;
    Message?: string;
    ResultCode: ''COMPLETED'' | ''PREVIEWED'' | ''ATTENTION'' | ''NO_PROVIDERS'' | ''ERROR'';
    Captured: number;
    Held: number;
    Unmatched: number;
    /** Orders.CapturePayment refused the capture (split-company order, ambiguous payer, configuration). Counts as attention. */
    Refused: number;
    /** Captured, then re-applied to different invoices in Bill.com. The cash is right; the allocation here is not. */
    Reapplied: number;
    ReversalNeeded: number;
    Ignored: number;
    Outcomes: ExternalPaymentOutcome[];
    NewWatermarks: Array<{ PaymentProviderID: string; Watermark: string | null }>;
    PreviewedOnly: boolean;
}
';
  p_OutputTypeIsArray_7353c339 := FALSE;
  p_ExecutionMode_7353c339 := 'LongRunning';
  p_RequiredScope_7353c339 := 'orders:write';
  p_RequiresSystemUser_7353c339 := FALSE;
  p_GenerationType_7353c339 := 'Manual';
  p_CodeApprovalStatus_7353c339 := 'Approved';
  p_Status_7353c339 := 'Active';
  p_CodeLocked_7353c339 := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_7353c339 OR "OperationKey" = p_OperationKey_7353c339) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_7353c339,
    'Name', p_Name_7353c339,
    'OperationKey', p_OperationKey_7353c339,
    'CategoryID', p_CategoryID_7353c339,
    'Description', p_Description_7353c339,
    'InputTypeName', p_InputTypeName_7353c339,
    'InputTypeDefinition', p_InputTypeDefinition_7353c339,
    'InputTypeIsArray', p_InputTypeIsArray_7353c339,
    'OutputTypeName', p_OutputTypeName_7353c339,
    'OutputTypeDefinition', p_OutputTypeDefinition_7353c339,
    'OutputTypeIsArray', p_OutputTypeIsArray_7353c339,
    'ExecutionMode', p_ExecutionMode_7353c339,
    'RequiredScope', p_RequiredScope_7353c339,
    'RequiresSystemUser', p_RequiresSystemUser_7353c339,
    'GenerationType', p_GenerationType_7353c339,
    'Code', p_Code_7353c339,
    'CodeApprovalStatus', p_CodeApprovalStatus_7353c339,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_7353c339,
    'CodeApprovedAt', p_CodeApprovedAt_7353c339,
    'ContractFingerprint', p_ContractFingerprint_7353c339,
    'Status', p_Status_7353c339,
    'CacheTTLSeconds', p_CacheTTLSeconds_7353c339,
    'TimeoutMS', p_TimeoutMS_7353c339,
    'MaxConcurrency', p_MaxConcurrency_7353c339,
    'CodeLocked', p_CodeLocked_7353c339,
    'CodeComments', p_CodeComments_7353c339,
    'Libraries', p_Libraries_7353c339
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_7353c339, p_Name := p_Name_7353c339, p_OperationKey := p_OperationKey_7353c339, p_CategoryID := p_CategoryID_7353c339, p_Description := p_Description_7353c339, p_InputTypeName := p_InputTypeName_7353c339, p_InputTypeDefinition := p_InputTypeDefinition_7353c339, p_InputTypeIsArray := p_InputTypeIsArray_7353c339, p_OutputTypeName := p_OutputTypeName_7353c339, p_OutputTypeDefinition := p_OutputTypeDefinition_7353c339, p_OutputTypeIsArray := p_OutputTypeIsArray_7353c339, p_ExecutionMode := p_ExecutionMode_7353c339, p_RequiredScope := p_RequiredScope_7353c339, p_RequiresSystemUser := p_RequiresSystemUser_7353c339, p_GenerationType := p_GenerationType_7353c339, p_Code := p_Code_7353c339, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_7353c339, p_CodeApprovedByUserID := p_CodeApprovedByUserID_7353c339, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_7353c339, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_7353c339, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_7353c339, p_CacheTTLSeconds := p_CacheTTLSeconds_7353c339, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_7353c339, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_7353c339, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_7353c339, p_CodeComments := p_CodeComments_7353c339, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_7353c339, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_706be237 UUID;
  p_Name_706be237 VARCHAR(255);
  p_OperationKey_706be237 VARCHAR(255);
  p_CategoryID_706be237 UUID;
  p_Description_706be237 TEXT;
  p_InputTypeName_706be237 VARCHAR(255);
  p_InputTypeDefinition_706be237 TEXT;
  p_InputTypeIsArray_706be237 BOOLEAN;
  p_OutputTypeName_706be237 VARCHAR(255);
  p_OutputTypeDefinition_706be237 TEXT;
  p_OutputTypeIsArray_706be237 BOOLEAN;
  p_ExecutionMode_706be237 VARCHAR(20);
  p_RequiredScope_706be237 VARCHAR(255);
  p_RequiresSystemUser_706be237 BOOLEAN;
  p_GenerationType_706be237 VARCHAR(20);
  p_Code_706be237 TEXT;
  p_CodeApprovalStatus_706be237 VARCHAR(20);
  p_CodeApprovedByUserID_706be237 UUID;
  p_CodeApprovedAt_706be237 TIMESTAMPTZ;
  p_ContractFingerprint_706be237 VARCHAR(100);
  p_Status_706be237 VARCHAR(20);
  p_CacheTTLSeconds_706be237 INTEGER;
  p_TimeoutMS_706be237 INTEGER;
  p_MaxConcurrency_706be237 INTEGER;
  p_CodeLocked_706be237 BOOLEAN;
  p_CodeComments_706be237 TEXT;
  p_Libraries_706be237 TEXT;
BEGIN
  p_ID_706be237 := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A06';
  p_Name_706be237 := 'Adopt External Invoice';
  p_OperationKey_706be237 := 'Orders.AdoptExternalInvoice';
  p_CategoryID_706be237 := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B303';
  p_Description_706be237 := 'Attaches an invoice the rail already holds to a unit whose send was never confirmed. A timed-out send leaves the unit claimed on purpose — the rail may or may not have committed the invoice, and retrying blindly is how one billing unit becomes two invoices in a customer''s inbox. This is the half of the answer where the invoice IS there; re-issuing with AllowReissue is the half where it is not. Reads the invoice back and refuses if its total does not tie to the unit.';
  p_InputTypeName_706be237 := 'OrdersAdoptExternalInvoiceInput';
  p_InputTypeDefinition_706be237 := '/**
 * Input for `Orders.AdoptExternalInvoice`.
 *
 * Attach an invoice the rail ALREADY HOLDS to a unit whose send was never confirmed.
 *
 * WHY THIS EXISTS. A send that times out leaves the unit claimed (`Sending`) on purpose: the rail may
 * or may not have committed the invoice, and retrying blindly is how one billing unit becomes two
 * invoices in a customer''s inbox. Resolving that is a person''s job, and it has two answers. If the
 * rail has nothing, they re-issue with `AllowReissue`. If the rail HAS the invoice, they bring its
 * reference here — which, until this operation existed, could only be done by editing the row by hand.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersAdoptExternalInvoiceInput {
    /** The claimed (`Sending`) ExternalInvoice row to resolve. */
    ExternalInvoiceID: string;
    /** The rail''s own invoice id — Bill.com `00e…` — that this unit''s send actually produced. */
    ExternalInvoiceRef: string;
    /** Report what would happen and write nothing. */
    Preview?: boolean;
}
';
  p_InputTypeIsArray_706be237 := FALSE;
  p_OutputTypeName_706be237 := 'OrdersAdoptExternalInvoiceOutput';
  p_OutputTypeDefinition_706be237 := '/**
 * Output for `Orders.AdoptExternalInvoice`.
 *
 * `TIE_FAILED` is the important refusal: the reference the person supplied points at an invoice whose
 * total is not this unit''s amount, so adopting it would tie our receivable to the customer''s document
 * for a different figure. Refused rather than recorded.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export type OrdersAdoptExternalInvoiceResultCode =
    | ''ADOPTED''
    | ''PREVIEWED''
    | ''NOT_CLAIMED''
    | ''NOT_FOUND_ON_RAIL''
    | ''TIE_FAILED''
    | ''ALREADY_ADOPTED''
    | ''ERROR'';

export interface OrdersAdoptExternalInvoiceOutput {
    Success: boolean;
    Message?: string;
    ResultCode: OrdersAdoptExternalInvoiceResultCode;
    ExternalInvoiceID?: string | null;
    ExternalInvoiceRef?: string | null;
    DocumentNumber?: string | null;
    /** What the rail says this invoice totals, when it could be read. */
    ExternalTotal?: number | null;
    /** What the unit is worth here. The two must agree to the cent. */
    Amount?: number | null;
}
';
  p_OutputTypeIsArray_706be237 := FALSE;
  p_ExecutionMode_706be237 := 'Sync';
  p_RequiredScope_706be237 := 'orders:write';
  p_RequiresSystemUser_706be237 := FALSE;
  p_GenerationType_706be237 := 'Manual';
  p_CodeApprovalStatus_706be237 := 'Approved';
  p_Status_706be237 := 'Active';
  p_CodeLocked_706be237 := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_706be237 OR "OperationKey" = p_OperationKey_706be237) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_706be237,
    'Name', p_Name_706be237,
    'OperationKey', p_OperationKey_706be237,
    'CategoryID', p_CategoryID_706be237,
    'Description', p_Description_706be237,
    'InputTypeName', p_InputTypeName_706be237,
    'InputTypeDefinition', p_InputTypeDefinition_706be237,
    'InputTypeIsArray', p_InputTypeIsArray_706be237,
    'OutputTypeName', p_OutputTypeName_706be237,
    'OutputTypeDefinition', p_OutputTypeDefinition_706be237,
    'OutputTypeIsArray', p_OutputTypeIsArray_706be237,
    'ExecutionMode', p_ExecutionMode_706be237,
    'RequiredScope', p_RequiredScope_706be237,
    'RequiresSystemUser', p_RequiresSystemUser_706be237,
    'GenerationType', p_GenerationType_706be237,
    'Code', p_Code_706be237,
    'CodeApprovalStatus', p_CodeApprovalStatus_706be237,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_706be237,
    'CodeApprovedAt', p_CodeApprovedAt_706be237,
    'ContractFingerprint', p_ContractFingerprint_706be237,
    'Status', p_Status_706be237,
    'CacheTTLSeconds', p_CacheTTLSeconds_706be237,
    'TimeoutMS', p_TimeoutMS_706be237,
    'MaxConcurrency', p_MaxConcurrency_706be237,
    'CodeLocked', p_CodeLocked_706be237,
    'CodeComments', p_CodeComments_706be237,
    'Libraries', p_Libraries_706be237
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_706be237, p_Name := p_Name_706be237, p_OperationKey := p_OperationKey_706be237, p_CategoryID := p_CategoryID_706be237, p_Description := p_Description_706be237, p_InputTypeName := p_InputTypeName_706be237, p_InputTypeDefinition := p_InputTypeDefinition_706be237, p_InputTypeIsArray := p_InputTypeIsArray_706be237, p_OutputTypeName := p_OutputTypeName_706be237, p_OutputTypeDefinition := p_OutputTypeDefinition_706be237, p_OutputTypeIsArray := p_OutputTypeIsArray_706be237, p_ExecutionMode := p_ExecutionMode_706be237, p_RequiredScope := p_RequiredScope_706be237, p_RequiresSystemUser := p_RequiresSystemUser_706be237, p_GenerationType := p_GenerationType_706be237, p_Code := p_Code_706be237, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_706be237, p_CodeApprovedByUserID := p_CodeApprovedByUserID_706be237, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_706be237, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_706be237, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_706be237, p_CacheTTLSeconds := p_CacheTTLSeconds_706be237, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_706be237, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_706be237, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_706be237, p_CodeComments := p_CodeComments_706be237, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_706be237, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_0846fbbf UUID;
  p_Name_0846fbbf VARCHAR(255);
  p_OperationKey_0846fbbf VARCHAR(255);
  p_CategoryID_0846fbbf UUID;
  p_Description_0846fbbf TEXT;
  p_InputTypeName_0846fbbf VARCHAR(255);
  p_InputTypeDefinition_0846fbbf TEXT;
  p_InputTypeIsArray_0846fbbf BOOLEAN;
  p_OutputTypeName_0846fbbf VARCHAR(255);
  p_OutputTypeDefinition_0846fbbf TEXT;
  p_OutputTypeIsArray_0846fbbf BOOLEAN;
  p_ExecutionMode_0846fbbf VARCHAR(20);
  p_RequiredScope_0846fbbf VARCHAR(255);
  p_RequiresSystemUser_0846fbbf BOOLEAN;
  p_GenerationType_0846fbbf VARCHAR(20);
  p_Code_0846fbbf TEXT;
  p_CodeApprovalStatus_0846fbbf VARCHAR(20);
  p_CodeApprovedByUserID_0846fbbf UUID;
  p_CodeApprovedAt_0846fbbf TIMESTAMPTZ;
  p_ContractFingerprint_0846fbbf VARCHAR(100);
  p_Status_0846fbbf VARCHAR(20);
  p_CacheTTLSeconds_0846fbbf INTEGER;
  p_TimeoutMS_0846fbbf INTEGER;
  p_MaxConcurrency_0846fbbf INTEGER;
  p_CodeLocked_0846fbbf BOOLEAN;
  p_CodeComments_0846fbbf TEXT;
  p_Libraries_0846fbbf TEXT;
BEGIN
  p_ID_0846fbbf := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A02';
  p_Name_0846fbbf := 'Cancel External Invoice';
  p_OperationKey_0846fbbf := 'Orders.CancelExternalInvoice';
  p_CategoryID_0846fbbf := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B303';
  p_Description_0846fbbf := 'Withdraw an unpaid invoice from the external rail (Bill.com archives it). Blocked when any payment is applied to the unit here or visible on the rail. No accounting event; the unit reads as unsent again and can be re-issued deliberately.';
  p_InputTypeName_0846fbbf := 'OrdersCancelExternalInvoiceInput';
  p_InputTypeDefinition_0846fbbf := '/**
 * Input for `Orders.CancelExternalInvoice`.
 *
 * Withdraw an UNPAID invoice from the external rail (Bill.com archives it). Blocked when any payment
 * has been applied to the unit here, or when the rail shows money applied that has not been polled
 * yet — a paid invoice follows the refund path, not this one (golive #147).
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersCancelExternalInvoiceInput {
    /** The Sent ExternalInvoice row to withdraw. */
    ExternalInvoiceID: string;
    /** Why, in the person''s words. Recorded on the row. */
    Reason: string;
}
';
  p_InputTypeIsArray_0846fbbf := FALSE;
  p_OutputTypeName_0846fbbf := 'OrdersCancelExternalInvoiceOutput';
  p_OutputTypeDefinition_0846fbbf := '/**
 * Output for `Orders.CancelExternalInvoice`.
 *
 * Cancellation is an invoice-lifecycle act, not an accounting event: no journal entry, no change to
 * the order or the instalment. The instalment''s SentAt returns to NULL so it reads as unsent again.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export type OrdersCancelExternalInvoiceResultCode =
    | ''CANCELED''
    | ''NOT_SENT''
    | ''HAS_PAYMENT''
    | ''PAYMENT_PENDING_ON_RAIL''
    | ''RAIL_REFUSED''
    | ''ERROR'';

export interface OrdersCancelExternalInvoiceOutput {
    Success: boolean;
    Message?: string;
    ResultCode: OrdersCancelExternalInvoiceResultCode;
    ExternalInvoiceID?: string | null;
    CanceledAt?: string | null;
}
';
  p_OutputTypeIsArray_0846fbbf := FALSE;
  p_ExecutionMode_0846fbbf := 'Sync';
  p_RequiredScope_0846fbbf := 'orders:write';
  p_RequiresSystemUser_0846fbbf := FALSE;
  p_GenerationType_0846fbbf := 'Manual';
  p_CodeApprovalStatus_0846fbbf := 'Approved';
  p_Status_0846fbbf := 'Active';
  p_CodeLocked_0846fbbf := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_0846fbbf OR "OperationKey" = p_OperationKey_0846fbbf) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_0846fbbf,
    'Name', p_Name_0846fbbf,
    'OperationKey', p_OperationKey_0846fbbf,
    'CategoryID', p_CategoryID_0846fbbf,
    'Description', p_Description_0846fbbf,
    'InputTypeName', p_InputTypeName_0846fbbf,
    'InputTypeDefinition', p_InputTypeDefinition_0846fbbf,
    'InputTypeIsArray', p_InputTypeIsArray_0846fbbf,
    'OutputTypeName', p_OutputTypeName_0846fbbf,
    'OutputTypeDefinition', p_OutputTypeDefinition_0846fbbf,
    'OutputTypeIsArray', p_OutputTypeIsArray_0846fbbf,
    'ExecutionMode', p_ExecutionMode_0846fbbf,
    'RequiredScope', p_RequiredScope_0846fbbf,
    'RequiresSystemUser', p_RequiresSystemUser_0846fbbf,
    'GenerationType', p_GenerationType_0846fbbf,
    'Code', p_Code_0846fbbf,
    'CodeApprovalStatus', p_CodeApprovalStatus_0846fbbf,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_0846fbbf,
    'CodeApprovedAt', p_CodeApprovedAt_0846fbbf,
    'ContractFingerprint', p_ContractFingerprint_0846fbbf,
    'Status', p_Status_0846fbbf,
    'CacheTTLSeconds', p_CacheTTLSeconds_0846fbbf,
    'TimeoutMS', p_TimeoutMS_0846fbbf,
    'MaxConcurrency', p_MaxConcurrency_0846fbbf,
    'CodeLocked', p_CodeLocked_0846fbbf,
    'CodeComments', p_CodeComments_0846fbbf,
    'Libraries', p_Libraries_0846fbbf
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_0846fbbf, p_Name := p_Name_0846fbbf, p_OperationKey := p_OperationKey_0846fbbf, p_CategoryID := p_CategoryID_0846fbbf, p_Description := p_Description_0846fbbf, p_InputTypeName := p_InputTypeName_0846fbbf, p_InputTypeDefinition := p_InputTypeDefinition_0846fbbf, p_InputTypeIsArray := p_InputTypeIsArray_0846fbbf, p_OutputTypeName := p_OutputTypeName_0846fbbf, p_OutputTypeDefinition := p_OutputTypeDefinition_0846fbbf, p_OutputTypeIsArray := p_OutputTypeIsArray_0846fbbf, p_ExecutionMode := p_ExecutionMode_0846fbbf, p_RequiredScope := p_RequiredScope_0846fbbf, p_RequiresSystemUser := p_RequiresSystemUser_0846fbbf, p_GenerationType := p_GenerationType_0846fbbf, p_Code := p_Code_0846fbbf, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_0846fbbf, p_CodeApprovedByUserID := p_CodeApprovedByUserID_0846fbbf, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_0846fbbf, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_0846fbbf, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_0846fbbf, p_CacheTTLSeconds := p_CacheTTLSeconds_0846fbbf, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_0846fbbf, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_0846fbbf, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_0846fbbf, p_CodeComments := p_CodeComments_0846fbbf, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_0846fbbf, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_b63188fb UUID;
  p_Name_b63188fb VARCHAR(255);
  p_OperationKey_b63188fb VARCHAR(255);
  p_CategoryID_b63188fb UUID;
  p_Description_b63188fb TEXT;
  p_InputTypeName_b63188fb VARCHAR(255);
  p_InputTypeDefinition_b63188fb TEXT;
  p_InputTypeIsArray_b63188fb BOOLEAN;
  p_OutputTypeName_b63188fb VARCHAR(255);
  p_OutputTypeDefinition_b63188fb TEXT;
  p_OutputTypeIsArray_b63188fb BOOLEAN;
  p_ExecutionMode_b63188fb VARCHAR(20);
  p_RequiredScope_b63188fb VARCHAR(255);
  p_RequiresSystemUser_b63188fb BOOLEAN;
  p_GenerationType_b63188fb VARCHAR(20);
  p_Code_b63188fb TEXT;
  p_CodeApprovalStatus_b63188fb VARCHAR(20);
  p_CodeApprovedByUserID_b63188fb UUID;
  p_CodeApprovedAt_b63188fb TIMESTAMPTZ;
  p_ContractFingerprint_b63188fb VARCHAR(100);
  p_Status_b63188fb VARCHAR(20);
  p_CacheTTLSeconds_b63188fb INTEGER;
  p_TimeoutMS_b63188fb INTEGER;
  p_MaxConcurrency_b63188fb INTEGER;
  p_CodeLocked_b63188fb BOOLEAN;
  p_CodeComments_b63188fb TEXT;
  p_Libraries_b63188fb TEXT;
BEGIN
  p_ID_b63188fb := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A03';
  p_Name_b63188fb := 'Get External Invoicing Worklist';
  p_OperationKey_b63188fb := 'Orders.GetExternalInvoicingWorklist';
  p_CategoryID_b63188fb := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B305';
  p_Description_b63188fb := 'Billing units that are invoiceable on a company''s external rail and unsent — Confirmed schedule-less orders with a balance and no rail history, Invoiced instalments with SentAt NULL — plus failed and in-flight sends on request. Companies without an active rail never appear.';
  p_InputTypeName_b63188fb := 'OrdersGetExternalInvoicingWorklistInput';
  p_InputTypeDefinition_b63188fb := '/**
 * Input for `Orders.GetExternalInvoicingWorklist`.
 *
 * Every billing unit that is invoiceable on a company''s external rail and has not been sent — a
 * Confirmed schedule-less order with a balance and no rail history, or an Invoiced instalment with
 * SentAt NULL — plus, on request, the units whose last send failed. Companies without an active rail
 * never appear.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersGetExternalInvoicingWorklistInput {
    /** Restrict to these selling companies. Omit for every company with an active rail. */
    CompanyIDs?: string[];
    /** Cap on rows. Default 200. Truncation is reported, never silent. */
    MaxCount?: number;
    /** Also list units whose last send failed (State ''Failed'') and stuck sends (State ''InFlight''). */
    IncludeFailed?: boolean;
}
';
  p_InputTypeIsArray_b63188fb := FALSE;
  p_OutputTypeName_b63188fb := 'OrdersGetExternalInvoicingWorklistOutput';
  p_OutputTypeDefinition_b63188fb := '/**
 * Output for `Orders.GetExternalInvoicingWorklist`.
 *
 * Each row carries enough to decide and to act — the unit key is what `Orders.IssueExternalInvoice`
 * takes — without a second round trip.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ExternalInvoicingWorklistRow {
    OrderHeaderID: string;
    OrderNumber: string;
    CompanyID: string;
    CompanyName: string;
    /** Null for an order billed as a whole. */
    OrderHeaderPaymentScheduleID: string | null;
    InstallmentNumber: number | null;
    /** The number the rail invoice will carry. */
    DocumentNumber: string;
    Amount: number;
    DueDate: string | null;
    CustomerName: string;
    /** Unsent: never attempted. Failed: last send refused. InFlight: a Sending row with no rail reference. */
    State: ''Unsent'' | ''Failed'' | ''InFlight'';
    /** The ExternalInvoice row behind a Failed or InFlight state. */
    ExternalInvoiceID: string | null;
    LastError: string | null;
    /** When the unit became invoiceable (ConfirmedAt or InvoicedAt), ISO. */
    SinceAt: string | null;
}

export interface OrdersGetExternalInvoicingWorklistOutput {
    Success: boolean;
    Message?: string;
    Rows: ExternalInvoicingWorklistRow[];
    RowCount: number;
    /** True when MaxCount clipped the result. */
    Truncated: boolean;
}
';
  p_OutputTypeIsArray_b63188fb := FALSE;
  p_ExecutionMode_b63188fb := 'Sync';
  p_RequiredScope_b63188fb := 'orders:read';
  p_RequiresSystemUser_b63188fb := FALSE;
  p_GenerationType_b63188fb := 'Manual';
  p_CodeApprovalStatus_b63188fb := 'Approved';
  p_Status_b63188fb := 'Active';
  p_CodeLocked_b63188fb := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_b63188fb OR "OperationKey" = p_OperationKey_b63188fb) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_b63188fb,
    'Name', p_Name_b63188fb,
    'OperationKey', p_OperationKey_b63188fb,
    'CategoryID', p_CategoryID_b63188fb,
    'Description', p_Description_b63188fb,
    'InputTypeName', p_InputTypeName_b63188fb,
    'InputTypeDefinition', p_InputTypeDefinition_b63188fb,
    'InputTypeIsArray', p_InputTypeIsArray_b63188fb,
    'OutputTypeName', p_OutputTypeName_b63188fb,
    'OutputTypeDefinition', p_OutputTypeDefinition_b63188fb,
    'OutputTypeIsArray', p_OutputTypeIsArray_b63188fb,
    'ExecutionMode', p_ExecutionMode_b63188fb,
    'RequiredScope', p_RequiredScope_b63188fb,
    'RequiresSystemUser', p_RequiresSystemUser_b63188fb,
    'GenerationType', p_GenerationType_b63188fb,
    'Code', p_Code_b63188fb,
    'CodeApprovalStatus', p_CodeApprovalStatus_b63188fb,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_b63188fb,
    'CodeApprovedAt', p_CodeApprovedAt_b63188fb,
    'ContractFingerprint', p_ContractFingerprint_b63188fb,
    'Status', p_Status_b63188fb,
    'CacheTTLSeconds', p_CacheTTLSeconds_b63188fb,
    'TimeoutMS', p_TimeoutMS_b63188fb,
    'MaxConcurrency', p_MaxConcurrency_b63188fb,
    'CodeLocked', p_CodeLocked_b63188fb,
    'CodeComments', p_CodeComments_b63188fb,
    'Libraries', p_Libraries_b63188fb
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_b63188fb, p_Name := p_Name_b63188fb, p_OperationKey := p_OperationKey_b63188fb, p_CategoryID := p_CategoryID_b63188fb, p_Description := p_Description_b63188fb, p_InputTypeName := p_InputTypeName_b63188fb, p_InputTypeDefinition := p_InputTypeDefinition_b63188fb, p_InputTypeIsArray := p_InputTypeIsArray_b63188fb, p_OutputTypeName := p_OutputTypeName_b63188fb, p_OutputTypeDefinition := p_OutputTypeDefinition_b63188fb, p_OutputTypeIsArray := p_OutputTypeIsArray_b63188fb, p_ExecutionMode := p_ExecutionMode_b63188fb, p_RequiredScope := p_RequiredScope_b63188fb, p_RequiresSystemUser := p_RequiresSystemUser_b63188fb, p_GenerationType := p_GenerationType_b63188fb, p_Code := p_Code_b63188fb, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_b63188fb, p_CodeApprovedByUserID := p_CodeApprovedByUserID_b63188fb, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_b63188fb, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_b63188fb, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_b63188fb, p_CacheTTLSeconds := p_CacheTTLSeconds_b63188fb, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_b63188fb, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_b63188fb, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_b63188fb, p_CodeComments := p_CodeComments_b63188fb, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_b63188fb, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Remote Operations (core SP call only)
DO $mj$
DECLARE
  p_ID_ef03a5f4 UUID;
  p_Name_ef03a5f4 VARCHAR(255);
  p_OperationKey_ef03a5f4 VARCHAR(255);
  p_CategoryID_ef03a5f4 UUID;
  p_Description_ef03a5f4 TEXT;
  p_InputTypeName_ef03a5f4 VARCHAR(255);
  p_InputTypeDefinition_ef03a5f4 TEXT;
  p_InputTypeIsArray_ef03a5f4 BOOLEAN;
  p_OutputTypeName_ef03a5f4 VARCHAR(255);
  p_OutputTypeDefinition_ef03a5f4 TEXT;
  p_OutputTypeIsArray_ef03a5f4 BOOLEAN;
  p_ExecutionMode_ef03a5f4 VARCHAR(20);
  p_RequiredScope_ef03a5f4 VARCHAR(255);
  p_RequiresSystemUser_ef03a5f4 BOOLEAN;
  p_GenerationType_ef03a5f4 VARCHAR(20);
  p_Code_ef03a5f4 TEXT;
  p_CodeApprovalStatus_ef03a5f4 VARCHAR(20);
  p_CodeApprovedByUserID_ef03a5f4 UUID;
  p_CodeApprovedAt_ef03a5f4 TIMESTAMPTZ;
  p_ContractFingerprint_ef03a5f4 VARCHAR(100);
  p_Status_ef03a5f4 VARCHAR(20);
  p_CacheTTLSeconds_ef03a5f4 INTEGER;
  p_TimeoutMS_ef03a5f4 INTEGER;
  p_MaxConcurrency_ef03a5f4 INTEGER;
  p_CodeLocked_ef03a5f4 BOOLEAN;
  p_CodeComments_ef03a5f4 TEXT;
  p_Libraries_ef03a5f4 TEXT;
BEGIN
  p_ID_ef03a5f4 := 'A7F3C2D1-9B4E-4C61-8D2A-5E1F7B3C9A01';
  p_Name_ef03a5f4 := 'Issue External Invoice';
  p_OperationKey_ef03a5f4 := 'Orders.IssueExternalInvoice';
  p_CategoryID_ef03a5f4 := 'B1C4E2A0-6F3D-4A18-9E52-7C0D5A81B303';
  p_Description_ef03a5f4 := 'Create one billing unit''s invoice on the company''s external AR rail (Bill.com): a Confirmed order billed as a whole, per selling company, or one Invoiced instalment. Idempotent per unit — a unit already on the rail returns its existing reference. Records the rail''s invoice id on ExternalInvoice (authoritative) and on the instalment row; never touches Balance, PaymentStatus or the ledger.';
  p_InputTypeName_ef03a5f4 := 'OrdersIssueExternalInvoiceInput';
  p_InputTypeDefinition_ef03a5f4 := '/**
 * Input for `Orders.IssueExternalInvoice`.
 *
 * One BILLING UNIT → one invoice on the company''s external AR rail (Bill.com). A unit is an order
 * billed as a whole for one selling company, or one Invoiced instalment of an order billed on a
 * schedule. The operation is idempotent per unit: a second call for a unit that is already on the
 * rail returns the existing reference and changes nothing.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface OrdersIssueExternalInvoiceInput {
    /** The order the unit bills. */
    OrderHeaderID: string;
    /**
     * The selling company of the document. Optional when the order sells for exactly one company or
     * when an instalment is named (the instalment carries its company). Required for a schedule-less
     * order that sells for several companies.
     */
    CompanyID?: string | null;
    /** The Invoiced instalment to send, for an order billed on a schedule. Omit for an order billed as a whole. */
    OrderHeaderPaymentScheduleID?: string | null;
    /** Build and return the payload without contacting the rail or writing anything. */
    Preview?: boolean;
    /**
     * Send a unit whose previous rail invoice was cancelled or whose send failed permanently.
     * Re-issuing is a deliberate human act (design D-B7); the sweep never sets this for a cancelled unit.
     */
    AllowReissue?: boolean;
}
';
  p_InputTypeIsArray_ef03a5f4 := FALSE;
  p_OutputTypeName_ef03a5f4 := 'OrdersIssueExternalInvoiceOutput';
  p_OutputTypeDefinition_ef03a5f4 := '/**
 * Output for `Orders.IssueExternalInvoice`.
 *
 * `ResultCode` says what happened in a word the UI and the sweep can branch on; `Message` says it in
 * a sentence a person can act on. Issuance never changes the order''s Balance or PaymentStatus and
 * books no journal entry — payment is a separate event (golive #146).
 *
 * NO import statements — definitions are emitted verbatim.
 */
export type OrdersIssueExternalInvoiceResultCode =
    | ''SENT''
    | ''ALREADY_SENT''
    | ''PREVIEWED''
    | ''NO_RAIL''
    | ''IN_FLIGHT''
    | ''HAS_HISTORY''
    | ''NOT_CONFIRMED''
    | ''NAME_THE_INSTALMENT''
    | ''NAME_THE_COMPANY''
    | ''INSTALMENT_NOT_INVOICED''
    | ''NO_CUSTOMER_EMAIL''
    | ''TIE_FAILED''
    | ''PART_PAID''
    | ''NOT_INVOICEABLE''
    | ''RAIL_REFUSED''
    /** The rail call did not complete; the invoice may or may not exist there. The claim is kept. */
    | ''UNCERTAIN''
    | ''ERROR'';

export interface OrdersIssueExternalInvoiceOutput {
    Success: boolean;
    Message?: string;
    ResultCode: OrdersIssueExternalInvoiceResultCode;
    /** The ExternalInvoice row (Sent, Failed, or the pre-existing Sent row on ALREADY_SENT). */
    ExternalInvoiceID?: string | null;
    /** The rail''s invoice id (Bill.com `00e…`). */
    ExternalInvoiceRef?: string | null;
    /** The rail''s customer id the invoice was issued to (Bill.com `0cu…`). */
    ExternalCustomerRef?: string | null;
    /** Our frozen document number, which is the rail''s invoice number. */
    DocumentNumber?: string | null;
    Amount?: number | null;
    DueDate?: string | null;
    SentAt?: string | null;
    /** On PREVIEWED: what would have been sent. */
    Payload?: unknown;
}
';
  p_OutputTypeIsArray_ef03a5f4 := FALSE;
  p_ExecutionMode_ef03a5f4 := 'Sync';
  p_RequiredScope_ef03a5f4 := 'orders:write';
  p_RequiresSystemUser_ef03a5f4 := FALSE;
  p_GenerationType_ef03a5f4 := 'Manual';
  p_CodeApprovalStatus_ef03a5f4 := 'Approved';
  p_Status_ef03a5f4 := 'Active';
  p_CodeLocked_ef03a5f4 := FALSE;
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation"
               WHERE "ID" = p_ID_ef03a5f4 OR "OperationKey" = p_OperationKey_ef03a5f4) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateRemoteOperation'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_data := jsonb_build_object(
    'ID', p_ID_ef03a5f4,
    'Name', p_Name_ef03a5f4,
    'OperationKey', p_OperationKey_ef03a5f4,
    'CategoryID', p_CategoryID_ef03a5f4,
    'Description', p_Description_ef03a5f4,
    'InputTypeName', p_InputTypeName_ef03a5f4,
    'InputTypeDefinition', p_InputTypeDefinition_ef03a5f4,
    'InputTypeIsArray', p_InputTypeIsArray_ef03a5f4,
    'OutputTypeName', p_OutputTypeName_ef03a5f4,
    'OutputTypeDefinition', p_OutputTypeDefinition_ef03a5f4,
    'OutputTypeIsArray', p_OutputTypeIsArray_ef03a5f4,
    'ExecutionMode', p_ExecutionMode_ef03a5f4,
    'RequiredScope', p_RequiredScope_ef03a5f4,
    'RequiresSystemUser', p_RequiresSystemUser_ef03a5f4,
    'GenerationType', p_GenerationType_ef03a5f4,
    'Code', p_Code_ef03a5f4,
    'CodeApprovalStatus', p_CodeApprovalStatus_ef03a5f4,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_ef03a5f4,
    'CodeApprovedAt', p_CodeApprovedAt_ef03a5f4,
    'ContractFingerprint', p_ContractFingerprint_ef03a5f4,
    'Status', p_Status_ef03a5f4,
    'CacheTTLSeconds', p_CacheTTLSeconds_ef03a5f4,
    'TimeoutMS', p_TimeoutMS_ef03a5f4,
    'MaxConcurrency', p_MaxConcurrency_ef03a5f4,
    'CodeLocked', p_CodeLocked_ef03a5f4,
    'CodeComments', p_CodeComments_ef03a5f4,
    'Libraries', p_Libraries_ef03a5f4
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateRemoteOperation"(p_ID := p_ID_ef03a5f4, p_Name := p_Name_ef03a5f4, p_OperationKey := p_OperationKey_ef03a5f4, p_CategoryID := p_CategoryID_ef03a5f4, p_Description := p_Description_ef03a5f4, p_InputTypeName := p_InputTypeName_ef03a5f4, p_InputTypeDefinition := p_InputTypeDefinition_ef03a5f4, p_InputTypeIsArray := p_InputTypeIsArray_ef03a5f4, p_OutputTypeName := p_OutputTypeName_ef03a5f4, p_OutputTypeDefinition := p_OutputTypeDefinition_ef03a5f4, p_OutputTypeIsArray := p_OutputTypeIsArray_ef03a5f4, p_ExecutionMode := p_ExecutionMode_ef03a5f4, p_RequiredScope := p_RequiredScope_ef03a5f4, p_RequiresSystemUser := p_RequiresSystemUser_ef03a5f4, p_GenerationType := p_GenerationType_ef03a5f4, p_Code := p_Code_ef03a5f4, p_Code_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_ef03a5f4, p_CodeApprovedByUserID := p_CodeApprovedByUserID_ef03a5f4, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_ef03a5f4, p_CodeApprovedAt_Clear := TRUE, p_ContractFingerprint := p_ContractFingerprint_ef03a5f4, p_ContractFingerprint_Clear := TRUE, p_Status := p_Status_ef03a5f4, p_CacheTTLSeconds := p_CacheTTLSeconds_ef03a5f4, p_CacheTTLSeconds_Clear := TRUE, p_TimeoutMS := p_TimeoutMS_ef03a5f4, p_TimeoutMS_Clear := TRUE, p_MaxConcurrency := p_MaxConcurrency_ef03a5f4, p_MaxConcurrency_Clear := TRUE, p_CodeLocked := p_CodeLocked_ef03a5f4, p_CodeComments := p_CodeComments_ef03a5f4, p_CodeComments_Clear := TRUE, p_Libraries := p_Libraries_ef03a5f4, p_Libraries_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Actions (core SP call only)
DO $mj$
DECLARE
  p_ID_447e032f UUID;
  p_CategoryID_447e032f UUID;
  p_Name_447e032f VARCHAR(425);
  p_Description_447e032f TEXT;
  p_Type_447e032f VARCHAR(20);
  p_UserPrompt_447e032f TEXT;
  p_UserComments_447e032f TEXT;
  p_Code_447e032f TEXT;
  p_CodeComments_447e032f TEXT;
  p_CodeApprovalStatus_447e032f VARCHAR(20);
  p_CodeApprovalComments_447e032f TEXT;
  p_CodeApprovedByUserID_447e032f UUID;
  p_CodeApprovedAt_447e032f TIMESTAMPTZ;
  p_CodeLocked_447e032f BOOLEAN;
  p_ForceCodeGeneration_447e032f BOOLEAN;
  p_RetentionPeriod_447e032f INTEGER;
  p_Status_447e032f VARCHAR(20);
  p_DriverClass_447e032f VARCHAR(255);
  p_ParentID_447e032f UUID;
  p_IconClass_447e032f VARCHAR(100);
  p_DefaultCompactPromptID_447e032f UUID;
  p_Config_447e032f TEXT;
  p_RuntimeActionConfiguration_447e032f TEXT;
  p_MaxExecutionTimeMS_447e032f INTEGER;
  p_CreatedByAgentID_447e032f UUID;
BEGIN
  p_ID_447e032f := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B01';
  p_CategoryID_447e032f := '359F5241-25D1-4949-A74F-C20CA3EECC3A';
  p_Name_447e032f := 'Send External Invoices';
  p_Description_447e032f := 'Work the external invoicing worklist: every billing unit that is invoiceable on its company''s Bill.com rail and not yet sent is created there through Orders.IssueExternalInvoice. Runs the Orders.SendExternalInvoices operation, which carries the selection, the idempotency guard and the tie check — this Action only reads parameters and reports the result. Preview lists what would be sent and sends nothing.';
  p_Type_447e032f := 'Custom';
  p_UserPrompt_447e032f := 'Send the invoices that are due to Bill.com, or preview what would be sent.';
  p_CodeApprovalStatus_447e032f := 'Approved';
  p_CodeLocked_447e032f := FALSE;
  p_ForceCodeGeneration_447e032f := FALSE;
  p_Status_447e032f := 'Active';
  p_DriverClass_447e032f := 'Orders.SendExternalInvoices';
  p_IconClass_447e032f := 'fa-solid fa-file-invoice-dollar';
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action"
               WHERE "ID" = p_ID_447e032f OR "DriverClass" = p_DriverClass_447e032f) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateAction'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateAction"(p_data := jsonb_build_object(
    'ID', p_ID_447e032f,
    'CategoryID', p_CategoryID_447e032f,
    'Name', p_Name_447e032f,
    'Description', p_Description_447e032f,
    'Type', p_Type_447e032f,
    'UserPrompt', p_UserPrompt_447e032f,
    'UserComments', p_UserComments_447e032f,
    'Code', p_Code_447e032f,
    'CodeComments', p_CodeComments_447e032f,
    'CodeApprovalStatus', p_CodeApprovalStatus_447e032f,
    'CodeApprovalComments', p_CodeApprovalComments_447e032f,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_447e032f,
    'CodeApprovedAt', p_CodeApprovedAt_447e032f,
    'CodeLocked', p_CodeLocked_447e032f,
    'ForceCodeGeneration', p_ForceCodeGeneration_447e032f,
    'RetentionPeriod', p_RetentionPeriod_447e032f,
    'Status', p_Status_447e032f,
    'DriverClass', p_DriverClass_447e032f,
    'ParentID', p_ParentID_447e032f,
    'IconClass', p_IconClass_447e032f,
    'DefaultCompactPromptID', p_DefaultCompactPromptID_447e032f,
    'Config', p_Config_447e032f,
    'RuntimeActionConfiguration', p_RuntimeActionConfiguration_447e032f,
    'MaxExecutionTimeMS', p_MaxExecutionTimeMS_447e032f,
    'CreatedByAgentID', p_CreatedByAgentID_447e032f
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateAction"(p_ID := p_ID_447e032f, p_CategoryID := p_CategoryID_447e032f, p_Name := p_Name_447e032f, p_Description := p_Description_447e032f, p_Type := p_Type_447e032f, p_UserPrompt := p_UserPrompt_447e032f, p_UserComments := p_UserComments_447e032f, p_UserComments_Clear := TRUE, p_Code := p_Code_447e032f, p_Code_Clear := TRUE, p_CodeComments := p_CodeComments_447e032f, p_CodeComments_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_447e032f, p_CodeApprovalComments := p_CodeApprovalComments_447e032f, p_CodeApprovalComments_Clear := TRUE, p_CodeApprovedByUserID := p_CodeApprovedByUserID_447e032f, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_447e032f, p_CodeApprovedAt_Clear := TRUE, p_CodeLocked := p_CodeLocked_447e032f, p_ForceCodeGeneration := p_ForceCodeGeneration_447e032f, p_RetentionPeriod := p_RetentionPeriod_447e032f, p_RetentionPeriod_Clear := TRUE, p_Status := p_Status_447e032f, p_DriverClass := p_DriverClass_447e032f, p_ParentID := p_ParentID_447e032f, p_ParentID_Clear := TRUE, p_IconClass := p_IconClass_447e032f, p_DefaultCompactPromptID := p_DefaultCompactPromptID_447e032f, p_DefaultCompactPromptID_Clear := TRUE, p_Config := p_Config_447e032f, p_Config_Clear := TRUE, p_RuntimeActionConfiguration := p_RuntimeActionConfiguration_447e032f, p_RuntimeActionConfiguration_Clear := TRUE, p_MaxExecutionTimeMS := p_MaxExecutionTimeMS_447e032f, p_MaxExecutionTimeMS_Clear := TRUE, p_CreatedByAgentID := p_CreatedByAgentID_447e032f, p_CreatedByAgentID_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Actions (core SP call only)
DO $mj$
DECLARE
  p_ID_9ef6f7d2 UUID;
  p_CategoryID_9ef6f7d2 UUID;
  p_Name_9ef6f7d2 VARCHAR(425);
  p_Description_9ef6f7d2 TEXT;
  p_Type_9ef6f7d2 VARCHAR(20);
  p_UserPrompt_9ef6f7d2 TEXT;
  p_UserComments_9ef6f7d2 TEXT;
  p_Code_9ef6f7d2 TEXT;
  p_CodeComments_9ef6f7d2 TEXT;
  p_CodeApprovalStatus_9ef6f7d2 VARCHAR(20);
  p_CodeApprovalComments_9ef6f7d2 TEXT;
  p_CodeApprovedByUserID_9ef6f7d2 UUID;
  p_CodeApprovedAt_9ef6f7d2 TIMESTAMPTZ;
  p_CodeLocked_9ef6f7d2 BOOLEAN;
  p_ForceCodeGeneration_9ef6f7d2 BOOLEAN;
  p_RetentionPeriod_9ef6f7d2 INTEGER;
  p_Status_9ef6f7d2 VARCHAR(20);
  p_DriverClass_9ef6f7d2 VARCHAR(255);
  p_ParentID_9ef6f7d2 UUID;
  p_IconClass_9ef6f7d2 VARCHAR(100);
  p_DefaultCompactPromptID_9ef6f7d2 UUID;
  p_Config_9ef6f7d2 TEXT;
  p_RuntimeActionConfiguration_9ef6f7d2 TEXT;
  p_MaxExecutionTimeMS_9ef6f7d2 INTEGER;
  p_CreatedByAgentID_9ef6f7d2 UUID;
BEGIN
  p_ID_9ef6f7d2 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B11';
  p_CategoryID_9ef6f7d2 := '359F5241-25D1-4949-A74F-C20CA3EECC3A';
  p_Name_9ef6f7d2 := 'Poll External Payments';
  p_Description_9ef6f7d2 := 'Read receivable payments from each company''s Bill.com rail since the stored watermark and capture every cleared payment exactly once through Orders.CapturePayment, applied to the orders its invoices belong to. Runs the Orders.PollExternalPayments operation — this Action only reads parameters and reports the result. Preview decides everything and writes nothing. A pass that leaves unmatched or reversed payments for a person reports failure so the job notifies.';
  p_Type_9ef6f7d2 := 'Custom';
  p_UserPrompt_9ef6f7d2 := 'Poll Bill.com for cleared customer payments and record them, or preview what would be recorded.';
  p_CodeApprovalStatus_9ef6f7d2 := 'Approved';
  p_CodeLocked_9ef6f7d2 := FALSE;
  p_ForceCodeGeneration_9ef6f7d2 := FALSE;
  p_Status_9ef6f7d2 := 'Active';
  p_DriverClass_9ef6f7d2 := 'Orders.PollExternalPayments';
  p_IconClass_9ef6f7d2 := 'fa-solid fa-money-bill-transfer';
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action"
               WHERE "ID" = p_ID_9ef6f7d2 OR "DriverClass" = p_DriverClass_9ef6f7d2) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateAction'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateAction"(p_data := jsonb_build_object(
    'ID', p_ID_9ef6f7d2,
    'CategoryID', p_CategoryID_9ef6f7d2,
    'Name', p_Name_9ef6f7d2,
    'Description', p_Description_9ef6f7d2,
    'Type', p_Type_9ef6f7d2,
    'UserPrompt', p_UserPrompt_9ef6f7d2,
    'UserComments', p_UserComments_9ef6f7d2,
    'Code', p_Code_9ef6f7d2,
    'CodeComments', p_CodeComments_9ef6f7d2,
    'CodeApprovalStatus', p_CodeApprovalStatus_9ef6f7d2,
    'CodeApprovalComments', p_CodeApprovalComments_9ef6f7d2,
    'CodeApprovedByUserID', p_CodeApprovedByUserID_9ef6f7d2,
    'CodeApprovedAt', p_CodeApprovedAt_9ef6f7d2,
    'CodeLocked', p_CodeLocked_9ef6f7d2,
    'ForceCodeGeneration', p_ForceCodeGeneration_9ef6f7d2,
    'RetentionPeriod', p_RetentionPeriod_9ef6f7d2,
    'Status', p_Status_9ef6f7d2,
    'DriverClass', p_DriverClass_9ef6f7d2,
    'ParentID', p_ParentID_9ef6f7d2,
    'IconClass', p_IconClass_9ef6f7d2,
    'DefaultCompactPromptID', p_DefaultCompactPromptID_9ef6f7d2,
    'Config', p_Config_9ef6f7d2,
    'RuntimeActionConfiguration', p_RuntimeActionConfiguration_9ef6f7d2,
    'MaxExecutionTimeMS', p_MaxExecutionTimeMS_9ef6f7d2,
    'CreatedByAgentID', p_CreatedByAgentID_9ef6f7d2
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateAction"(p_ID := p_ID_9ef6f7d2, p_CategoryID := p_CategoryID_9ef6f7d2, p_Name := p_Name_9ef6f7d2, p_Description := p_Description_9ef6f7d2, p_Type := p_Type_9ef6f7d2, p_UserPrompt := p_UserPrompt_9ef6f7d2, p_UserComments := p_UserComments_9ef6f7d2, p_UserComments_Clear := TRUE, p_Code := p_Code_9ef6f7d2, p_Code_Clear := TRUE, p_CodeComments := p_CodeComments_9ef6f7d2, p_CodeComments_Clear := TRUE, p_CodeApprovalStatus := p_CodeApprovalStatus_9ef6f7d2, p_CodeApprovalComments := p_CodeApprovalComments_9ef6f7d2, p_CodeApprovalComments_Clear := TRUE, p_CodeApprovedByUserID := p_CodeApprovedByUserID_9ef6f7d2, p_CodeApprovedByUserID_Clear := TRUE, p_CodeApprovedAt := p_CodeApprovedAt_9ef6f7d2, p_CodeApprovedAt_Clear := TRUE, p_CodeLocked := p_CodeLocked_9ef6f7d2, p_ForceCodeGeneration := p_ForceCodeGeneration_9ef6f7d2, p_RetentionPeriod := p_RetentionPeriod_9ef6f7d2, p_RetentionPeriod_Clear := TRUE, p_Status := p_Status_9ef6f7d2, p_DriverClass := p_DriverClass_9ef6f7d2, p_ParentID := p_ParentID_9ef6f7d2, p_ParentID_Clear := TRUE, p_IconClass := p_IconClass_9ef6f7d2, p_DefaultCompactPromptID := p_DefaultCompactPromptID_9ef6f7d2, p_DefaultCompactPromptID_Clear := TRUE, p_Config := p_Config_9ef6f7d2, p_Config_Clear := TRUE, p_RuntimeActionConfiguration := p_RuntimeActionConfiguration_9ef6f7d2, p_RuntimeActionConfiguration_Clear := TRUE, p_MaxExecutionTimeMS := p_MaxExecutionTimeMS_9ef6f7d2, p_MaxExecutionTimeMS_Clear := TRUE, p_CreatedByAgentID := p_CreatedByAgentID_9ef6f7d2, p_CreatedByAgentID_Clear := TRUE);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_3b12e494 UUID;
  p_ActionID_3b12e494 UUID;
  p_Name_3b12e494 VARCHAR(255);
  p_DefaultValue_3b12e494 TEXT;
  p_Type_3b12e494 CHAR(10);
  p_ValueType_3b12e494 VARCHAR(30);
  p_IsArray_3b12e494 BOOLEAN;
  p_Description_3b12e494 TEXT;
  p_IsRequired_3b12e494 BOOLEAN;
  p_MediaModality_3b12e494 VARCHAR(20);
  p_LogValue_3b12e494 BOOLEAN;
BEGIN
  p_ID_3b12e494 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B02';
  p_ActionID_3b12e494 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_3b12e494 := 'CompanyIDs';
  p_Type_3b12e494 := 'Input';
  p_ValueType_3b12e494 := 'Scalar';
  p_IsArray_3b12e494 := FALSE;
  p_Description_3b12e494 := 'Restrict the sweep to these selling companies (comma-separated IDs). Omit for every company with an active Bill.com provider row. A value that is not a list of IDs is refused.';
  p_IsRequired_3b12e494 := FALSE;
  p_LogValue_3b12e494 := TRUE;
  IF p_ActionID_3b12e494 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_3b12e494 OR ("Name" = p_Name_3b12e494 AND "ActionID" = p_ActionID_3b12e494)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_3b12e494,
    'ActionID', p_ActionID_3b12e494,
    'Name', p_Name_3b12e494,
    'DefaultValue', p_DefaultValue_3b12e494,
    'Type', p_Type_3b12e494,
    'ValueType', p_ValueType_3b12e494,
    'IsArray', p_IsArray_3b12e494,
    'Description', p_Description_3b12e494,
    'IsRequired', p_IsRequired_3b12e494,
    'MediaModality', p_MediaModality_3b12e494,
    'LogValue', p_LogValue_3b12e494
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_3b12e494, p_ActionID := p_ActionID_3b12e494, p_Name := p_Name_3b12e494, p_DefaultValue := p_DefaultValue_3b12e494, p_DefaultValue_Clear := TRUE, p_Type := p_Type_3b12e494, p_ValueType := p_ValueType_3b12e494, p_IsArray := p_IsArray_3b12e494, p_Description := p_Description_3b12e494, p_IsRequired := p_IsRequired_3b12e494, p_MediaModality := p_MediaModality_3b12e494, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_3b12e494);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_41e24314 UUID;
  p_ActionID_41e24314 UUID;
  p_Name_41e24314 VARCHAR(255);
  p_DefaultValue_41e24314 TEXT;
  p_Type_41e24314 CHAR(10);
  p_ValueType_41e24314 VARCHAR(30);
  p_IsArray_41e24314 BOOLEAN;
  p_Description_41e24314 TEXT;
  p_IsRequired_41e24314 BOOLEAN;
  p_MediaModality_41e24314 VARCHAR(20);
  p_LogValue_41e24314 BOOLEAN;
BEGIN
  p_ID_41e24314 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B03';
  p_ActionID_41e24314 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_41e24314 := 'MaxCount';
  p_Type_41e24314 := 'Input';
  p_ValueType_41e24314 := 'Scalar';
  p_IsArray_41e24314 := FALSE;
  p_Description_41e24314 := 'Cap on units sent in one pass, and on the units a preview lists, so the list confirmed at the go-live gate is the pass that follows it. The first-run safety valve: a mis-configuration invoices this many customers, not the book. Default 25. A value that is not a whole number of at least 1 is refused, never dropped: a dropped cap is no cap.';
  p_IsRequired_41e24314 := FALSE;
  p_LogValue_41e24314 := TRUE;
  IF p_ActionID_41e24314 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_41e24314 OR ("Name" = p_Name_41e24314 AND "ActionID" = p_ActionID_41e24314)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_41e24314,
    'ActionID', p_ActionID_41e24314,
    'Name', p_Name_41e24314,
    'DefaultValue', p_DefaultValue_41e24314,
    'Type', p_Type_41e24314,
    'ValueType', p_ValueType_41e24314,
    'IsArray', p_IsArray_41e24314,
    'Description', p_Description_41e24314,
    'IsRequired', p_IsRequired_41e24314,
    'MediaModality', p_MediaModality_41e24314,
    'LogValue', p_LogValue_41e24314
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_41e24314, p_ActionID := p_ActionID_41e24314, p_Name := p_Name_41e24314, p_DefaultValue := p_DefaultValue_41e24314, p_DefaultValue_Clear := TRUE, p_Type := p_Type_41e24314, p_ValueType := p_ValueType_41e24314, p_IsArray := p_IsArray_41e24314, p_Description := p_Description_41e24314, p_IsRequired := p_IsRequired_41e24314, p_MediaModality := p_MediaModality_41e24314, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_41e24314);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_9b9db7da UUID;
  p_ActionID_9b9db7da UUID;
  p_Name_9b9db7da VARCHAR(255);
  p_DefaultValue_9b9db7da TEXT;
  p_Type_9b9db7da CHAR(10);
  p_ValueType_9b9db7da VARCHAR(30);
  p_IsArray_9b9db7da BOOLEAN;
  p_Description_9b9db7da TEXT;
  p_IsRequired_9b9db7da BOOLEAN;
  p_MediaModality_9b9db7da VARCHAR(20);
  p_LogValue_9b9db7da BOOLEAN;
BEGIN
  p_ID_9b9db7da := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B04';
  p_ActionID_9b9db7da := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_9b9db7da := 'Preview';
  p_Type_9b9db7da := 'Input';
  p_ValueType_9b9db7da := 'Scalar';
  p_IsArray_9b9db7da := FALSE;
  p_Description_9b9db7da := 'True lists what WOULD be sent and sends nothing; false (the default) sends. A value that is neither is refused rather than guessed — the wrong guess sends customers invoices. A scheduler stores params as text, so "false" arrives as a string and is read as false, not as a truthy value.';
  p_IsRequired_9b9db7da := FALSE;
  p_LogValue_9b9db7da := TRUE;
  IF p_ActionID_9b9db7da IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_9b9db7da OR ("Name" = p_Name_9b9db7da AND "ActionID" = p_ActionID_9b9db7da)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_9b9db7da,
    'ActionID', p_ActionID_9b9db7da,
    'Name', p_Name_9b9db7da,
    'DefaultValue', p_DefaultValue_9b9db7da,
    'Type', p_Type_9b9db7da,
    'ValueType', p_ValueType_9b9db7da,
    'IsArray', p_IsArray_9b9db7da,
    'Description', p_Description_9b9db7da,
    'IsRequired', p_IsRequired_9b9db7da,
    'MediaModality', p_MediaModality_9b9db7da,
    'LogValue', p_LogValue_9b9db7da
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_9b9db7da, p_ActionID := p_ActionID_9b9db7da, p_Name := p_Name_9b9db7da, p_DefaultValue := p_DefaultValue_9b9db7da, p_DefaultValue_Clear := TRUE, p_Type := p_Type_9b9db7da, p_ValueType := p_ValueType_9b9db7da, p_IsArray := p_IsArray_9b9db7da, p_Description := p_Description_9b9db7da, p_IsRequired := p_IsRequired_9b9db7da, p_MediaModality := p_MediaModality_9b9db7da, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_9b9db7da);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_aa3cedfd UUID;
  p_ActionID_aa3cedfd UUID;
  p_Name_aa3cedfd VARCHAR(255);
  p_DefaultValue_aa3cedfd TEXT;
  p_Type_aa3cedfd CHAR(10);
  p_ValueType_aa3cedfd VARCHAR(30);
  p_IsArray_aa3cedfd BOOLEAN;
  p_Description_aa3cedfd TEXT;
  p_IsRequired_aa3cedfd BOOLEAN;
  p_MediaModality_aa3cedfd VARCHAR(20);
  p_LogValue_aa3cedfd BOOLEAN;
BEGIN
  p_ID_aa3cedfd := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B05';
  p_ActionID_aa3cedfd := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_aa3cedfd := 'RetryTransientFailures';
  p_Type_aa3cedfd := 'Input';
  p_ValueType_aa3cedfd := 'Scalar';
  p_IsArray_aa3cedfd := FALSE;
  p_Description_aa3cedfd := 'True (the default) also retries units whose last send failed for a transient reason — a timeout, a 5xx, a lost session. Permanent failures (a customer with no email) are never retried; they wait in the Bill.com queue for a person.';
  p_IsRequired_aa3cedfd := FALSE;
  p_LogValue_aa3cedfd := TRUE;
  IF p_ActionID_aa3cedfd IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_aa3cedfd OR ("Name" = p_Name_aa3cedfd AND "ActionID" = p_ActionID_aa3cedfd)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_aa3cedfd,
    'ActionID', p_ActionID_aa3cedfd,
    'Name', p_Name_aa3cedfd,
    'DefaultValue', p_DefaultValue_aa3cedfd,
    'Type', p_Type_aa3cedfd,
    'ValueType', p_ValueType_aa3cedfd,
    'IsArray', p_IsArray_aa3cedfd,
    'Description', p_Description_aa3cedfd,
    'IsRequired', p_IsRequired_aa3cedfd,
    'MediaModality', p_MediaModality_aa3cedfd,
    'LogValue', p_LogValue_aa3cedfd
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_aa3cedfd, p_ActionID := p_ActionID_aa3cedfd, p_Name := p_Name_aa3cedfd, p_DefaultValue := p_DefaultValue_aa3cedfd, p_DefaultValue_Clear := TRUE, p_Type := p_Type_aa3cedfd, p_ValueType := p_ValueType_aa3cedfd, p_IsArray := p_IsArray_aa3cedfd, p_Description := p_Description_aa3cedfd, p_IsRequired := p_IsRequired_aa3cedfd, p_MediaModality := p_MediaModality_aa3cedfd, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_aa3cedfd);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_fa166649 UUID;
  p_ActionID_fa166649 UUID;
  p_Name_fa166649 VARCHAR(255);
  p_DefaultValue_fa166649 TEXT;
  p_Type_fa166649 CHAR(10);
  p_ValueType_fa166649 VARCHAR(30);
  p_IsArray_fa166649 BOOLEAN;
  p_Description_fa166649 TEXT;
  p_IsRequired_fa166649 BOOLEAN;
  p_MediaModality_fa166649 VARCHAR(20);
  p_LogValue_fa166649 BOOLEAN;
BEGIN
  p_ID_fa166649 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B06';
  p_ActionID_fa166649 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_fa166649 := 'Sent';
  p_Type_fa166649 := 'Output';
  p_ValueType_fa166649 := 'Scalar';
  p_IsArray_fa166649 := FALSE;
  p_Description_fa166649 := 'Units created on the rail this pass (or that would be, on a preview).';
  p_IsRequired_fa166649 := FALSE;
  p_LogValue_fa166649 := TRUE;
  IF p_ActionID_fa166649 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_fa166649 OR ("Name" = p_Name_fa166649 AND "ActionID" = p_ActionID_fa166649)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_fa166649,
    'ActionID', p_ActionID_fa166649,
    'Name', p_Name_fa166649,
    'DefaultValue', p_DefaultValue_fa166649,
    'Type', p_Type_fa166649,
    'ValueType', p_ValueType_fa166649,
    'IsArray', p_IsArray_fa166649,
    'Description', p_Description_fa166649,
    'IsRequired', p_IsRequired_fa166649,
    'MediaModality', p_MediaModality_fa166649,
    'LogValue', p_LogValue_fa166649
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_fa166649, p_ActionID := p_ActionID_fa166649, p_Name := p_Name_fa166649, p_DefaultValue := p_DefaultValue_fa166649, p_DefaultValue_Clear := TRUE, p_Type := p_Type_fa166649, p_ValueType := p_ValueType_fa166649, p_IsArray := p_IsArray_fa166649, p_Description := p_Description_fa166649, p_IsRequired := p_IsRequired_fa166649, p_MediaModality := p_MediaModality_fa166649, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_fa166649);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_4f18ffa7 UUID;
  p_ActionID_4f18ffa7 UUID;
  p_Name_4f18ffa7 VARCHAR(255);
  p_DefaultValue_4f18ffa7 TEXT;
  p_Type_4f18ffa7 CHAR(10);
  p_ValueType_4f18ffa7 VARCHAR(30);
  p_IsArray_4f18ffa7 BOOLEAN;
  p_Description_4f18ffa7 TEXT;
  p_IsRequired_4f18ffa7 BOOLEAN;
  p_MediaModality_4f18ffa7 VARCHAR(20);
  p_LogValue_4f18ffa7 BOOLEAN;
BEGIN
  p_ID_4f18ffa7 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B07';
  p_ActionID_4f18ffa7 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_4f18ffa7 := 'Failed';
  p_Type_4f18ffa7 := 'Output';
  p_ValueType_4f18ffa7 := 'Scalar';
  p_IsArray_4f18ffa7 := FALSE;
  p_Description_4f18ffa7 := 'Units the rail or the tie check refused; each reason is on Results.';
  p_IsRequired_4f18ffa7 := FALSE;
  p_LogValue_4f18ffa7 := TRUE;
  IF p_ActionID_4f18ffa7 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_4f18ffa7 OR ("Name" = p_Name_4f18ffa7 AND "ActionID" = p_ActionID_4f18ffa7)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_4f18ffa7,
    'ActionID', p_ActionID_4f18ffa7,
    'Name', p_Name_4f18ffa7,
    'DefaultValue', p_DefaultValue_4f18ffa7,
    'Type', p_Type_4f18ffa7,
    'ValueType', p_ValueType_4f18ffa7,
    'IsArray', p_IsArray_4f18ffa7,
    'Description', p_Description_4f18ffa7,
    'IsRequired', p_IsRequired_4f18ffa7,
    'MediaModality', p_MediaModality_4f18ffa7,
    'LogValue', p_LogValue_4f18ffa7
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_4f18ffa7, p_ActionID := p_ActionID_4f18ffa7, p_Name := p_Name_4f18ffa7, p_DefaultValue := p_DefaultValue_4f18ffa7, p_DefaultValue_Clear := TRUE, p_Type := p_Type_4f18ffa7, p_ValueType := p_ValueType_4f18ffa7, p_IsArray := p_IsArray_4f18ffa7, p_Description := p_Description_4f18ffa7, p_IsRequired := p_IsRequired_4f18ffa7, p_MediaModality := p_MediaModality_4f18ffa7, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_4f18ffa7);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_a02de50d UUID;
  p_ActionID_a02de50d UUID;
  p_Name_a02de50d VARCHAR(255);
  p_DefaultValue_a02de50d TEXT;
  p_Type_a02de50d CHAR(10);
  p_ValueType_a02de50d VARCHAR(30);
  p_IsArray_a02de50d BOOLEAN;
  p_Description_a02de50d TEXT;
  p_IsRequired_a02de50d BOOLEAN;
  p_MediaModality_a02de50d VARCHAR(20);
  p_LogValue_a02de50d BOOLEAN;
BEGIN
  p_ID_a02de50d := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B08';
  p_ActionID_a02de50d := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_a02de50d := 'Skipped';
  p_Type_a02de50d := 'Output';
  p_ValueType_a02de50d := 'Scalar';
  p_IsArray_a02de50d := FALSE;
  p_Description_a02de50d := 'Units beyond MaxCount, in flight, or permanent failures. Not lost — still due next pass or waiting for a person.';
  p_IsRequired_a02de50d := FALSE;
  p_LogValue_a02de50d := TRUE;
  IF p_ActionID_a02de50d IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_a02de50d OR ("Name" = p_Name_a02de50d AND "ActionID" = p_ActionID_a02de50d)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_a02de50d,
    'ActionID', p_ActionID_a02de50d,
    'Name', p_Name_a02de50d,
    'DefaultValue', p_DefaultValue_a02de50d,
    'Type', p_Type_a02de50d,
    'ValueType', p_ValueType_a02de50d,
    'IsArray', p_IsArray_a02de50d,
    'Description', p_Description_a02de50d,
    'IsRequired', p_IsRequired_a02de50d,
    'MediaModality', p_MediaModality_a02de50d,
    'LogValue', p_LogValue_a02de50d
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_a02de50d, p_ActionID := p_ActionID_a02de50d, p_Name := p_Name_a02de50d, p_DefaultValue := p_DefaultValue_a02de50d, p_DefaultValue_Clear := TRUE, p_Type := p_Type_a02de50d, p_ValueType := p_ValueType_a02de50d, p_IsArray := p_IsArray_a02de50d, p_Description := p_Description_a02de50d, p_IsRequired := p_IsRequired_a02de50d, p_MediaModality := p_MediaModality_a02de50d, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_a02de50d);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_d481808b UUID;
  p_ActionID_d481808b UUID;
  p_Name_d481808b VARCHAR(255);
  p_DefaultValue_d481808b TEXT;
  p_Type_d481808b CHAR(10);
  p_ValueType_d481808b VARCHAR(30);
  p_IsArray_d481808b BOOLEAN;
  p_Description_d481808b TEXT;
  p_IsRequired_d481808b BOOLEAN;
  p_MediaModality_d481808b VARCHAR(20);
  p_LogValue_d481808b BOOLEAN;
BEGIN
  p_ID_d481808b := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B09';
  p_ActionID_d481808b := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_d481808b := 'Results';
  p_Type_d481808b := 'Output';
  p_ValueType_d481808b := 'Simple Object';
  p_IsArray_d481808b := TRUE;
  p_Description_d481808b := 'Every unit considered, with its outcome. The deliverable of a preview run — stored on the ScheduledJobRun, where the person confirming the list reads it.';
  p_IsRequired_d481808b := FALSE;
  p_LogValue_d481808b := TRUE;
  IF p_ActionID_d481808b IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_d481808b OR ("Name" = p_Name_d481808b AND "ActionID" = p_ActionID_d481808b)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_d481808b,
    'ActionID', p_ActionID_d481808b,
    'Name', p_Name_d481808b,
    'DefaultValue', p_DefaultValue_d481808b,
    'Type', p_Type_d481808b,
    'ValueType', p_ValueType_d481808b,
    'IsArray', p_IsArray_d481808b,
    'Description', p_Description_d481808b,
    'IsRequired', p_IsRequired_d481808b,
    'MediaModality', p_MediaModality_d481808b,
    'LogValue', p_LogValue_d481808b
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_d481808b, p_ActionID := p_ActionID_d481808b, p_Name := p_Name_d481808b, p_DefaultValue := p_DefaultValue_d481808b, p_DefaultValue_Clear := TRUE, p_Type := p_Type_d481808b, p_ValueType := p_ValueType_d481808b, p_IsArray := p_IsArray_d481808b, p_Description := p_Description_d481808b, p_IsRequired := p_IsRequired_d481808b, p_MediaModality := p_MediaModality_d481808b, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_d481808b);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_d350b71a UUID;
  p_ActionID_d350b71a UUID;
  p_Name_d350b71a VARCHAR(255);
  p_DefaultValue_d350b71a TEXT;
  p_Type_d350b71a CHAR(10);
  p_ValueType_d350b71a VARCHAR(30);
  p_IsArray_d350b71a BOOLEAN;
  p_Description_d350b71a TEXT;
  p_IsRequired_d350b71a BOOLEAN;
  p_MediaModality_d350b71a VARCHAR(20);
  p_LogValue_d350b71a BOOLEAN;
BEGIN
  p_ID_d350b71a := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B0A';
  p_ActionID_d350b71a := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.SendExternalInvoices' LIMIT 1);
  p_Name_d350b71a := 'PreviewedOnly';
  p_Type_d350b71a := 'Output';
  p_ValueType_d350b71a := 'Scalar';
  p_IsArray_d350b71a := FALSE;
  p_Description_d350b71a := 'True when this pass was a rehearsal. Deliberately not named Preview, so the input''s record survives.';
  p_IsRequired_d350b71a := FALSE;
  p_LogValue_d350b71a := TRUE;
  IF p_ActionID_d350b71a IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_d350b71a OR ("Name" = p_Name_d350b71a AND "ActionID" = p_ActionID_d350b71a)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_d350b71a,
    'ActionID', p_ActionID_d350b71a,
    'Name', p_Name_d350b71a,
    'DefaultValue', p_DefaultValue_d350b71a,
    'Type', p_Type_d350b71a,
    'ValueType', p_ValueType_d350b71a,
    'IsArray', p_IsArray_d350b71a,
    'Description', p_Description_d350b71a,
    'IsRequired', p_IsRequired_d350b71a,
    'MediaModality', p_MediaModality_d350b71a,
    'LogValue', p_LogValue_d350b71a
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_d350b71a, p_ActionID := p_ActionID_d350b71a, p_Name := p_Name_d350b71a, p_DefaultValue := p_DefaultValue_d350b71a, p_DefaultValue_Clear := TRUE, p_Type := p_Type_d350b71a, p_ValueType := p_ValueType_d350b71a, p_IsArray := p_IsArray_d350b71a, p_Description := p_Description_d350b71a, p_IsRequired := p_IsRequired_d350b71a, p_MediaModality := p_MediaModality_d350b71a, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_d350b71a);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_b747276b UUID;
  p_ActionID_b747276b UUID;
  p_Name_b747276b VARCHAR(255);
  p_DefaultValue_b747276b TEXT;
  p_Type_b747276b CHAR(10);
  p_ValueType_b747276b VARCHAR(30);
  p_IsArray_b747276b BOOLEAN;
  p_Description_b747276b TEXT;
  p_IsRequired_b747276b BOOLEAN;
  p_MediaModality_b747276b VARCHAR(20);
  p_LogValue_b747276b BOOLEAN;
BEGIN
  p_ID_b747276b := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B12';
  p_ActionID_b747276b := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_b747276b := 'PaymentProviderID';
  p_Type_b747276b := 'Input';
  p_ValueType_b747276b := 'Scalar';
  p_IsArray_b747276b := FALSE;
  p_Description_b747276b := 'Poll one provider row (one company''s Bill.com organisation) only. Omit for every active one.';
  p_IsRequired_b747276b := FALSE;
  p_LogValue_b747276b := TRUE;
  IF p_ActionID_b747276b IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_b747276b OR ("Name" = p_Name_b747276b AND "ActionID" = p_ActionID_b747276b)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_b747276b,
    'ActionID', p_ActionID_b747276b,
    'Name', p_Name_b747276b,
    'DefaultValue', p_DefaultValue_b747276b,
    'Type', p_Type_b747276b,
    'ValueType', p_ValueType_b747276b,
    'IsArray', p_IsArray_b747276b,
    'Description', p_Description_b747276b,
    'IsRequired', p_IsRequired_b747276b,
    'MediaModality', p_MediaModality_b747276b,
    'LogValue', p_LogValue_b747276b
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_b747276b, p_ActionID := p_ActionID_b747276b, p_Name := p_Name_b747276b, p_DefaultValue := p_DefaultValue_b747276b, p_DefaultValue_Clear := TRUE, p_Type := p_Type_b747276b, p_ValueType := p_ValueType_b747276b, p_IsArray := p_IsArray_b747276b, p_Description := p_Description_b747276b, p_IsRequired := p_IsRequired_b747276b, p_MediaModality := p_MediaModality_b747276b, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_b747276b);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_e2cab210 UUID;
  p_ActionID_e2cab210 UUID;
  p_Name_e2cab210 VARCHAR(255);
  p_DefaultValue_e2cab210 TEXT;
  p_Type_e2cab210 CHAR(10);
  p_ValueType_e2cab210 VARCHAR(30);
  p_IsArray_e2cab210 BOOLEAN;
  p_Description_e2cab210 TEXT;
  p_IsRequired_e2cab210 BOOLEAN;
  p_MediaModality_e2cab210 VARCHAR(20);
  p_LogValue_e2cab210 BOOLEAN;
BEGIN
  p_ID_e2cab210 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B13';
  p_ActionID_e2cab210 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_e2cab210 := 'Preview';
  p_Type_e2cab210 := 'Input';
  p_ValueType_e2cab210 := 'Scalar';
  p_IsArray_e2cab210 := FALSE;
  p_Description_e2cab210 := 'True decides every payment and writes nothing — no Payment rows, no dispositions, no watermark. False (the default) records. A value that is neither is refused rather than guessed. A scheduler stores params as text, so "false" arrives as a string and is read as false.';
  p_IsRequired_e2cab210 := FALSE;
  p_LogValue_e2cab210 := TRUE;
  IF p_ActionID_e2cab210 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_e2cab210 OR ("Name" = p_Name_e2cab210 AND "ActionID" = p_ActionID_e2cab210)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_e2cab210,
    'ActionID', p_ActionID_e2cab210,
    'Name', p_Name_e2cab210,
    'DefaultValue', p_DefaultValue_e2cab210,
    'Type', p_Type_e2cab210,
    'ValueType', p_ValueType_e2cab210,
    'IsArray', p_IsArray_e2cab210,
    'Description', p_Description_e2cab210,
    'IsRequired', p_IsRequired_e2cab210,
    'MediaModality', p_MediaModality_e2cab210,
    'LogValue', p_LogValue_e2cab210
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_e2cab210, p_ActionID := p_ActionID_e2cab210, p_Name := p_Name_e2cab210, p_DefaultValue := p_DefaultValue_e2cab210, p_DefaultValue_Clear := TRUE, p_Type := p_Type_e2cab210, p_ValueType := p_ValueType_e2cab210, p_IsArray := p_IsArray_e2cab210, p_Description := p_Description_e2cab210, p_IsRequired := p_IsRequired_e2cab210, p_MediaModality := p_MediaModality_e2cab210, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_e2cab210);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_49f4a9ff UUID;
  p_ActionID_49f4a9ff UUID;
  p_Name_49f4a9ff VARCHAR(255);
  p_DefaultValue_49f4a9ff TEXT;
  p_Type_49f4a9ff CHAR(10);
  p_ValueType_49f4a9ff VARCHAR(30);
  p_IsArray_49f4a9ff BOOLEAN;
  p_Description_49f4a9ff TEXT;
  p_IsRequired_49f4a9ff BOOLEAN;
  p_MediaModality_49f4a9ff VARCHAR(20);
  p_LogValue_49f4a9ff BOOLEAN;
BEGIN
  p_ID_49f4a9ff := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B14';
  p_ActionID_49f4a9ff := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_49f4a9ff := 'MaxCount';
  p_Type_49f4a9ff := 'Input';
  p_ValueType_49f4a9ff := 'Scalar';
  p_IsArray_49f4a9ff := FALSE;
  p_Description_49f4a9ff := 'Cap on payments considered per provider in one pass. Default 100. The remainder is read next pass (the watermark does not advance past a capped pass). A value that is not a whole number of at least 1 is refused.';
  p_IsRequired_49f4a9ff := FALSE;
  p_LogValue_49f4a9ff := TRUE;
  IF p_ActionID_49f4a9ff IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_49f4a9ff OR ("Name" = p_Name_49f4a9ff AND "ActionID" = p_ActionID_49f4a9ff)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_49f4a9ff,
    'ActionID', p_ActionID_49f4a9ff,
    'Name', p_Name_49f4a9ff,
    'DefaultValue', p_DefaultValue_49f4a9ff,
    'Type', p_Type_49f4a9ff,
    'ValueType', p_ValueType_49f4a9ff,
    'IsArray', p_IsArray_49f4a9ff,
    'Description', p_Description_49f4a9ff,
    'IsRequired', p_IsRequired_49f4a9ff,
    'MediaModality', p_MediaModality_49f4a9ff,
    'LogValue', p_LogValue_49f4a9ff
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_49f4a9ff, p_ActionID := p_ActionID_49f4a9ff, p_Name := p_Name_49f4a9ff, p_DefaultValue := p_DefaultValue_49f4a9ff, p_DefaultValue_Clear := TRUE, p_Type := p_Type_49f4a9ff, p_ValueType := p_ValueType_49f4a9ff, p_IsArray := p_IsArray_49f4a9ff, p_Description := p_Description_49f4a9ff, p_IsRequired := p_IsRequired_49f4a9ff, p_MediaModality := p_MediaModality_49f4a9ff, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_49f4a9ff);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_52702443 UUID;
  p_ActionID_52702443 UUID;
  p_Name_52702443 VARCHAR(255);
  p_DefaultValue_52702443 TEXT;
  p_Type_52702443 CHAR(10);
  p_ValueType_52702443 VARCHAR(30);
  p_IsArray_52702443 BOOLEAN;
  p_Description_52702443 TEXT;
  p_IsRequired_52702443 BOOLEAN;
  p_MediaModality_52702443 VARCHAR(20);
  p_LogValue_52702443 BOOLEAN;
BEGIN
  p_ID_52702443 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B15';
  p_ActionID_52702443 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_52702443 := 'SinceWatermark';
  p_Type_52702443 := 'Input';
  p_ValueType_52702443 := 'Scalar';
  p_IsArray_52702443 := FALSE;
  p_Description_52702443 := 'Override the stored watermark (ISO 8601) for a first run or a deliberate re-read. Safe: dedupe is by Bill.com payment id and by PaymentHeader.IdempotencyKey. An unreadable value is refused.';
  p_IsRequired_52702443 := FALSE;
  p_LogValue_52702443 := TRUE;
  IF p_ActionID_52702443 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_52702443 OR ("Name" = p_Name_52702443 AND "ActionID" = p_ActionID_52702443)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_52702443,
    'ActionID', p_ActionID_52702443,
    'Name', p_Name_52702443,
    'DefaultValue', p_DefaultValue_52702443,
    'Type', p_Type_52702443,
    'ValueType', p_ValueType_52702443,
    'IsArray', p_IsArray_52702443,
    'Description', p_Description_52702443,
    'IsRequired', p_IsRequired_52702443,
    'MediaModality', p_MediaModality_52702443,
    'LogValue', p_LogValue_52702443
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_52702443, p_ActionID := p_ActionID_52702443, p_Name := p_Name_52702443, p_DefaultValue := p_DefaultValue_52702443, p_DefaultValue_Clear := TRUE, p_Type := p_Type_52702443, p_ValueType := p_ValueType_52702443, p_IsArray := p_IsArray_52702443, p_Description := p_Description_52702443, p_IsRequired := p_IsRequired_52702443, p_MediaModality := p_MediaModality_52702443, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_52702443);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_fe7eb7a5 UUID;
  p_ActionID_fe7eb7a5 UUID;
  p_Name_fe7eb7a5 VARCHAR(255);
  p_DefaultValue_fe7eb7a5 TEXT;
  p_Type_fe7eb7a5 CHAR(10);
  p_ValueType_fe7eb7a5 VARCHAR(30);
  p_IsArray_fe7eb7a5 BOOLEAN;
  p_Description_fe7eb7a5 TEXT;
  p_IsRequired_fe7eb7a5 BOOLEAN;
  p_MediaModality_fe7eb7a5 VARCHAR(20);
  p_LogValue_fe7eb7a5 BOOLEAN;
BEGIN
  p_ID_fe7eb7a5 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B16';
  p_ActionID_fe7eb7a5 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_fe7eb7a5 := 'Captured';
  p_Type_fe7eb7a5 := 'Output';
  p_ValueType_fe7eb7a5 := 'Scalar';
  p_IsArray_fe7eb7a5 := FALSE;
  p_Description_fe7eb7a5 := 'Payments recorded this pass.';
  p_IsRequired_fe7eb7a5 := FALSE;
  p_LogValue_fe7eb7a5 := TRUE;
  IF p_ActionID_fe7eb7a5 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_fe7eb7a5 OR ("Name" = p_Name_fe7eb7a5 AND "ActionID" = p_ActionID_fe7eb7a5)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_fe7eb7a5,
    'ActionID', p_ActionID_fe7eb7a5,
    'Name', p_Name_fe7eb7a5,
    'DefaultValue', p_DefaultValue_fe7eb7a5,
    'Type', p_Type_fe7eb7a5,
    'ValueType', p_ValueType_fe7eb7a5,
    'IsArray', p_IsArray_fe7eb7a5,
    'Description', p_Description_fe7eb7a5,
    'IsRequired', p_IsRequired_fe7eb7a5,
    'MediaModality', p_MediaModality_fe7eb7a5,
    'LogValue', p_LogValue_fe7eb7a5
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_fe7eb7a5, p_ActionID := p_ActionID_fe7eb7a5, p_Name := p_Name_fe7eb7a5, p_DefaultValue := p_DefaultValue_fe7eb7a5, p_DefaultValue_Clear := TRUE, p_Type := p_Type_fe7eb7a5, p_ValueType := p_ValueType_fe7eb7a5, p_IsArray := p_IsArray_fe7eb7a5, p_Description := p_Description_fe7eb7a5, p_IsRequired := p_IsRequired_fe7eb7a5, p_MediaModality := p_MediaModality_fe7eb7a5, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_fe7eb7a5);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_58f9540c UUID;
  p_ActionID_58f9540c UUID;
  p_Name_58f9540c VARCHAR(255);
  p_DefaultValue_58f9540c TEXT;
  p_Type_58f9540c CHAR(10);
  p_ValueType_58f9540c VARCHAR(30);
  p_IsArray_58f9540c BOOLEAN;
  p_Description_58f9540c TEXT;
  p_IsRequired_58f9540c BOOLEAN;
  p_MediaModality_58f9540c VARCHAR(20);
  p_LogValue_58f9540c BOOLEAN;
BEGIN
  p_ID_58f9540c := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B17';
  p_ActionID_58f9540c := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_58f9540c := 'Held';
  p_Type_58f9540c := 'Output';
  p_ValueType_58f9540c := 'Scalar';
  p_IsArray_58f9540c := FALSE;
  p_Description_58f9540c := 'Payments not yet cleared, or with a status the decision table does not know.';
  p_IsRequired_58f9540c := FALSE;
  p_LogValue_58f9540c := TRUE;
  IF p_ActionID_58f9540c IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_58f9540c OR ("Name" = p_Name_58f9540c AND "ActionID" = p_ActionID_58f9540c)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_58f9540c,
    'ActionID', p_ActionID_58f9540c,
    'Name', p_Name_58f9540c,
    'DefaultValue', p_DefaultValue_58f9540c,
    'Type', p_Type_58f9540c,
    'ValueType', p_ValueType_58f9540c,
    'IsArray', p_IsArray_58f9540c,
    'Description', p_Description_58f9540c,
    'IsRequired', p_IsRequired_58f9540c,
    'MediaModality', p_MediaModality_58f9540c,
    'LogValue', p_LogValue_58f9540c
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_58f9540c, p_ActionID := p_ActionID_58f9540c, p_Name := p_Name_58f9540c, p_DefaultValue := p_DefaultValue_58f9540c, p_DefaultValue_Clear := TRUE, p_Type := p_Type_58f9540c, p_ValueType := p_ValueType_58f9540c, p_IsArray := p_IsArray_58f9540c, p_Description := p_Description_58f9540c, p_IsRequired := p_IsRequired_58f9540c, p_MediaModality := p_MediaModality_58f9540c, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_58f9540c);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_ba4986fb UUID;
  p_ActionID_ba4986fb UUID;
  p_Name_ba4986fb VARCHAR(255);
  p_DefaultValue_ba4986fb TEXT;
  p_Type_ba4986fb CHAR(10);
  p_ValueType_ba4986fb VARCHAR(30);
  p_IsArray_ba4986fb BOOLEAN;
  p_Description_ba4986fb TEXT;
  p_IsRequired_ba4986fb BOOLEAN;
  p_MediaModality_ba4986fb VARCHAR(20);
  p_LogValue_ba4986fb BOOLEAN;
BEGIN
  p_ID_ba4986fb := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B18';
  p_ActionID_ba4986fb := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_ba4986fb := 'Unmatched';
  p_Type_ba4986fb := 'Output';
  p_ValueType_ba4986fb := 'Scalar';
  p_IsArray_ba4986fb := FALSE;
  p_Description_ba4986fb := 'Payments applied to a Bill.com invoice Orders did not issue. Nothing captured; a person decides.';
  p_IsRequired_ba4986fb := FALSE;
  p_LogValue_ba4986fb := TRUE;
  IF p_ActionID_ba4986fb IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_ba4986fb OR ("Name" = p_Name_ba4986fb AND "ActionID" = p_ActionID_ba4986fb)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_ba4986fb,
    'ActionID', p_ActionID_ba4986fb,
    'Name', p_Name_ba4986fb,
    'DefaultValue', p_DefaultValue_ba4986fb,
    'Type', p_Type_ba4986fb,
    'ValueType', p_ValueType_ba4986fb,
    'IsArray', p_IsArray_ba4986fb,
    'Description', p_Description_ba4986fb,
    'IsRequired', p_IsRequired_ba4986fb,
    'MediaModality', p_MediaModality_ba4986fb,
    'LogValue', p_LogValue_ba4986fb
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_ba4986fb, p_ActionID := p_ActionID_ba4986fb, p_Name := p_Name_ba4986fb, p_DefaultValue := p_DefaultValue_ba4986fb, p_DefaultValue_Clear := TRUE, p_Type := p_Type_ba4986fb, p_ValueType := p_ValueType_ba4986fb, p_IsArray := p_IsArray_ba4986fb, p_Description := p_Description_ba4986fb, p_IsRequired := p_IsRequired_ba4986fb, p_MediaModality := p_MediaModality_ba4986fb, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_ba4986fb);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_c0bbe363 UUID;
  p_ActionID_c0bbe363 UUID;
  p_Name_c0bbe363 VARCHAR(255);
  p_DefaultValue_c0bbe363 TEXT;
  p_Type_c0bbe363 CHAR(10);
  p_ValueType_c0bbe363 VARCHAR(30);
  p_IsArray_c0bbe363 BOOLEAN;
  p_Description_c0bbe363 TEXT;
  p_IsRequired_c0bbe363 BOOLEAN;
  p_MediaModality_c0bbe363 VARCHAR(20);
  p_LogValue_c0bbe363 BOOLEAN;
BEGIN
  p_ID_c0bbe363 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1E';
  p_ActionID_c0bbe363 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_c0bbe363 := 'Refused';
  p_Type_c0bbe363 := 'Output';
  p_ValueType_c0bbe363 := 'Scalar';
  p_IsArray_c0bbe363 := FALSE;
  p_Description_c0bbe363 := 'Payments Orders.CapturePayment refused — a split-company order, an ambiguous payer, a configuration fault. Nothing captured; a person decides. Counts as attention.';
  p_IsRequired_c0bbe363 := FALSE;
  p_LogValue_c0bbe363 := TRUE;
  IF p_ActionID_c0bbe363 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_c0bbe363 OR ("Name" = p_Name_c0bbe363 AND "ActionID" = p_ActionID_c0bbe363)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_c0bbe363,
    'ActionID', p_ActionID_c0bbe363,
    'Name', p_Name_c0bbe363,
    'DefaultValue', p_DefaultValue_c0bbe363,
    'Type', p_Type_c0bbe363,
    'ValueType', p_ValueType_c0bbe363,
    'IsArray', p_IsArray_c0bbe363,
    'Description', p_Description_c0bbe363,
    'IsRequired', p_IsRequired_c0bbe363,
    'MediaModality', p_MediaModality_c0bbe363,
    'LogValue', p_LogValue_c0bbe363
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_c0bbe363, p_ActionID := p_ActionID_c0bbe363, p_Name := p_Name_c0bbe363, p_DefaultValue := p_DefaultValue_c0bbe363, p_DefaultValue_Clear := TRUE, p_Type := p_Type_c0bbe363, p_ValueType := p_ValueType_c0bbe363, p_IsArray := p_IsArray_c0bbe363, p_Description := p_Description_c0bbe363, p_IsRequired := p_IsRequired_c0bbe363, p_MediaModality := p_MediaModality_c0bbe363, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_c0bbe363);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_a5c58309 UUID;
  p_ActionID_a5c58309 UUID;
  p_Name_a5c58309 VARCHAR(255);
  p_DefaultValue_a5c58309 TEXT;
  p_Type_a5c58309 CHAR(10);
  p_ValueType_a5c58309 VARCHAR(30);
  p_IsArray_a5c58309 BOOLEAN;
  p_Description_a5c58309 TEXT;
  p_IsRequired_a5c58309 BOOLEAN;
  p_MediaModality_a5c58309 VARCHAR(20);
  p_LogValue_a5c58309 BOOLEAN;
BEGIN
  p_ID_a5c58309 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B19';
  p_ActionID_a5c58309 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_a5c58309 := 'ReversalNeeded';
  p_Type_a5c58309 := 'Output';
  p_ValueType_a5c58309 := 'Scalar';
  p_IsArray_a5c58309 := FALSE;
  p_Description_a5c58309 := 'Payments captured earlier that Bill.com now reports void or failed. Reverse through the bank-return path.';
  p_IsRequired_a5c58309 := FALSE;
  p_LogValue_a5c58309 := TRUE;
  IF p_ActionID_a5c58309 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_a5c58309 OR ("Name" = p_Name_a5c58309 AND "ActionID" = p_ActionID_a5c58309)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_a5c58309,
    'ActionID', p_ActionID_a5c58309,
    'Name', p_Name_a5c58309,
    'DefaultValue', p_DefaultValue_a5c58309,
    'Type', p_Type_a5c58309,
    'ValueType', p_ValueType_a5c58309,
    'IsArray', p_IsArray_a5c58309,
    'Description', p_Description_a5c58309,
    'IsRequired', p_IsRequired_a5c58309,
    'MediaModality', p_MediaModality_a5c58309,
    'LogValue', p_LogValue_a5c58309
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_a5c58309, p_ActionID := p_ActionID_a5c58309, p_Name := p_Name_a5c58309, p_DefaultValue := p_DefaultValue_a5c58309, p_DefaultValue_Clear := TRUE, p_Type := p_Type_a5c58309, p_ValueType := p_ValueType_a5c58309, p_IsArray := p_IsArray_a5c58309, p_Description := p_Description_a5c58309, p_IsRequired := p_IsRequired_a5c58309, p_MediaModality := p_MediaModality_a5c58309, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_a5c58309);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_ef6fa6d3 UUID;
  p_ActionID_ef6fa6d3 UUID;
  p_Name_ef6fa6d3 VARCHAR(255);
  p_DefaultValue_ef6fa6d3 TEXT;
  p_Type_ef6fa6d3 CHAR(10);
  p_ValueType_ef6fa6d3 VARCHAR(30);
  p_IsArray_ef6fa6d3 BOOLEAN;
  p_Description_ef6fa6d3 TEXT;
  p_IsRequired_ef6fa6d3 BOOLEAN;
  p_MediaModality_ef6fa6d3 VARCHAR(20);
  p_LogValue_ef6fa6d3 BOOLEAN;
BEGIN
  p_ID_ef6fa6d3 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1F';
  p_ActionID_ef6fa6d3 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_ef6fa6d3 := 'Reapplied';
  p_Type_ef6fa6d3 := 'Output';
  p_ValueType_ef6fa6d3 := 'Scalar';
  p_IsArray_ef6fa6d3 := FALSE;
  p_Description_ef6fa6d3 := 'How many payments were already captured but have since been applied to different invoices on the rail. The cash is right and nothing is re-captured; the allocation held here is stale and a person has to move it. Counted as attention, like Unmatched.';
  p_IsRequired_ef6fa6d3 := FALSE;
  p_LogValue_ef6fa6d3 := TRUE;
  IF p_ActionID_ef6fa6d3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_ef6fa6d3 OR ("Name" = p_Name_ef6fa6d3 AND "ActionID" = p_ActionID_ef6fa6d3)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_ef6fa6d3,
    'ActionID', p_ActionID_ef6fa6d3,
    'Name', p_Name_ef6fa6d3,
    'DefaultValue', p_DefaultValue_ef6fa6d3,
    'Type', p_Type_ef6fa6d3,
    'ValueType', p_ValueType_ef6fa6d3,
    'IsArray', p_IsArray_ef6fa6d3,
    'Description', p_Description_ef6fa6d3,
    'IsRequired', p_IsRequired_ef6fa6d3,
    'MediaModality', p_MediaModality_ef6fa6d3,
    'LogValue', p_LogValue_ef6fa6d3
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_ef6fa6d3, p_ActionID := p_ActionID_ef6fa6d3, p_Name := p_Name_ef6fa6d3, p_DefaultValue := p_DefaultValue_ef6fa6d3, p_DefaultValue_Clear := TRUE, p_Type := p_Type_ef6fa6d3, p_ValueType := p_ValueType_ef6fa6d3, p_IsArray := p_IsArray_ef6fa6d3, p_Description := p_Description_ef6fa6d3, p_IsRequired := p_IsRequired_ef6fa6d3, p_MediaModality := p_MediaModality_ef6fa6d3, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_ef6fa6d3);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_fc311f46 UUID;
  p_ActionID_fc311f46 UUID;
  p_Name_fc311f46 VARCHAR(255);
  p_DefaultValue_fc311f46 TEXT;
  p_Type_fc311f46 CHAR(10);
  p_ValueType_fc311f46 VARCHAR(30);
  p_IsArray_fc311f46 BOOLEAN;
  p_Description_fc311f46 TEXT;
  p_IsRequired_fc311f46 BOOLEAN;
  p_MediaModality_fc311f46 VARCHAR(20);
  p_LogValue_fc311f46 BOOLEAN;
BEGIN
  p_ID_fc311f46 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1A';
  p_ActionID_fc311f46 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_fc311f46 := 'Ignored';
  p_Type_fc311f46 := 'Output';
  p_ValueType_fc311f46 := 'Scalar';
  p_IsArray_fc311f46 := FALSE;
  p_Description_fc311f46 := 'Payments already known and unchanged.';
  p_IsRequired_fc311f46 := FALSE;
  p_LogValue_fc311f46 := TRUE;
  IF p_ActionID_fc311f46 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_fc311f46 OR ("Name" = p_Name_fc311f46 AND "ActionID" = p_ActionID_fc311f46)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_fc311f46,
    'ActionID', p_ActionID_fc311f46,
    'Name', p_Name_fc311f46,
    'DefaultValue', p_DefaultValue_fc311f46,
    'Type', p_Type_fc311f46,
    'ValueType', p_ValueType_fc311f46,
    'IsArray', p_IsArray_fc311f46,
    'Description', p_Description_fc311f46,
    'IsRequired', p_IsRequired_fc311f46,
    'MediaModality', p_MediaModality_fc311f46,
    'LogValue', p_LogValue_fc311f46
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_fc311f46, p_ActionID := p_ActionID_fc311f46, p_Name := p_Name_fc311f46, p_DefaultValue := p_DefaultValue_fc311f46, p_DefaultValue_Clear := TRUE, p_Type := p_Type_fc311f46, p_ValueType := p_ValueType_fc311f46, p_IsArray := p_IsArray_fc311f46, p_Description := p_Description_fc311f46, p_IsRequired := p_IsRequired_fc311f46, p_MediaModality := p_MediaModality_fc311f46, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_fc311f46);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_e660fc6e UUID;
  p_ActionID_e660fc6e UUID;
  p_Name_e660fc6e VARCHAR(255);
  p_DefaultValue_e660fc6e TEXT;
  p_Type_e660fc6e CHAR(10);
  p_ValueType_e660fc6e VARCHAR(30);
  p_IsArray_e660fc6e BOOLEAN;
  p_Description_e660fc6e TEXT;
  p_IsRequired_e660fc6e BOOLEAN;
  p_MediaModality_e660fc6e VARCHAR(20);
  p_LogValue_e660fc6e BOOLEAN;
BEGIN
  p_ID_e660fc6e := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1B';
  p_ActionID_e660fc6e := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_e660fc6e := 'Outcomes';
  p_Type_e660fc6e := 'Output';
  p_ValueType_e660fc6e := 'Simple Object';
  p_IsArray_e660fc6e := TRUE;
  p_Description_e660fc6e := 'Every payment considered, with its disposition and reason. Stored on the ScheduledJobRun.';
  p_IsRequired_e660fc6e := FALSE;
  p_LogValue_e660fc6e := TRUE;
  IF p_ActionID_e660fc6e IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_e660fc6e OR ("Name" = p_Name_e660fc6e AND "ActionID" = p_ActionID_e660fc6e)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_e660fc6e,
    'ActionID', p_ActionID_e660fc6e,
    'Name', p_Name_e660fc6e,
    'DefaultValue', p_DefaultValue_e660fc6e,
    'Type', p_Type_e660fc6e,
    'ValueType', p_ValueType_e660fc6e,
    'IsArray', p_IsArray_e660fc6e,
    'Description', p_Description_e660fc6e,
    'IsRequired', p_IsRequired_e660fc6e,
    'MediaModality', p_MediaModality_e660fc6e,
    'LogValue', p_LogValue_e660fc6e
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_e660fc6e, p_ActionID := p_ActionID_e660fc6e, p_Name := p_Name_e660fc6e, p_DefaultValue := p_DefaultValue_e660fc6e, p_DefaultValue_Clear := TRUE, p_Type := p_Type_e660fc6e, p_ValueType := p_ValueType_e660fc6e, p_IsArray := p_IsArray_e660fc6e, p_Description := p_Description_e660fc6e, p_IsRequired := p_IsRequired_e660fc6e, p_MediaModality := p_MediaModality_e660fc6e, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_e660fc6e);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_78972ba6 UUID;
  p_ActionID_78972ba6 UUID;
  p_Name_78972ba6 VARCHAR(255);
  p_DefaultValue_78972ba6 TEXT;
  p_Type_78972ba6 CHAR(10);
  p_ValueType_78972ba6 VARCHAR(30);
  p_IsArray_78972ba6 BOOLEAN;
  p_Description_78972ba6 TEXT;
  p_IsRequired_78972ba6 BOOLEAN;
  p_MediaModality_78972ba6 VARCHAR(20);
  p_LogValue_78972ba6 BOOLEAN;
BEGIN
  p_ID_78972ba6 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1C';
  p_ActionID_78972ba6 := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_78972ba6 := 'NewWatermarks';
  p_Type_78972ba6 := 'Output';
  p_ValueType_78972ba6 := 'Simple Object';
  p_IsArray_78972ba6 := TRUE;
  p_Description_78972ba6 := 'The watermark each provider row ended the pass on.';
  p_IsRequired_78972ba6 := FALSE;
  p_LogValue_78972ba6 := TRUE;
  IF p_ActionID_78972ba6 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_78972ba6 OR ("Name" = p_Name_78972ba6 AND "ActionID" = p_ActionID_78972ba6)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_78972ba6,
    'ActionID', p_ActionID_78972ba6,
    'Name', p_Name_78972ba6,
    'DefaultValue', p_DefaultValue_78972ba6,
    'Type', p_Type_78972ba6,
    'ValueType', p_ValueType_78972ba6,
    'IsArray', p_IsArray_78972ba6,
    'Description', p_Description_78972ba6,
    'IsRequired', p_IsRequired_78972ba6,
    'MediaModality', p_MediaModality_78972ba6,
    'LogValue', p_LogValue_78972ba6
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_78972ba6, p_ActionID := p_ActionID_78972ba6, p_Name := p_Name_78972ba6, p_DefaultValue := p_DefaultValue_78972ba6, p_DefaultValue_Clear := TRUE, p_Type := p_Type_78972ba6, p_ValueType := p_ValueType_78972ba6, p_IsArray := p_IsArray_78972ba6, p_Description := p_Description_78972ba6, p_IsRequired := p_IsRequired_78972ba6, p_MediaModality := p_MediaModality_78972ba6, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_78972ba6);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Action Params (core SP call only)
DO $mj$
DECLARE
  p_ID_d122c96d UUID;
  p_ActionID_d122c96d UUID;
  p_Name_d122c96d VARCHAR(255);
  p_DefaultValue_d122c96d TEXT;
  p_Type_d122c96d CHAR(10);
  p_ValueType_d122c96d VARCHAR(30);
  p_IsArray_d122c96d BOOLEAN;
  p_Description_d122c96d TEXT;
  p_IsRequired_d122c96d BOOLEAN;
  p_MediaModality_d122c96d VARCHAR(20);
  p_LogValue_d122c96d BOOLEAN;
BEGIN
  p_ID_d122c96d := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B1D';
  p_ActionID_d122c96d := (SELECT "ID" FROM ${mjSchema}."Action" WHERE "DriverClass" = 'Orders.PollExternalPayments' LIMIT 1);
  p_Name_d122c96d := 'PreviewedOnly';
  p_Type_d122c96d := 'Output';
  p_ValueType_d122c96d := 'Scalar';
  p_IsArray_d122c96d := FALSE;
  p_Description_d122c96d := 'True when this pass was a rehearsal.';
  p_IsRequired_d122c96d := FALSE;
  p_LogValue_d122c96d := TRUE;
  IF p_ActionID_d122c96d IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam"
               WHERE "ID" = p_ID_d122c96d OR ("Name" = p_Name_d122c96d AND "ActionID" = p_ActionID_d122c96d)) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateActionParam'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateActionParam"(p_data := jsonb_build_object(
    'ID', p_ID_d122c96d,
    'ActionID', p_ActionID_d122c96d,
    'Name', p_Name_d122c96d,
    'DefaultValue', p_DefaultValue_d122c96d,
    'Type', p_Type_d122c96d,
    'ValueType', p_ValueType_d122c96d,
    'IsArray', p_IsArray_d122c96d,
    'Description', p_Description_d122c96d,
    'IsRequired', p_IsRequired_d122c96d,
    'MediaModality', p_MediaModality_d122c96d,
    'LogValue', p_LogValue_d122c96d
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateActionParam"(p_ID := p_ID_d122c96d, p_ActionID := p_ActionID_d122c96d, p_Name := p_Name_d122c96d, p_DefaultValue := p_DefaultValue_d122c96d, p_DefaultValue_Clear := TRUE, p_Type := p_Type_d122c96d, p_ValueType := p_ValueType_d122c96d, p_IsArray := p_IsArray_d122c96d, p_Description := p_Description_d122c96d, p_IsRequired := p_IsRequired_d122c96d, p_MediaModality := p_MediaModality_d122c96d, p_MediaModality_Clear := TRUE, p_LogValue := p_LogValue_d122c96d);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Scheduled Jobs (core SP call only)
DO $mj$
DECLARE
  p_ID_40e8337a UUID;
  p_JobTypeID_40e8337a UUID;
  p_Name_40e8337a VARCHAR(200);
  p_Description_40e8337a TEXT;
  p_CronExpression_40e8337a VARCHAR(120);
  p_Timezone_40e8337a VARCHAR(64);
  p_StartAt_40e8337a TIMESTAMPTZ;
  p_EndAt_40e8337a TIMESTAMPTZ;
  p_Status_40e8337a VARCHAR(20);
  p_Configuration_40e8337a TEXT;
  p_OwnerUserID_40e8337a UUID;
  p_LastRunAt_40e8337a TIMESTAMPTZ;
  p_NextRunAt_40e8337a TIMESTAMPTZ;
  p_RunCount_40e8337a INTEGER;
  p_SuccessCount_40e8337a INTEGER;
  p_FailureCount_40e8337a INTEGER;
  p_NotifyOnSuccess_40e8337a BOOLEAN;
  p_NotifyOnFailure_40e8337a BOOLEAN;
  p_NotifyUserID_40e8337a UUID;
  p_NotifyViaEmail_40e8337a BOOLEAN;
  p_NotifyViaInApp_40e8337a BOOLEAN;
  p_LockToken_40e8337a UUID;
  p_LockedAt_40e8337a TIMESTAMPTZ;
  p_LockedByInstance_40e8337a VARCHAR(255);
  p_ExpectedCompletionAt_40e8337a TIMESTAMPTZ;
  p_ConcurrencyMode_40e8337a VARCHAR(20);
  p_RunImmediatelyIfNeverRun_40e8337a BOOLEAN;
  p_MaxRuntimeMinutes_40e8337a INTEGER;
  p_MissedRunPolicy_40e8337a VARCHAR(20);
BEGIN
  p_ID_40e8337a := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B20';
  p_JobTypeID_40e8337a := COALESCE((SELECT "ID" FROM ${mjSchema}."ScheduledJobType" WHERE "Name" = 'Action' LIMIT 1), '3B94DD43-E961-4D85-B7F4-B6783D748766');
  p_Name_40e8337a := 'Orders — Send External Invoices (half-hourly, business hours)';
  p_Description_40e8337a := 'Creates Bill.com invoices for billing units that have become invoiceable: confirmed orders billed as a whole and issued instalments. Ships disabled and set to Preview: enable it, confirm the Results list on the run, then set Preview to false to begin sending.';
  p_CronExpression_40e8337a := '0 */30 13-23 * * 1-5';
  p_Timezone_40e8337a := 'UTC';
  p_Status_40e8337a := 'Disabled';
  p_Configuration_40e8337a := '{"ActionID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B01", "Params": [{"ActionParamID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B04", "ValueType": "Static", "Value": "true"}, {"ActionParamID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B03", "ValueType": "Static", "Value": "25"}]}';
  p_RunCount_40e8337a := 0;
  p_SuccessCount_40e8337a := 0;
  p_FailureCount_40e8337a := 0;
  p_NotifyOnSuccess_40e8337a := FALSE;
  p_NotifyOnFailure_40e8337a := TRUE;
  p_NotifyViaEmail_40e8337a := FALSE;
  p_NotifyViaInApp_40e8337a := TRUE;
  p_ConcurrencyMode_40e8337a := 'Skip';
  p_RunImmediatelyIfNeverRun_40e8337a := FALSE;
  p_MaxRuntimeMinutes_40e8337a := 20;
  p_MissedRunPolicy_40e8337a := 'RunOnce';
  IF p_JobTypeID_40e8337a IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ScheduledJob"
               WHERE "ID" = p_ID_40e8337a OR "Name" = p_Name_40e8337a) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateScheduledJob'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateScheduledJob"(p_data := jsonb_build_object(
    'ID', p_ID_40e8337a,
    'JobTypeID', p_JobTypeID_40e8337a,
    'Name', p_Name_40e8337a,
    'Description', p_Description_40e8337a,
    'CronExpression', p_CronExpression_40e8337a,
    'Timezone', p_Timezone_40e8337a,
    'StartAt', p_StartAt_40e8337a,
    'EndAt', p_EndAt_40e8337a,
    'Status', p_Status_40e8337a,
    'Configuration', p_Configuration_40e8337a,
    'OwnerUserID', p_OwnerUserID_40e8337a,
    'LastRunAt', p_LastRunAt_40e8337a,
    'NextRunAt', p_NextRunAt_40e8337a,
    'RunCount', p_RunCount_40e8337a,
    'SuccessCount', p_SuccessCount_40e8337a,
    'FailureCount', p_FailureCount_40e8337a,
    'NotifyOnSuccess', p_NotifyOnSuccess_40e8337a,
    'NotifyOnFailure', p_NotifyOnFailure_40e8337a,
    'NotifyUserID', p_NotifyUserID_40e8337a,
    'NotifyViaEmail', p_NotifyViaEmail_40e8337a,
    'NotifyViaInApp', p_NotifyViaInApp_40e8337a,
    'LockToken', p_LockToken_40e8337a,
    'LockedAt', p_LockedAt_40e8337a,
    'LockedByInstance', p_LockedByInstance_40e8337a,
    'ExpectedCompletionAt', p_ExpectedCompletionAt_40e8337a,
    'ConcurrencyMode', p_ConcurrencyMode_40e8337a,
    'RunImmediatelyIfNeverRun', p_RunImmediatelyIfNeverRun_40e8337a,
    'MaxRuntimeMinutes', p_MaxRuntimeMinutes_40e8337a,
    'MissedRunPolicy', p_MissedRunPolicy_40e8337a
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateScheduledJob"(p_ID := p_ID_40e8337a, p_JobTypeID := p_JobTypeID_40e8337a, p_Name := p_Name_40e8337a, p_Description := p_Description_40e8337a, p_CronExpression := p_CronExpression_40e8337a, p_Timezone := p_Timezone_40e8337a, p_StartAt := p_StartAt_40e8337a, p_StartAt_Clear := TRUE, p_EndAt := p_EndAt_40e8337a, p_EndAt_Clear := TRUE, p_Status := p_Status_40e8337a, p_Configuration := p_Configuration_40e8337a, p_OwnerUserID := p_OwnerUserID_40e8337a, p_OwnerUserID_Clear := TRUE, p_LastRunAt := p_LastRunAt_40e8337a, p_LastRunAt_Clear := TRUE, p_NextRunAt := p_NextRunAt_40e8337a, p_NextRunAt_Clear := TRUE, p_RunCount := p_RunCount_40e8337a, p_SuccessCount := p_SuccessCount_40e8337a, p_FailureCount := p_FailureCount_40e8337a, p_NotifyOnSuccess := p_NotifyOnSuccess_40e8337a, p_NotifyOnFailure := p_NotifyOnFailure_40e8337a, p_NotifyUserID := p_NotifyUserID_40e8337a, p_NotifyUserID_Clear := TRUE, p_NotifyViaEmail := p_NotifyViaEmail_40e8337a, p_NotifyViaInApp := p_NotifyViaInApp_40e8337a, p_LockToken := p_LockToken_40e8337a, p_LockToken_Clear := TRUE, p_LockedAt := p_LockedAt_40e8337a, p_LockedAt_Clear := TRUE, p_LockedByInstance := p_LockedByInstance_40e8337a, p_LockedByInstance_Clear := TRUE, p_ExpectedCompletionAt := p_ExpectedCompletionAt_40e8337a, p_ExpectedCompletionAt_Clear := TRUE, p_ConcurrencyMode := p_ConcurrencyMode_40e8337a, p_RunImmediatelyIfNeverRun := p_RunImmediatelyIfNeverRun_40e8337a, p_MaxRuntimeMinutes := p_MaxRuntimeMinutes_40e8337a, p_MissedRunPolicy := p_MissedRunPolicy_40e8337a);
  END IF;
  END IF;
END $mj$;

-- Save MJ: Scheduled Jobs (core SP call only)
DO $mj$
DECLARE
  p_ID_5f6d7fa3 UUID;
  p_JobTypeID_5f6d7fa3 UUID;
  p_Name_5f6d7fa3 VARCHAR(200);
  p_Description_5f6d7fa3 TEXT;
  p_CronExpression_5f6d7fa3 VARCHAR(120);
  p_Timezone_5f6d7fa3 VARCHAR(64);
  p_StartAt_5f6d7fa3 TIMESTAMPTZ;
  p_EndAt_5f6d7fa3 TIMESTAMPTZ;
  p_Status_5f6d7fa3 VARCHAR(20);
  p_Configuration_5f6d7fa3 TEXT;
  p_OwnerUserID_5f6d7fa3 UUID;
  p_LastRunAt_5f6d7fa3 TIMESTAMPTZ;
  p_NextRunAt_5f6d7fa3 TIMESTAMPTZ;
  p_RunCount_5f6d7fa3 INTEGER;
  p_SuccessCount_5f6d7fa3 INTEGER;
  p_FailureCount_5f6d7fa3 INTEGER;
  p_NotifyOnSuccess_5f6d7fa3 BOOLEAN;
  p_NotifyOnFailure_5f6d7fa3 BOOLEAN;
  p_NotifyUserID_5f6d7fa3 UUID;
  p_NotifyViaEmail_5f6d7fa3 BOOLEAN;
  p_NotifyViaInApp_5f6d7fa3 BOOLEAN;
  p_LockToken_5f6d7fa3 UUID;
  p_LockedAt_5f6d7fa3 TIMESTAMPTZ;
  p_LockedByInstance_5f6d7fa3 VARCHAR(255);
  p_ExpectedCompletionAt_5f6d7fa3 TIMESTAMPTZ;
  p_ConcurrencyMode_5f6d7fa3 VARCHAR(20);
  p_RunImmediatelyIfNeverRun_5f6d7fa3 BOOLEAN;
  p_MaxRuntimeMinutes_5f6d7fa3 INTEGER;
  p_MissedRunPolicy_5f6d7fa3 VARCHAR(20);
BEGIN
  p_ID_5f6d7fa3 := 'B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B21';
  p_JobTypeID_5f6d7fa3 := COALESCE((SELECT "ID" FROM ${mjSchema}."ScheduledJobType" WHERE "Name" = 'Action' LIMIT 1), '3B94DD43-E961-4D85-B7F4-B6783D748766');
  p_Name_5f6d7fa3 := 'Orders — Poll External Payments (hourly)';
  p_Description_5f6d7fa3 := 'Reads cleared customer payments from Bill.com and records each once against the orders its invoices belong to. Ships disabled and set to Preview: enable it, confirm the Outcomes list on the run, then set Preview to false to begin recording cash.';
  p_CronExpression_5f6d7fa3 := '0 15 * * * *';
  p_Timezone_5f6d7fa3 := 'UTC';
  p_Status_5f6d7fa3 := 'Disabled';
  p_Configuration_5f6d7fa3 := '{"ActionID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B11", "Params": [{"ActionParamID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B13", "ValueType": "Static", "Value": "true"}, {"ActionParamID": "B8C4D3E2-0A5F-4D72-9E3B-6F2A8C4D0B14", "ValueType": "Static", "Value": "100"}]}';
  p_RunCount_5f6d7fa3 := 0;
  p_SuccessCount_5f6d7fa3 := 0;
  p_FailureCount_5f6d7fa3 := 0;
  p_NotifyOnSuccess_5f6d7fa3 := FALSE;
  p_NotifyOnFailure_5f6d7fa3 := TRUE;
  p_NotifyViaEmail_5f6d7fa3 := FALSE;
  p_NotifyViaInApp_5f6d7fa3 := TRUE;
  p_ConcurrencyMode_5f6d7fa3 := 'Skip';
  p_RunImmediatelyIfNeverRun_5f6d7fa3 := FALSE;
  p_MaxRuntimeMinutes_5f6d7fa3 := 30;
  p_MissedRunPolicy_5f6d7fa3 := 'RunOnce';
  IF p_JobTypeID_5f6d7fa3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."ScheduledJob"
               WHERE "ID" = p_ID_5f6d7fa3 OR "Name" = p_Name_5f6d7fa3) THEN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = '__mj' AND p.proname = 'spCreateScheduledJob'
       AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
  ) THEN
    PERFORM ${mjSchema}."spCreateScheduledJob"(p_data := jsonb_build_object(
    'ID', p_ID_5f6d7fa3,
    'JobTypeID', p_JobTypeID_5f6d7fa3,
    'Name', p_Name_5f6d7fa3,
    'Description', p_Description_5f6d7fa3,
    'CronExpression', p_CronExpression_5f6d7fa3,
    'Timezone', p_Timezone_5f6d7fa3,
    'StartAt', p_StartAt_5f6d7fa3,
    'EndAt', p_EndAt_5f6d7fa3,
    'Status', p_Status_5f6d7fa3,
    'Configuration', p_Configuration_5f6d7fa3,
    'OwnerUserID', p_OwnerUserID_5f6d7fa3,
    'LastRunAt', p_LastRunAt_5f6d7fa3,
    'NextRunAt', p_NextRunAt_5f6d7fa3,
    'RunCount', p_RunCount_5f6d7fa3,
    'SuccessCount', p_SuccessCount_5f6d7fa3,
    'FailureCount', p_FailureCount_5f6d7fa3,
    'NotifyOnSuccess', p_NotifyOnSuccess_5f6d7fa3,
    'NotifyOnFailure', p_NotifyOnFailure_5f6d7fa3,
    'NotifyUserID', p_NotifyUserID_5f6d7fa3,
    'NotifyViaEmail', p_NotifyViaEmail_5f6d7fa3,
    'NotifyViaInApp', p_NotifyViaInApp_5f6d7fa3,
    'LockToken', p_LockToken_5f6d7fa3,
    'LockedAt', p_LockedAt_5f6d7fa3,
    'LockedByInstance', p_LockedByInstance_5f6d7fa3,
    'ExpectedCompletionAt', p_ExpectedCompletionAt_5f6d7fa3,
    'ConcurrencyMode', p_ConcurrencyMode_5f6d7fa3,
    'RunImmediatelyIfNeverRun', p_RunImmediatelyIfNeverRun_5f6d7fa3,
    'MaxRuntimeMinutes', p_MaxRuntimeMinutes_5f6d7fa3,
    'MissedRunPolicy', p_MissedRunPolicy_5f6d7fa3
  ));
  ELSE
    PERFORM ${mjSchema}."spCreateScheduledJob"(p_ID := p_ID_5f6d7fa3, p_JobTypeID := p_JobTypeID_5f6d7fa3, p_Name := p_Name_5f6d7fa3, p_Description := p_Description_5f6d7fa3, p_CronExpression := p_CronExpression_5f6d7fa3, p_Timezone := p_Timezone_5f6d7fa3, p_StartAt := p_StartAt_5f6d7fa3, p_StartAt_Clear := TRUE, p_EndAt := p_EndAt_5f6d7fa3, p_EndAt_Clear := TRUE, p_Status := p_Status_5f6d7fa3, p_Configuration := p_Configuration_5f6d7fa3, p_OwnerUserID := p_OwnerUserID_5f6d7fa3, p_OwnerUserID_Clear := TRUE, p_LastRunAt := p_LastRunAt_5f6d7fa3, p_LastRunAt_Clear := TRUE, p_NextRunAt := p_NextRunAt_5f6d7fa3, p_NextRunAt_Clear := TRUE, p_RunCount := p_RunCount_5f6d7fa3, p_SuccessCount := p_SuccessCount_5f6d7fa3, p_FailureCount := p_FailureCount_5f6d7fa3, p_NotifyOnSuccess := p_NotifyOnSuccess_5f6d7fa3, p_NotifyOnFailure := p_NotifyOnFailure_5f6d7fa3, p_NotifyUserID := p_NotifyUserID_5f6d7fa3, p_NotifyUserID_Clear := TRUE, p_NotifyViaEmail := p_NotifyViaEmail_5f6d7fa3, p_NotifyViaInApp := p_NotifyViaInApp_5f6d7fa3, p_LockToken := p_LockToken_5f6d7fa3, p_LockToken_Clear := TRUE, p_LockedAt := p_LockedAt_5f6d7fa3, p_LockedAt_Clear := TRUE, p_LockedByInstance := p_LockedByInstance_5f6d7fa3, p_LockedByInstance_Clear := TRUE, p_ExpectedCompletionAt := p_ExpectedCompletionAt_5f6d7fa3, p_ExpectedCompletionAt_Clear := TRUE, p_ConcurrencyMode := p_ConcurrencyMode_5f6d7fa3, p_RunImmediatelyIfNeverRun := p_RunImmediatelyIfNeverRun_5f6d7fa3, p_MaxRuntimeMinutes := p_MaxRuntimeMinutes_5f6d7fa3, p_MissedRunPolicy := p_MissedRunPolicy_5f6d7fa3);
  END IF;
  END IF;
END $mj$;
