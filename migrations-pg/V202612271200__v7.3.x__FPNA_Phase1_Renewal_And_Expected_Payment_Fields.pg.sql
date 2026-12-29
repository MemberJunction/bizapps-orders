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
-- V202612271200 — Subscription cancel-at-period-end, renewal payment schedule
--                 retention, and expected payment date fields on orders and
--                 installments (golive #547, #554, #565)
-- =============================================================================
-- Adds three additive sets of fields used by Orders and FP&A cash forecasting:
--
--   1. Subscription cancel-at-period-end (#547):
--      - Subscription.CancelAtPeriodEnd (BOOLEAN NOT NULL DEFAULT FALSE)
--      - Subscription.CancelNoticeDate (DATE NULL)
--      - Subscription.CancelNoticeReason (VARCHAR(500) NULL)
--      Lets finance record a customer's cancellation notice while keeping the
--      contract's auto-renew terms intact. Automated renewal spawning skips
--      subscriptions marked CancelAtPeriodEnd = 1.
--
--   2. Subscription payment schedule retention (#554):
--      - Subscription.RetainPaymentScheduleOnRenewal (BOOLEAN NOT NULL DEFAULT FALSE)
--      - OrderCompanyPolicy.DefaultRetainPaymentScheduleOnRenewal (BOOLEAN NOT NULL DEFAULT FALSE)
--      Marks subscriptions whose future renewals should retain their prior
--      order's multi-installment payment schedule shape.
--
--   3. Expected payment dates from remittances / scheduled payments (#565):
--      - OrderHeader.ExpectedPaymentDate, ExpectedPaymentSource, ExpectedPaymentNote
--      - OrderHeaderPaymentSchedule.ExpectedPaymentDate, ExpectedPaymentSource, ExpectedPaymentNote
--      Allows AR staff to record an expected payment date from a customer
--      remittance notice or scheduled payment without changing invoice due dates.
--      Cleared automatically when the order or installment balance reaches zero.
--      (Who changed it and when is already tracked by MemberJunction's RecordChange audit log.)
--
-- RUN CODEGEN AFTER THIS (pnpm run mj:migrate -> pnpm run mj:codegen ->
-- scripts/append-codegen.sh) so the entity fields, views, CRUD procs, and
-- generated TypeScript subclasses include these columns.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Subscription: CancelAtPeriodEnd, CancelNoticeDate, CancelNoticeReason,
--    RetainPaymentScheduleOnRenewal
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."Subscription"
 ADD COLUMN IF NOT EXISTS "CancelAtPeriodEnd" BOOLEAN NOT NULL CONSTRAINT "DF_Subscription_CancelAtPeriodEnd" DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS "CancelNoticeDate" DATE NULL,
 ADD COLUMN IF NOT EXISTS "CancelNoticeReason" VARCHAR(500) NULL,
 ADD COLUMN IF NOT EXISTS "RetainPaymentScheduleOnRenewal" BOOLEAN NOT NULL CONSTRAINT "DF_Subscription_RetainPaymentScheduleOnRenewal" DEFAULT FALSE;

-- -----------------------------------------------------------------------------
-- 2. OrderCompanyPolicy: DefaultRetainPaymentScheduleOnRenewal
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."OrderCompanyPolicy"
 ADD COLUMN IF NOT EXISTS "DefaultRetainPaymentScheduleOnRenewal" BOOLEAN NOT NULL CONSTRAINT "DF_OrderCompanyPolicy_DefaultRetainPaymentScheduleOnRenewal" DEFAULT FALSE;

-- -----------------------------------------------------------------------------
-- 3. OrderHeader: ExpectedPaymentDate fields (#565)
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."OrderHeader"
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentDate" DATE NULL,
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentSource" VARCHAR(30) NULL
            CONSTRAINT "CK_OrderHeader_ExpectedPaymentSource"
            CHECK ("ExpectedPaymentSource" IS NULL OR "ExpectedPaymentSource" IN ('Remittance', 'ScheduledPayment', 'Other')),
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentNote" VARCHAR(500) NULL;

-- -----------------------------------------------------------------------------
-- 4. OrderHeaderPaymentSchedule: ExpectedPaymentDate fields (#565)
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentDate" DATE NULL,
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentSource" VARCHAR(30) NULL
            CONSTRAINT "CK_OrderHeaderPaymentSchedule_ExpectedPaymentSource"
            CHECK ("ExpectedPaymentSource" IS NULL OR "ExpectedPaymentSource" IN ('Remittance', 'ScheduledPayment', 'Other')),
 ADD COLUMN IF NOT EXISTS "ExpectedPaymentNote" VARCHAR(500) NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID" ON __mj_BizAppsOrders."EventOrderLine" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderCompanyPolicy_DefaultPriceListID" ON __mj_BizAppsOrders."OrderCompanyPolicy" ("DefaultPriceListID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_OrderHeaderID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_CompanyID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("CompanyID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_InvoicedByUserID" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule" ("InvoicedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID" ON __mj_BizAppsOrders."OrderHeader" ("CompanyID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID" ON __mj_BizAppsOrders."OrderHeader" ("BillToPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID" ON __mj_BizAppsOrders."OrderHeader" ("BillToOrganizationID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID" ON __mj_BizAppsOrders."OrderHeader" ("SalesRepUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID" ON __mj_BizAppsOrders."OrderHeader" ("BillToAddressID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID" ON __mj_BizAppsOrders."OrderHeader" ("ShipToAddressID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID" ON __mj_BizAppsOrders."OrderHeader" ("ShipToOrganizationID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID" ON __mj_BizAppsOrders."OrderHeader" ("ShipToPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID" ON __mj_BizAppsOrders."OrderHeader" ("PaymentTermsTypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID" ON __mj_BizAppsOrders."OrderHeader" ("InitialPaymentTypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID" ON __mj_BizAppsOrders."OrderHeader" ("InitialPaymentDetailID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID" ON __mj_BizAppsOrders."OrderHeader" ("PostedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID" ON __mj_BizAppsOrders."OrderHeader" ("ReversesOrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID" ON __mj_BizAppsOrders."OrderHeader" ("ApprovalTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID" ON __mj_BizAppsOrders."OrderHeader" ("SourceCheckoutWidgetID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID" ON __mj_BizAppsOrders."OrderHeader" ("ConfirmedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_CompanyID" ON __mj_BizAppsOrders."Subscription" ("CompanyID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_OrderLineID" ON __mj_BizAppsOrders."Subscription" ("OrderLineID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_SubscriptionTypeID" ON __mj_BizAppsOrders."Subscription" ("SubscriptionTypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_ProductID" ON __mj_BizAppsOrders."Subscription" ("ProductID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_HolderOrganizationID" ON __mj_BizAppsOrders."Subscription" ("HolderOrganizationID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_BeneficiaryPersonID" ON __mj_BizAppsOrders."Subscription" ("BeneficiaryPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_PaymentProviderID" ON __mj_BizAppsOrders."Subscription" ("PaymentProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_MigratesFromSubscriptionID" ON __mj_BizAppsOrders."Subscription" ("MigratesFromSubscriptionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_MigratesToSubscriptionID" ON __mj_BizAppsOrders."Subscription" ("MigratesToSubscriptionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Subscription_DefaultCustomerPaymentMethodID" ON __mj_BizAppsOrders."Subscription" ("DefaultCustomerPaymentMethodID");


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
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderCompanyPolicies';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderCompanyPolicies"
AS SELECT
    o.*,
    "mjBizAppsOrdersPriceList_DefaultPriceListID"."Name" AS "DefaultPriceList"
FROM
    __mj_BizAppsOrders."OrderCompanyPolicy" AS o
LEFT OUTER JOIN
    __mj_BizAppsOrders."PriceList" AS "mjBizAppsOrdersPriceList_DefaultPriceListID"
  ON
    o."DefaultPriceListID" = "mjBizAppsOrdersPriceList_DefaultPriceListID"."ID"$vsql$;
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
LEFT OUTER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    o."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
LEFT OUTER JOIN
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
  v_target_name CONSTANT TEXT := 'vwOrderHeadersGenerated';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeadersGenerated"
AS SELECT
    o.*,
    "MJCompany_CompanyID"."Name" AS "Company",
    "mjBizAppsCommonPerson_BillToPersonID"."DisplayName" AS "BillToPerson",
    "mjBizAppsCommonOrganization_BillToOrganizationID"."Name" AS "BillToOrganization",
    "MJUser_SalesRepUserID"."Name" AS "SalesRepUser",
    "mjBizAppsCommonAddress_BillToAddressID"."DisplayName" AS "BillToAddress",
    "mjBizAppsCommonAddress_ShipToAddressID"."DisplayName" AS "ShipToAddress",
    "mjBizAppsCommonOrganization_ShipToOrganizationID"."Name" AS "ShipToOrganization",
    "mjBizAppsCommonPerson_ShipToPersonID"."DisplayName" AS "ShipToPerson",
    "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"."Name" AS "PaymentTermsType",
    "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"."Name" AS "InitialPaymentType",
    "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"."Last4" AS "InitialPaymentDetail",
    "MJUser_PostedByUserID"."Name" AS "PostedByUser",
    "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."OrderNumber" AS "ReversesOrderHeader",
    "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"."Name" AS "SourceCheckoutWidget",
    "MJUser_ConfirmedByUserID"."Name" AS "ConfirmedByUser",
    __mj_emb_BillToAddressID."Latitude" AS "__mj_Latitude_BillToAddressID",
    __mj_emb_BillToAddressID."Longitude" AS "__mj_Longitude_BillToAddressID",
    __mj_emb_ShipToAddressID."Latitude" AS "__mj_Latitude_ShipToAddressID",
    __mj_emb_ShipToAddressID."Longitude" AS "__mj_Longitude_ShipToAddressID"
FROM
    __mj_BizAppsOrders."OrderHeader" AS o
LEFT OUTER JOIN
    ${mjSchema}."Company" AS "MJCompany_CompanyID"
  ON
    o."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BillToPersonID"
  ON
    o."BillToPersonID" = "mjBizAppsCommonPerson_BillToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_BillToOrganizationID"
  ON
    o."BillToOrganizationID" = "mjBizAppsCommonOrganization_BillToOrganizationID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_SalesRepUserID"
  ON
    o."SalesRepUserID" = "MJUser_SalesRepUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS "mjBizAppsCommonAddress_BillToAddressID"
  ON
    o."BillToAddressID" = "mjBizAppsCommonAddress_BillToAddressID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS "mjBizAppsCommonAddress_ShipToAddressID"
  ON
    o."ShipToAddressID" = "mjBizAppsCommonAddress_ShipToAddressID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_ShipToOrganizationID"
  ON
    o."ShipToOrganizationID" = "mjBizAppsCommonOrganization_ShipToOrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_ShipToPersonID"
  ON
    o."ShipToPersonID" = "mjBizAppsCommonPerson_ShipToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentTermsType" AS "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"
  ON
    o."PaymentTermsTypeID" = "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentType" AS "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"
  ON
    o."InitialPaymentTypeID" = "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentDetail" AS "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"
  ON
    o."InitialPaymentDetailID" = "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_PostedByUserID"
  ON
    o."PostedByUserID" = "MJUser_PostedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"
  ON
    o."ReversesOrderHeaderID" = "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."CheckoutWidget" AS "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"
  ON
    o."SourceCheckoutWidgetID" = "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_ConfirmedByUserID"
  ON
    o."ConfirmedByUserID" = "MJUser_ConfirmedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS __mj_emb_BillToAddressID
  ON
    o."BillToAddressID" = __mj_emb_BillToAddressID."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS __mj_emb_ShipToAddressID
  ON
    o."ShipToAddressID" = __mj_emb_ShipToAddressID."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwSubscriptions';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwSubscriptions"
AS SELECT
    s.*,
    "MJCompany_CompanyID"."Name" AS "Company",
    "mjBizAppsOrdersSubscriptionType_SubscriptionTypeID"."Name" AS "SubscriptionType",
    "mjBizAppsOrdersProduct_ProductID"."Name" AS "Product",
    "mjBizAppsCommonOrganization_HolderOrganizationID"."Name" AS "HolderOrganization",
    "mjBizAppsCommonPerson_BeneficiaryPersonID"."DisplayName" AS "BeneficiaryPerson",
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsOrdersSubscription_MigratesFromSubscriptionID"."SubscriptionNumber" AS "MigratesFromSubscription",
    "mjBizAppsOrdersSubscription_MigratesToSubscriptionID"."SubscriptionNumber" AS "MigratesToSubscription",
    "mjBizAppsOrdersCustomerPaymentMethod_DefaultCustomerPaymentMethodID"."Nickname" AS "DefaultCustomerPaymentMethod"
FROM
    __mj_BizAppsOrders."Subscription" AS s
LEFT OUTER JOIN
    ${mjSchema}."Company" AS "MJCompany_CompanyID"
  ON
    s."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."SubscriptionType" AS "mjBizAppsOrdersSubscriptionType_SubscriptionTypeID"
  ON
    s."SubscriptionTypeID" = "mjBizAppsOrdersSubscriptionType_SubscriptionTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Product" AS "mjBizAppsOrdersProduct_ProductID"
  ON
    s."ProductID" = "mjBizAppsOrdersProduct_ProductID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_HolderOrganizationID"
  ON
    s."HolderOrganizationID" = "mjBizAppsCommonOrganization_HolderOrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BeneficiaryPersonID"
  ON
    s."BeneficiaryPersonID" = "mjBizAppsCommonPerson_BeneficiaryPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    s."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Subscription" AS "mjBizAppsOrdersSubscription_MigratesFromSubscriptionID"
  ON
    s."MigratesFromSubscriptionID" = "mjBizAppsOrdersSubscription_MigratesFromSubscriptionID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Subscription" AS "mjBizAppsOrdersSubscription_MigratesToSubscriptionID"
  ON
    s."MigratesToSubscriptionID" = "mjBizAppsOrdersSubscription_MigratesToSubscriptionID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."CustomerPaymentMethod" AS "mjBizAppsOrdersCustomerPaymentMethod_DefaultCustomerPaymentMethodID"
  ON
    s."DefaultCustomerPaymentMethodID" = "mjBizAppsOrdersCustomerPaymentMethod_DefaultCustomerPaymentMethodID"."ID"$vsql$;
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
           WHERE proname = 'spCreateOrderCompanyPolicy'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy"(
    IN p_ID UUID DEFAULT NULL,
    IN p_AllowPromotionStacking BOOLEAN DEFAULT NULL,
    IN p_StackingMode VARCHAR(20) DEFAULT NULL,
    IN p_RefuseUnpricedLines BOOLEAN DEFAULT NULL,
    IN p_DefaultPriceListID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultPriceListID UUID DEFAULT NULL,
    IN p_DefaultPaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultPaymentTermsTypeID UUID DEFAULT NULL,
    IN p_PricingDriverClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_PricingDriverClass VARCHAR(255) DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_DefaultRetainPaymentScheduleOnRenewal BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderCompanyPolicies" AS
$$
DECLARE
    p_ActualID UUID := COALESCE(p_ID, gen_random_uuid());
BEGIN
INSERT INTO
    __mj_BizAppsOrders."OrderCompanyPolicy"
        (
            "AllowPromotionStacking",
                "StackingMode",
                "RefuseUnpricedLines",
                "DefaultPriceListID",
                "DefaultPaymentTermsTypeID",
                "PricingDriverClass",
                "RenewalIncreasePercent",
                "DefaultRetainPaymentScheduleOnRenewal",
                "ID"
        )
    VALUES
        (
            COALESCE(p_AllowPromotionStacking, FALSE),
                COALESCE(p_StackingMode, 'Sequential'),
                COALESCE(p_RefuseUnpricedLines, TRUE),
                CASE WHEN p_DefaultPriceListID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultPriceListID, NULL) END,
                CASE WHEN p_DefaultPaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultPaymentTermsTypeID, NULL) END,
                CASE WHEN p_PricingDriverClass_Clear = TRUE THEN NULL ELSE COALESCE(p_PricingDriverClass, NULL) END,
                CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, NULL) END,
                COALESCE(p_DefaultRetainPaymentScheduleOnRenewal, FALSE),
                p_ActualID
        );
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderCompanyPolicies" WHERE "ID" = p_ActualID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderCompanyPolicy'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy"(
    IN p_ID UUID,
    IN p_AllowPromotionStacking BOOLEAN DEFAULT NULL,
    IN p_StackingMode VARCHAR(20) DEFAULT NULL,
    IN p_RefuseUnpricedLines BOOLEAN DEFAULT NULL,
    IN p_DefaultPriceListID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultPriceListID UUID DEFAULT NULL,
    IN p_DefaultPaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultPaymentTermsTypeID UUID DEFAULT NULL,
    IN p_PricingDriverClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_PricingDriverClass VARCHAR(255) DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_DefaultRetainPaymentScheduleOnRenewal BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderCompanyPolicies" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."OrderCompanyPolicy"
    SET
        "AllowPromotionStacking" = COALESCE(p_AllowPromotionStacking, "AllowPromotionStacking"),
        "StackingMode" = COALESCE(p_StackingMode, "StackingMode"),
        "RefuseUnpricedLines" = COALESCE(p_RefuseUnpricedLines, "RefuseUnpricedLines"),
        "DefaultPriceListID" = CASE WHEN p_DefaultPriceListID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultPriceListID, "DefaultPriceListID") END,
        "DefaultPaymentTermsTypeID" = CASE WHEN p_DefaultPaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultPaymentTermsTypeID, "DefaultPaymentTermsTypeID") END,
        "PricingDriverClass" = CASE WHEN p_PricingDriverClass_Clear = TRUE THEN NULL ELSE COALESCE(p_PricingDriverClass, "PricingDriverClass") END,
        "RenewalIncreasePercent" = CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, "RenewalIncreasePercent") END,
        "DefaultRetainPaymentScheduleOnRenewal" = COALESCE(p_DefaultRetainPaymentScheduleOnRenewal, "DefaultRetainPaymentScheduleOnRenewal"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderCompanyPolicies" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderCompanyPolicies" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteOrderCompanyPolicy'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."OrderCompanyPolicy"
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
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" AS
$$
DECLARE
    p___mj_InsertedID UUID;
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
                "InvoiceText",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote"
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
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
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
                "InvoiceText",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote"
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
                CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" WHERE "ID" = p___mj_InsertedID;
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
    IN p_InvoiceText VARCHAR(500) DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL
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
        "InvoiceText" = CASE WHEN p_InvoiceText_Clear = TRUE THEN NULL ELSE COALESCE(p_InvoiceText, "InvoiceText") END,
        "ExpectedPaymentDate" = CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, "ExpectedPaymentDate") END,
        "ExpectedPaymentSource" = CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, "ExpectedPaymentSource") END,
        "ExpectedPaymentNote" = CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, "ExpectedPaymentNote") END,
        "__mj_UpdatedAt" = NOW()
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
           WHERE proname = 'spDeleteOrderHeaderPaymentSchedule'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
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
           WHERE proname = 'spCreateOrderHeader'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderHeader"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_OrderType VARCHAR(20) DEFAULT NULL,
    IN p_OrderDate DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_TotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_TotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_DueDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_ExternalDocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalDocumentNumber VARCHAR(80) DEFAULT NULL,
    IN p_InitialPaymentTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentTypeID UUID DEFAULT NULL,
    IN p_InitialPaymentAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InitialPaymentDetailID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentDetailID UUID DEFAULT NULL,
    IN p_PostedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PostedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedByUserID UUID DEFAULT NULL,
    IN p_ReversesOrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderHeaderID UUID DEFAULT NULL,
    IN p_ReversalReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversalReason TEXT DEFAULT NULL,
    IN p_RequestedDeliveryDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequestedDeliveryDate DATE DEFAULT NULL,
    IN p_ApprovalTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ApprovalTaskID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_ConfirmedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Origin VARCHAR(50) DEFAULT NULL,
    IN p_SourceCheckoutWidgetID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceCheckoutWidgetID UUID DEFAULT NULL,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_BillToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ConfirmedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedByUserID UUID DEFAULT NULL,
    IN p_IPCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_IPCountry CHAR(2) DEFAULT NULL,
    IN p_CardIssuingCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_CardIssuingCountry CHAR(2) DEFAULT NULL,
    IN p_InitialPaymentReceivedDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentReceivedDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaders" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."OrderHeader"
            (
                "ID",
                "OrderNumber",
                "OrderType",
                "OrderDate",
                "Status",
                "CompanyID",
                "BillToPersonID",
                "BillToOrganizationID",
                "SalesRepUserID",
                "BillToAddressID",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "PaymentTermsTypeID",
                "TotalGross",
                "AmountPaid",
                "Balance",
                "DueDate",
                "ExternalDocumentNumber",
                "InitialPaymentTypeID",
                "InitialPaymentAmount",
                "InitialPaymentDetailID",
                "PostedAt",
                "PostedByUserID",
                "ReversesOrderHeaderID",
                "ReversalReason",
                "RequestedDeliveryDate",
                "ApprovalTaskID",
                "Description",
                "Notes",
                "ConfirmedAt",
                "Origin",
                "SourceCheckoutWidgetID",
                "FulfillmentStatus",
                "BillToAddressSnapshot",
                "ShipToAddressSnapshot",
                "ConfirmedByUserID",
                "IPCountry",
                "CardIssuingCountry",
                "InitialPaymentReceivedDate",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote"
            )
        VALUES
            (
                p_ID,
                p_OrderNumber,
                COALESCE(p_OrderType, 'Sale'),
                p_OrderDate,
                COALESCE(p_Status, 'Draft'),
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, NULL) END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, NULL) END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, NULL) END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, NULL) END,
                CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, NULL) END,
                CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, NULL) END,
                CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, NULL) END,
                COALESCE(p_InitialPaymentAmount, 0),
                CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, NULL) END,
                CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, NULL) END,
                CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, NULL) END,
                CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, NULL) END,
                CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, NULL) END,
                CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, NULL) END,
                CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, NULL) END,
                COALESCE(p_Origin, 'Direct'),
                CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, NULL) END,
                COALESCE(p_FulfillmentStatus, 'Pending'),
                CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, NULL) END,
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, NULL) END,
                CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, NULL) END,
                CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, NULL) END,
                CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."OrderHeader"
            (
                "OrderNumber",
                "OrderType",
                "OrderDate",
                "Status",
                "CompanyID",
                "BillToPersonID",
                "BillToOrganizationID",
                "SalesRepUserID",
                "BillToAddressID",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "PaymentTermsTypeID",
                "TotalGross",
                "AmountPaid",
                "Balance",
                "DueDate",
                "ExternalDocumentNumber",
                "InitialPaymentTypeID",
                "InitialPaymentAmount",
                "InitialPaymentDetailID",
                "PostedAt",
                "PostedByUserID",
                "ReversesOrderHeaderID",
                "ReversalReason",
                "RequestedDeliveryDate",
                "ApprovalTaskID",
                "Description",
                "Notes",
                "ConfirmedAt",
                "Origin",
                "SourceCheckoutWidgetID",
                "FulfillmentStatus",
                "BillToAddressSnapshot",
                "ShipToAddressSnapshot",
                "ConfirmedByUserID",
                "IPCountry",
                "CardIssuingCountry",
                "InitialPaymentReceivedDate",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote"
            )
        VALUES
            (
                p_OrderNumber,
                COALESCE(p_OrderType, 'Sale'),
                p_OrderDate,
                COALESCE(p_Status, 'Draft'),
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, NULL) END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, NULL) END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, NULL) END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, NULL) END,
                CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, NULL) END,
                CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, NULL) END,
                CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, NULL) END,
                COALESCE(p_InitialPaymentAmount, 0),
                CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, NULL) END,
                CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, NULL) END,
                CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, NULL) END,
                CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, NULL) END,
                CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, NULL) END,
                CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, NULL) END,
                CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, NULL) END,
                COALESCE(p_Origin, 'Direct'),
                CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, NULL) END,
                COALESCE(p_FulfillmentStatus, 'Pending'),
                CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, NULL) END,
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, NULL) END,
                CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, NULL) END,
                CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, NULL) END,
                CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderHeader'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader"(
    IN p_ID UUID,
    IN p_OrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_OrderType VARCHAR(20) DEFAULT NULL,
    IN p_OrderDate DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_TotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_TotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_DueDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_ExternalDocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalDocumentNumber VARCHAR(80) DEFAULT NULL,
    IN p_InitialPaymentTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentTypeID UUID DEFAULT NULL,
    IN p_InitialPaymentAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InitialPaymentDetailID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentDetailID UUID DEFAULT NULL,
    IN p_PostedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PostedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedByUserID UUID DEFAULT NULL,
    IN p_ReversesOrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderHeaderID UUID DEFAULT NULL,
    IN p_ReversalReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversalReason TEXT DEFAULT NULL,
    IN p_RequestedDeliveryDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequestedDeliveryDate DATE DEFAULT NULL,
    IN p_ApprovalTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ApprovalTaskID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_ConfirmedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Origin VARCHAR(50) DEFAULT NULL,
    IN p_SourceCheckoutWidgetID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceCheckoutWidgetID UUID DEFAULT NULL,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_BillToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ConfirmedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedByUserID UUID DEFAULT NULL,
    IN p_IPCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_IPCountry CHAR(2) DEFAULT NULL,
    IN p_CardIssuingCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_CardIssuingCountry CHAR(2) DEFAULT NULL,
    IN p_InitialPaymentReceivedDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentReceivedDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaders" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."OrderHeader"
    SET
        "OrderNumber" = COALESCE(p_OrderNumber, "OrderNumber"),
        "OrderType" = COALESCE(p_OrderType, "OrderType"),
        "OrderDate" = COALESCE(p_OrderDate, "OrderDate"),
        "Status" = COALESCE(p_Status, "Status"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, "BillToOrganizationID") END,
        "SalesRepUserID" = CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, "SalesRepUserID") END,
        "BillToAddressID" = CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, "BillToAddressID") END,
        "ShipToAddressID" = CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, "ShipToPersonID") END,
        "PaymentTermsTypeID" = CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, "PaymentTermsTypeID") END,
        "TotalGross" = CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, "TotalGross") END,
        "AmountPaid" = COALESCE(p_AmountPaid, "AmountPaid"),
        "Balance" = CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, "Balance") END,
        "DueDate" = CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, "DueDate") END,
        "ExternalDocumentNumber" = CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, "ExternalDocumentNumber") END,
        "InitialPaymentTypeID" = CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, "InitialPaymentTypeID") END,
        "InitialPaymentAmount" = COALESCE(p_InitialPaymentAmount, "InitialPaymentAmount"),
        "InitialPaymentDetailID" = CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, "InitialPaymentDetailID") END,
        "PostedAt" = CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, "PostedAt") END,
        "PostedByUserID" = CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, "PostedByUserID") END,
        "ReversesOrderHeaderID" = CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, "ReversesOrderHeaderID") END,
        "ReversalReason" = CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, "ReversalReason") END,
        "RequestedDeliveryDate" = CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, "RequestedDeliveryDate") END,
        "ApprovalTaskID" = CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, "ApprovalTaskID") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "ConfirmedAt" = CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, "ConfirmedAt") END,
        "Origin" = COALESCE(p_Origin, "Origin"),
        "SourceCheckoutWidgetID" = CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, "SourceCheckoutWidgetID") END,
        "FulfillmentStatus" = COALESCE(p_FulfillmentStatus, "FulfillmentStatus"),
        "BillToAddressSnapshot" = CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, "BillToAddressSnapshot") END,
        "ShipToAddressSnapshot" = CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, "ShipToAddressSnapshot") END,
        "ConfirmedByUserID" = CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, "ConfirmedByUserID") END,
        "IPCountry" = CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, "IPCountry") END,
        "CardIssuingCountry" = CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, "CardIssuingCountry") END,
        "InitialPaymentReceivedDate" = CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, "InitialPaymentReceivedDate") END,
        "ExpectedPaymentDate" = CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, "ExpectedPaymentDate") END,
        "ExpectedPaymentSource" = CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, "ExpectedPaymentSource") END,
        "ExpectedPaymentNote" = CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, "ExpectedPaymentNote") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteOrderHeader'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."OrderHeader"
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
           WHERE proname = 'spCreateSubscription'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateSubscription"(
    IN p_ID UUID DEFAULT NULL,
    IN p_SubscriptionNumber VARCHAR(40) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_SubscriptionTypeID UUID DEFAULT NULL,
    IN p_ProductID UUID DEFAULT NULL,
    IN p_HolderOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_HolderOrganizationID UUID DEFAULT NULL,
    IN p_BeneficiaryPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BeneficiaryPersonID UUID DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_TrialEndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrialEndDate DATE DEFAULT NULL,
    IN p_CanceledAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CanceledAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_AutoRenew BOOLEAN DEFAULT NULL,
    IN p_RenewalLeadDays_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalLeadDays INTEGER DEFAULT NULL,
    IN p_PaymentProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentProviderID UUID DEFAULT NULL,
    IN p_ProviderSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProviderSubscriptionID VARCHAR(100) DEFAULT NULL,
    IN p_MigratesFromSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MigratesFromSubscriptionID UUID DEFAULT NULL,
    IN p_MigratesToSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MigratesToSubscriptionID UUID DEFAULT NULL,
    IN p_DefaultCustomerPaymentMethodID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultCustomerPaymentMethodID UUID DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_CarryDiscountOnRenewal BOOLEAN DEFAULT NULL,
    IN p_CancelAtPeriodEnd BOOLEAN DEFAULT NULL,
    IN p_CancelNoticeDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelNoticeDate DATE DEFAULT NULL,
    IN p_CancelNoticeReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelNoticeReason VARCHAR(500) DEFAULT NULL,
    IN p_RetainPaymentScheduleOnRenewal BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwSubscriptions" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsOrders."Subscription"
            (
                "ID",
                "SubscriptionNumber",
                "CompanyID",
                "OrderLineID",
                "SubscriptionTypeID",
                "ProductID",
                "HolderOrganizationID",
                "BeneficiaryPersonID",
                "Status",
                "StartDate",
                "TrialEndDate",
                "CanceledAt",
                "EndDate",
                "AutoRenew",
                "RenewalLeadDays",
                "PaymentProviderID",
                "ProviderSubscriptionID",
                "MigratesFromSubscriptionID",
                "MigratesToSubscriptionID",
                "DefaultCustomerPaymentMethodID",
                "RenewalIncreasePercent",
                "CarryDiscountOnRenewal",
                "CancelAtPeriodEnd",
                "CancelNoticeDate",
                "CancelNoticeReason",
                "RetainPaymentScheduleOnRenewal"
            )
        VALUES
            (
                p_ID,
                p_SubscriptionNumber,
                p_CompanyID,
                p_OrderLineID,
                p_SubscriptionTypeID,
                p_ProductID,
                CASE WHEN p_HolderOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_HolderOrganizationID, NULL) END,
                CASE WHEN p_BeneficiaryPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BeneficiaryPersonID, NULL) END,
                p_Status,
                p_StartDate,
                CASE WHEN p_TrialEndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_TrialEndDate, NULL) END,
                CASE WHEN p_CanceledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CanceledAt, NULL) END,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_EndDate, NULL) END,
                COALESCE(p_AutoRenew, TRUE),
                CASE WHEN p_RenewalLeadDays_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalLeadDays, NULL) END,
                CASE WHEN p_PaymentProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentProviderID, NULL) END,
                CASE WHEN p_ProviderSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProviderSubscriptionID, NULL) END,
                CASE WHEN p_MigratesFromSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesFromSubscriptionID, NULL) END,
                CASE WHEN p_MigratesToSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesToSubscriptionID, NULL) END,
                CASE WHEN p_DefaultCustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultCustomerPaymentMethodID, NULL) END,
                CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, NULL) END,
                COALESCE(p_CarryDiscountOnRenewal, FALSE),
                COALESCE(p_CancelAtPeriodEnd, FALSE),
                CASE WHEN p_CancelNoticeDate_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeDate, NULL) END,
                CASE WHEN p_CancelNoticeReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeReason, NULL) END,
                COALESCE(p_RetainPaymentScheduleOnRenewal, FALSE)
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsOrders."Subscription"
            (
                "SubscriptionNumber",
                "CompanyID",
                "OrderLineID",
                "SubscriptionTypeID",
                "ProductID",
                "HolderOrganizationID",
                "BeneficiaryPersonID",
                "Status",
                "StartDate",
                "TrialEndDate",
                "CanceledAt",
                "EndDate",
                "AutoRenew",
                "RenewalLeadDays",
                "PaymentProviderID",
                "ProviderSubscriptionID",
                "MigratesFromSubscriptionID",
                "MigratesToSubscriptionID",
                "DefaultCustomerPaymentMethodID",
                "RenewalIncreasePercent",
                "CarryDiscountOnRenewal",
                "CancelAtPeriodEnd",
                "CancelNoticeDate",
                "CancelNoticeReason",
                "RetainPaymentScheduleOnRenewal"
            )
        VALUES
            (
                p_SubscriptionNumber,
                p_CompanyID,
                p_OrderLineID,
                p_SubscriptionTypeID,
                p_ProductID,
                CASE WHEN p_HolderOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_HolderOrganizationID, NULL) END,
                CASE WHEN p_BeneficiaryPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BeneficiaryPersonID, NULL) END,
                p_Status,
                p_StartDate,
                CASE WHEN p_TrialEndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_TrialEndDate, NULL) END,
                CASE WHEN p_CanceledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CanceledAt, NULL) END,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_EndDate, NULL) END,
                COALESCE(p_AutoRenew, TRUE),
                CASE WHEN p_RenewalLeadDays_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalLeadDays, NULL) END,
                CASE WHEN p_PaymentProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentProviderID, NULL) END,
                CASE WHEN p_ProviderSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProviderSubscriptionID, NULL) END,
                CASE WHEN p_MigratesFromSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesFromSubscriptionID, NULL) END,
                CASE WHEN p_MigratesToSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesToSubscriptionID, NULL) END,
                CASE WHEN p_DefaultCustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultCustomerPaymentMethodID, NULL) END,
                CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, NULL) END,
                COALESCE(p_CarryDiscountOnRenewal, FALSE),
                COALESCE(p_CancelAtPeriodEnd, FALSE),
                CASE WHEN p_CancelNoticeDate_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeDate, NULL) END,
                CASE WHEN p_CancelNoticeReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeReason, NULL) END,
                COALESCE(p_RetainPaymentScheduleOnRenewal, FALSE)
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwSubscriptions" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateSubscription'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateSubscription"(
    IN p_ID UUID,
    IN p_SubscriptionNumber VARCHAR(40) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_SubscriptionTypeID UUID DEFAULT NULL,
    IN p_ProductID UUID DEFAULT NULL,
    IN p_HolderOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_HolderOrganizationID UUID DEFAULT NULL,
    IN p_BeneficiaryPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BeneficiaryPersonID UUID DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_TrialEndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrialEndDate DATE DEFAULT NULL,
    IN p_CanceledAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CanceledAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_AutoRenew BOOLEAN DEFAULT NULL,
    IN p_RenewalLeadDays_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalLeadDays INTEGER DEFAULT NULL,
    IN p_PaymentProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentProviderID UUID DEFAULT NULL,
    IN p_ProviderSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProviderSubscriptionID VARCHAR(100) DEFAULT NULL,
    IN p_MigratesFromSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MigratesFromSubscriptionID UUID DEFAULT NULL,
    IN p_MigratesToSubscriptionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MigratesToSubscriptionID UUID DEFAULT NULL,
    IN p_DefaultCustomerPaymentMethodID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultCustomerPaymentMethodID UUID DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_CarryDiscountOnRenewal BOOLEAN DEFAULT NULL,
    IN p_CancelAtPeriodEnd BOOLEAN DEFAULT NULL,
    IN p_CancelNoticeDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelNoticeDate DATE DEFAULT NULL,
    IN p_CancelNoticeReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelNoticeReason VARCHAR(500) DEFAULT NULL,
    IN p_RetainPaymentScheduleOnRenewal BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwSubscriptions" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsOrders."Subscription"
    SET
        "SubscriptionNumber" = COALESCE(p_SubscriptionNumber, "SubscriptionNumber"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "OrderLineID" = COALESCE(p_OrderLineID, "OrderLineID"),
        "SubscriptionTypeID" = COALESCE(p_SubscriptionTypeID, "SubscriptionTypeID"),
        "ProductID" = COALESCE(p_ProductID, "ProductID"),
        "HolderOrganizationID" = CASE WHEN p_HolderOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_HolderOrganizationID, "HolderOrganizationID") END,
        "BeneficiaryPersonID" = CASE WHEN p_BeneficiaryPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BeneficiaryPersonID, "BeneficiaryPersonID") END,
        "Status" = COALESCE(p_Status, "Status"),
        "StartDate" = COALESCE(p_StartDate, "StartDate"),
        "TrialEndDate" = CASE WHEN p_TrialEndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_TrialEndDate, "TrialEndDate") END,
        "CanceledAt" = CASE WHEN p_CanceledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CanceledAt, "CanceledAt") END,
        "EndDate" = CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_EndDate, "EndDate") END,
        "AutoRenew" = COALESCE(p_AutoRenew, "AutoRenew"),
        "RenewalLeadDays" = CASE WHEN p_RenewalLeadDays_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalLeadDays, "RenewalLeadDays") END,
        "PaymentProviderID" = CASE WHEN p_PaymentProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentProviderID, "PaymentProviderID") END,
        "ProviderSubscriptionID" = CASE WHEN p_ProviderSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_ProviderSubscriptionID, "ProviderSubscriptionID") END,
        "MigratesFromSubscriptionID" = CASE WHEN p_MigratesFromSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesFromSubscriptionID, "MigratesFromSubscriptionID") END,
        "MigratesToSubscriptionID" = CASE WHEN p_MigratesToSubscriptionID_Clear = TRUE THEN NULL ELSE COALESCE(p_MigratesToSubscriptionID, "MigratesToSubscriptionID") END,
        "DefaultCustomerPaymentMethodID" = CASE WHEN p_DefaultCustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultCustomerPaymentMethodID, "DefaultCustomerPaymentMethodID") END,
        "RenewalIncreasePercent" = CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, "RenewalIncreasePercent") END,
        "CarryDiscountOnRenewal" = COALESCE(p_CarryDiscountOnRenewal, "CarryDiscountOnRenewal"),
        "CancelAtPeriodEnd" = COALESCE(p_CancelAtPeriodEnd, "CancelAtPeriodEnd"),
        "CancelNoticeDate" = CASE WHEN p_CancelNoticeDate_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeDate, "CancelNoticeDate") END,
        "CancelNoticeReason" = CASE WHEN p_CancelNoticeReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelNoticeReason, "CancelNoticeReason") END,
        "RetainPaymentScheduleOnRenewal" = COALESCE(p_RetainPaymentScheduleOnRenewal, "RetainPaymentScheduleOnRenewal"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwSubscriptions" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwSubscriptions" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteSubscription'
             AND pronamespace = '__mj_BizAppsOrders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteSubscription"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsOrders."Subscription"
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

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderCompanyPolicy_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderCompanyPolicy" ON __mj_BizAppsOrders."OrderCompanyPolicy";
CREATE TRIGGER "trgUpdateOrderCompanyPolicy"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderCompanyPolicy"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderCompanyPolicy_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderHeaderPaymentSchedule_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderHeaderPaymentSchedule" ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule";
CREATE TRIGGER "trgUpdateOrderHeaderPaymentSchedule"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderHeaderPaymentSchedule_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderHeader_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderHeader" ON __mj_BizAppsOrders."OrderHeader";
CREATE TRIGGER "trgUpdateOrderHeader"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderHeader"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderHeader_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateSubscription_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateSubscription" ON __mj_BizAppsOrders."Subscription";
CREATE TRIGGER "trgUpdateSubscription"
    BEFORE UPDATE ON __mj_BizAppsOrders."Subscription"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateSubscription_func"();


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'ea09a656-dca8-400f-baec-cebf44af49f9' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'ExpectedPaymentDate')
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
        'ea09a656-dca8-400f-baec-cebf44af49f9',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
        'ExpectedPaymentDate',
        'Expected Payment Date',
        'Expected cash receipt date recorded from a customer remittance notice or scheduled payment. Used by cash forecasting in place of standard days-to-pay without altering the invoice due date. Cleared automatically when the order balance reaches zero.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd7086ad1-d979-465b-99df-87c8096759cf' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'ExpectedPaymentSource')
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
        'd7086ad1-d979-465b-99df-87c8096759cf',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
        'ExpectedPaymentSource',
        'Expected Payment Source',
        'Source of ExpectedPaymentDate: Remittance, ScheduledPayment, or Other.',
        'nvarchar',
        60,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '490f1d33-c056-4750-815e-7fca2f49f10c' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'ExpectedPaymentNote')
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
        '490f1d33-c056-4750-815e-7fca2f49f10c',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
        'ExpectedPaymentNote',
        'Expected Payment Note',
        'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '004560b4-2173-4470-87d3-bbad4b48b31b' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ExpectedPaymentDate')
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
        '004560b4-2173-4470-87d3-bbad4b48b31b',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'),
        'ExpectedPaymentDate',
        'Expected Payment Date',
        'Expected cash receipt date recorded for this installment from a customer remittance notice or scheduled payment. Used by cash forecasting without altering DueDate. Cleared automatically when the installment balance reaches zero.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e162e0c0-f5f6-4c81-ab9d-2295bbd78154' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ExpectedPaymentSource')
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
        'e162e0c0-f5f6-4c81-ab9d-2295bbd78154',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'),
        'ExpectedPaymentSource',
        'Expected Payment Source',
        'Source of ExpectedPaymentDate for this installment: Remittance, ScheduledPayment, or Other.',
        'nvarchar',
        60,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b5b985c9-c379-4dcd-9c2d-0d3b82d2a8e2' OR ("EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ExpectedPaymentNote')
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
        'b5b985c9-c379-4dcd-9c2d-0d3b82d2a8e2',
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- "Entity": "MJ_BizApps_Orders": Order "Header" "Payment" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'),
        'ExpectedPaymentNote',
        'Expected Payment Note',
        'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '76a94e94-fe6c-4f9b-907f-6eaccefac5b8' OR ("EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D' AND "Name" = 'DefaultRetainPaymentScheduleOnRenewal')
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
        '76a94e94-fe6c-4f9b-907f-6eaccefac5b8',
        '646F03F8-C718-4DFF-B83D-F90A079C370D', -- "Entity": "MJ_BizApps_Orders": Order "Company" "Policies"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'),
        'DefaultRetainPaymentScheduleOnRenewal',
        'Default Retain Payment Schedule On Renewal',
        'Default value applied to Subscription.RetainPaymentScheduleOnRenewal for new subscriptions created under this company.',
        'BOOLEAN',
        1,
        1,
        0,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e6ac42cd-1832-4ce6-b97d-868928441fc9' OR ("EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05' AND "Name" = 'CancelAtPeriodEnd')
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
        'e6ac42cd-1832-4ce6-b97d-868928441fc9',
        'E9B55146-3351-440C-AD47-FD4DE05BDA05', -- "Entity": "MJ_BizApps_Orders": "Subscriptions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'),
        'CancelAtPeriodEnd',
        'Cancel At Period End',
        'True when the customer has given notice that this subscription will cancel at the end of its current term. Keeps the subscription active through its paid term while preventing automated renewal spawning and excluding future renewals from cash forecasts.',
        'BOOLEAN',
        1,
        1,
        0,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '95e7e7ec-ad0d-43ba-8fa9-e4e3a11da531' OR ("EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05' AND "Name" = 'CancelNoticeDate')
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
        '95e7e7ec-ad0d-43ba-8fa9-e4e3a11da531',
        'E9B55146-3351-440C-AD47-FD4DE05BDA05', -- "Entity": "MJ_BizApps_Orders": "Subscriptions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'),
        'CancelNoticeDate',
        'Cancel Notice Date',
        'Date the customer gave notice to cancel at period end.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '01232544-aa19-4ba8-a107-c866157951ad' OR ("EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05' AND "Name" = 'CancelNoticeReason')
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
        '01232544-aa19-4ba8-a107-c866157951ad',
        'E9B55146-3351-440C-AD47-FD4DE05BDA05', -- "Entity": "MJ_BizApps_Orders": "Subscriptions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'),
        'CancelNoticeReason',
        'Cancel Notice Reason',
        'Optional reason recorded when a subscription is marked Cancel at Period End.',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '01446e0f-fd11-43e1-8902-ee71d70edc13' OR ("EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05' AND "Name" = 'RetainPaymentScheduleOnRenewal')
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
        '01446e0f-fd11-43e1-8902-ee71d70edc13',
        'E9B55146-3351-440C-AD47-FD4DE05BDA05', -- "Entity": "MJ_BizApps_Orders": "Subscriptions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'),
        'RetainPaymentScheduleOnRenewal',
        'Retain Payment Schedule On Renewal',
        'True when renewals of this subscription should retain the prior order''s multi-installment payment schedule proportions and timing.',
        'BOOLEAN',
        1,
        1,
        0,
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

UPDATE ${mjSchema}."EntityField"
                  SET "IsVirtual" = TRUE,
                      "Type"='bit',
                      "Length"=1,
                      "Precision"=1,
                      "Scale"=0,
                      "AllowsNull" = FALSE,
                      "AllowUpdateAPI" = TRUE,
                      "IncludeRelatedEntityNameFieldInBaseView" = FALSE,
                      "RelatedEntityID"=NULL,
                      "RelatedEntityFieldName"=NULL,
                      "RelatedEntityDisplayType"='Search'
                  WHERE "ID"='971302D4-8175-492E-BCBE-EC99F2EEBA51';

/* Update IS-A parent field PriceOverrideReason on MJ_BizApps_Orders: Event Order Lines */

UPDATE ${mjSchema}."EntityField"
                  SET "IsVirtual" = TRUE,
                      "Type"='nvarchar',
                      "Length"=-1,
                      "Precision"=0,
                      "Scale"=0,
                      "AllowsNull" = TRUE,
                      "AllowUpdateAPI" = TRUE,
                      "IncludeRelatedEntityNameFieldInBaseView" = FALSE,
                      "RelatedEntityID"=NULL,
                      "RelatedEntityFieldName"=NULL,
                      "RelatedEntityDisplayType"='Search'
                  WHERE "ID"='E4CCA478-E45D-4DA9-BCE0-B1E5FBE43B37';

/* Update entity timestamp for MJ_BizApps_Orders: Event Order Lines after IS-A field sync */

UPDATE ${mjSchema}."Entity" SET "__mj_UpdatedAt"=NOW() WHERE "ID"='90A1060F-35D6-44A7-9076-A9053BBF60E6';

/* SQL text to update display name for field PriceOverrideReason */

UPDATE ${mjSchema}."EntityField" SET "__mj_UpdatedAt"=NOW(), "DisplayName" = 'Price Override Reason' WHERE "ID" = 'E4CCA478-E45D-4DA9-BCE0-B1E5FBE43B37';

/* SQL text to update display name for field PriceOverridden */

UPDATE ${mjSchema}."EntityField" SET "__mj_UpdatedAt"=NOW(), "DisplayName" = 'Price Overridden' WHERE "ID" = '971302D4-8175-492E-BCBE-EC99F2EEBA51';

/* SQL text to sync 3 entity field value row(s) for entity field ID D7086AD1-D979-465B-99DF-87C8096759CF */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('301abe1d-a703-4bff-ab4d-a87580862cfb', 'D7086AD1-D979-465B-99DF-87C8096759CF', 1, 'Other', 'Other', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('85697018-e7ad-45fd-b750-45e4b93e185f', 'D7086AD1-D979-465B-99DF-87C8096759CF', 2, 'Remittance', 'Remittance', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('799bf5eb-b4bb-4c51-922d-074d94d20968', 'D7086AD1-D979-465B-99DF-87C8096759CF', 3, 'ScheduledPayment', 'ScheduledPayment', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID D7086AD1-D979-465B-99DF-87C8096759CF */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='D7086AD1-D979-465B-99DF-87C8096759CF';

/* SQL text to sync 3 entity field value row(s) for entity field ID E162E0C0-F5F6-4C81-AB9D-2295BBD78154 */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('5853b678-6395-4ce3-ac22-8dc40a02080d', 'E162E0C0-F5F6-4C81-AB9D-2295BBD78154', 1, 'Other', 'Other', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('96e3118e-909e-4442-a604-ab13e5d38987', 'E162E0C0-F5F6-4C81-AB9D-2295BBD78154', 2, 'Remittance', 'Remittance', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('ef9ce6c1-fd4d-4bb4-bb8a-7577bede7571', 'E162E0C0-F5F6-4C81-AB9D-2295BBD78154', 3, 'ScheduledPayment', 'ScheduledPayment', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID E162E0C0-F5F6-4C81-AB9D-2295BBD78154 */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='E162E0C0-F5F6-4C81-AB9D-2295BBD78154';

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
/* Index for Foreign Keys for OrderCompanyPolicy */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Company Policies
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key DefaultPriceListID in table OrderCompanyPolicy
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Order Company Policies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Company Policies
-- Item: Permissions for vwOrderCompanyPolicies
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderCompanyPolicies" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Company Policies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Company Policies
-- Item: spCreateOrderCompanyPolicy
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderCompanyPolicy
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Company Policies */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Company Policies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Company Policies
-- Item: spUpdateOrderCompanyPolicy
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderCompanyPolicy
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Company Policies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Company Policies
-- Item: spDeleteOrderCompanyPolicy
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderCompanyPolicy
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Company Policies */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCompanyPolicy" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID 6767C975-3F07-4A8A-A847-7FCFD5939B9B */

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaderPaymentSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for OrderHeader */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key CompanyID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$
BEGIN
    IF to_regclass('__mj_BizAppsOrders."vwOrderHeaders"') IS NOT NULL THEN
        REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Developer"
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
    END IF;
END $$;

DO $$
BEGIN
    IF to_regclass('__mj_BizAppsOrders."vwOrderHeaders"') IS NOT NULL THEN
        REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Developer"
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
    END IF;
END $$;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Headers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spUpdateOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderHeader
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spDeleteOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderHeader
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Headers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID 4029C2A4-36E6-4E64-8582-24154366BAE6 */

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwSubscriptions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Subscriptions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Subscriptions
-- Item: Permissions for vwSubscriptions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwSubscriptions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwSubscriptions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Subscriptions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Subscriptions
-- Item: spCreateSubscription
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR Subscription
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Subscriptions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Subscriptions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Subscriptions
-- Item: spUpdateSubscription
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR Subscription
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Subscriptions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Subscriptions
-- Item: spDeleteSubscription
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR Subscription
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Subscriptions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteSubscription" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Refresh custom base views for modified entities so schema changes are picked up */


-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."Subscription"."CancelAtPeriodEnd" IS 'True when the customer has given notice that this subscription will cancel at the end of its current term. Keeps the subscription active through its paid term while preventing automated renewal spawning and excluding future renewals from cash forecasts.';

COMMENT ON COLUMN __mj_BizAppsOrders."Subscription"."CancelNoticeDate" IS 'Date the customer gave notice to cancel at period end.';

COMMENT ON COLUMN __mj_BizAppsOrders."Subscription"."CancelNoticeReason" IS 'Optional reason recorded when a subscription is marked Cancel at Period End.';

COMMENT ON COLUMN __mj_BizAppsOrders."Subscription"."RetainPaymentScheduleOnRenewal" IS 'True when renewals of this subscription should retain the prior order''s multi-installment payment schedule proportions and timing.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCompanyPolicy"."DefaultRetainPaymentScheduleOnRenewal" IS 'Default value applied to Subscription.RetainPaymentScheduleOnRenewal for new subscriptions created under this company.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."ExpectedPaymentDate" IS 'Expected cash receipt date recorded from a customer remittance notice or scheduled payment. Used by cash forecasting in place of standard days-to-pay without altering the invoice due date. Cleared automatically when the order balance reaches zero.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."ExpectedPaymentSource" IS 'Source of ExpectedPaymentDate: Remittance, ScheduledPayment, or Other.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."ExpectedPaymentNote" IS 'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."ExpectedPaymentDate" IS 'Expected cash receipt date recorded for this installment from a customer remittance notice or scheduled payment. Used by cash forecasting without altering DueDate. Cleared automatically when the installment balance reaches zero.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."ExpectedPaymentSource" IS 'Source of ExpectedPaymentDate for this installment: Remittance, ScheduledPayment, or Other.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeaderPaymentSchedule"."ExpectedPaymentNote" IS 'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================


/* SQL text to insert 11 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Event Order Lines */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Company Policies */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

-- WARNING: sp_refreshview '__mj_BizAppsOrders.vwOrderHeadersGenerated' has no PostgreSQL equivalent; rebuild the view with CREATE OR REPLACE VIEW so it carries the new columns

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: Permissions for vwOrderHeaders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

/* spUpdate Permissions for MJ_BizApps_Orders: Order Headers */

/* spUpdate Permissions for MJ_BizApps_Orders: Subscriptions */

-- WARNING: sp_refreshview '__mj_BizAppsOrders.vwOrderHeadersGenerated' has no PostgreSQL equivalent; rebuild the view with CREATE OR REPLACE VIEW so it carries the new columns
