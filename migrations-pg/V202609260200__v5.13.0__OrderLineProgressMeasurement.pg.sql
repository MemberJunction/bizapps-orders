-- =============================================================================
-- PostgreSQL counterpart of V202609260200__v5.13.0__OrderLineProgressMeasurement.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 42 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609260200 — Percentage-of-completion revenue recognition (W10)
-- (bc-aidp-next-golive#241 · orders PR #201 plan Part F · D90)
-- =============================================================================
-- The three shipped revenue-recognition types answer "given what we know at
-- booking, when is this earned?" and are evaluated once, inside the booking
-- transaction. Percentage-of-completion answers a different question — "given
-- what we now know about progress, how much should be earned TO DATE?" — and the
-- answer is not knowable at booking (plan §9.1). So it is not a fourth booking
-- driver. Instead:
--
--   1. RevenueRecognitionType.ScheduleBasis — 'AtBooking' (the three existing
--      types, by default, with no backfill) or 'OnMeasurement' (a POC type). A
--      POC line still books to Deferred Revenue, but stages NO forward-dated
--      release entries; the factory's release branch is gated on 'AtBooking'.
--   2. OrderLineProgressMeasurement — one row per attested observation: the
--      cumulative percent complete on a date, who signed it, and the recognition
--      entry the observation produced (plan §9.3). Orders.RecordProgress computes
--      the catch-up as target − recognised-to-date and posts the difference, so a
--      backward slide reverses through the same subtraction (§9.2).
--   3. A posted observation is immutable. Corrections happen forward: observe
--      again in the current period and let the catch-up absorb it.
--
-- Nothing here changes a non-POC line. ScheduleBasis defaults to 'AtBooking',
-- so every existing type takes exactly the path it took before.
--
-- The trigger early-returns on a zero-row statement — SQL Server fires AFTER
-- triggers for statements affecting no rows, CodeGen's __mj_UpdatedAt backfill
-- is one, and the guard keeps the migration's own transaction out of trouble
-- (copied from trg_OrderHeaderPaymentSchedule_RollupTotals).
--
-- Hand-written DDL here is PLAIN (orders PR #220 review): no existence guards,
-- no cursors, no table variables. Migrations run once, in order; the guards
-- buy nothing and the cursor shape breaks the PostgreSQL conversion.
--
-- CodeGen output for this app is folded below the banner at the end of this file.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. RevenueRecognitionType.ScheduleBasis
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."RevenueRecognitionType"
 ADD COLUMN IF NOT EXISTS "ScheduleBasis" VARCHAR(20) NOT NULL
        DEFAULT ('AtBooking'),
 ADD CONSTRAINT "CK_RevenueRecognitionType_ScheduleBasis"
        CHECK ("ScheduleBasis" IN ('AtBooking', 'OnMeasurement')) NOT VALID;

-- -----------------------------------------------------------------------------
-- 2. OrderLineProgressMeasurement
-- -----------------------------------------------------------------------------
CREATE TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OrderLineID" UUID NOT NULL,
 -- The period this observation governs. One observation per line per day.
 "MeasurementDate" DATE NOT NULL,
 -- CUMULATIVE, 0..1. The entry is the difference from what is already recognised.
 "PercentComplete" DECIMAL(7,4) NOT NULL,
 -- The ProgressRecognitionDriver key that produced the percent (ManualAttestation, ...).
 "MethodCode" VARCHAR(40) NOT NULL,

 -- Quantitative inputs, kept for audit even though PercentComplete drives the entry.
 "MeasureNumerator" DECIMAL(18,4) NULL,
 "MeasureDenominator" DECIMAL(18,4) NULL,

 -- Provenance: who signed, and where a derived number came from.
 "AttestedByUserID" UUID NULL,
 "SourceEntityID" UUID NULL,
 "SourceRecordID" VARCHAR(400) NULL,
 "Notes" TEXT NULL,

 -- Result, stamped when the entry is written.
 "RecognizedToDateBefore" DECIMAL(18,2) NULL,
 "RecognizedToDateAfter" DECIMAL(18,2) NULL,
 -- The delta. NEGATIVE on a backward slide; zero when the observation moved nothing.
 "RecognitionAmount" DECIMAL(18,2) NULL,
 -- Soft reference into accounting, like OrderLine.JournalEntryID. NULL when the delta was zero.
 "JournalEntryID" UUID NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Draft',

 CONSTRAINT "PK_OrderLineProgressMeasurement" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_OrderLineProgressMeasurement_OrderLine" FOREIGN KEY ("OrderLineID")
 REFERENCES __mj_BizAppsOrders."OrderLine"("ID"),
 CONSTRAINT "FK_OrderLineProgressMeasurement_AttestedByUser" FOREIGN KEY ("AttestedByUserID")
 REFERENCES __mj."User"("ID"),
 CONSTRAINT "FK_OrderLineProgressMeasurement_SourceEntity" FOREIGN KEY ("SourceEntityID")
 REFERENCES __mj."Entity"("ID"),
 CONSTRAINT "UQ_OLPM_Period" UNIQUE ("OrderLineID", "MeasurementDate"),
 CONSTRAINT "CK_OLPM_Percent" CHECK ("PercentComplete" >= 0 AND "PercentComplete" <= 1),
 CONSTRAINT "CK_OLPM_Status" CHECK ("Status" IN ('Draft', 'Posted'))
);

ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderLineProgressMeasurement */
ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_OrderLineID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("OrderLineID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_AttestedByUserID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("AttestedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SourceEntityID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("SourceEntityID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderLineProgressMeasurements';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderLineProgressMeasurements"
AS SELECT
    o.*,
    "MJUser_AttestedByUserID"."Name" AS "AttestedByUser",
    "MJEntity_SourceEntityID"."Name" AS "SourceEntity"
FROM
    __mj_BizAppsOrders."OrderLineProgressMeasurement" AS o
LEFT OUTER JOIN
    __mj."User" AS "MJUser_AttestedByUserID"
  ON
    o."AttestedByUserID" = "MJUser_AttestedByUserID"."ID"
LEFT OUTER JOIN
    __mj."Entity" AS "MJEntity_SourceEntityID"
  ON
    o."SourceEntityID" = "MJEntity_SourceEntityID"."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwRevenueRecognitionTypes';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwRevenueRecognitionTypes"
AS SELECT
    r.*
FROM
    __mj_BizAppsOrders."RevenueRecognitionType" AS r$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderLineProgressMeasurement]
--     @ID UUID = NULL,
--     @OrderLineID UUID,
--     @MeasurementDate date,
--     @PercentComplete decimal...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderLineProgressMeasurement]
--     @ID UUID,
--     @OrderLineID UUID = NULL,
--     @MeasurementDate date = NULL,
--     @PercentComplete ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderLineProgressMeasurement]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderLineProgressMeasu...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateRevenueRecognitionType]
--     @ID UUID = NULL,
--     @Code VARCHAR(40),
--     @Name VARCHAR(200),
--     @Description_Clear bit = 0,
--     @Descriptio...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateRevenueRecognitionType]
--     @ID UUID,
--     @Code VARCHAR(40) = NULL,
--     @Name VARCHAR(200) = NULL,
--     @Description_Clear bit = 0,
--     @Des...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteRevenueRecognitionType]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[RevenueRecognitionType]
--     ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderLineProgressMeasurement
-- ON __mj_BizAppsOrders."OrderLineProgressMeasurement"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizA

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdateRevenueRecognitionType
-- ON __mj_BizAppsOrders."RevenueRecognitionType"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[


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
         '9f5508e8-9f4f-4f5d-b991-c98bf0043498',
         'MJ_BizApps_Orders: Order Line Progress Measurements',
         'Order Line Progress Measurements',
         'One attested progress observation on a percentage-of-completion order line (D90). PercentComplete is CUMULATIVE; Orders.RecordProgress posts the difference between the target it implies and what is already recognised, so a backward slide reverses through the same subtraction. A Posted row is immutable — corrections happen forward, in the next observation.',
         NULL,
         'OrderLineProgressMeasurement',
         'vwOrderLineProgressMeasurements',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Order Line Progress Measurements to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '9f5508e8-9f4f-4f5d-b991-c98bf0043498', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Line Progress Measurements for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9f5508e8-9f4f-4f5d-b991-c98bf0043498', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Line Progress Measurements for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9f5508e8-9f4f-4f5d-b991-c98bf0043498', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Line Progress Measurements for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9f5508e8-9f4f-4f5d-b991-c98bf0043498', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderLineProgressMeasurement" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderLineProgressMeasurement" */
UPDATE __mj_BizAppsOrders."OrderLineProgressMeasurement" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OrderLineProgressMeasurement */
ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."OrderLineProgressMeasurement" */
UPDATE __mj_BizAppsOrders."OrderLineProgressMeasurement" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderLineProgressMeasurement */
ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '73c34a99-16c9-4866-86bb-111759fcb1e2' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'ID')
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
        '73c34a99-16c9-4866-86bb-111759fcb1e2',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'ID',
        'ID',
        NULL,
        'UUID',
        16,
        0,
        0,
        FALSE,
        '(gen_random_uuid())',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8b17a626-f700-491a-bda3-bf48bb986e0f' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'OrderLineID')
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
        '8b17a626-f700-491a-bda3-bf48bb986e0f',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'OrderLineID',
        'Order Line ID',
        'The percentage-of-completion order line this observation is about.',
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
        '66D82C24-9C9F-4CD6-B019-53C20274AB00',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '636d0721-7605-41cf-a2fc-65c4929bb26b' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'MeasurementDate')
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
        '636d0721-7605-41cf-a2fc-65c4929bb26b',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'MeasurementDate',
        'Measurement Date',
        'The date this observation governs — the period it belongs to on the close calendar. One observation per line per date (UQ_OLPM_Period); it is also the recognition entry''s EffectiveDate.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f12a0445-d789-469a-9bb7-5570c5eb22fb' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'PercentComplete')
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
        'f12a0445-d789-469a-9bb7-5570c5eb22fb',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'PercentComplete',
        'Percent Complete',
        'CUMULATIVE fraction earned to date, 0..1. Not the increment: the entry is target (LineTotalNet × PercentComplete) minus what is already recognised.',
        'decimal',
        5,
        7,
        4,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a025e927-ee2b-4af8-99b2-e22dfb9dfc35' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'MethodCode')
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
        'a025e927-ee2b-4af8-99b2-e22dfb9dfc35',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'MethodCode',
        'Method Code',
        'The ProgressRecognitionDriver that produced the percent — ManualAttestation is the one that ships. Whatever the method, a named person signs the observation and the attestation is what posts.',
        'TEXT',
        80,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b286df17-9cb2-4441-a369-fadadb90faec' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'MeasureNumerator')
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
        'b286df17-9cb2-4441-a369-fadadb90faec',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'MeasureNumerator',
        'Measure Numerator',
        'Optional quantitative input behind the percent (cost incurred, units delivered), kept for audit. PercentComplete drives the entry regardless.',
        'decimal',
        9,
        18,
        4,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6ff4072f-078a-44ca-bb26-c60d8edc4be9' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'MeasureDenominator')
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
        '6ff4072f-078a-44ca-bb26-c60d8edc4be9',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'MeasureDenominator',
        'Measure Denominator',
        'Optional quantitative denominator behind the percent (estimated total cost, total units), kept for audit.',
        'decimal',
        9,
        18,
        4,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a8ef2ca5-95f2-45a6-ad81-8006fd3e4ad2' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'AttestedByUserID')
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
        'a8ef2ca5-95f2-45a6-ad81-8006fd3e4ad2',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'AttestedByUserID',
        'Attested By User ID',
        'Who signed this observation. Every recognition entry names the observation and the person who signed it.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3d04846a-21f2-4604-a5ad-e0f7e01a6257' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'SourceEntityID')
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
        '3d04846a-21f2-4604-a5ad-e0f7e01a6257',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'SourceEntityID',
        'Source Entity ID',
        'Where a derived number came from, when it was derived (entity). NULL for a plain attestation.',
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
        'E0238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '618dc65b-8bd5-42cf-9410-4e5e6f4e5f92' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'SourceRecordID')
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
        '618dc65b-8bd5-42cf-9410-4e5e6f4e5f92',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'SourceRecordID',
        'Source Record ID',
        'Where a derived number came from, when it was derived (record). NULL for a plain attestation.',
        'TEXT',
        800,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8da617e3-ee8c-4561-930c-857032a1be6b' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'Notes')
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
        '8da617e3-ee8c-4561-930c-857032a1be6b',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'Notes',
        'Notes',
        'Free text from the signer.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2e4cca34-6e40-49c5-b0e0-76518d46c996' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'RecognizedToDateBefore')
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
        '2e4cca34-6e40-49c5-b0e0-76518d46c996',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'RecognizedToDateBefore',
        'Recognized To Date Before',
        'Revenue recognised on the line before this observation posted. Materialised for the audit chain; agrees with the sum of posted recognition entries for the line.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7a282fa0-4d4b-4dce-8689-d579505e2886' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'RecognizedToDateAfter')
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
        '7a282fa0-4d4b-4dce-8689-d579505e2886',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'RecognizedToDateAfter',
        'Recognized To Date After',
        'Revenue recognised on the line after this observation posted: LineTotalNet × PercentComplete, rounded to the cent. At 100% it is the line amount exactly.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9f902b65-2d21-4dcf-be61-dc0904dfefbc' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'RecognitionAmount')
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
        '9f902b65-2d21-4dcf-be61-dc0904dfefbc',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'RecognitionAmount',
        'Recognition Amount',
        'The delta this observation posted: After − Before. NEGATIVE on a backward slide (the entry is mirrored, Dr Sales / Cr Deferred Revenue). Zero when the observation moved nothing, in which case no entry was written.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f61d5473-e8b1-4aa2-b6d0-06796732b34f' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'JournalEntryID')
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
        'f61d5473-e8b1-4aa2-b6d0-06796732b34f',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'JournalEntryID',
        'Journal Entry ID',
        'The RevenueRecognition journal entry this observation produced. Soft reference into accounting. NULL when the delta was zero.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b0cad038-aec6-4152-8120-e90c126217c0' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'Status')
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
        'b0cad038-aec6-4152-8120-e90c126217c0',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'Status',
        'Status',
        'Draft | Posted. Orders.RecordProgress writes Posted rows; a Posted row is immutable (trigger). Draft is reserved for an observation saved before it is posted.',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        '(''Draft'')',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5fceabcf-b585-4b91-9777-3b7dc2840e15' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = '__mj_CreatedAt')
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
        '5fceabcf-b585-4b91-9777-3b7dc2840e15',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        '__mj_CreatedAt',
        'Created At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        '(NOW())',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f22d2436-fa43-4db0-b521-40fef5f15f5f' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = '__mj_UpdatedAt')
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
        'f22d2436-fa43-4db0-b521-40fef5f15f5f',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        '__mj_UpdatedAt',
        'Updated At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        '(NOW())',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'cd612866-b396-40a8-a8ae-f687f8d06dba' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'AttestedByUser')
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
        'cd612866-b396-40a8-a8ae-f687f8d06dba',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'AttestedByUser',
        'Attested By User',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6ddc4b4b-ec85-48f1-a0c3-7a07c6ae9ccb' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'SourceEntity')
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
        '6ddc4b4b-ec85-48f1-a0c3-7a07c6ae9ccb',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'SourceEntity',
        'Source Entity',
        NULL,
        'TEXT',
        510,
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '694a13ef-b8ba-4133-a7de-c3c1fa7643e1' OR ("EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A' AND "Name" = 'ScheduleBasis')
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
        '694a13ef-b8ba-4133-a7de-c3c1fa7643e1',
        'B611425A-630F-4CF7-A639-02E5C938923A', -- "Entity": "MJ_BizApps_Orders": "Revenue" "Recognition" "Types"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A') + 1,
        'ScheduleBasis',
        'Schedule Basis',
        'AtBooking: the driver computes the whole schedule at booking and every release entry is written forward-dated then. OnMeasurement: nothing is staged at booking; revenue is recognised by cumulative catch-up as progress observations are recorded (Orders.RecordProgress). A POC type is IsDeferred = 1 with OnMeasurement.',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        '(''AtBooking'')',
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

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('6a995705-31ee-41ca-a81e-23ae9fd53577', 'B0CAD038-AEC6-4152-8120-E90C126217C0', 1, 'Draft', 'Draft', NOW(), NOW());

/* SQL text to insert entity field value with ID ef96e133-ed60-43b9-9f04-e393d0311f8e */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('ef96e133-ed60-43b9-9f04-e393d0311f8e', 'B0CAD038-AEC6-4152-8120-E90C126217C0', 2, 'Posted', 'Posted', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID B0CAD038-AEC6-4152-8120-E90C126217C0 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='B0CAD038-AEC6-4152-8120-E90C126217C0';

/* SQL text to insert entity field value with ID 4194889a-9fe5-4947-bc74-4c43019c5bf9 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('4194889a-9fe5-4947-bc74-4c43019c5bf9', '694A13EF-B8BA-4133-A7DE-C3C1FA7643E1', 1, 'AtBooking', 'AtBooking', NOW(), NOW());

/* SQL text to insert entity field value with ID a575d0fd-04ed-4696-a227-b24c662e6776 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('a575d0fd-04ed-4696-a227-b24c662e6776', '694A13EF-B8BA-4133-A7DE-C3C1FA7643E1', 2, 'OnMeasurement', 'OnMeasurement', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 694A13EF-B8BA-4133-A7DE-C3C1FA7643E1 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='694A13EF-B8BA-4133-A7DE-C3C1FA7643E1';

/* Create Entity Relationship: MJ: Entities -> MJ_BizApps_Orders: Order Line Progress Measurements (One To Many via SourceEntityID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '0076c2a6-596d-4e9d-ad96-35070e77f25c'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('0076c2a6-596d-4e9d-ad96-35070e77f25c', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '9F5508E8-9F4F-4F5D-B991-C98BF0043498', 'SourceEntityID', 'One To Many', TRUE, TRUE, 87, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'ace6f63f-e296-400d-bab8-01763c3ab9df'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ace6f63f-e296-400d-bab8-01763c3ab9df', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '9F5508E8-9F4F-4F5D-B991-C98BF0043498', 'AttestedByUserID', 'One To Many', TRUE, TRUE, 119, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '71711d38-2b32-4545-a7ca-6837f9a072ab'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('71711d38-2b32-4545-a7ca-6837f9a072ab', '66D82C24-9C9F-4CD6-B019-53C20274AB00', '9F5508E8-9F4F-4F5D-B991-C98BF0043498', 'OrderLineID', 'One To Many', TRUE, TRUE, 14, NOW(), NOW());
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLineProgressMeasurements" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Line Progress Measurements
-- Item: Permissions for vwOrderLineProgressMeasurements
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLineProgressMeasurements" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwRevenueRecognitionTypes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Revenue Recognition Types
-- Item: Permissions for vwRevenueRecognitionTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwRevenueRecognitionTypes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteRevenueRecognitionType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."RevenueRecognitionType"."ScheduleBasis" IS 'AtBooking: the driver computes the whole schedule at booking and every release entry is written forward-dated then. OnMeasurement: nothing is staged at booking; revenue is recognised by cumulative catch-up as progress observations are recorded (Orders.RecordProgress). A POC type is IsDeferred = 1 with OnMeasurement.';

COMMENT ON TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement" IS 'One attested progress observation on a percentage-of-completion order line (D90). PercentComplete is CUMULATIVE; Orders.RecordProgress posts the difference between the target it implies and what is already recognised, so a backward slide reverses through the same subtraction. A Posted row is immutable — corrections happen forward, in the next observation.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."OrderLineID" IS 'The percentage-of-completion order line this observation is about.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."MeasurementDate" IS 'The date this observation governs — the period it belongs to on the close calendar. One observation per line per date (UQ_OLPM_Period); it is also the recognition entry''s EffectiveDate.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."PercentComplete" IS 'CUMULATIVE fraction earned to date, 0..1. Not the increment: the entry is target (LineTotalNet × PercentComplete) minus what is already recognised.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."MethodCode" IS 'The ProgressRecognitionDriver that produced the percent — ManualAttestation is the one that ships. Whatever the method, a named person signs the observation and the attestation is what posts.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."MeasureNumerator" IS 'Optional quantitative input behind the percent (cost incurred, units delivered), kept for audit. PercentComplete drives the entry regardless.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."MeasureDenominator" IS 'Optional quantitative denominator behind the percent (estimated total cost, total units), kept for audit.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."AttestedByUserID" IS 'Who signed this observation. Every recognition entry names the observation and the person who signed it.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."SourceEntityID" IS 'Where a derived number came from, when it was derived (entity). NULL for a plain attestation.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."SourceRecordID" IS 'Where a derived number came from, when it was derived (record). NULL for a plain attestation.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."Notes" IS 'Free text from the signer.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."RecognizedToDateBefore" IS 'Revenue recognised on the line before this observation posted. Materialised for the audit chain; agrees with the sum of posted recognition entries for the line.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."RecognizedToDateAfter" IS 'Revenue recognised on the line after this observation posted: LineTotalNet × PercentComplete, rounded to the cent. At 100% it is the line amount exactly.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."RecognitionAmount" IS 'The delta this observation posted: After − Before. NEGATIVE on a backward slide (the entry is mirrored, Dr Sales / Cr Deferred Revenue). Zero when the observation moved nothing, in which case no entry was written.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."JournalEntryID" IS 'The RevenueRecognition journal entry this observation produced. Soft reference into accounting. NULL when the delta was zero.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."Status" IS 'Draft | Posted. Orders.RecordProgress writes Posted rows; a Posted row is immutable (trigger). Draft is reserved for an observation saved before it is posted.';


-- ===================== Other =====================

-- NOTE: unrecognized batch type (UNKNOWN) — passed through as-is
-- -----------------------------------------------------------------------------
-- 3. A posted observation is immutable (plan §9.3).
--
--    You do not restate a period that has been recognised and swept into a batch;
--    you observe again in the current period and let the catch-up absorb it. That
--    is the accounting-correct answer and the only one compatible with accounting
--    having no period-close machinery to reopen (D2).
-- -----------------------------------------------------------------------------
-- Guard trigger installed natively in PostgreSQL by V202610091200__v5.30.x__Guard_Triggers_Throw_Without_Rollback.pg.sql

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL (the OrderLineProgressMeasurement entity, its view,
-- CRUD procs and permissions, and the ScheduleBasis field on Revenue Recognition
-- Types) is folded here by scripts/append-codegen.sh.
-- =============================================================================


/* SQL generated to create new entity MJ_BizApps_Orders: Order Line Progress Measurements */

/* SQL text to insert 21 new entity field(s) */
-- (Every Sequence is written as MAX + 1 rather than CodeGen's literal, so it cannot collide with UQ_EntityField_EntityID_Sequence on another database.)
