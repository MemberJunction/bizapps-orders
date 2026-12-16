-- ============================================================================
-- MemberJunction PostgreSQL Migration
-- Converted from SQL Server using TypeScript conversion pipeline
-- ============================================================================

-- Extensions
-- None required: UUID defaults use the built-in gen_random_uuid() (PostgreSQL 13+).

-- Schema
--
-- The schema name is emitted UNQUOTED, so PostgreSQL folds it to lowercase. That is deliberate and
-- self-consistent: everything downstream in a converted migration refers to it unquoted too, so
-- both definition and lookup land on the same folded name.
--
-- DOWNSTREAM NOTE for the build engineer: a PostgreSQL database that was populated by an EARLIER
-- converter — one that emitted a quoted, case-preserved name — already holds that mixed-case
-- schema: for a target named MySchema_Name, the quoted "MySchema_Name". Re-converting against
-- that database creates a SECOND, empty schema myschema_name rather than reusing the existing
-- one, because IF NOT EXISTS compares the folded name and finds no match. The repo's own committed
-- migrations-pg files are unaffected (the only quoted CREATE SCHEMAs there are the four pg_dump
-- baselines, which this path does not produce), so this is an open-app / downstream concern, not
-- one for this repo's Flyway history.
CREATE SCHEMA IF NOT EXISTS __mj_BizAppsOrders;
SET search_path TO __mj_BizAppsOrders, public;

-- Ensure backslashes in string literals are treated literally (not as escape sequences)
SET standard_conforming_strings = on;

-- NOTE: Earlier converter versions made INTEGER to BOOLEAN cast implicit by
-- modifying the system catalog so SS-style INSERT INTO bool_col VALUES (1)
-- would work. That modification required pg_catalog write privileges, which
-- managed PG (RDS, Aurora, Cloud SQL, Azure) does not grant. As of v5.30 all
-- bulk INSERTs are emitted with native TRUE/FALSE values directly, so the
-- cast modification is no longer needed. Removed to support managed-PG
-- installs out of the box.


-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202612170400 — Per-allocation invoice text (golive #510)
-- =============================================================================
-- When an instalment is allocated to specific order lines, the invoice prints
-- and sends one row per allocated order line instead of a single summary row.
-- A rep sometimes needs wording specific to that instalment's portion of a line
-- (for example "Software license — 50% milestone" or "Q1 advisory retainer")
-- without changing the order line's own wording for other instalments.
--
-- What this file does:
--   1. InstalmentLineAllocation.InvoiceText: optional per-allocation wording
--      (VARCHAR(500) NULL). Falls back to OrderLine.InvoiceText, then the
--      product name and service period. Frozen once the instalment is invoiced
--      by the existing trg_InstalmentLineAllocation_Frozen trigger.
--   2. Updates the column description on OrderHeaderPaymentSchedule.InvoiceText
--      to note that when an instalment is itemized by line allocations, the
--      instalment's own InvoiceText is sent as the invoice-level memo.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. InstalmentLineAllocation.InvoiceText
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation"
 ADD COLUMN IF NOT EXISTS "InvoiceText" VARCHAR(500) NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID" ON __mj_BizAppsOrders."EventOrderLine" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderP_44acbfe6" ON __mj_BizAppsOrders."InstalmentLineAllocation" ("OrderHeaderPaymentScheduleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID" ON __mj_BizAppsOrders."InstalmentLineAllocation" ("OrderLineID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsOrders';
  v_target_name CONSTANT TEXT := 'vwEventOrderLines';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwEventOrderLines"
AS SELECT
    e.*,
    __mj_isa_p1."OrderHeaderID",
    __mj_isa_p1."ProductID",
    __mj_isa_p1."CompanyID",
    __mj_isa_p1."LineNumber",
    __mj_isa_p1."Quantity",
    __mj_isa_p1."UnitPrice",
    __mj_isa_p1."ProductPriceID",
    __mj_isa_p1."DiscountPct",
    __mj_isa_p1."DiscountAmount",
    __mj_isa_p1."LineTotalNet",
    __mj_isa_p1."ChargeAmount",
    __mj_isa_p1."LineTax",
    __mj_isa_p1."LineTotalGross",
    __mj_isa_p1."ShipToAddressID",
    __mj_isa_p1."ShipToOrganizationID",
    __mj_isa_p1."ShipToPersonID",
    __mj_isa_p1."RenewsSubscriptionID",
    __mj_isa_p1."ServicePeriodStart",
    __mj_isa_p1."ServicePeriodEnd",
    __mj_isa_p1."FulfillmentStatus",
    __mj_isa_p1."ReversesOrderLineID",
    __mj_isa_p1."SourceBundleProductID",
    __mj_isa_p1."ParentOrderLineID",
    __mj_isa_p1."IsRollupParent",
    __mj_isa_p1."IsQuantityOverridden",
    __mj_isa_p1."SubscriptionID",
    __mj_isa_p1."Description",
    __mj_isa_p1."JournalEntryID",
    __mj_isa_p1."PriceOverridden",
    __mj_isa_p1."PriceOverrideReason",
    __mj_isa_p1."DimensionID",
    __mj_isa_p1."DimensionValueID",
    __mj_isa_p1."BilledToDate",
    __mj_isa_p1."RecognizedToDate",
    __mj_isa_p1."ShipToAddressSnapshot",
    __mj_isa_p1."SubscriptionAction",
    __mj_isa_p1."AcknowledgesCoverageOverlap",
    __mj_isa_p1."ExtendedAmount",
    __mj_isa_p1."CoverageOverlapReason",
    __mj_isa_p1."ScheduleReduction",
    __mj_isa_p1."CreditMemoAmount",
    __mj_isa_p1."InvoiceText",
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person"
FROM
    __mj_BizAppsOrders."EventOrderLine" AS e
INNER JOIN
    __mj_BizAppsOrders."OrderLine" AS __mj_isa_p1
  ON
    e."ID" = __mj_isa_p1."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    e."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"$vsql$;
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
  v_target_schema CONSTANT TEXT := '__mj_BizAppsOrders';
  v_target_name CONSTANT TEXT := 'vwInstalmentLineAllocations';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwInstalmentLineAllocations"
AS SELECT
    i.*,
    "mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID"."DocumentNumber" AS "OrderHeaderPaymentSchedule"
FROM
    __mj_BizAppsOrders."InstalmentLineAllocation" AS i
LEFT OUTER JOIN
    __mj_BizAppsOrders."OrderHeaderPaymentSchedule" AS "mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID"
  ON
    i."OrderHeaderPaymentScheduleID" = "mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID"."ID"$vsql$;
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

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateEventOrderLine'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine"(
    IN p_ID UUID DEFAULT NULL,
    IN p_CheckInAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_DietaryPreferences_Clear BOOLEAN DEFAULT FALSE,
    IN p_DietaryPreferences VARCHAR(500) DEFAULT NULL,
    IN p_Allergies_Clear BOOLEAN DEFAULT FALSE,
    IN p_Allergies VARCHAR(500) DEFAULT NULL,
    IN p_Comments_Clear BOOLEAN DEFAULT FALSE,
    IN p_Comments VARCHAR(2000) DEFAULT NULL,
    IN p_AttendanceStatus VARCHAR(20) DEFAULT NULL,
    IN p_BadgePrintedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgePrintedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_BadgeName_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeName VARCHAR(200) DEFAULT NULL,
    IN p_BadgeCompany_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeCompany VARCHAR(200) DEFAULT NULL,
    IN p_BadgeTitle_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeTitle VARCHAR(200) DEFAULT NULL,
    IN p_TicketTier_Clear BOOLEAN DEFAULT FALSE,
    IN p_TicketTier VARCHAR(50) DEFAULT NULL,
    IN p_TableAssignment_Clear BOOLEAN DEFAULT FALSE,
    IN p_TableAssignment VARCHAR(100) DEFAULT NULL,
    IN p_SpecialRequests_Clear BOOLEAN DEFAULT FALSE,
    IN p_SpecialRequests VARCHAR(2000) DEFAULT NULL,
    IN p_CheckInNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInNotes VARCHAR(2000) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwEventOrderLines" AS
$$
DECLARE
    p_ActualID UUID := COALESCE(p_ID, gen_random_uuid());
BEGIN
INSERT INTO
    __mj_BizAppsOrders."EventOrderLine"
        (
            "CheckInAt",
                "PersonID",
                "DietaryPreferences",
                "Allergies",
                "Comments",
                "AttendanceStatus",
                "BadgePrintedAt",
                "BadgeName",
                "BadgeCompany",
                "BadgeTitle",
                "TicketTier",
                "TableAssignment",
                "SpecialRequests",
                "CheckInNotes",
                "ID"
        )
    VALUES
        (
            CASE WHEN p_CheckInAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInAt, NULL) END,
                p_PersonID,
                CASE WHEN p_DietaryPreferences_Clear = TRUE THEN NULL ELSE COALESCE(p_DietaryPreferences, NULL) END,
                CASE WHEN p_Allergies_Clear = TRUE THEN NULL ELSE COALESCE(p_Allergies, NULL) END,
                CASE WHEN p_Comments_Clear = TRUE THEN NULL ELSE COALESCE(p_Comments, NULL) END,
                COALESCE(p_AttendanceStatus, 'Registered'),
                CASE WHEN p_BadgePrintedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgePrintedAt, NULL) END,
                CASE WHEN p_BadgeName_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeName, NULL) END,
                CASE WHEN p_BadgeCompany_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeCompany, NULL) END,
                CASE WHEN p_BadgeTitle_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeTitle, NULL) END,
                CASE WHEN p_TicketTier_Clear = TRUE THEN NULL ELSE COALESCE(p_TicketTier, NULL) END,
                CASE WHEN p_TableAssignment_Clear = TRUE THEN NULL ELSE COALESCE(p_TableAssignment, NULL) END,
                CASE WHEN p_SpecialRequests_Clear = TRUE THEN NULL ELSE COALESCE(p_SpecialRequests, NULL) END,
                CASE WHEN p_CheckInNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInNotes, NULL) END,
                p_ActualID
        );
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwEventOrderLines" WHERE "ID" = p_ActualID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateEventOrderLine'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine"(
    IN p_ID UUID,
    IN p_CheckInAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_DietaryPreferences_Clear BOOLEAN DEFAULT FALSE,
    IN p_DietaryPreferences VARCHAR(500) DEFAULT NULL,
    IN p_Allergies_Clear BOOLEAN DEFAULT FALSE,
    IN p_Allergies VARCHAR(500) DEFAULT NULL,
    IN p_Comments_Clear BOOLEAN DEFAULT FALSE,
    IN p_Comments VARCHAR(2000) DEFAULT NULL,
    IN p_AttendanceStatus VARCHAR(20) DEFAULT NULL,
    IN p_BadgePrintedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgePrintedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_BadgeName_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeName VARCHAR(200) DEFAULT NULL,
    IN p_BadgeCompany_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeCompany VARCHAR(200) DEFAULT NULL,
    IN p_BadgeTitle_Clear BOOLEAN DEFAULT FALSE,
    IN p_BadgeTitle VARCHAR(200) DEFAULT NULL,
    IN p_TicketTier_Clear BOOLEAN DEFAULT FALSE,
    IN p_TicketTier VARCHAR(50) DEFAULT NULL,
    IN p_TableAssignment_Clear BOOLEAN DEFAULT FALSE,
    IN p_TableAssignment VARCHAR(100) DEFAULT NULL,
    IN p_SpecialRequests_Clear BOOLEAN DEFAULT FALSE,
    IN p_SpecialRequests VARCHAR(2000) DEFAULT NULL,
    IN p_CheckInNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInNotes VARCHAR(2000) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwEventOrderLines" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."EventOrderLine"
    SET
        "CheckInAt" = CASE WHEN p_CheckInAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInAt, "CheckInAt") END,
        "PersonID" = COALESCE(p_PersonID, "PersonID"),
        "DietaryPreferences" = CASE WHEN p_DietaryPreferences_Clear = TRUE THEN NULL ELSE COALESCE(p_DietaryPreferences, "DietaryPreferences") END,
        "Allergies" = CASE WHEN p_Allergies_Clear = TRUE THEN NULL ELSE COALESCE(p_Allergies, "Allergies") END,
        "Comments" = CASE WHEN p_Comments_Clear = TRUE THEN NULL ELSE COALESCE(p_Comments, "Comments") END,
        "AttendanceStatus" = COALESCE(p_AttendanceStatus, "AttendanceStatus"),
        "BadgePrintedAt" = CASE WHEN p_BadgePrintedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgePrintedAt, "BadgePrintedAt") END,
        "BadgeName" = CASE WHEN p_BadgeName_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeName, "BadgeName") END,
        "BadgeCompany" = CASE WHEN p_BadgeCompany_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeCompany, "BadgeCompany") END,
        "BadgeTitle" = CASE WHEN p_BadgeTitle_Clear = TRUE THEN NULL ELSE COALESCE(p_BadgeTitle, "BadgeTitle") END,
        "TicketTier" = CASE WHEN p_TicketTier_Clear = TRUE THEN NULL ELSE COALESCE(p_TicketTier, "TicketTier") END,
        "TableAssignment" = CASE WHEN p_TableAssignment_Clear = TRUE THEN NULL ELSE COALESCE(p_TableAssignment, "TableAssignment") END,
        "SpecialRequests" = CASE WHEN p_SpecialRequests_Clear = TRUE THEN NULL ELSE COALESCE(p_SpecialRequests, "SpecialRequests") END,
        "CheckInNotes" = CASE WHEN p_CheckInNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInNotes, "CheckInNotes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwEventOrderLines" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwEventOrderLines" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteEventOrderLine'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."EventOrderLine"
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateInstalmentLineAllocation'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderHeaderPaymentScheduleID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Amount NUMERIC(18,2) DEFAULT NULL,
    IN p_Percent_Clear BOOLEAN DEFAULT FALSE,
    IN p_Percent NUMERIC(9,4) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwInstalmentLineAllocations" AS
$$
DECLARE
    p___mj_InsertedID UUID := SELECT TOP (1) "ID" FROM p_InsertedRow;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "ID",
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent",
                "InvoiceText"
            )
        VALUES
            (
                p_ID,
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END,
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent",
                "InvoiceText"
            )
        VALUES
            (
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END,
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwInstalmentLineAllocations" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateInstalmentLineAllocation'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation"(
    IN p_ID UUID,
    IN p_OrderHeaderPaymentScheduleID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Amount NUMERIC(18,2) DEFAULT NULL,
    IN p_Percent_Clear BOOLEAN DEFAULT FALSE,
    IN p_Percent NUMERIC(9,4) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwInstalmentLineAllocations" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."InstalmentLineAllocation"
    SET
        "OrderHeaderPaymentScheduleID" = COALESCE(p_OrderHeaderPaymentScheduleID, "OrderHeaderPaymentScheduleID"),
        "OrderLineID" = COALESCE(p_OrderLineID, "OrderLineID"),
        "Amount" = COALESCE(p_Amount, "Amount"),
        "Percent" = CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, "Percent") END,
        "InvoiceText" = CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, "InvoiceText") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwInstalmentLineAllocations" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwInstalmentLineAllocations" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteInstalmentLineAllocation'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."InstalmentLineAllocation"
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;


-- ===================== Triggers =====================

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateEventOrderLine_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateEventOrderLine" ON __mj_BizAppsOrders."EventOrderLine";
CREATE TRIGGER "trgUpdateEventOrderLine"
    BEFORE UPDATE ON __mj_BizAppsOrders."EventOrderLine"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateEventOrderLine_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateInstalmentLineAllocation_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateInstalmentLineAllocation" ON __mj_BizAppsOrders."InstalmentLineAllocation";
CREATE TRIGGER "trgUpdateInstalmentLineAllocation"
    BEFORE UPDATE ON __mj_BizAppsOrders."InstalmentLineAllocation"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateInstalmentLineAllocation_func"();


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '2cacbde3-5b26-4ee7-aad8-81804affba48' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'InvoiceText')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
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
        '2cacbde3-5b26-4ee7-aad8-81804affba48',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'InvoiceText',
        'Invoice Text',
        'What the invoice prints for this allocated order line on this instalment, exactly as written, in place of the order line''s invoice text or the product name and service period. Empty falls back to OrderLine.InvoiceText, then the product name. Cannot change once the instalment is invoiced.',
        'nvarchar',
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

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5752B781-612D-4319-8445-5311980C5486';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5C59ED4A-596B-405F-A9DD-ED836C6A3952';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='ED8831C3-C9E8-42BC-97F2-954164DB4CF1';

/* Index for Foreign Keys for EventOrderLine */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PersonID in table EventOrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = '2CACBDE3-5B26-4EE7-AAD8-81804AFFBA48'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.InvoiceText

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Instalment',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2CACBDE3-5B26-4EE7-AAD8-81804AFFBA48';


-- ===================== Grants =====================

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEventOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: Permissions for vwEventOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEventOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spCreateEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR EventOrderLine
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Event Order Lines */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spUpdateEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR EventOrderLine
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spDeleteEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR EventOrderLine
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Event Order Lines */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for InstalmentLineAllocation */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderPaymentScheduleID in table InstalmentLineAllocation
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations
-- Item: Permissions for vwInstalmentLineAllocations
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwInstalmentLineAllocations" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations
-- Item: spCreateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations
-- Item: spUpdateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations
-- Item: spDeleteInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Set field properties for entity */


-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."InstalmentLineAllocation"."InvoiceText" IS 'What the invoice prints for this allocated order line on this instalment, exactly as written, in place of the order line''s invoice text or the product name and service period. Empty falls back to OrderLine.InvoiceText, then the product name. Cannot change once the instalment is invoiced.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."InvoiceText" IS 'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail when unallocated, or the invoice-level memo when itemized by line allocations. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================


/* SQL text to insert 1 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Event Order Lines */

/* spUpdate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */
