-- =============================================================================
-- PostgreSQL counterpart of V202609291002__v5.20.0__ExternalPayment.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 50 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- ExternalPayment and PaymentProviderSyncState — the payment poller's ledger and watermark.
--
-- golive #148: poll Bill.com for receivable payments and create exactly one Payment per cleared
-- payment. ExternalPayment records EVERY rail payment the poller has seen and what it did with it —
-- Captured (with the PaymentHeader it made), Held (not yet cleared, or an unknown status), Unmatched
-- (an invoice we did not issue), Ignored, Refused, or ReversalNeeded (captured, and the rail now says void).
-- The audit trail and the exceptions worklist are the same table. The D19 idempotency guarantee is
-- PaymentHeader.IdempotencyKey ('billcom:0rp…') and its unique index; this row is the cheap lookup
-- in front of it and the answer to "why was this payment not applied".
--
-- PaymentProviderSyncState is the poll watermark per provider row per rail object. Orders-owned
-- because the MJ sync engine's watermark is keyed by entity map, which this integration does not use.
--
-- Plain DDL, GO-separated, one sp_addextendedproperty per description (the #219/#220 shape).
-- No __mj_CreatedAt/__mj_UpdatedAt, no FK indexes — CodeGen owns both.
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."ExternalPayment" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentProviderID" UUID NOT NULL,
 "ExternalPaymentRef" VARCHAR(100) NOT NULL,
 "ExternalCustomerRef" VARCHAR(100) NULL,
 "Amount" DECIMAL(18,2) NOT NULL,
 "UnappliedAmount" DECIMAL(18,2) NOT NULL DEFAULT 0,
 "PaymentDate" DATE NULL,
 "ExternalStatus" VARCHAR(40) NULL,
 "ExternalUpdatedAt" TIMESTAMPTZ NULL,
 "Disposition" VARCHAR(20) NOT NULL,
 "DispositionReason" VARCHAR(500) NULL,
 "PaymentHeaderID" UUID NULL,
 "Payload" TEXT NULL,
 "FirstSeenAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "LastSeenAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CONSTRAINT "PK_ExternalPayment" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_ExternalPayment_PaymentProvider" FOREIGN KEY ("PaymentProviderID") REFERENCES __mj_BizAppsOrders."PaymentProvider"("ID"),
 CONSTRAINT "FK_ExternalPayment_PaymentHeader" FOREIGN KEY ("PaymentHeaderID") REFERENCES __mj_BizAppsOrders."PaymentHeader"("ID"),
 CONSTRAINT "UQ_ExternalPayment_Ref" UNIQUE ("PaymentProviderID", "ExternalPaymentRef"),
 CONSTRAINT "CK_ExternalPayment_Disposition" CHECK ("Disposition" IN ('Captured', 'Held', 'Unmatched', 'Refused', 'Ignored', 'Reapplied', 'ReversalNeeded')),
 -- A captured payment always knows which PaymentHeader it made.
 CONSTRAINT "CK_ExternalPayment_CapturedHasHeader" CHECK ("Disposition" <> 'Captured' OR "PaymentHeaderID" IS NOT NULL)
);

CREATE TABLE __mj_BizAppsOrders."PaymentProviderSyncState" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentProviderID" UUID NOT NULL,
 "ObjectName" VARCHAR(100) NOT NULL,
 "Watermark" VARCHAR(100) NULL,
 "LastPolledAt" TIMESTAMPTZ NULL,
 "LastSucceededAt" TIMESTAMPTZ NULL,
 "LastError" TEXT NULL,
 CONSTRAINT "PK_PaymentProviderSyncState" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_PaymentProviderSyncState_PaymentProvider" FOREIGN KEY ("PaymentProviderID") REFERENCES __mj_BizAppsOrders."PaymentProvider"("ID"),
 CONSTRAINT "UQ_PaymentProviderSyncState" UNIQUE ("PaymentProviderID", "ObjectName")
);

ALTER TABLE __mj_BizAppsOrders."ExternalPayment"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalPayment */
ALTER TABLE __mj_BizAppsOrders."ExternalPayment"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.PaymentProviderSyncState */
ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.PaymentProviderSyncState */
ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentProviderID" ON __mj_BizAppsOrders."ExternalPayment" ("PaymentProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentHeaderID" ON __mj_BizAppsOrders."ExternalPayment" ("PaymentHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentProviderSyncState_PaymentProviderID" ON __mj_BizAppsOrders."PaymentProviderSyncState" ("PaymentProviderID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwExternalPayments';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwExternalPayments"
AS SELECT
    e.*,
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."PaymentNumber" AS "PaymentHeader"
FROM
    __mj_BizAppsOrders."ExternalPayment" AS e
INNER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    e."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentHeader" AS "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"
  ON
    e."PaymentHeaderID" = "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwPaymentProviderSyncStates';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwPaymentProviderSyncStates"
AS SELECT
    p.*,
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider"
FROM
    __mj_BizAppsOrders."PaymentProviderSyncState" AS p
INNER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    p."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateExternalPayment]
--     @ID UUID = NULL,
--     @PaymentProviderID UUID,
--     @ExternalPaymentRef VARCHAR(100),
--     @ExternalCustomerRe...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateExternalPayment]
--     @ID UUID,
--     @PaymentProviderID UUID = NULL,
--     @ExternalPaymentRef VARCHAR(100) = NULL,
--     @ExternalCus...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteExternalPayment]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[ExternalPayment]
--     WHERE
--         ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreatePaymentProviderSyncState]
--     @ID UUID = NULL,
--     @PaymentProviderID UUID,
--     @ObjectName VARCHAR(100),
--     @Watermark_Clear b...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdatePaymentProviderSyncState]
--     @ID UUID,
--     @PaymentProviderID UUID = NULL,
--     @ObjectName VARCHAR(100) = NULL,
--     @Watermark_...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeletePaymentProviderSyncState]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[PaymentProviderSyncState]
-- ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateExternalPayment
-- ON __mj_BizAppsOrders."ExternalPayment"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."ExternalPaymen

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdatePaymentProviderSyncState
-- ON __mj_BizAppsOrders."PaymentProviderSyncState"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         [__mj_BizAppsOrder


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
         'bf3b92da-2c31-4c81-87ba-6ce08fc5b85d',
         'MJ_BizApps_Orders: External Payments',
         'External Payments',
         'Every receivable payment the poller has seen on an external AR rail (Bill.com), and what it did with it. Captured rows name the PaymentHeader they created; Held, Unmatched and ReversalNeeded rows are the exceptions worklist. The idempotency guarantee itself is PaymentHeader.IdempotencyKey; this is the lookup in front of it and the audit trail.',
         NULL,
         'ExternalPayment',
         'vwExternalPayments',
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

/* SQL generated to add new entity MJ_BizApps_Orders: External Payments to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'bf3b92da-2c31-4c81-87ba-6ce08fc5b85d', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Payments for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('bf3b92da-2c31-4c81-87ba-6ce08fc5b85d', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Payments for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('bf3b92da-2c31-4c81-87ba-6ce08fc5b85d', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Payments for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('bf3b92da-2c31-4c81-87ba-6ce08fc5b85d', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to create new entity MJ_BizApps_Orders: Payment Provider Sync States */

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
         'cc876ff9-d182-498d-8d34-e109adf56a0e',
         'MJ_BizApps_Orders: Payment Provider Sync States',
         'Payment Provider Sync States',
         'Poll watermark and last-run outcome per provider row per rail object (e.g. receivable-payments). Advanced only after a pass completes without a fault.',
         NULL,
         'PaymentProviderSyncState',
         'vwPaymentProviderSyncStates',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Payment Provider Sync States to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'cc876ff9-d182-498d-8d34-e109adf56a0e', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Provider Sync States for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('cc876ff9-d182-498d-8d34-e109adf56a0e', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Provider Sync States for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('cc876ff9-d182-498d-8d34-e109adf56a0e', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Provider Sync States for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('cc876ff9-d182-498d-8d34-e109adf56a0e', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."ExternalPayment" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."ExternalPayment" */
UPDATE __mj_BizAppsOrders."ExternalPayment" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.ExternalPayment */
ALTER TABLE __mj_BizAppsOrders."ExternalPayment" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalPayment"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."ExternalPayment" */
UPDATE __mj_BizAppsOrders."ExternalPayment" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalPayment */
ALTER TABLE __mj_BizAppsOrders."ExternalPayment" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalPayment"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."PaymentProviderSyncState" */
UPDATE __mj_BizAppsOrders."PaymentProviderSyncState" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.PaymentProviderSyncState */
ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."PaymentProviderSyncState" */
UPDATE __mj_BizAppsOrders."PaymentProviderSyncState" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.PaymentProviderSyncState */
ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."PaymentProviderSyncState"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '035c9d20-ea33-4144-aba6-369d1d66f935' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'ID')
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
        '035c9d20-ea33-4144-aba6-369d1d66f935',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c11aa055-85e2-4d56-bbd4-fd90b86756d0' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'PaymentProviderID')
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
        'c11aa055-85e2-4d56-bbd4-fd90b86756d0',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'PaymentProviderID',
        'Payment Provider ID',
        'The provider row (rail + company) the payment was read from.',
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
        'FDC49E63-B229-40BB-9ABC-F384D7750123',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4b274763-06f1-410c-9a8f-60ef285da244' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'ExternalPaymentRef')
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
        '4b274763-06f1-410c-9a8f-60ef285da244',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'ExternalPaymentRef',
        'External Payment Ref',
        'The rail''s payment id (Bill.com 0rp…). Unique per provider.',
        'TEXT',
        200,
        0,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '45ab2005-2ad6-4099-b9f5-4cbbc8c23bfa' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'ExternalCustomerRef')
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
        '45ab2005-2ad6-4099-b9f5-4cbbc8c23bfa',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'ExternalCustomerRef',
        'External Customer Ref',
        'The rail''s customer id the payment came from.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3abdcb7e-5549-4ede-9e47-3e6789e96f9d' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'Amount')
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
        '3abdcb7e-5549-4ede-9e47-3e6789e96f9d',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'Amount',
        'Amount',
        'The payment''s gross amount as the rail reports it.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0eac9798-4fe1-4d59-96f9-37410f441fe0' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'UnappliedAmount')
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
        '0eac9798-4fe1-4d59-96f9-37410f441fe0',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'UnappliedAmount',
        'Unapplied Amount',
        'The part the rail has not applied to any invoice (over-payment or unlinked). Stays on the rail as the customer''s credit.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b1755b9b-a887-440a-b13f-391b7ba33328' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'PaymentDate')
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
        'b1755b9b-a887-440a-b13f-391b7ba33328',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'PaymentDate',
        'Payment Date',
        'When the rail says funds moved.',
        'date',
        3,
        10,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7b26fe6c-e304-4b63-89e5-6ff4afc6dc5f' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'ExternalStatus')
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
        '7b26fe6c-e304-4b63-89e5-6ff4afc6dc5f',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'ExternalStatus',
        'External Status',
        'The rail''s status string, verbatim, as last seen.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd515c784-70d5-4a2f-8941-e355391b399f' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'ExternalUpdatedAt')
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
        'd515c784-70d5-4a2f-8941-e355391b399f',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'ExternalUpdatedAt',
        'External Updated At',
        'The rail''s updatedTime as last seen — the watermark candidate.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'bb6560e3-6e78-4b6d-a11b-f7d45253c370' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'Disposition')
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
        'bb6560e3-6e78-4b6d-a11b-f7d45253c370',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'Disposition',
        'Disposition',
        'Captured, Held (pending or unknown status), Unmatched (an invoice we did not issue), Refused (Orders.CapturePayment refused it — a split-company order, an ambiguous payer, a configuration fault), Ignored (nothing to do, or set aside by a person), Reapplied (captured, and the rail has since applied it to different invoices), ReversalNeeded (captured, and the rail now reports it reversed).',
        'TEXT',
        40,
        0,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '64dd727b-80b2-4a3f-bc00-fe12e54fea56' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'DispositionReason')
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
        '64dd727b-80b2-4a3f-bc00-fe12e54fea56',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'DispositionReason',
        'Disposition Reason',
        'Why, in words a person can act on.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b1761381-eccc-45e1-ba4e-55165eb9286d' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'PaymentHeaderID')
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
        'b1761381-eccc-45e1-ba4e-55165eb9286d',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'PaymentHeaderID',
        'Payment Header ID',
        'The Orders payment created for a Captured row.',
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
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '10bfebe2-6343-47ad-85a9-c8adae725f7a' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'Payload')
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
        '10bfebe2-6343-47ad-85a9-c8adae725f7a',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'Payload',
        'Payload',
        'The rail''s record as received, JSON, for the audit trail.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7c9456d8-4266-44b5-a113-241b7b656478' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'FirstSeenAt')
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
        '7c9456d8-4266-44b5-a113-241b7b656478',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'FirstSeenAt',
        'First Seen At',
        'First poll that saw this payment.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '62938db4-026e-4bee-9059-3695bcb5dfb2' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'LastSeenAt')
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
        '62938db4-026e-4bee-9059-3695bcb5dfb2',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'LastSeenAt',
        'Last Seen At',
        'Most recent poll that saw this payment.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1864dcf1-a508-49c6-b0c1-c55252a49813' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = '__mj_CreatedAt')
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
        '1864dcf1-a508-49c6-b0c1-c55252a49813',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3507a4cd-b05f-42e3-a45b-afaeff763dd1' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = '__mj_UpdatedAt')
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
        '3507a4cd-b05f-42e3-a45b-afaeff763dd1',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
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

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '542954ce-513f-4691-8848-6f92754c387b' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'ID')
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
        '542954ce-513f-4691-8848-6f92754c387b',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b993912b-46ea-435e-8e9f-9b527f583596' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'PaymentProviderID')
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
        'b993912b-46ea-435e-8e9f-9b527f583596',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'PaymentProviderID',
        'Payment Provider ID',
        'The provider row (rail + company) this watermark belongs to.',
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
        'FDC49E63-B229-40BB-9ABC-F384D7750123',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c7b2055e-556b-45cb-a2d7-571029515688' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'ObjectName')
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
        'c7b2055e-556b-45cb-a2d7-571029515688',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'ObjectName',
        'Object Name',
        'The rail object polled, e.g. receivable-payments.',
        'TEXT',
        200,
        0,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1af06c51-62e2-4949-9489-c1ffc7be79e7' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'Watermark')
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
        '1af06c51-62e2-4949-9489-c1ffc7be79e7',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'Watermark',
        'Watermark',
        'The rail''s max updatedTime seen on the last clean pass (ISO). The next pass reads from one day before it; dedupe is by payment id.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a3f1ccbd-a2a5-44d9-960e-01a6066da070' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'LastPolledAt')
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
        'a3f1ccbd-a2a5-44d9-960e-01a6066da070',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'LastPolledAt',
        'Last Polled At',
        'When the last pass started.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0ffa66f4-0dfb-4cb5-8810-03bb01e0cf34' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'LastSucceededAt')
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
        '0ffa66f4-0dfb-4cb5-8810-03bb01e0cf34',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'LastSucceededAt',
        'Last Succeeded At',
        'When the last pass completed without a fault.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ebc0273e-bd40-4b9d-9ee7-be1a16c65774' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'LastError')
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
        'ebc0273e-bd40-4b9d-9ee7-be1a16c65774',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'LastError',
        'Last Error',
        'The fault that stopped the last pass, if any.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ca825ef3-9533-4c16-8785-fdd4363b5a89' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = '__mj_CreatedAt')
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
        'ca825ef3-9533-4c16-8785-fdd4363b5a89',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2c099c9f-16c7-47b9-941c-05df22899ede' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = '__mj_UpdatedAt')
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
        '2c099c9f-16c7-47b9-941c-05df22899ede',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '0c7b3128-adb5-4888-8ef5-216942e7504b'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('0c7b3128-adb5-4888-8ef5-216942e7504b', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD', 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', 'PaymentHeaderID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '15d08ba2-9836-4411-9d53-fa520ad6ae60'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('15d08ba2-9836-4411-9d53-fa520ad6ae60', 'FDC49E63-B229-40BB-9ABC-F384D7750123', 'CC876FF9-D182-498D-8D34-E109ADF56A0E', 'PaymentProviderID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'cb2dcd4b-d2cb-4fc6-a33e-6b346052c748'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('cb2dcd4b-d2cb-4fc6-a33e-6b346052c748', 'FDC49E63-B229-40BB-9ABC-F384D7750123', 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', 'PaymentProviderID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b6b0bb4d-1c04-42d8-b4ea-44cc9ddeeaf5' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'PaymentProvider')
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
        'b6b0bb4d-1c04-42d8-b4ea-44cc9ddeeaf5',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'PaymentProvider',
        'Payment Provider',
        NULL,
        'TEXT',
        400,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b4ccee7a-e75d-476e-a702-ddb040fec7e3' OR ("EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D' AND "Name" = 'PaymentHeader')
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
        'b4ccee7a-e75d-476e-a702-ddb040fec7e3',
        'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D', -- "Entity": "MJ_BizApps_Orders": "External" "Payments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'),
        'PaymentHeader',
        'Payment Header',
        NULL,
        'TEXT',
        80,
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

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7eca88cf-09dc-4b95-a216-00d877fe4ed7' OR ("EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E' AND "Name" = 'PaymentProvider')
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
        '7eca88cf-09dc-4b95-a216-00d877fe4ed7',
        'CC876FF9-D182-498D-8D34-E109ADF56A0E', -- "Entity": "MJ_BizApps_Orders": "Payment" "Provider" "Sync" "States"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'),
        'PaymentProvider',
        'Payment Provider',
        NULL,
        'TEXT',
        400,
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


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalPayments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: External Payments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Payments
-- Item: Permissions for vwExternalPayments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalPayments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: External Payments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Payments
-- Item: spCreateExternalPayment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ExternalPayment
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: External Payments */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: External Payments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Payments
-- Item: spUpdateExternalPayment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ExternalPayment
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: External Payments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Payments
-- Item: spDeleteExternalPayment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ExternalPayment
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: External Payments */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalPayment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for PaymentProviderSyncState */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Provider Sync States
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PaymentProviderID in table PaymentProviderSyncState;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentProviderSyncStates" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Payment Provider Sync States */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Provider Sync States
-- Item: Permissions for vwPaymentProviderSyncStates
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentProviderSyncStates" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Payment Provider Sync States */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Provider Sync States
-- Item: spCreatePaymentProviderSyncState
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR PaymentProviderSyncState
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Payment Provider Sync States */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Payment Provider Sync States */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Provider Sync States
-- Item: spUpdatePaymentProviderSyncState
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR PaymentProviderSyncState
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Payment Provider Sync States */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Provider Sync States
-- Item: spDeletePaymentProviderSyncState
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR PaymentProviderSyncState
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Payment Provider Sync States */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentProviderSyncState" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Every receivable payment the poller has seen on an external AR rail (Bill.com), and what it did with it. Captured rows name the PaymentHeader they created; Held, Unmatched and ReversalNeeded rows are the exceptions worklist. The idempotency guarantee itself is PaymentHeader.IdempotencyKey; this is the lookup in front of it and the audit trail.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The provider row (rail + company) the payment was read from.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'PaymentProviderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s payment id (Bill.com 0rp…). Unique per provider.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'ExternalPaymentRef';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s customer id the payment came from.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'ExternalCustomerRef';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The payment''s gross amount as the rail reports it.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'Amount';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The part the rail has not applied to any invoice (over-payment or unlinked). Stays on the rail as the customer''s credit.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'UnappliedAmount';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the rail says funds moved.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'PaymentDate';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s status string, verbatim, as last seen.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'ExternalStatus';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s updatedTime as last seen — the watermark candidate.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'ExternalUpdatedAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Captured, Held (pending or unknown status), Unmatched (an invoice we did not issue), Refused (Orders.CapturePayment refused it — a split-company order, an ambiguous payer, a configuration fault), Ignored (nothing to do, or set aside by a person), Reapplied (captured, and the rail has since applied it to different invoices), ReversalNeeded (captured, and the rail now reports it reversed).', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'Disposition';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Why, in words a person can act on.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'DispositionReason';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The Orders payment created for a Captured row.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'PaymentHeaderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s record as received, JSON, for the audit trail.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'Payload';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'First poll that saw this payment.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'FirstSeenAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Most recent poll that saw this payment.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalPayment', N'COLUMN', N'LastSeenAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Poll watermark and last-run outcome per provider row per rail object (e.g. receivable-payments). Advanced only after a pass completes without a fault.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The provider row (rail + company) this watermark belongs to.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'PaymentProviderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail object polled, e.g. receivable-payments.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'ObjectName';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s max updatedTime seen on the last clean pass (ISO). The next pass reads from one day before it; dedupe is by payment id.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'Watermark';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the last pass started.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'LastPolledAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the last pass completed without a fault.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'LastSucceededAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The fault that stopped the last pass, if any.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'PaymentProviderSyncState', N'COLUMN', N'LastError';


-- ===================== Other =====================

-- -----------------------------------------------------------------------------
-- Descriptions
-- -----------------------------------------------------------------------------

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the External Payments and Payment Provider Sync States entities, their fields, relationships,
-- base views, CRUD procedures and permissions. Produced by MJ CodeGen 6.1 against
-- MJ_BizAppsSales_QA on 2026-09-21 and carved to this migration's objects (the same run also
-- regenerated Event Products / Order Lines objects from unrelated drift; those are not here).
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: External Payments */

/* spUpdate Permissions for MJ_BizApps_Orders: External Payments */

/* spUpdate Permissions for MJ_BizApps_Orders: Payment Provider Sync States */
