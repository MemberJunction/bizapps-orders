-- ============================================================================
-- MemberJunction PostgreSQL Migration
-- Converted from SQL Server using TypeScript conversion pipeline
-- ============================================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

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
-- V202611301710 — Which order lines an instalment bills (golive #505)
-- =============================================================================
-- An instalment invoice splits its amount across every line of the order pro
-- rata, and on an order with lines from several companies it first splits the
-- instalment between those companies by their share of the order. A contract
-- that ties payments to products cannot be entered: "half of each licence fee
-- with the first quarter's service fee, the other half on a later date, the
-- service fee quarterly after that" bills every product on every instalment,
-- and puts part of each service invoice in the licence company's books.
--
-- What this file does:
-- 1. InstalmentLineAllocation: for an instalment whose lines the contract
-- names, one row per order line holding the gross amount it bills of that
-- line. An instalment with no rows bills what is left of the lines pro
-- rata, as before.
-- 2. trg_InstalmentLineAllocation_Frozen: once the instalment is invoiced its
-- allocation is history (InstalmentLineBilling records what it billed),
-- so rows of an invoiced, paid or written-off instalment cannot be added,
-- changed or deleted.
-- 3. OrderHeaderPaymentSchedule.InvoiceText: what an instalment's invoice
-- prints in place of the standard wording. Description is restated as the
-- internal note it is used as.
-- 4. OrderLine.InvoiceText: the same for the row a line prints on the invoice
-- of an order billed as a whole.
--
-- The rows of an instalment go with it: the schedule foreign key cascades, so
-- replacing or deleting a scheduled instalment needs no second delete. The
-- order-line foreign key does not cascade; the server deletes a removed line's
-- allocations with the line's other dependents.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. InstalmentLineAllocation
-- -----------------------------------------------------------------------------
CREATE TABLE __mj_BizAppsOrders."InstalmentLineAllocation" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OrderHeaderPaymentScheduleID" UUID NOT NULL,
 "OrderLineID" UUID NOT NULL,
 "Amount" DECIMAL(18,2) NOT NULL,
 "Percent" DECIMAL(9,4) NULL,
 CONSTRAINT "PK_InstalmentLineAllocation" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_InstalmentLineAllocation_OrderHeaderPaymentSchedule" FOREIGN KEY ("OrderHeaderPaymentScheduleID")
 REFERENCES __mj_BizAppsOrders."OrderHeaderPaymentSchedule"("ID") ON DELETE CASCADE,
 CONSTRAINT "FK_InstalmentLineAllocation_OrderLine" FOREIGN KEY ("OrderLineID")
 REFERENCES __mj_BizAppsOrders."OrderLine"("ID"),
 CONSTRAINT "UQ_InstalmentLineAllocation_Schedule_Line" UNIQUE ("OrderHeaderPaymentScheduleID", "OrderLineID"),
 CONSTRAINT "CK_InstalmentLineAllocation_Amount" CHECK ("Amount" > 0),
 CONSTRAINT "CK_InstalmentLineAllocation_Percent" CHECK ("Percent" IS NULL OR ("Percent" > 0 AND "Percent" <= 100))
);

-- -----------------------------------------------------------------------------
-- 3. OrderHeaderPaymentSchedule.InvoiceText
-- -----------------------------------------------------------------------------
-- What the instalment's invoice prints in place of the standard "Installment 2
-- of 4" wording. Description stays an internal note and is never printed.
ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
 ADD COLUMN IF NOT EXISTS "InvoiceText" VARCHAR(500) NULL;

-- -----------------------------------------------------------------------------
-- 4. OrderLine.InvoiceText
-- -----------------------------------------------------------------------------
-- The same idea for an order billed as a whole, where the invoice prints one
-- row per line. Description stays what it was: text printed after the product
-- name.
ALTER TABLE __mj_BizAppsOrders."OrderLine"
 ADD COLUMN IF NOT EXISTS "InvoiceText" VARCHAR(500) NULL;

ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.InstalmentLineAllocation */
ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderP_44acbfe6" ON __mj_BizAppsOrders."InstalmentLineAllocation" ("OrderHeaderPaymentScheduleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID" ON __mj_BizAppsOrders."InstalmentLineAllocation" ("OrderLineID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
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
INNER JOIN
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
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwInstalmentLineAllocations';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwInstalmentLineAllocations"
AS SELECT
    i.*
FROM
    __mj_BizAppsOrders."InstalmentLineAllocation" AS i$vsql$;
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
    ${mjSchema}."Company" AS "MJCompany_CompanyID"
  ON
    o."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_InvoicedByUserID"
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
  v_target_name CONSTANT TEXT := 'vwOrderLines';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderLines"
AS SELECT
    o.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "mjBizAppsOrdersProduct_ProductID"."Name" AS "Product",
    "MJCompany_CompanyID"."Name" AS "Company",
    "mjBizAppsOrdersProductPrice_ProductPriceID"."Name" AS "ProductPrice",
    "mjBizAppsCommonOrganization_ShipToOrganizationID"."Name" AS "ShipToOrganization",
    "mjBizAppsCommonPerson_ShipToPersonID"."DisplayName" AS "ShipToPerson",
    "mjBizAppsOrdersProduct_SourceBundleProductID"."Name" AS "SourceBundleProduct",
    "mjBizAppsOrdersSubscription_SubscriptionID"."SubscriptionNumber" AS "Subscription",
    "mjBizAppsAccountingJournalEntry_JournalEntryID"."EntryNumber" AS "JournalEntry",
    "mjBizAppsAccountingDimension_DimensionID"."Name" AS "Dimension",
    "mjBizAppsAccountingDimensionValue_DimensionValueID"."Name" AS "DimensionValue",
    "hier_ParentOrderLineID"."RootID" AS "RootParentOrderLineID",
    "hier_ParentOrderLineID"."Depth" AS "ParentOrderLineIDDepth",
    "hier_ParentOrderLineID"."Path" AS "ParentOrderLineIDPath",
    "hier_ParentOrderLineID"."IsLeaf" AS "ParentOrderLineIDIsLeaf",
    "hier_ParentOrderLineID"."ChildCount" AS "ParentOrderLineIDChildCount"
FROM
    __mj_BizAppsOrders."OrderLine" AS o
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    o."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
INNER JOIN
    __mj_BizAppsOrders."Product" AS "mjBizAppsOrdersProduct_ProductID"
  ON
    o."ProductID" = "mjBizAppsOrdersProduct_ProductID"."ID"
INNER JOIN
    ${mjSchema}."Company" AS "MJCompany_CompanyID"
  ON
    o."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."ProductPrice" AS "mjBizAppsOrdersProductPrice_ProductPriceID"
  ON
    o."ProductPriceID" = "mjBizAppsOrdersProductPrice_ProductPriceID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_ShipToOrganizationID"
  ON
    o."ShipToOrganizationID" = "mjBizAppsCommonOrganization_ShipToOrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_ShipToPersonID"
  ON
    o."ShipToPersonID" = "mjBizAppsCommonPerson_ShipToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Product" AS "mjBizAppsOrdersProduct_SourceBundleProductID"
  ON
    o."SourceBundleProductID" = "mjBizAppsOrdersProduct_SourceBundleProductID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Subscription" AS "mjBizAppsOrdersSubscription_SubscriptionID"
  ON
    o."SubscriptionID" = "mjBizAppsOrdersSubscription_SubscriptionID"."ID"
LEFT OUTER JOIN
    "__mj_BizAppsAccounting"."JournalEntry" AS "mjBizAppsAccountingJournalEntry_JournalEntryID"
  ON
    o."JournalEntryID" = "mjBizAppsAccountingJournalEntry_JournalEntryID"."ID"
LEFT OUTER JOIN
    "__mj_BizAppsAccounting"."Dimension" AS "mjBizAppsAccountingDimension_DimensionID"
  ON
    o."DimensionID" = "mjBizAppsAccountingDimension_DimensionID"."ID"
LEFT OUTER JOIN
    "__mj_BizAppsAccounting"."DimensionValue" AS "mjBizAppsAccountingDimensionValue_DimensionValueID"
  ON
    o."DimensionValueID" = "mjBizAppsAccountingDimensionValue_DimensionValueID"."ID"
LEFT JOIN LATERAL (SELECT * FROM __mj_BizAppsOrders."fnOrderLineParentOrderLineID_GetHierarchyMeta"(o."ID", o."ParentOrderLineID")) AS "hier_ParentOrderLineID"
    ON TRUE$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwInstalmentLineAllocations';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwInstalmentLineAllocations"
AS SELECT
    i.*,
    "mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID"."DocumentNumber" AS "OrderHeaderPaymentSchedule"
FROM
    __mj_BizAppsOrders."InstalmentLineAllocation" AS i
INNER JOIN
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
        "CheckInNotes" = CASE WHEN p_CheckInNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInNotes, "CheckInNotes") END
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
    IN p_Percent NUMERIC(9,4) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwInstalmentLineAllocations" AS
$$
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "ID",
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent"
            )
        VALUES
            (
                p_ID,
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END
            );
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent"
            )
        VALUES
            (
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwInstalmentLineAllocations" WHERE "ID" = p_ID;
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
    IN p_Percent NUMERIC(9,4) DEFAULT NULL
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
        "Percent" = CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, "Percent") END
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

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderHeaderPaymentSchedule'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_InstallmentNumber INTEGER DEFAULT NULL,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_Amount NUMERIC(18,2) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_DocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_DocumentNumber VARCHAR(40) DEFAULT NULL,
    IN p_InvoicedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoicedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_InvoicedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoicedByUserID UUID DEFAULT NULL,
    IN p_JournalEntryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_JournalEntryID UUID DEFAULT NULL,
    IN p_ExternalSystem_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalSystem VARCHAR(40) DEFAULT NULL,
    IN p_ExternalInvoiceRef_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalInvoiceRef VARCHAR(100) DEFAULT NULL,
    IN p_SentAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_SentAt TIMESTAMPTZ DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_AmountCredited NUMERIC(18,2) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" AS
$$
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
            (
                "ID",
                "OrderHeaderID",
                "CompanyID",
                "InstallmentNumber",
                "DueDate",
                "Amount",
                "Status",
                "DocumentNumber",
                "InvoicedAt",
                "InvoicedByUserID",
                "JournalEntryID",
                "ExternalSystem",
                "ExternalInvoiceRef",
                "SentAt",
                "AmountPaid",
                "Balance",
                "Description",
                "Notes",
                "AmountCredited",
                "InvoiceText"
            )
        VALUES
            (
                p_ID,
                p_OrderHeaderID,
                p_CompanyID,
                p_InstallmentNumber,
                p_DueDate,
                p_Amount,
                COALESCE(p_Status, 'Scheduled'),
                CASE WHEN p_DocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_DocumentNumber, NULL) END,
                CASE WHEN p_InvoicedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedAt, NULL) END,
                CASE WHEN p_InvoicedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedByUserID, NULL) END,
                CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, NULL) END,
                CASE WHEN p_ExternalSystem_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalSystem, NULL) END,
                CASE WHEN p_ExternalInvoiceRef_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalInvoiceRef, NULL) END,
                CASE WHEN p_SentAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SentAt, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_AmountCredited, 0),
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
            (
                "OrderHeaderID",
                "CompanyID",
                "InstallmentNumber",
                "DueDate",
                "Amount",
                "Status",
                "DocumentNumber",
                "InvoicedAt",
                "InvoicedByUserID",
                "JournalEntryID",
                "ExternalSystem",
                "ExternalInvoiceRef",
                "SentAt",
                "AmountPaid",
                "Balance",
                "Description",
                "Notes",
                "AmountCredited",
                "InvoiceText"
            )
        VALUES
            (
                p_OrderHeaderID,
                p_CompanyID,
                p_InstallmentNumber,
                p_DueDate,
                p_Amount,
                COALESCE(p_Status, 'Scheduled'),
                CASE WHEN p_DocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_DocumentNumber, NULL) END,
                CASE WHEN p_InvoicedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedAt, NULL) END,
                CASE WHEN p_InvoicedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedByUserID, NULL) END,
                CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, NULL) END,
                CASE WHEN p_ExternalSystem_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalSystem, NULL) END,
                CASE WHEN p_ExternalInvoiceRef_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalInvoiceRef, NULL) END,
                CASE WHEN p_SentAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SentAt, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_AmountCredited, 0),
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderHeaderPaymentSchedule'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule"(
    IN p_ID UUID,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_InstallmentNumber INTEGER DEFAULT NULL,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_Amount NUMERIC(18,2) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_DocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_DocumentNumber VARCHAR(40) DEFAULT NULL,
    IN p_InvoicedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoicedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_InvoicedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoicedByUserID UUID DEFAULT NULL,
    IN p_JournalEntryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_JournalEntryID UUID DEFAULT NULL,
    IN p_ExternalSystem_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalSystem VARCHAR(40) DEFAULT NULL,
    IN p_ExternalInvoiceRef_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalInvoiceRef VARCHAR(100) DEFAULT NULL,
    IN p_SentAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_SentAt TIMESTAMPTZ DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_AmountCredited NUMERIC(18,2) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
    SET
        "OrderHeaderID" = COALESCE(p_OrderHeaderID, "OrderHeaderID"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "InstallmentNumber" = COALESCE(p_InstallmentNumber, "InstallmentNumber"),
        "DueDate" = COALESCE(p_DueDate, "DueDate"),
        "Amount" = COALESCE(p_Amount, "Amount"),
        "Status" = COALESCE(p_Status, "Status"),
        "DocumentNumber" = CASE WHEN p_DocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_DocumentNumber, "DocumentNumber") END,
        "InvoicedAt" = CASE WHEN p_InvoicedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedAt, "InvoicedAt") END,
        "InvoicedByUserID" = CASE WHEN p_InvoicedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoicedByUserID, "InvoicedByUserID") END,
        "JournalEntryID" = CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, "JournalEntryID") END,
        "ExternalSystem" = CASE WHEN p_ExternalSystem_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalSystem, "ExternalSystem") END,
        "ExternalInvoiceRef" = CASE WHEN p_ExternalInvoiceRef_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalInvoiceRef, "ExternalInvoiceRef") END,
        "SentAt" = CASE WHEN p_SentAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SentAt, "SentAt") END,
        "AmountPaid" = COALESCE(p_AmountPaid, "AmountPaid"),
        "Balance" = CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, "Balance") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "AmountCredited" = COALESCE(p_AmountCredited, "AmountCredited"),
        "InvoiceText" = CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, "InvoiceText") END
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderLine'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderLine"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_ProductID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_LineNumber INTEGER DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_ProductPriceID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProductPriceID UUID DEFAULT NULL,
    IN p_DiscountPct NUMERIC(7,4) DEFAULT NULL,
    IN p_DiscountAmount NUMERIC(19,4) DEFAULT NULL,
    IN p_LineTotalNet_Clear BOOLEAN DEFAULT FALSE,
    IN p_LineTotalNet NUMERIC(18,2) DEFAULT NULL,
    IN p_ChargeAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_LineTax NUMERIC(18,2) DEFAULT NULL,
    IN p_LineTotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_LineTotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_RenewsSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewsSubscriptionID UUID DEFAULT NULL,
    IN p_ServicePeriodStart_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServicePeriodStart DATE DEFAULT NULL,
    IN p_ServicePeriodEnd_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServicePeriodEnd DATE DEFAULT NULL,
    IN p_FulfillmentStatus_Clear BOOLEAN DEFAULT FALSE,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_ReversesOrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderLineID UUID DEFAULT NULL,
    IN p_SourceBundleProductID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceBundleProductID UUID DEFAULT NULL,
    IN p_ParentOrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentOrderLineID UUID DEFAULT NULL,
    IN p_IsRollupParent BOOLEAN DEFAULT NULL,
    IN p_IsQuantityOverridden BOOLEAN DEFAULT NULL,
    IN p_SubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL,
    IN p_JournalEntryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_JournalEntryID UUID DEFAULT NULL,
    IN p_PriceOverridden BOOLEAN DEFAULT NULL,
    IN p_PriceOverrideReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PriceOverrideReason TEXT DEFAULT NULL,
    IN p_DimensionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionID UUID DEFAULT NULL,
    IN p_DimensionValueID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionValueID UUID DEFAULT NULL,
    IN p_BilledToDate NUMERIC(18,2) DEFAULT NULL,
    IN p_RecognizedToDate NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_SubscriptionAction_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionAction VARCHAR(20) DEFAULT NULL,
    IN p_AcknowledgesCoverageOverlap BOOLEAN DEFAULT NULL,
    IN p_ExtendedAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExtendedAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_CoverageOverlapReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CoverageOverlapReason VARCHAR(1000) DEFAULT NULL,
    IN p_ScheduleReduction_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScheduleReduction NUMERIC(18,2) DEFAULT NULL,
    IN p_CreditMemoAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreditMemoAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderLines" AS
$$
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."OrderLine"
            (
                "ID",
                "OrderHeaderID",
                "ProductID",
                "CompanyID",
                "LineNumber",
                "Quantity",
                "UnitPrice",
                "ProductPriceID",
                "DiscountPct",
                "DiscountAmount",
                "LineTotalNet",
                "ChargeAmount",
                "LineTax",
                "LineTotalGross",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "RenewsSubscriptionID",
                "ServicePeriodStart",
                "ServicePeriodEnd",
                "FulfillmentStatus",
                "ReversesOrderLineID",
                "SourceBundleProductID",
                "ParentOrderLineID",
                "IsRollupParent",
                "IsQuantityOverridden",
                "SubscriptionID",
                "Description",
                "JournalEntryID",
                "PriceOverridden",
                "PriceOverrideReason",
                "DimensionID",
                "DimensionValueID",
                "BilledToDate",
                "RecognizedToDate",
                "ShipToAddressSnapshot",
                "SubscriptionAction",
                "AcknowledgesCoverageOverlap",
                "ExtendedAmount",
                "CoverageOverlapReason",
                "ScheduleReduction",
                "CreditMemoAmount",
                "InvoiceText"
            )
        VALUES
            (
                p_ID,
                p_OrderHeaderID,
                p_ProductID,
                p_CompanyID,
                p_LineNumber,
                p_Quantity,
                p_UnitPrice,
                CASE WHEN p_ProductPriceID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProductPriceID, NULL) END,
                COALESCE(p_DiscountPct, 0),
                COALESCE(p_DiscountAmount, 0),
                CASE WHEN p_LineTotalNet_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalNet, NULL) END,
                COALESCE(p_ChargeAmount, 0),
                COALESCE(p_LineTax, 0),
                CASE WHEN p_LineTotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalGross, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_RenewsSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewsSubscriptionID, NULL) END,
                CASE WHEN p_ServicePeriodStart_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodStart, NULL) END,
                CASE WHEN p_ServicePeriodEnd_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodEnd, NULL) END,
                CASE WHEN p_FulfillmentStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_FulfillmentStatus, NULL) END,
                CASE WHEN p_ReversesOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderLineID, NULL) END,
                CASE WHEN p_SourceBundleProductID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceBundleProductID, NULL) END,
                CASE WHEN p_ParentOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentOrderLineID, NULL) END,
                COALESCE(p_IsRollupParent, FALSE),
                COALESCE(p_IsQuantityOverridden, FALSE),
                CASE WHEN p_SubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, NULL) END,
                COALESCE(p_PriceOverridden, FALSE),
                CASE WHEN p_PriceOverrideReason_Clear = TRUE THEN NULL ELSE COALESCE(p_PriceOverrideReason, NULL) END,
                CASE WHEN p_DimensionID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionID, NULL) END,
                CASE WHEN p_DimensionValueID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionValueID, NULL) END,
                COALESCE(p_BilledToDate, 0),
                COALESCE(p_RecognizedToDate, 0),
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_SubscriptionAction_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionAction, NULL) END,
                COALESCE(p_AcknowledgesCoverageOverlap, FALSE),
                CASE WHEN p_ExtendedAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtendedAmount, NULL) END,
                CASE WHEN p_CoverageOverlapReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CoverageOverlapReason, NULL) END,
                CASE WHEN p_ScheduleReduction_Clear = TRUE THEN NULL ELSE COALESCE(p_ScheduleReduction, NULL) END,
                CASE WHEN p_CreditMemoAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_CreditMemoAmount, NULL) END,
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."OrderLine"
            (
                "OrderHeaderID",
                "ProductID",
                "CompanyID",
                "LineNumber",
                "Quantity",
                "UnitPrice",
                "ProductPriceID",
                "DiscountPct",
                "DiscountAmount",
                "LineTotalNet",
                "ChargeAmount",
                "LineTax",
                "LineTotalGross",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "RenewsSubscriptionID",
                "ServicePeriodStart",
                "ServicePeriodEnd",
                "FulfillmentStatus",
                "ReversesOrderLineID",
                "SourceBundleProductID",
                "ParentOrderLineID",
                "IsRollupParent",
                "IsQuantityOverridden",
                "SubscriptionID",
                "Description",
                "JournalEntryID",
                "PriceOverridden",
                "PriceOverrideReason",
                "DimensionID",
                "DimensionValueID",
                "BilledToDate",
                "RecognizedToDate",
                "ShipToAddressSnapshot",
                "SubscriptionAction",
                "AcknowledgesCoverageOverlap",
                "ExtendedAmount",
                "CoverageOverlapReason",
                "ScheduleReduction",
                "CreditMemoAmount",
                "InvoiceText"
            )
        VALUES
            (
                p_OrderHeaderID,
                p_ProductID,
                p_CompanyID,
                p_LineNumber,
                p_Quantity,
                p_UnitPrice,
                CASE WHEN p_ProductPriceID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProductPriceID, NULL) END,
                COALESCE(p_DiscountPct, 0),
                COALESCE(p_DiscountAmount, 0),
                CASE WHEN p_LineTotalNet_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalNet, NULL) END,
                COALESCE(p_ChargeAmount, 0),
                COALESCE(p_LineTax, 0),
                CASE WHEN p_LineTotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalGross, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_RenewsSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewsSubscriptionID, NULL) END,
                CASE WHEN p_ServicePeriodStart_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodStart, NULL) END,
                CASE WHEN p_ServicePeriodEnd_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodEnd, NULL) END,
                CASE WHEN p_FulfillmentStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_FulfillmentStatus, NULL) END,
                CASE WHEN p_ReversesOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderLineID, NULL) END,
                CASE WHEN p_SourceBundleProductID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceBundleProductID, NULL) END,
                CASE WHEN p_ParentOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentOrderLineID, NULL) END,
                COALESCE(p_IsRollupParent, FALSE),
                COALESCE(p_IsQuantityOverridden, FALSE),
                CASE WHEN p_SubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, NULL) END,
                COALESCE(p_PriceOverridden, FALSE),
                CASE WHEN p_PriceOverrideReason_Clear = TRUE THEN NULL ELSE COALESCE(p_PriceOverrideReason, NULL) END,
                CASE WHEN p_DimensionID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionID, NULL) END,
                CASE WHEN p_DimensionValueID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionValueID, NULL) END,
                COALESCE(p_BilledToDate, 0),
                COALESCE(p_RecognizedToDate, 0),
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_SubscriptionAction_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionAction, NULL) END,
                COALESCE(p_AcknowledgesCoverageOverlap, FALSE),
                CASE WHEN p_ExtendedAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtendedAmount, NULL) END,
                CASE WHEN p_CoverageOverlapReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CoverageOverlapReason, NULL) END,
                CASE WHEN p_ScheduleReduction_Clear = TRUE THEN NULL ELSE COALESCE(p_ScheduleReduction, NULL) END,
                CASE WHEN p_CreditMemoAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_CreditMemoAmount, NULL) END,
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderLines" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderLine'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderLine"(
    IN p_ID UUID,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_ProductID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_LineNumber INTEGER DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_ProductPriceID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProductPriceID UUID DEFAULT NULL,
    IN p_DiscountPct NUMERIC(7,4) DEFAULT NULL,
    IN p_DiscountAmount NUMERIC(19,4) DEFAULT NULL,
    IN p_LineTotalNet_Clear BOOLEAN DEFAULT FALSE,
    IN p_LineTotalNet NUMERIC(18,2) DEFAULT NULL,
    IN p_ChargeAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_LineTax NUMERIC(18,2) DEFAULT NULL,
    IN p_LineTotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_LineTotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_RenewsSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewsSubscriptionID UUID DEFAULT NULL,
    IN p_ServicePeriodStart_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServicePeriodStart DATE DEFAULT NULL,
    IN p_ServicePeriodEnd_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServicePeriodEnd DATE DEFAULT NULL,
    IN p_FulfillmentStatus_Clear BOOLEAN DEFAULT FALSE,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_ReversesOrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderLineID UUID DEFAULT NULL,
    IN p_SourceBundleProductID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceBundleProductID UUID DEFAULT NULL,
    IN p_ParentOrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentOrderLineID UUID DEFAULT NULL,
    IN p_IsRollupParent BOOLEAN DEFAULT NULL,
    IN p_IsQuantityOverridden BOOLEAN DEFAULT NULL,
    IN p_SubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL,
    IN p_JournalEntryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_JournalEntryID UUID DEFAULT NULL,
    IN p_PriceOverridden BOOLEAN DEFAULT NULL,
    IN p_PriceOverrideReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PriceOverrideReason TEXT DEFAULT NULL,
    IN p_DimensionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionID UUID DEFAULT NULL,
    IN p_DimensionValueID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionValueID UUID DEFAULT NULL,
    IN p_BilledToDate NUMERIC(18,2) DEFAULT NULL,
    IN p_RecognizedToDate NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_SubscriptionAction_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionAction VARCHAR(20) DEFAULT NULL,
    IN p_AcknowledgesCoverageOverlap BOOLEAN DEFAULT NULL,
    IN p_ExtendedAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExtendedAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_CoverageOverlapReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CoverageOverlapReason VARCHAR(1000) DEFAULT NULL,
    IN p_ScheduleReduction_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScheduleReduction NUMERIC(18,2) DEFAULT NULL,
    IN p_CreditMemoAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreditMemoAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InvoiceText_Clear BOOLEAN DEFAULT FALSE,
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderLines" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."OrderLine"
    SET
        "OrderHeaderID" = COALESCE(p_OrderHeaderID, "OrderHeaderID"),
        "ProductID" = COALESCE(p_ProductID, "ProductID"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "LineNumber" = COALESCE(p_LineNumber, "LineNumber"),
        "Quantity" = COALESCE(p_Quantity, "Quantity"),
        "UnitPrice" = COALESCE(p_UnitPrice, "UnitPrice"),
        "ProductPriceID" = CASE WHEN p_ProductPriceID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProductPriceID, "ProductPriceID") END,
        "DiscountPct" = COALESCE(p_DiscountPct, "DiscountPct"),
        "DiscountAmount" = COALESCE(p_DiscountAmount, "DiscountAmount"),
        "LineTotalNet" = CASE WHEN p_LineTotalNet_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalNet, "LineTotalNet") END,
        "ChargeAmount" = COALESCE(p_ChargeAmount, "ChargeAmount"),
        "LineTax" = COALESCE(p_LineTax, "LineTax"),
        "LineTotalGross" = CASE WHEN p_LineTotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_LineTotalGross, "LineTotalGross") END,
        "ShipToAddressID" = CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, "ShipToPersonID") END,
        "RenewsSubscriptionID" = CASE WHEN p_RenewsSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewsSubscriptionID, "RenewsSubscriptionID") END,
        "ServicePeriodStart" = CASE WHEN p_ServicePeriodStart_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodStart, "ServicePeriodStart") END,
        "ServicePeriodEnd" = CASE WHEN p_ServicePeriodEnd_Clear = TRUE THEN NULL ELSE COALESCE(p_ServicePeriodEnd, "ServicePeriodEnd") END,
        "FulfillmentStatus" = CASE WHEN p_FulfillmentStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_FulfillmentStatus, "FulfillmentStatus") END,
        "ReversesOrderLineID" = CASE WHEN p_ReversesOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderLineID, "ReversesOrderLineID") END,
        "SourceBundleProductID" = CASE WHEN p_SourceBundleProductID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceBundleProductID, "SourceBundleProductID") END,
        "ParentOrderLineID" = CASE WHEN p_ParentOrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentOrderLineID, "ParentOrderLineID") END,
        "IsRollupParent" = COALESCE(p_IsRollupParent, "IsRollupParent"),
        "IsQuantityOverridden" = COALESCE(p_IsQuantityOverridden, "IsQuantityOverridden"),
        "SubscriptionID" = CASE WHEN p_SubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionID, "SubscriptionID") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "JournalEntryID" = CASE WHEN p_JournalEntryID_Clear = TRUE THEN NULL ELSE COALESCE(p_JournalEntryID, "JournalEntryID") END,
        "PriceOverridden" = COALESCE(p_PriceOverridden, "PriceOverridden"),
        "PriceOverrideReason" = CASE WHEN p_PriceOverrideReason_Clear = TRUE THEN NULL ELSE COALESCE(p_PriceOverrideReason, "PriceOverrideReason") END,
        "DimensionID" = CASE WHEN p_DimensionID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionID, "DimensionID") END,
        "DimensionValueID" = CASE WHEN p_DimensionValueID_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionValueID, "DimensionValueID") END,
        "BilledToDate" = COALESCE(p_BilledToDate, "BilledToDate"),
        "RecognizedToDate" = COALESCE(p_RecognizedToDate, "RecognizedToDate"),
        "ShipToAddressSnapshot" = CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, "ShipToAddressSnapshot") END,
        "SubscriptionAction" = CASE WHEN p_SubscriptionAction_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionAction, "SubscriptionAction") END,
        "AcknowledgesCoverageOverlap" = COALESCE(p_AcknowledgesCoverageOverlap, "AcknowledgesCoverageOverlap"),
        "ExtendedAmount" = CASE WHEN p_ExtendedAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtendedAmount, "ExtendedAmount") END,
        "CoverageOverlapReason" = CASE WHEN p_CoverageOverlapReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CoverageOverlapReason, "CoverageOverlapReason") END,
        "ScheduleReduction" = CASE WHEN p_ScheduleReduction_Clear = TRUE THEN NULL ELSE COALESCE(p_ScheduleReduction, "ScheduleReduction") END,
        "CreditMemoAmount" = CASE WHEN p_CreditMemoAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_CreditMemoAmount, "CreditMemoAmount") END,
        "InvoiceText" = CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, "InvoiceText") END
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderLines" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderLines" WHERE "ID" = p_ID;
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
    IN p_Percent NUMERIC(9,4) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwInstalmentLineAllocations" AS
$$
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "ID",
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent"
            )
        VALUES
            (
                p_ID,
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END
            );
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."InstalmentLineAllocation"
            (
                "OrderHeaderPaymentScheduleID",
                "OrderLineID",
                "Amount",
                "Percent"
            )
        VALUES
            (
                p_OrderHeaderPaymentScheduleID,
                p_OrderLineID,
                p_Amount,
                CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, NULL) END
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwInstalmentLineAllocations" WHERE "ID" = p_ID;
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
    IN p_Percent NUMERIC(9,4) DEFAULT NULL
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
        "Percent" = CASE WHEN p_Percent_Clear = TRUE THEN NULL ELSE COALESCE(p_Percent, "Percent") END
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

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trg_InstalmentLineAllocation_Frozen_fn"()
RETURNS TRIGGER AS $$
DECLARE
    v_schedule_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_schedule_id := OLD."OrderHeaderPaymentScheduleID";
    ELSE
        v_schedule_id := NEW."OrderHeaderPaymentScheduleID";
    END IF;

    IF EXISTS (
        SELECT 1
        FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" AS s
        WHERE s."ID" IN (
            v_schedule_id,
            CASE WHEN TG_OP = 'UPDATE' THEN OLD."OrderHeaderPaymentScheduleID" ELSE v_schedule_id END
        )
          AND s."Status" IN ('Invoiced', 'Paid', 'WrittenOff')
    ) THEN
        RAISE EXCEPTION 'This instalment has been invoiced, so the lines it is allocated to cannot be changed. What it billed each line is recorded with the invoice.'
            USING DETAIL = 'error 51034';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_InstalmentLineAllocation_Frozen" ON __mj_BizAppsOrders."InstalmentLineAllocation";
CREATE TRIGGER "trg_InstalmentLineAllocation_Frozen"
    AFTER INSERT OR UPDATE OR DELETE ON __mj_BizAppsOrders."InstalmentLineAllocation"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trg_InstalmentLineAllocation_Frozen_fn"();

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

INSERT INTO ${mjSchema}."Entity" (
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
         "AllowCaching",
         "TrackRecordChanges",
         "AuditRecordAccess",
         "AuditViewRuns",
         "AllowAllRowsAPI",
         "AllowCreateAPI",
         "AllowUpdateAPI",
         "AllowDeleteAPI",
         "UserViewMaxRows"
         , "__mj_CreatedAt"
         , "__mj_UpdatedAt"
      )
      VALUES (
         'a43999b7-1427-4f1a-b366-df7f7a389aba',
         'MJ_BizApps_Orders: Instalment Line Allocations',
         'Instalment Line Allocations',
         'Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order''s lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.',
         NULL,
         'InstalmentLineAllocation',
         'vwInstalmentLineAllocations',
         '__mj_BizAppsOrders',
         TRUE,
         TRUE,
         FALSE,
         TRUE,
         FALSE,
         FALSE,
         FALSE,
         TRUE,
         TRUE,
         TRUE,
         1000
         , NOW()
         , NOW()
      );

/* SQL generated to add entity MJ_BizApps_Orders: Instalment Line Allocations to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO ${mjSchema}."ApplicationEntity"
                                    ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                    ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a43999b7-1427-4f1a-b366-df7f7a389aba', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM ${mjSchema}."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role UI */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role Developer */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role Integration */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."InstalmentLineAllocation" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."InstalmentLineAllocation" */
UPDATE __mj_BizAppsOrders."InstalmentLineAllocation" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.InstalmentLineAllocation */
ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."InstalmentLineAllocation" */
UPDATE __mj_BizAppsOrders."InstalmentLineAllocation" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.InstalmentLineAllocation */
ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."InstalmentLineAllocation"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '0df37a68-8acd-463f-9958-ab77e5a3aead' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'InvoiceText')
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
        '0df37a68-8acd-463f-9958-ab77e5a3aead',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "Entity": "MJ_BizApps_Orders": Order "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'InvoiceText',
        'Invoice Text',
        'What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6c1c3fbf-6264-4fd8-8bf9-444b9e1dece2' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'InvoiceText')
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
        '6c1c3fbf-6264-4fd8-8bf9-444b9e1dece2',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'),
        'InvoiceText',
        'Invoice Text',
        'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '428b95a7-362c-43aa-8f14-61ebeca5593b' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'ID')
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
        '428b95a7-362c-43aa-8f14-61ebeca5593b',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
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
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '9b1d4e2a-ee8e-4e63-8d07-a5b59ec77298' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'OrderHeaderPaymentScheduleID')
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
        '9b1d4e2a-ee8e-4e63-8d07-a5b59ec77298',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'OrderHeaderPaymentScheduleID',
        'Order Header Payment Schedule ID',
        'The instalment.',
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
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '480cfb02-1461-4f6e-a3de-03e7e90d8eca' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'OrderLineID')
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
        '480cfb02-1461-4f6e-a3de-03e7e90d8eca',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'OrderLineID',
        'Order Line ID',
        'The line of the same order that the instalment bills.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f4f80263-1555-4101-817f-1fd56e19510a' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'Amount')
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
        'f4f80263-1555-4101-817f-1fd56e19510a',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'Amount',
        'Amount',
        'How much of the line the instalment bills, tax and charges included. This is what is invoiced.',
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
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a207c171-d9dd-4825-9d33-b6c8e9efb745' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'Percent')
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
        'a207c171-d9dd-4825-9d33-b6c8e9efb745',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'Percent',
        'Percent',
        'The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.',
        'decimal',
        5,
        9,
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
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a0292a30-f8ec-46b4-8cd9-edb730a4957c' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = '__mj_CreatedAt')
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
        'a0292a30-f8ec-46b4-8cd9-edb730a4957c',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '21d443a9-c223-43f1-9bd6-8bfcc1410689' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = '__mj_UpdatedAt')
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
        '21d443a9-c223-43f1-9bd6-8bfcc1410689',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '5a549e48-ef81-4a4d-b2e0-281e57c1eab4' OR ("EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'InvoiceText')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField" (
        "ID", "EntityID", "Name", "Type", "AllowsNull",
        "Length", "Precision", "Scale",
        "Sequence", "IsVirtual", "AllowUpdateAPI",
        "IsPrimaryKey", "IsUnique",
        "RelatedEntityID", "RelatedEntityFieldName", "RelatedEntityDisplayType",
        "IncludeRelatedEntityNameFieldInBaseView",
        "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES (
        '5a549e48-ef81-4a4d-b2e0-281e57c1eab4', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'InvoiceText',
        'TEXT', TRUE,
        1000, 0, 0,
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, 'Search',
        FALSE,
        NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField" SET "__mj_UpdatedAt"=NOW(), "DisplayName" = 'Invoice Text' WHERE "ID" = '5A549E48-EF81-4A4D-B2E0-281E57C1EAB4';

/* Create Entity Relationship: MJ_BizApps_Orders: Order Lines -> MJ_BizApps_Orders: Instalment Line Allocations (One To Many via OrderLineID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = 'fa94e8bc-857b-4d08-90d9-ba5ac6931c6a' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "RelatedEntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "RelatedEntityJoinField" = 'OrderLineID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('fa94e8bc-857b-4d08-90d9-ba5ac6931c6a', '66D82C24-9C9F-4CD6-B019-53C20274AB00', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'OrderLineID', 'One To Many', TRUE, TRUE, 18, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = 'd72e0303-0479-41af-9b93-bc44ef6afb92' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "RelatedEntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "RelatedEntityJoinField" = 'OrderHeaderPaymentScheduleID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('d72e0303-0479-41af-9b93-bc44ef6afb92', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'OrderHeaderPaymentScheduleID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = '9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298'
               AND "AutoUpdateDefaultInView" = TRUE;

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = '480CFB02-1461-4F6E-A3DE-03E7E90D8ECA'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.InvoiceText

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Line Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0DF37A68-8ACD-463F-9958-AB77E5A3AEAD';

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.InvoiceText

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Order Lines',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '5A549E48-EF81-4A4D-B2E0-281E57C1EAB4';

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.InvoiceText

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Invoicing',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '6C1C3FBF-6264-4FD8-8BF9-444B9E1DECE2';

/* Set categories for 7 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.ID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '428B95A7-362C-43AA-8F14-61EBECA5593B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderHeaderPaymentScheduleID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Allocation Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Schedule'
WHERE 
   "ID" = '9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderLineID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Allocation Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Order Line'
WHERE 
   "ID" = '480CFB02-1461-4F6E-A3DE-03E7E90D8ECA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.Amount

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Allocation Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F4F80263-1555-4101-817F-1FD56E19510A';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.Percent

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Allocation Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A207C171-D9DD-4825-9D33-B6C8E9EFB745';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A0292A30-F8EC-46B4-8CD9-EDB730A4957C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '21D443A9-C223-43F1-9BD6-8BFCC1410689';

/* Set entity icon to fa fa-file-invoice-dollar */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-file-invoice-dollar', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('17d23ca1-2a7d-59a8-82fa-bb1efe125e97', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'FieldCategoryInfo', '{
        "Allocation Details": {
        "description": "Details linking instalments to specific order lines along with billed amounts and percentages",
        "icon": "fa fa-tasks"
        },
        "System Metadata": {
        "description": "System-managed audit and tracking fields",
        "icon": "fa fa-cog"
        }
        }', NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('7eb5a38c-453d-5398-bd5d-d476cafd05ec', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'FieldCategoryIcons', '{
        "Allocation Details": "fa fa-tasks",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."ApplicationEntity"
         SET "DefaultForNewUser" = FALSE, "__mj_UpdatedAt" = NOW()
         WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA';

/* Generated Validation Functions for MJ_BizApps_Orders: Instalment Line Allocations */
-- CHECK constraint for MJ_BizApps_Orders: Instalment Line Allocations: Field: Amount was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'F4F80263-1555-4101-817F-1FD56E19510A'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('a16893a0-df7e-4937-a715-2bf15115d98f', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([Amount]>(0))', 'public ValidateAmountGreaterThanZero(result: ValidationResult) {
        if (this.Amount != null && this.Amount <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "Amount",
        "Amount must be greater than zero.",
        this.Amount,
        ValidationErrorType.Failure
        ));
        }
        }', 'Amount must be greater than zero.', 'ValidateAmountGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'F4F80263-1555-4101-817F-1FD56E19510A');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A207C171-D9DD-4825-9D33-B6C8E9EFB745'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('6c9cc5bf-5a35-4fa4-ad7b-5c52b37770dd', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([Percent] IS NULL OR [Percent]>(0) AND [Percent]<=(100))', 'public ValidatePercentRange(result: ValidationResult) {
        if (this.Percent != null && (this.Percent <= 0 || this.Percent > 100)) {
        result.Errors.push(new ValidationErrorInfo(
        "Percent",
        "Percent must be greater than 0 and less than or equal to 100.",
        this.Percent,
        ValidationErrorType.Failure
        ));
        }
        }', 'Percent, if specified, must be greater than 0 and less than or equal to 100.', 'ValidatePercentRange', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'A207C171-D9DD-4825-9D33-B6C8E9EFB745');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '91e07bfb-32be-484b-8402-4dca91eefba9' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'OrderHeaderPaymentSchedule')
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
        '91e07bfb-32be-484b-8402-4dca91eefba9',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'OrderHeaderPaymentSchedule',
        'Order Header Payment Schedule',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c500eff2-8bc1-41bb-aed5-5f2a4df5543f' OR ("EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1' AND "Name" = 'OrderHeaderPaymentSchedule')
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
        'c500eff2-8bc1-41bb-aed5-5f2a4df5543f',
        '83A06268-2C96-400F-9CC8-21EEEF6654D1', -- "Entity": "MJ_BizApps_Orders": "Payment" "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'),
        'OrderHeaderPaymentSchedule',
        'Order Header Payment Schedule',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd91e42b7-fbd3-4c79-b4f4-5cec9db3085a' OR ("EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3' AND "Name" = 'OrderHeaderPaymentSchedule')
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
        'd91e42b7-fbd3-4c79-b4f4-5cec9db3085a',
        '3CE400FF-48BE-43CD-87CB-610E180E24E3', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Billings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'),
        'OrderHeaderPaymentSchedule',
        'Order Header Payment Schedule',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '414dad34-dd8f-44db-9da8-fea1defb9e74' OR ("EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178' AND "Name" = 'AppliesToPaymentSchedule')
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
        '414dad34-dd8f-44db-9da8-fea1defb9e74',
        '0E13E45B-0FF1-4B09-8919-CE576829E178', -- "Entity": "MJ_BizApps_Orders": Order "Concessions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'),
        'AppliesToPaymentSchedule',
        'Applies To Payment Schedule',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'OrderHeaderPaymentSchedule')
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
        '1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f',
        'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- "Entity": "MJ_BizApps_Orders": "Instalment" "Line" "Allocations"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
        'OrderHeaderPaymentSchedule',
        'Order Header Payment Schedule',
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

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderHeaderPaymentSchedule

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Instalment',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Schedule'
WHERE 
   "ID" = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F';


-- ===================== Grants =====================

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEventOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: Permissions for vwEventOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwEventOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEventOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteInstalmentLineAllocation" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: Permissions for vwOrderHeaderPaymentSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: spCreateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: spUpdateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: Permissions for vwOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderLines" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: spCreateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderLine
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Lines */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- Item: spUpdateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderLine
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."InstalmentLineAllocation" IS 'Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order''s lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.';

COMMENT ON COLUMN __mj_BizAppsOrders."InstalmentLineAllocation"."OrderHeaderPaymentScheduleID" IS 'The instalment.';

COMMENT ON COLUMN __mj_BizAppsOrders."InstalmentLineAllocation"."OrderLineID" IS 'The line of the same order that the instalment bills.';

COMMENT ON COLUMN __mj_BizAppsOrders."InstalmentLineAllocation"."Amount" IS 'How much of the line the instalment bills, tax and charges included. This is what is invoiced.';

COMMENT ON COLUMN __mj_BizAppsOrders."InstalmentLineAllocation"."Percent" IS 'The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."InvoiceText" IS 'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."Description" IS 'What this instalment is for (e.g. "Year 2 of 3"), shown on the order and the billing worklist. An internal note: the invoice does not print it. InvoiceText is what the invoice prints.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."InvoiceText" IS 'What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================


/* SQL generated to create new entity MJ_BizApps_Orders: Instalment Line Allocations */

/* SQL text to insert 9 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Event Order Lines */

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

/* spUpdate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Lines */

/* Set field properties for entity */

/* SQL text to update entity field related entity name field map for entity field ID 9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298 */

/* spUpdate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

/* SQL text to insert 5 new entity field(s) */
