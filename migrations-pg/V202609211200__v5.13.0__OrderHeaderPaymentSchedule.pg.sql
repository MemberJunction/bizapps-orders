-- =============================================================================
-- PostgreSQL counterpart of V202609211200__v5.13.0__OrderHeaderPaymentSchedule.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 4 PL/pgSQL function(s)
-- and 48 metadata/guard DO block(s) hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609211200 — OrderHeaderPaymentSchedule: instalments on the order header
-- (bc-aidp-next-golive#239 · orders PR #201 plan Parts A/C/D · D85–D88)
-- =============================================================================
-- An order can now be billed in instalments. Each row is an authored commitment —
-- a date and an amount the customer agreed to — that carries its own invoice
-- identity once invoiced (D87), its own AmountPaid / Balance rollup, and its own
-- lifecycle: editable while Scheduled, frozen once Invoiced (D88).
--
-- AN ORDER WITH NO ROWS BEHAVES EXACTLY AS BEFORE. Nothing here changes the
-- ledger, the document, the ageing or the payment path for such an order; the
-- code synthesises one implicit instalment (the header's DueDate and Balance).
--
-- What this file does, in order:
-- 1. The table, its constraints, its column descriptions.
-- 2. PaymentLine.OrderHeaderPaymentScheduleID — a payment aimed at one instalment.
-- 3. spRecalcOrderHeaderPaymentSchedule — AmountPaid / Balance / Status per row.
-- Named payments count against their row; unnamed ones cascade oldest-due-first.
-- 4. spRecalcOrderHeaderTotals — the existing header rollup, extended by ONE line
-- so every path that already recalculates the header (OrderLine, PaymentLine and
-- PaymentHeader triggers) recalculates the schedule too. No new payment triggers.
-- 5. Triggers on the schedule table: rollup and immutability. The tie invariant
-- (per-company sum equals the lines' gross) is enforced in code at confirm and
-- at invoicing — see 5.2 for why not by trigger.
-- 6. vwOrderHeaders gains NextDueDate — the earliest unpaid instalment's due date,
-- or the header's DueDate when there is no schedule — and IsOverdue reads it.
-- The predicate is OverdueSQL('g', 'nd.NextDueDate') from
-- packages/Entities/src/overdue.ts. Never retype it.
--
-- Every rollup trigger early-returns on a zero-row statement. SQL Server fires AFTER
-- triggers for statements affecting no rows, CodeGen's __mj_UpdatedAt backfill is one,
-- and touching a table-type variable there deadlocks inside the migration's own
-- transaction. The guard is copied verbatim from trg_PaymentLine_RollupTotals.
--
-- CodeGen output for this app is folded below the banner at the end of this file.
-- It was CARVED from the run rather than folded whole, because the shared dev
-- database it ran against had drifted from `next` (older core geo virtual fields,
-- missing LLM-generated validators, FulfillmentStatus value-list rows). Kept: the
-- new entity and everything CodeGen emits for it, the PaymentLine column and its
-- regenerated view/CRUD (diffed against the last committed text: only the new
-- column differs), and the NextDueDate virtual field on Order Headers. Dropped:
-- the Order Headers view/CRUD regeneration and the unrelated value-list churn.
-- Every EntityField Sequence is written by hand as `MAX(Sequence) + 1` (the IsOverdue
-- precedent, V202608131542) rather than the literal CodeGen emits. A literal was only
-- ever free on the database CodeGen ran against, and it collides with
-- UQ_EntityField_EntityID_Sequence on any other; the changes.yml gate enforces this.
-- CodeGen's `+100000` bump blocks are removed with them, since nothing here inserts a
-- literal that could need renumbering out of the way.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. The table
-- -----------------------------------------------------------------------------
CREATE TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OrderHeaderID" UUID NOT NULL,
 -- Stamped server-side from the lines the row bills, never authored (D86).
 "CompanyID" UUID NOT NULL,
 "InstallmentNumber" INTEGER NOT NULL,
 "DueDate" DATE NOT NULL,
 "Amount" DECIMAL(18,2) NOT NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Scheduled',

 -- Invoice identity, frozen at invoicing (D87). There is still no Invoice table.
 "DocumentNumber" VARCHAR(40) NULL,
 "InvoicedAt" TIMESTAMPTZ NULL,
 "InvoicedByUserID" UUID NULL,
 -- The AR reclass entry (Unbilled -> AR). Soft reference, like OrderLine.JournalEntryID.
 -- Written by AIDP-25 (#240); NULL until then.
 "JournalEntryID" UUID NULL,

 -- What the customer actually holds (D88, plan §8). Written by the outbound
 -- delivery integration; unsent is SentAt IS NULL.
 "ExternalSystem" VARCHAR(40) NULL,
 "ExternalInvoiceRef" VARCHAR(100) NULL,
 "SentAt" TIMESTAMPTZ NULL,

 -- Trigger-maintained, same statement, same shape as OrderHeader (D41).
 "AmountPaid" DECIMAL(18,2) NOT NULL DEFAULT 0,
 "Balance" DECIMAL(18,2) NULL,
 "Description" VARCHAR(500) NULL,
 "Notes" TEXT NULL,

 CONSTRAINT "PK_OrderHeaderPaymentSchedule" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_OrderHeaderPaymentSchedule_OrderHeader" FOREIGN KEY ("OrderHeaderID")
 REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
 CONSTRAINT "FK_OrderHeaderPaymentSchedule_Company" FOREIGN KEY ("CompanyID")
 REFERENCES __mj."Company"("ID"),
 CONSTRAINT "FK_OrderHeaderPaymentSchedule_InvoicedByUser" FOREIGN KEY ("InvoicedByUserID")
 REFERENCES __mj."User"("ID"),
 CONSTRAINT "UQ_OrderHeaderPaymentSchedule_Installment" UNIQUE ("OrderHeaderID", "CompanyID", "InstallmentNumber"),
 CONSTRAINT "CK_OrderHeaderPaymentSchedule_Status"
 CHECK ("Status" IN ('Scheduled', 'Invoiced', 'Paid', 'Canceled', 'WrittenOff')),
 CONSTRAINT "CK_OrderHeaderPaymentSchedule_Amount" CHECK ("Amount" > 0),
 -- D87 as structure rather than convention: nothing past Scheduled without an identity.
 -- Canceled is the one exception — a Scheduled row may be cancelled before it is ever invoiced.
 CONSTRAINT "CK_OrderHeaderPaymentSchedule_InvoicedHasIdentity"
 CHECK ("Status" IN ('Scheduled', 'Canceled') OR ("DocumentNumber" IS NOT NULL AND "InvoicedAt" IS NOT NULL))
);

-- A frozen document number is what the customer's AP department matches on. Two rows
-- must never carry the same one.
CREATE UNIQUE  INDEX IF NOT EXISTS "UX_OrderHeaderPaymentSchedule_DocumentNumber"
    ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("DocumentNumber")
    WHERE "DocumentNumber" IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 2. PaymentLine.OrderHeaderPaymentScheduleID — direct a payment at one instalment.
--    NULL is the ordinary case and means "against the order", which the rollup
--    below applies oldest-due-first. trg_PaymentLine_ImmutableAfterCapture is
--    not relaxed: a mis-aimed payment is corrected by reversal, not by re-pointing.
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."PaymentLine"
 ADD COLUMN IF NOT EXISTS "OrderHeaderPaymentScheduleID" UUID NULL
        CONSTRAINT "FK_PaymentLine_OrderHeaderPaymentSchedule"
        REFERENCES __mj_BizAppsOrders."OrderHeaderPaymentSchedule"("ID");

ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderHeaderPaymentSchedule */
ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_OrderHeaderID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_CompanyID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("CompanyID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_InvoicedByUserID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("InvoicedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentLine_PaymentHeaderID" ON __mj_BizAppsOrders."PaymentLine" ("PaymentHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderID" ON __mj_BizAppsOrders."PaymentLine" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentLine_OrderLineID" ON __mj_BizAppsOrders."PaymentLine" ("OrderLineID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentLine_AllocatedByUserID" ON __mj_BizAppsOrders."PaymentLine" ("AllocatedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderPaymentScheduleID" ON __mj_BizAppsOrders."PaymentLine" ("OrderHeaderPaymentScheduleID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderHeaderPaymentSchedules';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules"
AS SELECT
    o.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "MJCompany_CompanyID"."Name" AS "Company",
    "MJUser_InvoicedByUserID"."Name" AS "InvoicedByUser"
FROM
    __mj_BizAppsOrders."OrderHeaderPaymentSchedule" AS o
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    o."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
INNER JOIN
    __mj."Company" AS "MJCompany_CompanyID"
  ON
    o."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_InvoicedByUserID"
  ON
    o."InvoicedByUserID" = "MJUser_InvoicedByUserID"."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwPaymentLines';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwPaymentLines"
AS SELECT
    p.*,
    "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."PaymentNumber" AS "PaymentHeader",
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "MJUser_AllocatedByUserID"."Name" AS "AllocatedByUser"
FROM
    __mj_BizAppsOrders."PaymentLine" AS p
INNER JOIN
    __mj_BizAppsOrders."PaymentHeader" AS "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"
  ON
    p."PaymentHeaderID" = "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."ID"
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    p."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_AllocatedByUserID"
  ON
    p."AllocatedByUserID" = "MJUser_AllocatedByUserID"."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;


-- ===================== Stored Procedures (sp*) =====================

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderHeaderPaymentSchedule]
--     @ID UUID = NULL,
--     @OrderHeaderID UUID,
--     @CompanyID UUID,
--     @InstallmentNumber...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderHeaderPaymentSchedule]
--     @ID UUID,
--     @OrderHeaderID UUID = NULL,
--     @CompanyID UUID = NULL,
--     @Installmen...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderHeaderPaymentSchedule]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderHeaderPaymentSchedu...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreatePaymentLine]
--     @ID UUID = NULL,
--     @PaymentHeaderID UUID,
--     @OrderHeaderID UUID,
--     @OrderLineID_Clear bit = 0,...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdatePaymentLine]
--     @ID UUID,
--     @PaymentHeaderID UUID = NULL,
--     @OrderHeaderID UUID = NULL,
--     @OrderLineID_Clear b...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeletePaymentLine]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[PaymentLine]
--     WHERE
--         [ID] = @...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderHeaderPaymentSchedule
-- ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsO

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdatePaymentLine
-- ON __mj_BizAppsOrders."PaymentLine"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."PaymentLine"
--     SET
 


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

INSERT INTO __mj."Entity" (
         "ID",
         "Name",
         "DisplayName",
         "Description",
         "NameSuffix",
         "BaseTable",
         "BaseView",
         "SchemaName",
         "IncludeInAPI",
         "AllowUserSearchAPI",
         "AllowCaching"
         , "TrackRecordChanges"
         , "AuditRecordAccess"
         , "AuditViewRuns"
         , "AllowAllRowsAPI"
         , "AllowCreateAPI"
         , "AllowUpdateAPI"
         , "AllowDeleteAPI"
         , "UserViewMaxRows"
         , "__mj_CreatedAt"
         , "__mj_UpdatedAt"
      )
      VALUES (
         'ebff8eaf-1ede-4988-b32d-92cde85e5560',
         'MJ_BizApps_Orders: Order Header Payment Schedules',
         'Order Header Payment Schedules',
         'One instalment of an order''s billing schedule (D85). Editable while Scheduled provided the per-company sum still ties to the order; immutable once Invoiced (D88). An order with no rows is billed as one implicit instalment on its DueDate.',
         NULL,
         'OrderHeaderPaymentSchedule',
         'vwOrderHeaderPaymentSchedules',
         '__mj_bizappsorders',
         TRUE,
         TRUE,
         FALSE
         , TRUE
         , FALSE
         , FALSE
         , FALSE
         , TRUE
         , TRUE
         , TRUE
         , 1000
         , NOW()
         , NOW()
      );

/* SQL generated to add new entity MJ_BizApps_Orders: Order Header Payment Schedules to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'ebff8eaf-1ede-4988-b32d-92cde85e5560', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Header Payment Schedules for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('ebff8eaf-1ede-4988-b32d-92cde85e5560', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Header Payment Schedules for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('ebff8eaf-1ede-4988-b32d-92cde85e5560', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Header Payment Schedules for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('ebff8eaf-1ede-4988-b32d-92cde85e5560', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderHeaderPaymentSchedule" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderHeaderPaymentSchedule" */
UPDATE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OrderHeaderPaymentSchedule */
ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."OrderHeaderPaymentSchedule" */
UPDATE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderHeaderPaymentSchedule */
ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '83359c17-0a6e-43e6-82c7-872a472a535c' OR ("EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1' AND "Name" = 'OrderHeaderPaymentScheduleID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '83359c17-0a6e-43e6-82c7-872a472a535c',
        '83A06268-2C96-400F-9CC8-21EEEF6654D1', -- "Entity": "MJ_BizApps_Orders": "Payment" "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1') + 1,
        'OrderHeaderPaymentScheduleID',
        'Order Header Payment Schedule ID',
        'The instalment this allocation settles, when the payer said which one ("this is for the 2027 payment"). NULL applies the money to the order as a whole, oldest instalment first. Frozen with the rest of the allocation once the payment is Captured.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'e8a34b4f-b280-4673-b278-95dff63db84b' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'NextDueDate')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'e8a34b4f-b280-4673-b278-95dff63db84b',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B') + 1,
        'NextDueDate',
        'Next Due Date',
        NULL,
        'date',
        3,
        10,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '852a46cf-86ab-44dc-a760-3261bac621dd' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '852a46cf-86ab-44dc-a760-3261bac621dd',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'ID',
        'ID',
        NULL,
        'UUID',
        16,
        0,
        0,
        FALSE,
        'gen_random_uuid()',
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ae47353d-9455-4411-a5ea-e4e079a46bf2' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'OrderHeaderID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'ae47353d-9455-4411-a5ea-e4e079a46bf2',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'OrderHeaderID',
        'Order Header ID',
        NULL,
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f7cc31fd-84a4-46cc-a883-f1b303b43279' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'CompanyID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'f7cc31fd-84a4-46cc-a883-f1b303b43279',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'CompanyID',
        'Company ID',
        'The selling company this instalment bills for. Stamped server-side from the order''s lines (D86), never authored; a multi-company order carries one schedule per company.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'D4238F34-2837-EF11-86D4-6045BDEE16E6',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd80d941c-6123-4dec-b62b-68f0fea25aff' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'InstallmentNumber')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'd80d941c-6123-4dec-b62b-68f0fea25aff',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'InstallmentNumber',
        'Installment Number',
        '1-based position within the order and company. Unique per (order, company). Part of the frozen document number, so it must not be renumbered after invoicing.',
        'INTEGER',
        4,
        10,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '912ee21d-dcde-4f7f-99c9-f77f730293ee' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'DueDate')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '912ee21d-dcde-4f7f-99c9-f77f730293ee',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'DueDate',
        'Due Date',
        'When this instalment is due. Re-datable while Scheduled; frozen once Invoiced. The earliest unpaid row''s DueDate is the order''s NextDueDate, which ageing reads.',
        'date',
        3,
        10,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8fdb348f-d2ba-4f56-97cd-6101d43665b0' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Amount')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '8fdb348f-d2ba-4f56-97cd-6101d43665b0',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Amount',
        'Amount',
        'The instalment amount. Per (order, company) the non-Canceled rows must sum to that company''s LineTotalGross once the order is Confirmed; enforced at confirm and again at invoicing.',
        'decimal',
        9,
        18,
        2,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c615094e-72cc-4d1d-9896-65e0a2fbb571' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Status')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'c615094e-72cc-4d1d-9896-65e0a2fbb571',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Status',
        'Status',
        'Scheduled | Invoiced | Paid | Canceled | WrittenOff. Scheduled -> Invoiced is Orders.IssueInstalmentInvoice; Invoiced <-> Paid follows the rollup; WrittenOff and Canceled are explicit and never overwritten.',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        'Scheduled',
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4dfe941d-ef3b-4095-a2b3-1d0ffc1ff5de' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'DocumentNumber')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '4dfe941d-ef3b-4095-a2b3-1d0ffc1ff5de',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'DocumentNumber',
        'Document Number',
        'The invoice number the customer holds, frozen by Orders.IssueInstalmentInvoice and never recomputed (D87). NULL while Scheduled. Format: ORD-1234-2, or ORD-1234-B2 on a company-split order.',
        'TEXT',
        80,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '46490338-70c9-47b8-8a72-0d2383899051' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'InvoicedAt')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '46490338-70c9-47b8-8a72-0d2383899051',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'InvoicedAt',
        'Invoiced At',
        'When the instalment was invoiced. NULL while Scheduled. Set once, never cleared.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2e77e9e8-9767-416a-8293-2bb58563314d' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'InvoicedByUserID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '2e77e9e8-9767-416a-8293-2bb58563314d',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'InvoicedByUserID',
        'Invoiced By User ID',
        'Who issued the instalment invoice.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'E1238F34-2837-EF11-86D4-6045BDEE16E6',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0b148b5c-b1cd-4469-9a78-55f470513be3' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'JournalEntryID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '0b148b5c-b1cd-4469-9a78-55f470513be3',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'JournalEntryID',
        'Journal Entry ID',
        'The AR reclass journal entry (Unbilled Receivable -> Accounts Receivable) booked when the instalment was invoiced. Soft reference into accounting. NULL until the reclass entry ships (AIDP-25).',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'fb9bd488-089e-4ac8-a0e7-e13f7daba0dd' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ExternalSystem')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'fb9bd488-089e-4ac8-a0e7-e13f7daba0dd',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'ExternalSystem',
        'External System',
        'The outbound system that holds the invoice (e.g. BillCom). Written by the delivery integration, not by Orders.',
        'TEXT',
        80,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c4bdffb5-4313-4fc0-a112-c7a8332aa09f' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ExternalInvoiceRef')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'c4bdffb5-4313-4fc0-a112-c7a8332aa09f',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'ExternalInvoiceRef',
        'External Invoice Ref',
        'The external system''s own invoice id, so "what is this invoice''s Bill.com id" is answerable from the database.',
        'TEXT',
        200,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '980ca142-a0bf-4e7e-abdd-0790fd0244f6' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'SentAt')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '980ca142-a0bf-4e7e-abdd-0790fd0244f6',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'SentAt',
        'Sent At',
        'When the invoice was delivered to the customer. NULL means unsent — the audit fact behind reversing an unsent invoice.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'cdde420f-a6fc-4a91-a388-138a05146c2a' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'AmountPaid')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'cdde420f-a6fc-4a91-a388-138a05146c2a',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'AmountPaid',
        'Amount Paid',
        'Trigger-maintained: payments named to this row plus the oldest-due-first share of payments applied to the order as a whole. Never authored.',
        'decimal',
        9,
        18,
        2,
        FALSE,
        '(0)',
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6c91efe9-8bba-4eaa-bef4-08e0e3cb3f41' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Balance')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '6c91efe9-8bba-4eaa-bef4-08e0e3cb3f41',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Balance',
        'Balance',
        'Trigger-maintained: Amount - AmountPaid, computed in the same statement as AmountPaid. Never authored.',
        'decimal',
        9,
        18,
        2,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ec720d5d-e3f1-4bc8-a4a7-9bdcc007e52e' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Description')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'ec720d5d-e3f1-4bc8-a4a7-9bdcc007e52e',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Description',
        'Description',
        'What this instalment is for, as it should print on the invoice (e.g. "Year 2 of 3").',
        'TEXT',
        1000,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'e3a49faf-a26b-4cea-9fae-8dfd747066ca' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Notes')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'e3a49faf-a26b-4cea-9fae-8dfd747066ca',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Notes',
        'Notes',
        'Free text. Editable at any status.',
        'TEXT',
        -1,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5fe9bd0f-e622-4c0a-a60e-890edb6d6c14' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = '__mj_CreatedAt')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '5fe9bd0f-e622-4c0a-a60e-890edb6d6c14',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        '__mj_CreatedAt',
        'Created At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ec0254f1-5673-4e6e-a681-96e127c150cf' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = '__mj_UpdatedAt')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'ec0254f1-5673-4e6e-a681-96e127c150cf',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        '__mj_UpdatedAt',
        'Updated At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('630369f3-035d-493b-94ca-0ae81fd10e78', 'C615094E-72CC-4D1D-9896-65E0A2FBB571', 1, 'Canceled', 'Canceled', NOW(), NOW());

/* SQL text to insert entity field value with ID e17c56b3-fa21-4d9c-80b5-ed95b13905ae */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('e17c56b3-fa21-4d9c-80b5-ed95b13905ae', 'C615094E-72CC-4D1D-9896-65E0A2FBB571', 2, 'Invoiced', 'Invoiced', NOW(), NOW());

/* SQL text to insert entity field value with ID a84d66fb-81c8-496e-b3c9-1cdafbf5df16 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('a84d66fb-81c8-496e-b3c9-1cdafbf5df16', 'C615094E-72CC-4D1D-9896-65E0A2FBB571', 3, 'Paid', 'Paid', NOW(), NOW());

/* SQL text to insert entity field value with ID 939b15cd-097d-4077-a7b7-27df245b3a60 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('939b15cd-097d-4077-a7b7-27df245b3a60', 'C615094E-72CC-4D1D-9896-65E0A2FBB571', 4, 'Scheduled', 'Scheduled', NOW(), NOW());

/* SQL text to insert entity field value with ID 309389cc-613b-4baf-8a2e-d5f01999de32 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('309389cc-613b-4baf-8a2e-d5f01999de32', 'C615094E-72CC-4D1D-9896-65E0A2FBB571', 5, 'WrittenOff', 'WrittenOff', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID C615094E-72CC-4D1D-9896-65E0A2FBB571 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='C615094E-72CC-4D1D-9896-65E0A2FBB571';


/* Create Entity Relationship: MJ_BizApps_Orders: Order Headers -> MJ_BizApps_Orders: Order Header Payment Schedules (One To Many via OrderHeaderID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'dfc641b6-5076-45ef-b60c-402a8d5882aa'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('dfc641b6-5076-45ef-b60c-402a8d5882aa', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 11, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '00f42878-f4c8-4826-98e1-ceeb552e6f6b'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('00f42878-f4c8-4826-98e1-ceeb552e6f6b', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', 'CompanyID', 'One To Many', TRUE, TRUE, 30, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '89e11df1-2f54-4879-8ac1-c87214603ff4'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('89e11df1-2f54-4879-8ac1-c87214603ff4', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', 'InvoicedByUserID', 'One To Many', TRUE, TRUE, 118, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'c939aeb5-f2b1-4a80-bf4e-e16232476970'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('c939aeb5-f2b1-4a80-bf4e-e16232476970', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', '83A06268-2C96-400F-9CC8-21EEEF6654D1', 'OrderHeaderPaymentScheduleID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a3e2aab0-53c2-4b01-9ec7-724149ba8b75' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'OrderHeader')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'a3e2aab0-53c2-4b01-9ec7-724149ba8b75',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'OrderHeader',
        'Order Header',
        NULL,
        'TEXT',
        80,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c3812c66-52ed-42ac-b2ae-e43f3576809b' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'Company')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'c3812c66-52ed-42ac-b2ae-e43f3576809b',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'Company',
        'Company',
        NULL,
        'TEXT',
        100,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'af2fe195-4bcb-401a-99b2-a17ffc9e59f3' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'InvoicedByUser')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'af2fe195-4bcb-401a-99b2-a17ffc9e59f3',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560') + 1,
        'InvoicedByUser',
        'Invoiced By User',
        NULL,
        'TEXT',
        200,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Order Header Payment Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Header Payment Schedules
-- Item: Permissions for vwOrderHeaderPaymentSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Header Payment Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Header Payment Schedules
-- Item: spCreateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Header Payment Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Header Payment Schedules
-- Item: spUpdateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Header Payment Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Header Payment Schedules
-- Item: spDeleteOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for PaymentLine */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Lines
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PaymentHeaderID in table PaymentLine;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Payment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Lines
-- Item: Permissions for vwPaymentLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Payment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Lines
-- Item: spCreatePaymentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR PaymentLine
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Payment Lines */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Payment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Lines
-- Item: spUpdatePaymentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR PaymentLine
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Payment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Lines
-- Item: spDeletePaymentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR PaymentLine
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Payment Lines */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 4 new entity field(s) */
-- (CodeGen's +100000 Sequence bump for entity EBFF8EAF-1EDE-4988-B32D-92CDE85E5560 removed by hand — see the migration header.);


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" IS 'One instalment of an order''s billing schedule (D85). Editable while Scheduled provided the per-company sum still ties to the order; immutable once Invoiced (D88). An order with no rows is billed as one implicit instalment on its DueDate.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."CompanyID" IS 'The selling company this instalment bills for. Stamped server-side from the order''s lines (D86), never authored; a multi-company order carries one schedule per company.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."InstallmentNumber" IS '1-based position within the order and company. Unique per (order, company). Part of the frozen document number, so it must not be renumbered after invoicing.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."DueDate" IS 'When this instalment is due. Re-datable while Scheduled; frozen once Invoiced. The earliest unpaid row''s DueDate is the order''s NextDueDate, which ageing reads.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Amount" IS 'The instalment amount. Per (order, company) the non-Canceled rows must sum to that company''s LineTotalGross once the order is Confirmed; enforced at confirm and again at invoicing.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Status" IS 'Scheduled | Invoiced | Paid | Canceled | WrittenOff. Scheduled -> Invoiced is Orders.IssueInstalmentInvoice; Invoiced <-> Paid follows the rollup; WrittenOff and Canceled are explicit and never overwritten.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."DocumentNumber" IS 'The invoice number the customer holds, frozen by Orders.IssueInstalmentInvoice and never recomputed (D87). NULL while Scheduled. Format: ORD-1234-2, or ORD-1234-B2 on a company-split order.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."InvoicedAt" IS 'When the instalment was invoiced. NULL while Scheduled. Set once, never cleared.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."InvoicedByUserID" IS 'Who issued the instalment invoice.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."JournalEntryID" IS 'The AR reclass journal entry (Unbilled Receivable -> Accounts Receivable) booked when the instalment was invoiced. Soft reference into accounting. NULL until the reclass entry ships (AIDP-25).';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."ExternalSystem" IS 'The outbound system that holds the invoice (e.g. BillCom). Written by the delivery integration, not by Orders.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."ExternalInvoiceRef" IS 'The external system''s own invoice id, so "what is this invoice''s Bill.com id" is answerable from the database.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."SentAt" IS 'When the invoice was delivered to the customer. NULL means unsent — the audit fact behind reversing an unsent invoice.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."AmountPaid" IS 'Trigger-maintained: payments named to this row plus the oldest-due-first share of payments applied to the order as a whole. Never authored.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Balance" IS 'Trigger-maintained: Amount - AmountPaid, computed in the same statement as AmountPaid. Never authored.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Description" IS 'What this instalment is for, as it should print on the invoice (e.g. "Year 2 of 3").';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Notes" IS 'Free text. Editable at any status.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentLine"."OrderHeaderPaymentScheduleID" IS 'The instalment this allocation settles, when the payer said which one ("this is for the 2027 payment"). NULL applies the money to the order as a whole, oldest instalment first. Frozen with the rest of the allocation once the payment is Captured.';


-- ===================== Other =====================

-- -----------------------------------------------------------------------------
-- 3. spRecalcOrderHeaderPaymentSchedule — AmountPaid / Balance / Status per row.
--
--    Named payments (OrderHeaderPaymentScheduleID set) count against their row.
--    Unnamed payments are the order-level total, cascaded oldest-due-first into
--    whatever room each row has left after its named payments. A window SUM gives
--    the running room, so the whole thing is one UPDATE.
--
--    Status mirrors spRecalcOrderHeaderTotals: derived between Invoiced and Paid,
--    and NEVER overwrites Scheduled (not yet invoiced, whatever was prepaid),
--    Canceled or WrittenOff, which are explicit acts.
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spRecalcOrderHeaderPaymentSchedule"(
    p_order_header_ids UUID[]
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_order_header_ids IS NULL OR array_length(p_order_header_ids, 1) IS NULL THEN
        RETURN;
    END IF;

    WITH ids AS (
        SELECT DISTINCT unnest(p_order_header_ids) AS "ID"
    ),
    named AS (
        SELECT pl."OrderHeaderPaymentScheduleID" AS "ScheduleID", SUM(pl."Amount") AS "Paid"
        FROM __mj_BizAppsOrders."PaymentLine" pl
        JOIN __mj_BizAppsOrders."PaymentHeader" ph ON ph."ID" = pl."PaymentHeaderID"
        JOIN ids ON ids."ID" = pl."OrderHeaderID"
        WHERE pl."OrderHeaderPaymentScheduleID" IS NOT NULL
          AND ph."Status" IN ('Captured','Refunded','Disputed')
        GROUP BY pl."OrderHeaderPaymentScheduleID"
    ),
    unnamed AS (
        SELECT pl."OrderHeaderID", SUM(pl."Amount") AS "Paid"
        FROM __mj_BizAppsOrders."PaymentLine" pl
        JOIN __mj_BizAppsOrders."PaymentHeader" ph ON ph."ID" = pl."PaymentHeaderID"
        JOIN ids ON ids."ID" = pl."OrderHeaderID"
        WHERE pl."OrderHeaderPaymentScheduleID" IS NULL
          AND ph."Status" IN ('Captured','Refunded','Disputed')
        GROUP BY pl."OrderHeaderID"
    ),
    room AS (
        SELECT s."ID",
               s."OrderHeaderID",
               s."Amount",
               s."Status",
               COALESCE(n."Paid", 0) AS "Named",
               CASE WHEN s."Status" = 'Canceled' THEN 0
                    ELSE GREATEST(s."Amount" - COALESCE(n."Paid", 0), 0)
               END AS "Room",
               SUM(CASE WHEN s."Status" = 'Canceled' THEN 0
                        ELSE GREATEST(s."Amount" - COALESCE(n."Paid", 0), 0)
                   END) OVER (PARTITION BY s."OrderHeaderID"
                              ORDER BY s."DueDate", s."InstallmentNumber", s."CompanyID"
                              ROWS UNBOUNDED PRECEDING) AS "RoomThrough",
               COALESCE(u."Paid", 0) AS "Unnamed"
        FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
        JOIN ids ON ids."ID" = s."OrderHeaderID"
        LEFT JOIN named n ON n."ScheduleID" = s."ID"
        LEFT JOIN unnamed u ON u."OrderHeaderID" = s."OrderHeaderID"
    ),
    computed AS (
        SELECT "ID", "Status", "Amount",
               "Named" + CASE WHEN "Unnamed" >= "RoomThrough" THEN "Room"
                              WHEN "Unnamed" > "RoomThrough" - "Room" THEN "Unnamed" - ("RoomThrough" - "Room")
                              ELSE 0 END AS "Paid"
        FROM room
    ),
    final AS (
        SELECT "ID",
               "Paid",
               "Amount" - "Paid" AS "Balance",
               CASE WHEN "Status" IN ('Scheduled','Canceled','WrittenOff') THEN "Status"
                    WHEN "Amount" - "Paid" <= 0 THEN 'Paid'
                    ELSE 'Invoiced'
               END AS "NewStatus"
        FROM computed
    )
    UPDATE __mj_BizAppsOrders."OrderHeaderPaymentSchedule" AS s
    SET "AmountPaid" = f."Paid",
        "Balance" = f."Balance",
        "Status" = f."NewStatus"
    FROM final f
    WHERE s."ID" = f."ID"
      AND (s."AmountPaid" IS DISTINCT FROM f."Paid"
           OR s."Balance" IS DISTINCT FROM f."Balance"
           OR s."Status" IS DISTINCT FROM f."NewStatus");
END;
$$;

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spRecalcOrderHeaderTotals"(
    p_order_header_ids UUID[]
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_order_header_ids IS NULL OR array_length(p_order_header_ids, 1) IS NULL THEN
        RETURN;
    END IF;

    UPDATE __mj_BizAppsOrders."OrderHeader" AS o
    SET "TotalGross" = COALESCE(l."LineTotal", 0),
        "AmountPaid" = COALESCE(p."Paid", 0),
        "Balance"    = COALESCE(l."LineTotal", 0) - COALESCE(p."Paid", 0),
        "FulfillmentStatus" =
            CASE
                WHEN o."Status" IN ('Draft', 'Quoted', 'Voided') THEN 'Pending'
                WHEN COALESCE(f."RequiresFulfillmentCount", 0) = 0 THEN 'NotApplicable'
                WHEN f."FulfilledCount" = f."RequiresFulfillmentCount" THEN 'Fulfilled'
                WHEN f."FulfilledCount" > 0 THEN 'PartiallyFulfilled'
                ELSE 'Pending'
            END
    FROM unnest(p_order_header_ids) AS ids("ID")
    LEFT JOIN LATERAL (
        SELECT SUM(ol."LineTotalGross") AS "LineTotal"
        FROM __mj_BizAppsOrders."OrderLine" ol
        WHERE ol."OrderHeaderID" = ids."ID"
    ) l ON TRUE
    LEFT JOIN LATERAL (
        SELECT SUM(pl."Amount") AS "Paid"
        FROM __mj_BizAppsOrders."PaymentLine" pl
        JOIN __mj_BizAppsOrders."PaymentHeader" ph ON ph."ID" = pl."PaymentHeaderID"
        WHERE pl."OrderHeaderID" = ids."ID"
          AND ph."Status" IN ('Captured', 'Refunded', 'Disputed')
    ) p ON TRUE
    LEFT JOIN LATERAL (
        SELECT
            COUNT(CASE WHEN pt."RequiresFulfillment" = TRUE AND ol."ReversesOrderLineID" IS NULL THEN 1 END) AS "RequiresFulfillmentCount",
            COUNT(CASE WHEN pt."RequiresFulfillment" = TRUE AND ol."ReversesOrderLineID" IS NULL AND ol."FulfillmentStatus" = 'Fulfilled' THEN 1 END) AS "FulfilledCount"
        FROM __mj_BizAppsOrders."OrderLine" ol
        JOIN __mj_BizAppsOrders."Product" pr ON pr."ID" = ol."ProductID"
        JOIN __mj_BizAppsOrders."ProductType" pt ON pt."ID" = pr."ProductTypeID"
        WHERE ol."OrderHeaderID" = ids."ID"
    ) f ON TRUE
    WHERE o."ID" = ids."ID";

    PERFORM __mj_BizAppsOrders."spRecalcOrderHeaderPaymentSchedule"(p_order_header_ids);
END;
$$;

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trg_OrderHeaderPaymentSchedule_RollupTotals_fn"()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_ids UUID[];
BEGIN
    IF pg_trigger_depth() > 1 THEN
        RETURN NULL;
    END IF;
    IF TG_OP = 'DELETE' THEN
        v_ids := ARRAY[OLD."OrderHeaderID"];
    ELSIF TG_OP = 'INSERT' THEN
        v_ids := ARRAY[NEW."OrderHeaderID"];
    ELSE
        v_ids := ARRAY[NEW."OrderHeaderID", OLD."OrderHeaderID"];
    END IF;
    PERFORM __mj_BizAppsOrders."spRecalcOrderHeaderPaymentSchedule"(v_ids);
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS "trg_OrderHeaderPaymentSchedule_RollupTotals" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule";
CREATE TRIGGER "trg_OrderHeaderPaymentSchedule_RollupTotals"
    AFTER INSERT OR UPDATE OR DELETE ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trg_OrderHeaderPaymentSchedule_RollupTotals_fn"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trg_OrderHeaderPaymentSchedule_Immutable_fn"()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD."Status" <> 'Scheduled' THEN
            RAISE EXCEPTION 'An instalment cannot be deleted once it is Invoiced (the customer holds its number). Cancel or write it off instead.'
                USING ERRCODE = 'P0001';
        END IF;
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS "trg_OrderHeaderPaymentSchedule_Immutable" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule";
CREATE TRIGGER "trg_OrderHeaderPaymentSchedule_Immutable"
    AFTER UPDATE OR DELETE ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trg_OrderHeaderPaymentSchedule_Immutable_fn"();

DROP VIEW IF EXISTS __mj_BizAppsOrders."vwOrderHeaders" CASCADE;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeaders"
AS
SELECT
    g.*,
    nd."NextDueDate",
    CASE WHEN g."Balance" > 0 AND nd."NextDueDate" IS NOT NULL AND nd."NextDueDate" < bt."Today" AND g."Status" NOT IN ('Draft','Quoted','Voided')
         THEN 1 ELSE 0 END AS "IsOverdue"
FROM __mj_BizAppsOrders."vwOrderHeadersGenerated" g
CROSS JOIN LATERAL (
    SELECT COALESCE(
        (SELECT MIN(s."DueDate")
           FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
          WHERE s."OrderHeaderID" = g."ID"
            AND s."Status" IN ('Scheduled','Invoiced')
            AND s."Balance" > 0),
        g."DueDate") AS "NextDueDate"
) nd
CROSS JOIN __mj_BizAppsCommon."fnBusinessToday"() AS bt;

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL (entity + field metadata, vwOrderHeaderPaymentSchedules,
-- CRUD procs, permissions, the NextDueDate virtual field on Order Headers, and the
-- PaymentLine column) is folded here by scripts/append-codegen.sh.
-- =============================================================================


/* SQL generated to create new entity MJ_BizApps_Orders: Order Header Payment Schedules */

/* SQL text to insert 25 new entity field(s) */
-- (Sequence bump for Payment Lines removed by hand: the new field is sequenced after MAX below, so existing rows keep their order.)

/* spUpdate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

/* spUpdate Permissions for MJ_BizApps_Orders: Payment Lines */
