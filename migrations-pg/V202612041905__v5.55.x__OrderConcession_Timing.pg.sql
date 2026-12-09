-- ============================================================================
-- MemberJunction PostgreSQL Migration
-- Converted from SQL Server using TypeScript conversion pipeline.
-- Trailing PostgreSQL-parity sections (vwOrderHeaders outer view refresh,
-- native typed CRUD functions for Orders entities lacking them, and BEFORE
-- UPDATE __mj_UpdatedAt triggers for all Orders tables) were generated from
-- the live PostgreSQL 17 schema following MJ PostgreSQL CodeGen conventions.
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
-- V202612041905 — Payment timing on a new sale needs approval (golive #268, #1097)
-- =============================================================================
-- Finance's rule: a new sale is invoiced at confirm and due on receipt, a renewal is
-- due on the first day of its new term, and agreed instalments follow the order's
-- payment schedule. A new sale that departs from it needed approval, and nothing
-- asked: a service start months out, an instalment due after the service starts,
-- or Net terms on a new sale all confirmed unchecked.
--
-- What this file does, in order:
--   1. OrderConcession gains the Timing delivery form. A Timing concession names the
--      order only and records, in TimingFacts, the order's payment timing as it stood
--      when it was recorded: the new-sale service starts, the payment terms and the
--      instalment due dates. Once approved it covers the order while those facts are
--      unchanged. It has no currency value.
--   2. SalesRule.RuleType gains PaymentTiming. The active PaymentTiming rule's
--      ApprovalRequiredRoleID decides Timing concessions. With no active rule the
--      confirm check for payment timing is off.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. OrderConcession: the Timing form
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."OrderConcession"
 ADD COLUMN IF NOT EXISTS "TimingFacts" VARCHAR(2000) NULL,
 ADD CONSTRAINT "CK_OrderConcession_Timing" CHECK (
        ("DeliveryForm" = 'Timing'
            AND "TimingFacts" IS NOT NULL
            AND "OrderLineID" IS NULL
            AND "SubscriptionTermID" IS NULL
            AND "AddedDays" IS NULL
            AND "AddedQuantity" IS NULL
            AND "ComputedValue" = 0)
        OR ("DeliveryForm" <> 'Timing' AND "TimingFacts" IS NULL)
    ) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."OrderConcession" DROP CONSTRAINT "CK_OrderConcession_DeliveryForm";

-- -----------------------------------------------------------------------------
-- 2. SalesRule.RuleType: PaymentTiming
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."SalesRule" DROP CONSTRAINT "CK_SalesRule_RuleType";

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_OrderHeaderID" ON __mj_BizAppsOrders."OrderConcession" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_OrderLineID" ON __mj_BizAppsOrders."OrderConcession" ("OrderLineID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_SubscriptionTermID" ON __mj_BizAppsOrders."OrderConcession" ("SubscriptionTermID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_RequestedByUserID" ON __mj_BizAppsOrders."OrderConcession" ("RequestedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_AuthorizedBySalesAuthorityID" ON __mj_BizAppsOrders."OrderConcession" ("AuthorizedBySalesAuthorityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_SalesRuleID" ON __mj_BizAppsOrders."OrderConcession" ("SalesRuleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_DecidedByUserID" ON __mj_BizAppsOrders."OrderConcession" ("DecidedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_PriorPaymentTermsTypeID" ON __mj_BizAppsOrders."OrderConcession" ("PriorPaymentTermsTypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_NewPaymentTermsTypeID" ON __mj_BizAppsOrders."OrderConcession" ("NewPaymentTermsTypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_ReferralProgramID" ON __mj_BizAppsOrders."OrderConcession" ("ReferralProgramID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_AppliesToPaymentScheduleID" ON __mj_BizAppsOrders."OrderConcession" ("AppliesToPaymentScheduleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderConcession_WithdrawnByUserID" ON __mj_BizAppsOrders."OrderConcession" ("WithdrawnByUserID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderConcessions';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderConcessions"
AS SELECT
    o.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "MJUser_RequestedByUserID"."Name" AS "RequestedByUser",
    "mjBizAppsOrdersSalesRule_SalesRuleID"."Name" AS "SalesRule",
    "MJUser_DecidedByUserID"."Name" AS "DecidedByUser",
    "mjBizAppsOrdersPaymentTermsType_PriorPaymentTermsTypeID"."Name" AS "PriorPaymentTermsType",
    "mjBizAppsOrdersPaymentTermsType_NewPaymentTermsTypeID"."Name" AS "NewPaymentTermsType",
    "mjBizAppsOrdersReferralProgram_ReferralProgramID"."Name" AS "ReferralProgram",
    "MJUser_WithdrawnByUserID"."Name" AS "WithdrawnByUser"
FROM
    __mj_BizAppsOrders."OrderConcession" AS o
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    o."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
INNER JOIN
    ${mjSchema}."User" AS "MJUser_RequestedByUserID"
  ON
    o."RequestedByUserID" = "MJUser_RequestedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."SalesRule" AS "mjBizAppsOrdersSalesRule_SalesRuleID"
  ON
    o."SalesRuleID" = "mjBizAppsOrdersSalesRule_SalesRuleID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_DecidedByUserID"
  ON
    o."DecidedByUserID" = "MJUser_DecidedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentTermsType" AS "mjBizAppsOrdersPaymentTermsType_PriorPaymentTermsTypeID"
  ON
    o."PriorPaymentTermsTypeID" = "mjBizAppsOrdersPaymentTermsType_PriorPaymentTermsTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentTermsType" AS "mjBizAppsOrdersPaymentTermsType_NewPaymentTermsTypeID"
  ON
    o."NewPaymentTermsTypeID" = "mjBizAppsOrdersPaymentTermsType_NewPaymentTermsTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."ReferralProgram" AS "mjBizAppsOrdersReferralProgram_ReferralProgramID"
  ON
    o."ReferralProgramID" = "mjBizAppsOrdersReferralProgram_ReferralProgramID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_WithdrawnByUserID"
  ON
    o."WithdrawnByUserID" = "MJUser_WithdrawnByUserID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderConcession]
--     @ID UUID = NULL,
--     @OrderHeaderID UUID,
--     @OrderLineID_Clear bit = 0,
--     @OrderLineID UUID ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderConcession]
--     @ID UUID,
--     @OrderHeaderID UUID = NULL,
--     @OrderLineID_Clear bit = 0,
--     @OrderLineID UUID ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderConcession]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderConcession]
--     WHERE
--         ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderConcession
-- ON "__mj_BizAppsOrders"."OrderConcession"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[OrderConcessio


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '012a444a-a880-482b-b883-544da8846052' OR ("EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178' AND "Name" = 'TimingFacts')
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
        '012a444a-a880-482b-b883-544da8846052',
        '0E13E45B-0FF1-4B09-8919-CE576829E178', -- "Entity": "MJ_BizApps_Orders": Order "Concessions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'),
        'TimingFacts',
        'Timing Facts',
        'For a Timing concession, the order''s payment timing when the concession was recorded: the service start of each line that is not a renewal, the payment terms, and each live instalment''s due date and amount. An approved Timing concession covers the order at confirm only while the order still has exactly these facts. NULL on every other form.',
        'TEXT',
        4000,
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

-- Value lists: OrderConcession.DeliveryForm gains Timing, SalesRule.RuleType gains PaymentTiming.
-- Keyed on each field's entity and name, not the authoring database's EntityField IDs.
INSERT INTO ${mjSchema}."EntityFieldValue"
       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
SELECT '06aefed8-be86-42ee-857f-87a5703a58ca', f."ID", 8, 'Timing', 'Timing', NOW(), NOW()
  FROM ${mjSchema}."EntityField" f
  JOIN ${mjSchema}."Entity" e ON e."ID" = f."EntityID"
 WHERE LOWER(e."SchemaName") = LOWER('${flyway:defaultSchema}')
   AND e."BaseTable" = 'OrderConcession'
   AND f."Name" = 'DeliveryForm'
   AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityFieldValue" x
                    WHERE x."EntityFieldID" = f."ID" AND x."Value" = 'Timing');

INSERT INTO ${mjSchema}."EntityFieldValue"
       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
SELECT '6590ba62-4eec-41e8-b434-b73a6ca1eb29', f."ID", 6, 'PaymentTiming', 'PaymentTiming', NOW(), NOW()
  FROM ${mjSchema}."EntityField" f
  JOIN ${mjSchema}."Entity" e ON e."ID" = f."EntityID"
 WHERE LOWER(e."SchemaName") = LOWER('${flyway:defaultSchema}')
   AND e."BaseTable" = 'SalesRule'
   AND f."Name" = 'RuleType'
   AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityFieldValue" x
                    WHERE x."EntityFieldID" = f."ID" AND x."Value" = 'PaymentTiming');

-- PaymentTiming sorts before ProductAuthorization, which moves from 6 to 7.
UPDATE ${mjSchema}."EntityFieldValue" v SET "Sequence" = 7
  FROM ${mjSchema}."EntityField" f
  JOIN ${mjSchema}."Entity" e ON e."ID" = f."EntityID"
 WHERE v."EntityFieldID" = f."ID"
   AND LOWER(e."SchemaName") = LOWER('${flyway:defaultSchema}')
   AND e."BaseTable" = 'SalesRule'
   AND f."Name" = 'RuleType'
   AND v."Value" = 'ProductAuthorization';


/* Index for Foreign Keys for OrderConcession */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Concessions
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderID in table OrderConcession


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsOrders."OrderConcession"
 ADD CONSTRAINT "CK_OrderConcession_DeliveryForm"
    CHECK ("DeliveryForm" IN ('Price','Duration','Scope','Seats','Terms','Shift','Shorten','Timing')) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."SalesRule"
 ADD CONSTRAINT "CK_SalesRule_RuleType"
    CHECK ("RuleType" IN ('DiscountLimit','ConcessionLimit','PaymentTiming','PaymentTermsRequired','ProductAuthorization','CreditLimit','Custom')) NOT VALID;


-- ===================== Grants =====================

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderConcessions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Order Concessions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Concessions
-- Item: Permissions for vwOrderConcessions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderConcessions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderConcessions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Concessions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Concessions
-- Item: spCreateOrderConcession
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderConcession
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Concessions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Concessions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Concessions
-- Item: spUpdateOrderConcession
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderConcession
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Concessions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Concessions
-- Item: spDeleteOrderConcession
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderConcession
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Concessions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderConcession" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."OrderConcession"."TimingFacts" IS 'For a Timing concession, the order''s payment timing when the concession was recorded: the service start of each line that is not a renewal, the payment terms, and each live instalment''s due date and amount. An approved Timing concession covers the order at confirm only while the order still has exactly these facts. NULL on every other form.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderConcession"."DeliveryForm" IS 'How the value was given: Price (a lower price than the price engine''s, or a booked term''s amount lowered when NewAmount is set), Duration (a term extended at no charge), Scope (a product added at no charge), Seats (quantity added at no charge), Terms (a confirmed order''s payment terms changed), Shift (a booked term''s start and end moved by the same number of days), Shorten (a booked term started later or ended earlier), Timing (a new sale''s payment timing departs from due on receipt at confirm: a delayed service start, an instalment due after the service starts, or payment terms other than due on receipt).';

COMMENT ON COLUMN __mj_BizAppsOrders."SalesRule"."RuleType" IS 'DiscountLimit | ConcessionLimit | PaymentTiming | PaymentTermsRequired | ProductAuthorization | CreditLimit | Custom. ConcessionLimit names the role that approves a concession outside a rep''s SalesAuthority. PaymentTiming names the role that approves a new sale''s payment timing when it departs from due on receipt at confirm (a Timing concession)WITH no active PaymentTiming rule that confirm check is off.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the change above, generated against a database
-- built from this repo's migrations: the new Order Concessions field TimingFacts,
-- the Timing and PaymentTiming value-list values, Order Concessions' foreign-key
-- indexes, vwOrderConcessions, the CRUD procs and permissions. CodeGen ran with
-- no AI key, so it wrote no validator for CK_OrderConcession_Timing.
-- =============================================================================


/* SQL text to insert 1 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Concessions */

-- ============================================================================
-- Refresh outer vwOrderHeaders view over the latest vwOrderHeadersGenerated
-- ============================================================================
-- PostgreSQL freezes SELECT g.* column lists at CREATE VIEW time. Later
-- migrations rebuilt vwOrderHeadersGenerated with ConfirmedByUserID,
-- InitialPaymentReceivedDate, IPCountry, CardIssuingCountry,
-- BillToAddressSnapshot, and ShipToAddressSnapshot, so rebuild vwOrderHeaders
-- here before spCreateOrderHeader / spUpdateOrderHeader are created below.
DROP VIEW IF EXISTS __mj_bizappsorders."vwOrderHeaders" CASCADE;
CREATE OR REPLACE VIEW __mj_bizappsorders."vwOrderHeaders"
AS
SELECT
    g.*,
    nd."NextDueDate",
    CASE WHEN g."Balance" > 0 AND nd."NextDueDate" IS NOT NULL AND nd."NextDueDate" < bt."Today" AND g."Status" NOT IN ('Draft','Quoted','Voided')
         THEN 1 ELSE 0 END AS "IsOverdue"
FROM __mj_bizappsorders."vwOrderHeadersGenerated" g
CROSS JOIN LATERAL (
    SELECT COALESCE(
        (SELECT MIN(s."DueDate")
           FROM __mj_bizappsorders."OrderHeaderPaymentSchedule" s
          WHERE s."OrderHeaderID" = g."ID"
            AND s."Status" IN ('Scheduled','Invoiced')
            AND s."Balance" > 0),
        g."DueDate") AS "NextDueDate"
) nd
CROSS JOIN __mj_BizAppsCommon."fnBusinessToday"() AS bt;
DO $$ BEGIN GRANT SELECT ON __mj_bizappsorders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

-- ============================================================================
-- Native PostgreSQL CRUD Functions (spCreate* / spUpdate* / spDelete*)
-- Baked for all Orders entities lacking PG CRUD functions after the v5.55.x
-- schema chain, matching MJ CodeGen PostgreSQL conventions so every entity
-- can be saved and deleted via PostgreSQLDataProvider without CodeGen.
-- ============================================================================

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Charge Types (ChargeType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateChargeType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateChargeType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_category text DEFAULT NULL,
    p_basis text DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_allowsoverride boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwChargeTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ChargeType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Category" = COALESCE(p_category, "Category"),
        "Basis" = COALESCE(p_basis, "Basis"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "AllowsOverride" = COALESCE(p_allowsoverride, "AllowsOverride"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwChargeTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateChargeType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateChargeType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteChargeType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteChargeType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ChargeType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteChargeType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteChargeType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Checkout Sessions (CheckoutSession)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCheckoutSession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCheckoutSession"(
    p_id uuid DEFAULT NULL,
    p_checkoutwidgetid uuid DEFAULT NULL,
    p_distributionid_clear boolean DEFAULT false,
    p_distributionid uuid DEFAULT NULL,
    p_clientsessionkey text DEFAULT NULL,
    p_email_clear boolean DEFAULT false,
    p_email text DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_draftorderid_clear boolean DEFAULT false,
    p_draftorderid uuid DEFAULT NULL,
    p_paymentintentid_clear boolean DEFAULT false,
    p_paymentintentid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_expiresat timestamp with time zone DEFAULT NULL,
    p_metadatajson_clear boolean DEFAULT false,
    p_metadatajson text DEFAULT NULL,
    p_autorenewconsentat_clear boolean DEFAULT false,
    p_autorenewconsentat timestamp with time zone DEFAULT NULL,
    p_autorenewconsenttext_clear boolean DEFAULT false,
    p_autorenewconsenttext text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutSessions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CheckoutSession"
        (
            "ID",
            "CheckoutWidgetID",
            "DistributionID",
            "ClientSessionKey",
            "Email",
            "PersonID",
            "DraftOrderID",
            "PaymentIntentID",
            "Status",
            "ExpiresAt",
            "MetadataJSON",
            "AutoRenewConsentAt",
            "AutoRenewConsentText"
        )
    VALUES
        (
            v_new_id,
            p_checkoutwidgetid,
            CASE WHEN p_distributionid_clear = true THEN NULL ELSE p_distributionid END,
            p_clientsessionkey,
            CASE WHEN p_email_clear = true THEN NULL ELSE p_email END,
            CASE WHEN p_personid_clear = true THEN NULL ELSE p_personid END,
            CASE WHEN p_draftorderid_clear = true THEN NULL ELSE p_draftorderid END,
            CASE WHEN p_paymentintentid_clear = true THEN NULL ELSE p_paymentintentid END,
            COALESCE(p_status, 'Open'::character varying),
            p_expiresat,
            CASE WHEN p_metadatajson_clear = true THEN NULL ELSE p_metadatajson END,
            CASE WHEN p_autorenewconsentat_clear = true THEN NULL ELSE p_autorenewconsentat END,
            CASE WHEN p_autorenewconsenttext_clear = true THEN NULL ELSE p_autorenewconsenttext END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutSessions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutSession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutSession" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCheckoutSession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCheckoutSession"(
    p_id uuid,
    p_checkoutwidgetid uuid DEFAULT NULL,
    p_distributionid_clear boolean DEFAULT false,
    p_distributionid uuid DEFAULT NULL,
    p_clientsessionkey text DEFAULT NULL,
    p_email_clear boolean DEFAULT false,
    p_email text DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_draftorderid_clear boolean DEFAULT false,
    p_draftorderid uuid DEFAULT NULL,
    p_paymentintentid_clear boolean DEFAULT false,
    p_paymentintentid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_expiresat timestamp with time zone DEFAULT NULL,
    p_metadatajson_clear boolean DEFAULT false,
    p_metadatajson text DEFAULT NULL,
    p_autorenewconsentat_clear boolean DEFAULT false,
    p_autorenewconsentat timestamp with time zone DEFAULT NULL,
    p_autorenewconsenttext_clear boolean DEFAULT false,
    p_autorenewconsenttext text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutSessions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CheckoutSession"
    SET
        "CheckoutWidgetID" = COALESCE(p_checkoutwidgetid, "CheckoutWidgetID"),
        "DistributionID" = CASE WHEN p_distributionid_clear = true THEN NULL ELSE COALESCE(p_distributionid, "DistributionID") END,
        "ClientSessionKey" = COALESCE(p_clientsessionkey, "ClientSessionKey"),
        "Email" = CASE WHEN p_email_clear = true THEN NULL ELSE COALESCE(p_email, "Email") END,
        "PersonID" = CASE WHEN p_personid_clear = true THEN NULL ELSE COALESCE(p_personid, "PersonID") END,
        "DraftOrderID" = CASE WHEN p_draftorderid_clear = true THEN NULL ELSE COALESCE(p_draftorderid, "DraftOrderID") END,
        "PaymentIntentID" = CASE WHEN p_paymentintentid_clear = true THEN NULL ELSE COALESCE(p_paymentintentid, "PaymentIntentID") END,
        "Status" = COALESCE(p_status, "Status"),
        "ExpiresAt" = COALESCE(p_expiresat, "ExpiresAt"),
        "MetadataJSON" = CASE WHEN p_metadatajson_clear = true THEN NULL ELSE COALESCE(p_metadatajson, "MetadataJSON") END,
        "AutoRenewConsentAt" = CASE WHEN p_autorenewconsentat_clear = true THEN NULL ELSE COALESCE(p_autorenewconsentat, "AutoRenewConsentAt") END,
        "AutoRenewConsentText" = CASE WHEN p_autorenewconsenttext_clear = true THEN NULL ELSE COALESCE(p_autorenewconsenttext, "AutoRenewConsentText") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutSessions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutSession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutSession" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCheckoutSession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCheckoutSession"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CheckoutSession"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutSession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutSession" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Checkout Session Steps (CheckoutSessionStep)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCheckoutSessionStep'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCheckoutSessionStep"(
    p_id uuid DEFAULT NULL,
    p_checkoutsessionid uuid DEFAULT NULL,
    p_stepname text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_attempts integer DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL,
    p_retryable_clear boolean DEFAULT false,
    p_retryable boolean DEFAULT NULL,
    p_lastattemptsource text DEFAULT NULL,
    p_lastreplayedbyuserid_clear boolean DEFAULT false,
    p_lastreplayedbyuserid uuid DEFAULT NULL,
    p_firstattemptat timestamp with time zone DEFAULT NULL,
    p_lastattemptat timestamp with time zone DEFAULT NULL,
    p_succeededat_clear boolean DEFAULT false,
    p_succeededat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutSessionSteps" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CheckoutSessionStep"
        (
            "ID",
            "CheckoutSessionID",
            "StepName",
            "Status",
            "Attempts",
            "LastError",
            "Retryable",
            "LastAttemptSource",
            "LastReplayedByUserID",
            "FirstAttemptAt",
            "LastAttemptAt",
            "SucceededAt"
        )
    VALUES
        (
            v_new_id,
            p_checkoutsessionid,
            p_stepname,
            COALESCE(p_status, 'Running'::character varying),
            COALESCE(p_attempts, 0),
            CASE WHEN p_lasterror_clear = true THEN NULL ELSE p_lasterror END,
            CASE WHEN p_retryable_clear = true THEN NULL ELSE p_retryable END,
            p_lastattemptsource,
            CASE WHEN p_lastreplayedbyuserid_clear = true THEN NULL ELSE p_lastreplayedbyuserid END,
            p_firstattemptat,
            p_lastattemptat,
            CASE WHEN p_succeededat_clear = true THEN NULL ELSE p_succeededat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutSessionSteps"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutSessionStep" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutSessionStep" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCheckoutSessionStep'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCheckoutSessionStep"(
    p_id uuid,
    p_checkoutsessionid uuid DEFAULT NULL,
    p_stepname text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_attempts integer DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL,
    p_retryable_clear boolean DEFAULT false,
    p_retryable boolean DEFAULT NULL,
    p_lastattemptsource text DEFAULT NULL,
    p_lastreplayedbyuserid_clear boolean DEFAULT false,
    p_lastreplayedbyuserid uuid DEFAULT NULL,
    p_firstattemptat timestamp with time zone DEFAULT NULL,
    p_lastattemptat timestamp with time zone DEFAULT NULL,
    p_succeededat_clear boolean DEFAULT false,
    p_succeededat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutSessionSteps" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CheckoutSessionStep"
    SET
        "CheckoutSessionID" = COALESCE(p_checkoutsessionid, "CheckoutSessionID"),
        "StepName" = COALESCE(p_stepname, "StepName"),
        "Status" = COALESCE(p_status, "Status"),
        "Attempts" = COALESCE(p_attempts, "Attempts"),
        "LastError" = CASE WHEN p_lasterror_clear = true THEN NULL ELSE COALESCE(p_lasterror, "LastError") END,
        "Retryable" = CASE WHEN p_retryable_clear = true THEN NULL ELSE COALESCE(p_retryable, "Retryable") END,
        "LastAttemptSource" = COALESCE(p_lastattemptsource, "LastAttemptSource"),
        "LastReplayedByUserID" = CASE WHEN p_lastreplayedbyuserid_clear = true THEN NULL ELSE COALESCE(p_lastreplayedbyuserid, "LastReplayedByUserID") END,
        "FirstAttemptAt" = COALESCE(p_firstattemptat, "FirstAttemptAt"),
        "LastAttemptAt" = COALESCE(p_lastattemptat, "LastAttemptAt"),
        "SucceededAt" = CASE WHEN p_succeededat_clear = true THEN NULL ELSE COALESCE(p_succeededat, "SucceededAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutSessionSteps"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutSessionStep" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutSessionStep" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCheckoutSessionStep'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCheckoutSessionStep"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CheckoutSessionStep"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutSessionStep" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutSessionStep" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Checkout Widgets (CheckoutWidget)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCheckoutWidget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCheckoutWidget"(
    p_id uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration text DEFAULT NULL,
    p_customcss_clear boolean DEFAULT false,
    p_customcss text DEFAULT NULL,
    p_customjs_clear boolean DEFAULT false,
    p_customjs text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutWidgets" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CheckoutWidget"
        (
            "ID",
            "Name",
            "Description",
            "CompanyID",
            "Status",
            "Configuration",
            "CustomCSS",
            "CustomJS"
        )
    VALUES
        (
            v_new_id,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_companyid,
            COALESCE(p_status, 'Draft'::character varying),
            CASE WHEN p_configuration_clear = true THEN NULL ELSE p_configuration END,
            CASE WHEN p_customcss_clear = true THEN NULL ELSE p_customcss END,
            CASE WHEN p_customjs_clear = true THEN NULL ELSE p_customjs END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutWidgets"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutWidget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutWidget" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCheckoutWidget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCheckoutWidget"(
    p_id uuid,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration text DEFAULT NULL,
    p_customcss_clear boolean DEFAULT false,
    p_customcss text DEFAULT NULL,
    p_customjs_clear boolean DEFAULT false,
    p_customjs text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutWidgets" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CheckoutWidget"
    SET
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Status" = COALESCE(p_status, "Status"),
        "Configuration" = CASE WHEN p_configuration_clear = true THEN NULL ELSE COALESCE(p_configuration, "Configuration") END,
        "CustomCSS" = CASE WHEN p_customcss_clear = true THEN NULL ELSE COALESCE(p_customcss, "CustomCSS") END,
        "CustomJS" = CASE WHEN p_customjs_clear = true THEN NULL ELSE COALESCE(p_customjs, "CustomJS") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutWidgets"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutWidget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutWidget" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCheckoutWidget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCheckoutWidget"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CheckoutWidget"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutWidget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutWidget" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Checkout Widget Distributions (CheckoutWidgetDistribution)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCheckoutWidgetDistribution'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCheckoutWidgetDistribution"(
    p_id uuid DEFAULT NULL,
    p_checkoutwidgetid uuid DEFAULT NULL,
    p_slug text DEFAULT NULL,
    p_magiclinkinviteid_clear boolean DEFAULT false,
    p_magiclinkinviteid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_revokedat_clear boolean DEFAULT false,
    p_revokedat timestamp with time zone DEFAULT NULL,
    p_revocationreason_clear boolean DEFAULT false,
    p_revocationreason text DEFAULT NULL,
    p_embedsnippet_clear boolean DEFAULT false,
    p_embedsnippet text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutWidgetDistributions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CheckoutWidgetDistribution"
        (
            "ID",
            "CheckoutWidgetID",
            "Slug",
            "MagicLinkInviteID",
            "Status",
            "RevokedAt",
            "RevocationReason",
            "EmbedSnippet"
        )
    VALUES
        (
            v_new_id,
            p_checkoutwidgetid,
            p_slug,
            CASE WHEN p_magiclinkinviteid_clear = true THEN NULL ELSE p_magiclinkinviteid END,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_revokedat_clear = true THEN NULL ELSE p_revokedat END,
            CASE WHEN p_revocationreason_clear = true THEN NULL ELSE p_revocationreason END,
            CASE WHEN p_embedsnippet_clear = true THEN NULL ELSE p_embedsnippet END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutWidgetDistributions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutWidgetDistribution" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCheckoutWidgetDistribution" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCheckoutWidgetDistribution'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCheckoutWidgetDistribution"(
    p_id uuid,
    p_checkoutwidgetid uuid DEFAULT NULL,
    p_slug text DEFAULT NULL,
    p_magiclinkinviteid_clear boolean DEFAULT false,
    p_magiclinkinviteid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_revokedat_clear boolean DEFAULT false,
    p_revokedat timestamp with time zone DEFAULT NULL,
    p_revocationreason_clear boolean DEFAULT false,
    p_revocationreason text DEFAULT NULL,
    p_embedsnippet_clear boolean DEFAULT false,
    p_embedsnippet text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCheckoutWidgetDistributions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CheckoutWidgetDistribution"
    SET
        "CheckoutWidgetID" = COALESCE(p_checkoutwidgetid, "CheckoutWidgetID"),
        "Slug" = COALESCE(p_slug, "Slug"),
        "MagicLinkInviteID" = CASE WHEN p_magiclinkinviteid_clear = true THEN NULL ELSE COALESCE(p_magiclinkinviteid, "MagicLinkInviteID") END,
        "Status" = COALESCE(p_status, "Status"),
        "RevokedAt" = CASE WHEN p_revokedat_clear = true THEN NULL ELSE COALESCE(p_revokedat, "RevokedAt") END,
        "RevocationReason" = CASE WHEN p_revocationreason_clear = true THEN NULL ELSE COALESCE(p_revocationreason, "RevocationReason") END,
        "EmbedSnippet" = CASE WHEN p_embedsnippet_clear = true THEN NULL ELSE COALESCE(p_embedsnippet, "EmbedSnippet") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCheckoutWidgetDistributions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutWidgetDistribution" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCheckoutWidgetDistribution" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCheckoutWidgetDistribution'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCheckoutWidgetDistribution"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CheckoutWidgetDistribution"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutWidgetDistribution" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCheckoutWidgetDistribution" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Customer Payment Methods (CustomerPaymentMethod)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCustomerPaymentMethod'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCustomerPaymentMethod"(
    p_id uuid DEFAULT NULL,
    p_ownerpersonid_clear boolean DEFAULT false,
    p_ownerpersonid uuid DEFAULT NULL,
    p_ownerorganizationid_clear boolean DEFAULT false,
    p_ownerorganizationid uuid DEFAULT NULL,
    p_paymentdetailid uuid DEFAULT NULL,
    p_nickname_clear boolean DEFAULT false,
    p_nickname text DEFAULT NULL,
    p_isdefault boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerPaymentMethods" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CustomerPaymentMethod"
        (
            "ID",
            "OwnerPersonID",
            "OwnerOrganizationID",
            "PaymentDetailID",
            "Nickname",
            "IsDefault",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_ownerpersonid_clear = true THEN NULL ELSE p_ownerpersonid END,
            CASE WHEN p_ownerorganizationid_clear = true THEN NULL ELSE p_ownerorganizationid END,
            p_paymentdetailid,
            CASE WHEN p_nickname_clear = true THEN NULL ELSE p_nickname END,
            COALESCE(p_isdefault, false),
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerPaymentMethods"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerPaymentMethod" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerPaymentMethod" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCustomerPaymentMethod'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentMethod"(
    p_id uuid,
    p_ownerpersonid_clear boolean DEFAULT false,
    p_ownerpersonid uuid DEFAULT NULL,
    p_ownerorganizationid_clear boolean DEFAULT false,
    p_ownerorganizationid uuid DEFAULT NULL,
    p_paymentdetailid uuid DEFAULT NULL,
    p_nickname_clear boolean DEFAULT false,
    p_nickname text DEFAULT NULL,
    p_isdefault boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerPaymentMethods" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CustomerPaymentMethod"
    SET
        "OwnerPersonID" = CASE WHEN p_ownerpersonid_clear = true THEN NULL ELSE COALESCE(p_ownerpersonid, "OwnerPersonID") END,
        "OwnerOrganizationID" = CASE WHEN p_ownerorganizationid_clear = true THEN NULL ELSE COALESCE(p_ownerorganizationid, "OwnerOrganizationID") END,
        "PaymentDetailID" = COALESCE(p_paymentdetailid, "PaymentDetailID"),
        "Nickname" = CASE WHEN p_nickname_clear = true THEN NULL ELSE COALESCE(p_nickname, "Nickname") END,
        "IsDefault" = COALESCE(p_isdefault, "IsDefault"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerPaymentMethods"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentMethod" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentMethod" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCustomerPaymentMethod'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentMethod"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CustomerPaymentMethod"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentMethod" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentMethod" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Customer Payment Terms (CustomerPaymentTerms)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCustomerPaymentTerms'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCustomerPaymentTerms"(
    p_id uuid DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_paymenttermstypeid uuid DEFAULT NULL,
    p_companyid_clear boolean DEFAULT false,
    p_companyid uuid DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerPaymentTerms" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CustomerPaymentTerms"
        (
            "ID",
            "OrganizationID",
            "PersonID",
            "PaymentTermsTypeID",
            "CompanyID",
            "StartedAt",
            "EndedAt",
            "Status",
            "Comments"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_organizationid_clear = true THEN NULL ELSE p_organizationid END,
            CASE WHEN p_personid_clear = true THEN NULL ELSE p_personid END,
            p_paymenttermstypeid,
            CASE WHEN p_companyid_clear = true THEN NULL ELSE p_companyid END,
            CASE WHEN p_startedat_clear = true THEN NULL ELSE p_startedat END,
            CASE WHEN p_endedat_clear = true THEN NULL ELSE p_endedat END,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_comments_clear = true THEN NULL ELSE p_comments END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerPaymentTerms"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerPaymentTerms" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerPaymentTerms" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCustomerPaymentTerms'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentTerms"(
    p_id uuid,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_paymenttermstypeid uuid DEFAULT NULL,
    p_companyid_clear boolean DEFAULT false,
    p_companyid uuid DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerPaymentTerms" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CustomerPaymentTerms"
    SET
        "OrganizationID" = CASE WHEN p_organizationid_clear = true THEN NULL ELSE COALESCE(p_organizationid, "OrganizationID") END,
        "PersonID" = CASE WHEN p_personid_clear = true THEN NULL ELSE COALESCE(p_personid, "PersonID") END,
        "PaymentTermsTypeID" = COALESCE(p_paymenttermstypeid, "PaymentTermsTypeID"),
        "CompanyID" = CASE WHEN p_companyid_clear = true THEN NULL ELSE COALESCE(p_companyid, "CompanyID") END,
        "StartedAt" = CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, "StartedAt") END,
        "EndedAt" = CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, "EndedAt") END,
        "Status" = COALESCE(p_status, "Status"),
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerPaymentTerms"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentTerms" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerPaymentTerms" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCustomerPaymentTerms'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentTerms"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CustomerPaymentTerms"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentTerms" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerPaymentTerms" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Customer Tax Exemptions (CustomerTaxExemption)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateCustomerTaxExemption'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateCustomerTaxExemption"(
    p_id uuid DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_taxjurisdictionid_clear boolean DEFAULT false,
    p_taxjurisdictionid uuid DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory text DEFAULT NULL,
    p_exemptiontype text DEFAULT NULL,
    p_certificateref_clear boolean DEFAULT false,
    p_certificateref text DEFAULT NULL,
    p_certificateissuedat_clear boolean DEFAULT false,
    p_certificateissuedat date DEFAULT NULL,
    p_certificateexpiresat_clear boolean DEFAULT false,
    p_certificateexpiresat date DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerTaxExemptions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."CustomerTaxExemption"
        (
            "ID",
            "OrganizationID",
            "PersonID",
            "TaxJurisdictionID",
            "TaxCategory",
            "ExemptionType",
            "CertificateRef",
            "CertificateIssuedAt",
            "CertificateExpiresAt",
            "StartedAt",
            "EndedAt",
            "Status",
            "Comments"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_organizationid_clear = true THEN NULL ELSE p_organizationid END,
            CASE WHEN p_personid_clear = true THEN NULL ELSE p_personid END,
            CASE WHEN p_taxjurisdictionid_clear = true THEN NULL ELSE p_taxjurisdictionid END,
            CASE WHEN p_taxcategory_clear = true THEN NULL ELSE p_taxcategory END,
            COALESCE(p_exemptiontype, 'Other'::character varying),
            CASE WHEN p_certificateref_clear = true THEN NULL ELSE p_certificateref END,
            CASE WHEN p_certificateissuedat_clear = true THEN NULL ELSE p_certificateissuedat END,
            CASE WHEN p_certificateexpiresat_clear = true THEN NULL ELSE p_certificateexpiresat END,
            CASE WHEN p_startedat_clear = true THEN NULL ELSE p_startedat END,
            CASE WHEN p_endedat_clear = true THEN NULL ELSE p_endedat END,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_comments_clear = true THEN NULL ELSE p_comments END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerTaxExemptions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerTaxExemption" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateCustomerTaxExemption" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateCustomerTaxExemption'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateCustomerTaxExemption"(
    p_id uuid,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_taxjurisdictionid_clear boolean DEFAULT false,
    p_taxjurisdictionid uuid DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory text DEFAULT NULL,
    p_exemptiontype text DEFAULT NULL,
    p_certificateref_clear boolean DEFAULT false,
    p_certificateref text DEFAULT NULL,
    p_certificateissuedat_clear boolean DEFAULT false,
    p_certificateissuedat date DEFAULT NULL,
    p_certificateexpiresat_clear boolean DEFAULT false,
    p_certificateexpiresat date DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwCustomerTaxExemptions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."CustomerTaxExemption"
    SET
        "OrganizationID" = CASE WHEN p_organizationid_clear = true THEN NULL ELSE COALESCE(p_organizationid, "OrganizationID") END,
        "PersonID" = CASE WHEN p_personid_clear = true THEN NULL ELSE COALESCE(p_personid, "PersonID") END,
        "TaxJurisdictionID" = CASE WHEN p_taxjurisdictionid_clear = true THEN NULL ELSE COALESCE(p_taxjurisdictionid, "TaxJurisdictionID") END,
        "TaxCategory" = CASE WHEN p_taxcategory_clear = true THEN NULL ELSE COALESCE(p_taxcategory, "TaxCategory") END,
        "ExemptionType" = COALESCE(p_exemptiontype, "ExemptionType"),
        "CertificateRef" = CASE WHEN p_certificateref_clear = true THEN NULL ELSE COALESCE(p_certificateref, "CertificateRef") END,
        "CertificateIssuedAt" = CASE WHEN p_certificateissuedat_clear = true THEN NULL ELSE COALESCE(p_certificateissuedat, "CertificateIssuedAt") END,
        "CertificateExpiresAt" = CASE WHEN p_certificateexpiresat_clear = true THEN NULL ELSE COALESCE(p_certificateexpiresat, "CertificateExpiresAt") END,
        "StartedAt" = CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, "StartedAt") END,
        "EndedAt" = CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, "EndedAt") END,
        "Status" = COALESCE(p_status, "Status"),
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwCustomerTaxExemptions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerTaxExemption" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateCustomerTaxExemption" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteCustomerTaxExemption'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteCustomerTaxExemption"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."CustomerTaxExemption"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerTaxExemption" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteCustomerTaxExemption" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Dimension Defaults (DimensionDefault)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateDimensionDefault'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateDimensionDefault"(
    p_id uuid DEFAULT NULL,
    p_entityid uuid DEFAULT NULL,
    p_recordid text DEFAULT NULL,
    p_dimensionid uuid DEFAULT NULL,
    p_dimensionvalueid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwDimensionDefaults" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."DimensionDefault"
        (
            "ID",
            "EntityID",
            "RecordID",
            "DimensionID",
            "DimensionValueID",
            "Status",
            "StartedAt",
            "EndedAt",
            "Comments"
        )
    VALUES
        (
            v_new_id,
            p_entityid,
            p_recordid,
            p_dimensionid,
            p_dimensionvalueid,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_startedat_clear = true THEN NULL ELSE p_startedat END,
            CASE WHEN p_endedat_clear = true THEN NULL ELSE p_endedat END,
            CASE WHEN p_comments_clear = true THEN NULL ELSE p_comments END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwDimensionDefaults"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateDimensionDefault" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateDimensionDefault" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateDimensionDefault'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateDimensionDefault"(
    p_id uuid,
    p_entityid uuid DEFAULT NULL,
    p_recordid text DEFAULT NULL,
    p_dimensionid uuid DEFAULT NULL,
    p_dimensionvalueid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwDimensionDefaults" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."DimensionDefault"
    SET
        "EntityID" = COALESCE(p_entityid, "EntityID"),
        "RecordID" = COALESCE(p_recordid, "RecordID"),
        "DimensionID" = COALESCE(p_dimensionid, "DimensionID"),
        "DimensionValueID" = COALESCE(p_dimensionvalueid, "DimensionValueID"),
        "Status" = COALESCE(p_status, "Status"),
        "StartedAt" = CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, "StartedAt") END,
        "EndedAt" = CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, "EndedAt") END,
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwDimensionDefaults"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateDimensionDefault" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateDimensionDefault" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteDimensionDefault'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteDimensionDefault"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."DimensionDefault"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteDimensionDefault" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteDimensionDefault" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Entitlement Access Overrides (EntitlementAccessOverride)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateEntitlementAccessOverride'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateEntitlementAccessOverride"(
    p_id uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_overridetype text DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_effectivethrough date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_requestedat timestamp with time zone DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_approvaltaskraisedat_clear boolean DEFAULT false,
    p_approvaltaskraisedat timestamp with time zone DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEntitlementAccessOverrides" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."EntitlementAccessOverride"
        (
            "ID",
            "OrderHeaderID",
            "OverrideType",
            "Reason",
            "EffectiveThrough",
            "Status",
            "RequestedByUserID",
            "RequestedAt",
            "ApprovalTaskID",
            "ApprovalTaskRaisedAt",
            "DecidedByUserID",
            "DecidedAt",
            "DecisionNotes"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
            p_overridetype,
            p_reason,
            p_effectivethrough,
            COALESCE(p_status, 'Requested'::character varying),
            p_requestedbyuserid,
            COALESCE(p_requestedat, now()),
            CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE p_approvaltaskid END,
            CASE WHEN p_approvaltaskraisedat_clear = true THEN NULL ELSE p_approvaltaskraisedat END,
            CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE p_decidedbyuserid END,
            CASE WHEN p_decidedat_clear = true THEN NULL ELSE p_decidedat END,
            CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE p_decisionnotes END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEntitlementAccessOverrides"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEntitlementAccessOverride" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEntitlementAccessOverride" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateEntitlementAccessOverride'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateEntitlementAccessOverride"(
    p_id uuid,
    p_orderheaderid uuid DEFAULT NULL,
    p_overridetype text DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_effectivethrough date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_requestedat timestamp with time zone DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_approvaltaskraisedat_clear boolean DEFAULT false,
    p_approvaltaskraisedat timestamp with time zone DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEntitlementAccessOverrides" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."EntitlementAccessOverride"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "OverrideType" = COALESCE(p_overridetype, "OverrideType"),
        "Reason" = COALESCE(p_reason, "Reason"),
        "EffectiveThrough" = COALESCE(p_effectivethrough, "EffectiveThrough"),
        "Status" = COALESCE(p_status, "Status"),
        "RequestedByUserID" = COALESCE(p_requestedbyuserid, "RequestedByUserID"),
        "RequestedAt" = COALESCE(p_requestedat, "RequestedAt"),
        "ApprovalTaskID" = CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE COALESCE(p_approvaltaskid, "ApprovalTaskID") END,
        "ApprovalTaskRaisedAt" = CASE WHEN p_approvaltaskraisedat_clear = true THEN NULL ELSE COALESCE(p_approvaltaskraisedat, "ApprovalTaskRaisedAt") END,
        "DecidedByUserID" = CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE COALESCE(p_decidedbyuserid, "DecidedByUserID") END,
        "DecidedAt" = CASE WHEN p_decidedat_clear = true THEN NULL ELSE COALESCE(p_decidedat, "DecidedAt") END,
        "DecisionNotes" = CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE COALESCE(p_decisionnotes, "DecisionNotes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEntitlementAccessOverrides"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEntitlementAccessOverride" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEntitlementAccessOverride" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEntitlementAccessOverride'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteEntitlementAccessOverride"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."EntitlementAccessOverride"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEntitlementAccessOverride" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEntitlementAccessOverride" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Entitlement Grants (EntitlementGrant)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateEntitlementGrant'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateEntitlementGrant"(
    p_id uuid DEFAULT NULL,
    p_productentitlementid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptionid_clear boolean DEFAULT false,
    p_subscriptionid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_beneficiaryorganizationid_clear boolean DEFAULT false,
    p_beneficiaryorganizationid uuid DEFAULT NULL,
    p_quantity_clear boolean DEFAULT false,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_validfrom_clear boolean DEFAULT false,
    p_validfrom timestamp with time zone DEFAULT NULL,
    p_validto_clear boolean DEFAULT false,
    p_validto timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_provisionedat_clear boolean DEFAULT false,
    p_provisionedat timestamp with time zone DEFAULT NULL,
    p_validitymodeapplied_clear boolean DEFAULT false,
    p_validitymodeapplied text DEFAULT NULL,
    p_subscriptiontermid_clear boolean DEFAULT false,
    p_subscriptiontermid uuid DEFAULT NULL,
    p_revokedat_clear boolean DEFAULT false,
    p_revokedat timestamp with time zone DEFAULT NULL,
    p_revocationreason_clear boolean DEFAULT false,
    p_revocationreason text DEFAULT NULL,
    p_granttimingapplied_clear boolean DEFAULT false,
    p_granttimingapplied text DEFAULT NULL,
    p_suspendedat_clear boolean DEFAULT false,
    p_suspendedat timestamp with time zone DEFAULT NULL,
    p_suspensionreason_clear boolean DEFAULT false,
    p_suspensionreason text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEntitlementGrants" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."EntitlementGrant"
        (
            "ID",
            "ProductEntitlementID",
            "OrderLineID",
            "SubscriptionID",
            "BeneficiaryPersonID",
            "BeneficiaryOrganizationID",
            "Quantity",
            "ValidFrom",
            "ValidTo",
            "Status",
            "ProvisionedAt",
            "ValidityModeApplied",
            "SubscriptionTermID",
            "RevokedAt",
            "RevocationReason",
            "GrantTimingApplied",
            "SuspendedAt",
            "SuspensionReason"
        )
    VALUES
        (
            v_new_id,
            p_productentitlementid,
            CASE WHEN p_orderlineid_clear = true THEN NULL ELSE p_orderlineid END,
            CASE WHEN p_subscriptionid_clear = true THEN NULL ELSE p_subscriptionid END,
            CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE p_beneficiarypersonid END,
            CASE WHEN p_beneficiaryorganizationid_clear = true THEN NULL ELSE p_beneficiaryorganizationid END,
            CASE WHEN p_quantity_clear = true THEN NULL ELSE p_quantity END,
            CASE WHEN p_validfrom_clear = true THEN NULL ELSE p_validfrom END,
            CASE WHEN p_validto_clear = true THEN NULL ELSE p_validto END,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_provisionedat_clear = true THEN NULL ELSE p_provisionedat END,
            CASE WHEN p_validitymodeapplied_clear = true THEN NULL ELSE p_validitymodeapplied END,
            CASE WHEN p_subscriptiontermid_clear = true THEN NULL ELSE p_subscriptiontermid END,
            CASE WHEN p_revokedat_clear = true THEN NULL ELSE p_revokedat END,
            CASE WHEN p_revocationreason_clear = true THEN NULL ELSE p_revocationreason END,
            CASE WHEN p_granttimingapplied_clear = true THEN NULL ELSE p_granttimingapplied END,
            CASE WHEN p_suspendedat_clear = true THEN NULL ELSE p_suspendedat END,
            CASE WHEN p_suspensionreason_clear = true THEN NULL ELSE p_suspensionreason END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEntitlementGrants"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEntitlementGrant" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEntitlementGrant" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateEntitlementGrant'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateEntitlementGrant"(
    p_id uuid,
    p_productentitlementid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptionid_clear boolean DEFAULT false,
    p_subscriptionid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_beneficiaryorganizationid_clear boolean DEFAULT false,
    p_beneficiaryorganizationid uuid DEFAULT NULL,
    p_quantity_clear boolean DEFAULT false,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_validfrom_clear boolean DEFAULT false,
    p_validfrom timestamp with time zone DEFAULT NULL,
    p_validto_clear boolean DEFAULT false,
    p_validto timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_provisionedat_clear boolean DEFAULT false,
    p_provisionedat timestamp with time zone DEFAULT NULL,
    p_validitymodeapplied_clear boolean DEFAULT false,
    p_validitymodeapplied text DEFAULT NULL,
    p_subscriptiontermid_clear boolean DEFAULT false,
    p_subscriptiontermid uuid DEFAULT NULL,
    p_revokedat_clear boolean DEFAULT false,
    p_revokedat timestamp with time zone DEFAULT NULL,
    p_revocationreason_clear boolean DEFAULT false,
    p_revocationreason text DEFAULT NULL,
    p_granttimingapplied_clear boolean DEFAULT false,
    p_granttimingapplied text DEFAULT NULL,
    p_suspendedat_clear boolean DEFAULT false,
    p_suspendedat timestamp with time zone DEFAULT NULL,
    p_suspensionreason_clear boolean DEFAULT false,
    p_suspensionreason text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEntitlementGrants" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."EntitlementGrant"
    SET
        "ProductEntitlementID" = COALESCE(p_productentitlementid, "ProductEntitlementID"),
        "OrderLineID" = CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, "OrderLineID") END,
        "SubscriptionID" = CASE WHEN p_subscriptionid_clear = true THEN NULL ELSE COALESCE(p_subscriptionid, "SubscriptionID") END,
        "BeneficiaryPersonID" = CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE COALESCE(p_beneficiarypersonid, "BeneficiaryPersonID") END,
        "BeneficiaryOrganizationID" = CASE WHEN p_beneficiaryorganizationid_clear = true THEN NULL ELSE COALESCE(p_beneficiaryorganizationid, "BeneficiaryOrganizationID") END,
        "Quantity" = CASE WHEN p_quantity_clear = true THEN NULL ELSE COALESCE(p_quantity, "Quantity") END,
        "ValidFrom" = CASE WHEN p_validfrom_clear = true THEN NULL ELSE COALESCE(p_validfrom, "ValidFrom") END,
        "ValidTo" = CASE WHEN p_validto_clear = true THEN NULL ELSE COALESCE(p_validto, "ValidTo") END,
        "Status" = COALESCE(p_status, "Status"),
        "ProvisionedAt" = CASE WHEN p_provisionedat_clear = true THEN NULL ELSE COALESCE(p_provisionedat, "ProvisionedAt") END,
        "ValidityModeApplied" = CASE WHEN p_validitymodeapplied_clear = true THEN NULL ELSE COALESCE(p_validitymodeapplied, "ValidityModeApplied") END,
        "SubscriptionTermID" = CASE WHEN p_subscriptiontermid_clear = true THEN NULL ELSE COALESCE(p_subscriptiontermid, "SubscriptionTermID") END,
        "RevokedAt" = CASE WHEN p_revokedat_clear = true THEN NULL ELSE COALESCE(p_revokedat, "RevokedAt") END,
        "RevocationReason" = CASE WHEN p_revocationreason_clear = true THEN NULL ELSE COALESCE(p_revocationreason, "RevocationReason") END,
        "GrantTimingApplied" = CASE WHEN p_granttimingapplied_clear = true THEN NULL ELSE COALESCE(p_granttimingapplied, "GrantTimingApplied") END,
        "SuspendedAt" = CASE WHEN p_suspendedat_clear = true THEN NULL ELSE COALESCE(p_suspendedat, "SuspendedAt") END,
        "SuspensionReason" = CASE WHEN p_suspensionreason_clear = true THEN NULL ELSE COALESCE(p_suspensionreason, "SuspensionReason") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEntitlementGrants"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEntitlementGrant" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEntitlementGrant" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEntitlementGrant'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteEntitlementGrant"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."EntitlementGrant"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEntitlementGrant" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEntitlementGrant" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Event Order Lines (EventOrderLine)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEventOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteEventOrderLine"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."EventOrderLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEventOrderLine" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEventOrderLine" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Event Products (EventProduct)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateEventProduct"(
    p_id uuid DEFAULT NULL,
    p_eventstartsat timestamp with time zone DEFAULT NULL,
    p_eventendsat_clear boolean DEFAULT false,
    p_eventendsat timestamp with time zone DEFAULT NULL,
    p_venuename_clear boolean DEFAULT false,
    p_venuename text DEFAULT NULL,
    p_venueaddressid_clear boolean DEFAULT false,
    p_venueaddressid uuid DEFAULT NULL,
    p_capacity_clear boolean DEFAULT false,
    p_capacity integer DEFAULT NULL,
    p_requiresattendeeinfo boolean DEFAULT NULL,
    p_eventformat text DEFAULT NULL,
    p_virtualmeetingurl_clear boolean DEFAULT false,
    p_virtualmeetingurl text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEventProducts" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."EventProduct"
        (
            "ID",
            "EventStartsAt",
            "EventEndsAt",
            "VenueName",
            "VenueAddressID",
            "Capacity",
            "RequiresAttendeeInfo",
            "EventFormat",
            "VirtualMeetingUrl"
        )
    VALUES
        (
            v_new_id,
            p_eventstartsat,
            CASE WHEN p_eventendsat_clear = true THEN NULL ELSE p_eventendsat END,
            CASE WHEN p_venuename_clear = true THEN NULL ELSE p_venuename END,
            CASE WHEN p_venueaddressid_clear = true THEN NULL ELSE p_venueaddressid END,
            CASE WHEN p_capacity_clear = true THEN NULL ELSE p_capacity END,
            COALESCE(p_requiresattendeeinfo, true),
            COALESCE(p_eventformat, 'In-Person'::character varying),
            CASE WHEN p_virtualmeetingurl_clear = true THEN NULL ELSE p_virtualmeetingurl END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEventProducts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEventProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateEventProduct" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateEventProduct"(
    p_id uuid,
    p_eventstartsat timestamp with time zone DEFAULT NULL,
    p_eventendsat_clear boolean DEFAULT false,
    p_eventendsat timestamp with time zone DEFAULT NULL,
    p_venuename_clear boolean DEFAULT false,
    p_venuename text DEFAULT NULL,
    p_venueaddressid_clear boolean DEFAULT false,
    p_venueaddressid uuid DEFAULT NULL,
    p_capacity_clear boolean DEFAULT false,
    p_capacity integer DEFAULT NULL,
    p_requiresattendeeinfo boolean DEFAULT NULL,
    p_eventformat text DEFAULT NULL,
    p_virtualmeetingurl_clear boolean DEFAULT false,
    p_virtualmeetingurl text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwEventProducts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."EventProduct"
    SET
        "EventStartsAt" = COALESCE(p_eventstartsat, "EventStartsAt"),
        "EventEndsAt" = CASE WHEN p_eventendsat_clear = true THEN NULL ELSE COALESCE(p_eventendsat, "EventEndsAt") END,
        "VenueName" = CASE WHEN p_venuename_clear = true THEN NULL ELSE COALESCE(p_venuename, "VenueName") END,
        "VenueAddressID" = CASE WHEN p_venueaddressid_clear = true THEN NULL ELSE COALESCE(p_venueaddressid, "VenueAddressID") END,
        "Capacity" = CASE WHEN p_capacity_clear = true THEN NULL ELSE COALESCE(p_capacity, "Capacity") END,
        "RequiresAttendeeInfo" = COALESCE(p_requiresattendeeinfo, "RequiresAttendeeInfo"),
        "EventFormat" = COALESCE(p_eventformat, "EventFormat"),
        "VirtualMeetingUrl" = CASE WHEN p_virtualmeetingurl_clear = true THEN NULL ELSE COALESCE(p_virtualmeetingurl, "VirtualMeetingUrl") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwEventProducts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEventProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateEventProduct" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteEventProduct"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."EventProduct"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEventProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteEventProduct" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: External Customers (ExternalCustomer)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateExternalCustomer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateExternalCustomer"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_externalcustomerref text DEFAULT NULL,
    p_lastsyncedat_clear boolean DEFAULT false,
    p_lastsyncedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalCustomers" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ExternalCustomer"
        (
            "ID",
            "PaymentProviderID",
            "BillToOrganizationID",
            "BillToPersonID",
            "ExternalCustomerRef",
            "LastSyncedAt"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE p_billtoorganizationid END,
            CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE p_billtopersonid END,
            p_externalcustomerref,
            CASE WHEN p_lastsyncedat_clear = true THEN NULL ELSE p_lastsyncedat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalCustomers"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalCustomer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalCustomer" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateExternalCustomer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateExternalCustomer"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_externalcustomerref text DEFAULT NULL,
    p_lastsyncedat_clear boolean DEFAULT false,
    p_lastsyncedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalCustomers" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ExternalCustomer"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "ExternalCustomerRef" = COALESCE(p_externalcustomerref, "ExternalCustomerRef"),
        "LastSyncedAt" = CASE WHEN p_lastsyncedat_clear = true THEN NULL ELSE COALESCE(p_lastsyncedat, "LastSyncedAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalCustomers"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalCustomer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalCustomer" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteExternalCustomer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteExternalCustomer"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ExternalCustomer"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalCustomer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalCustomer" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: External Invoices (ExternalInvoice)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateExternalInvoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateExternalInvoice"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_orderheaderpaymentscheduleid_clear boolean DEFAULT false,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL,
    p_documentnumber text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_externalcustomerref_clear boolean DEFAULT false,
    p_externalcustomerref text DEFAULT NULL,
    p_externalinvoiceref_clear boolean DEFAULT false,
    p_externalinvoiceref text DEFAULT NULL,
    p_externaltotal_clear boolean DEFAULT false,
    p_externaltotal numeric(18,2) DEFAULT NULL,
    p_externaldueamount_clear boolean DEFAULT false,
    p_externaldueamount numeric(18,2) DEFAULT NULL,
    p_externalstatus_clear boolean DEFAULT false,
    p_externalstatus text DEFAULT NULL,
    p_sentat_clear boolean DEFAULT false,
    p_sentat timestamp with time zone DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_cancelreason_clear boolean DEFAULT false,
    p_cancelreason text DEFAULT NULL,
    p_lastsyncedat_clear boolean DEFAULT false,
    p_lastsyncedat timestamp with time zone DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL,
    p_issuedbyuserid_clear boolean DEFAULT false,
    p_issuedbyuserid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalInvoices" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ExternalInvoice"
        (
            "ID",
            "PaymentProviderID",
            "OrderHeaderID",
            "CompanyID",
            "OrderHeaderPaymentScheduleID",
            "DocumentNumber",
            "Amount",
            "DueDate",
            "Status",
            "ExternalCustomerRef",
            "ExternalInvoiceRef",
            "ExternalTotal",
            "ExternalDueAmount",
            "ExternalStatus",
            "SentAt",
            "CanceledAt",
            "CancelReason",
            "LastSyncedAt",
            "LastError",
            "IssuedByUserID"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            p_orderheaderid,
            p_companyid,
            CASE WHEN p_orderheaderpaymentscheduleid_clear = true THEN NULL ELSE p_orderheaderpaymentscheduleid END,
            p_documentnumber,
            p_amount,
            CASE WHEN p_duedate_clear = true THEN NULL ELSE p_duedate END,
            COALESCE(p_status, 'Sending'::character varying),
            CASE WHEN p_externalcustomerref_clear = true THEN NULL ELSE p_externalcustomerref END,
            CASE WHEN p_externalinvoiceref_clear = true THEN NULL ELSE p_externalinvoiceref END,
            CASE WHEN p_externaltotal_clear = true THEN NULL ELSE p_externaltotal END,
            CASE WHEN p_externaldueamount_clear = true THEN NULL ELSE p_externaldueamount END,
            CASE WHEN p_externalstatus_clear = true THEN NULL ELSE p_externalstatus END,
            CASE WHEN p_sentat_clear = true THEN NULL ELSE p_sentat END,
            CASE WHEN p_canceledat_clear = true THEN NULL ELSE p_canceledat END,
            CASE WHEN p_cancelreason_clear = true THEN NULL ELSE p_cancelreason END,
            CASE WHEN p_lastsyncedat_clear = true THEN NULL ELSE p_lastsyncedat END,
            CASE WHEN p_lasterror_clear = true THEN NULL ELSE p_lasterror END,
            CASE WHEN p_issuedbyuserid_clear = true THEN NULL ELSE p_issuedbyuserid END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalInvoices"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalInvoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalInvoice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateExternalInvoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateExternalInvoice"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_orderheaderpaymentscheduleid_clear boolean DEFAULT false,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL,
    p_documentnumber text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_externalcustomerref_clear boolean DEFAULT false,
    p_externalcustomerref text DEFAULT NULL,
    p_externalinvoiceref_clear boolean DEFAULT false,
    p_externalinvoiceref text DEFAULT NULL,
    p_externaltotal_clear boolean DEFAULT false,
    p_externaltotal numeric(18,2) DEFAULT NULL,
    p_externaldueamount_clear boolean DEFAULT false,
    p_externaldueamount numeric(18,2) DEFAULT NULL,
    p_externalstatus_clear boolean DEFAULT false,
    p_externalstatus text DEFAULT NULL,
    p_sentat_clear boolean DEFAULT false,
    p_sentat timestamp with time zone DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_cancelreason_clear boolean DEFAULT false,
    p_cancelreason text DEFAULT NULL,
    p_lastsyncedat_clear boolean DEFAULT false,
    p_lastsyncedat timestamp with time zone DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL,
    p_issuedbyuserid_clear boolean DEFAULT false,
    p_issuedbyuserid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalInvoices" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ExternalInvoice"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "OrderHeaderPaymentScheduleID" = CASE WHEN p_orderheaderpaymentscheduleid_clear = true THEN NULL ELSE COALESCE(p_orderheaderpaymentscheduleid, "OrderHeaderPaymentScheduleID") END,
        "DocumentNumber" = COALESCE(p_documentnumber, "DocumentNumber"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "DueDate" = CASE WHEN p_duedate_clear = true THEN NULL ELSE COALESCE(p_duedate, "DueDate") END,
        "Status" = COALESCE(p_status, "Status"),
        "ExternalCustomerRef" = CASE WHEN p_externalcustomerref_clear = true THEN NULL ELSE COALESCE(p_externalcustomerref, "ExternalCustomerRef") END,
        "ExternalInvoiceRef" = CASE WHEN p_externalinvoiceref_clear = true THEN NULL ELSE COALESCE(p_externalinvoiceref, "ExternalInvoiceRef") END,
        "ExternalTotal" = CASE WHEN p_externaltotal_clear = true THEN NULL ELSE COALESCE(p_externaltotal, "ExternalTotal") END,
        "ExternalDueAmount" = CASE WHEN p_externaldueamount_clear = true THEN NULL ELSE COALESCE(p_externaldueamount, "ExternalDueAmount") END,
        "ExternalStatus" = CASE WHEN p_externalstatus_clear = true THEN NULL ELSE COALESCE(p_externalstatus, "ExternalStatus") END,
        "SentAt" = CASE WHEN p_sentat_clear = true THEN NULL ELSE COALESCE(p_sentat, "SentAt") END,
        "CanceledAt" = CASE WHEN p_canceledat_clear = true THEN NULL ELSE COALESCE(p_canceledat, "CanceledAt") END,
        "CancelReason" = CASE WHEN p_cancelreason_clear = true THEN NULL ELSE COALESCE(p_cancelreason, "CancelReason") END,
        "LastSyncedAt" = CASE WHEN p_lastsyncedat_clear = true THEN NULL ELSE COALESCE(p_lastsyncedat, "LastSyncedAt") END,
        "LastError" = CASE WHEN p_lasterror_clear = true THEN NULL ELSE COALESCE(p_lasterror, "LastError") END,
        "IssuedByUserID" = CASE WHEN p_issuedbyuserid_clear = true THEN NULL ELSE COALESCE(p_issuedbyuserid, "IssuedByUserID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalInvoices"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalInvoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalInvoice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteExternalInvoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteExternalInvoice"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ExternalInvoice"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalInvoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalInvoice" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: External Payments (ExternalPayment)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateExternalPayment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateExternalPayment"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_externalpaymentref text DEFAULT NULL,
    p_externalcustomerref_clear boolean DEFAULT false,
    p_externalcustomerref text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_unappliedamount numeric(18,2) DEFAULT NULL,
    p_paymentdate_clear boolean DEFAULT false,
    p_paymentdate date DEFAULT NULL,
    p_externalstatus_clear boolean DEFAULT false,
    p_externalstatus text DEFAULT NULL,
    p_externalupdatedat_clear boolean DEFAULT false,
    p_externalupdatedat timestamp with time zone DEFAULT NULL,
    p_disposition text DEFAULT NULL,
    p_dispositionreason_clear boolean DEFAULT false,
    p_dispositionreason text DEFAULT NULL,
    p_paymentheaderid_clear boolean DEFAULT false,
    p_paymentheaderid uuid DEFAULT NULL,
    p_payload_clear boolean DEFAULT false,
    p_payload text DEFAULT NULL,
    p_firstseenat timestamp with time zone DEFAULT NULL,
    p_lastseenat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalPayments" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ExternalPayment"
        (
            "ID",
            "PaymentProviderID",
            "ExternalPaymentRef",
            "ExternalCustomerRef",
            "Amount",
            "UnappliedAmount",
            "PaymentDate",
            "ExternalStatus",
            "ExternalUpdatedAt",
            "Disposition",
            "DispositionReason",
            "PaymentHeaderID",
            "Payload",
            "FirstSeenAt",
            "LastSeenAt"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            p_externalpaymentref,
            CASE WHEN p_externalcustomerref_clear = true THEN NULL ELSE p_externalcustomerref END,
            p_amount,
            COALESCE(p_unappliedamount, 0),
            CASE WHEN p_paymentdate_clear = true THEN NULL ELSE p_paymentdate END,
            CASE WHEN p_externalstatus_clear = true THEN NULL ELSE p_externalstatus END,
            CASE WHEN p_externalupdatedat_clear = true THEN NULL ELSE p_externalupdatedat END,
            p_disposition,
            CASE WHEN p_dispositionreason_clear = true THEN NULL ELSE p_dispositionreason END,
            CASE WHEN p_paymentheaderid_clear = true THEN NULL ELSE p_paymentheaderid END,
            CASE WHEN p_payload_clear = true THEN NULL ELSE p_payload END,
            COALESCE(p_firstseenat, now()),
            COALESCE(p_lastseenat, now())
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalPayments"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalPayment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateExternalPayment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateExternalPayment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateExternalPayment"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_externalpaymentref text DEFAULT NULL,
    p_externalcustomerref_clear boolean DEFAULT false,
    p_externalcustomerref text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_unappliedamount numeric(18,2) DEFAULT NULL,
    p_paymentdate_clear boolean DEFAULT false,
    p_paymentdate date DEFAULT NULL,
    p_externalstatus_clear boolean DEFAULT false,
    p_externalstatus text DEFAULT NULL,
    p_externalupdatedat_clear boolean DEFAULT false,
    p_externalupdatedat timestamp with time zone DEFAULT NULL,
    p_disposition text DEFAULT NULL,
    p_dispositionreason_clear boolean DEFAULT false,
    p_dispositionreason text DEFAULT NULL,
    p_paymentheaderid_clear boolean DEFAULT false,
    p_paymentheaderid uuid DEFAULT NULL,
    p_payload_clear boolean DEFAULT false,
    p_payload text DEFAULT NULL,
    p_firstseenat timestamp with time zone DEFAULT NULL,
    p_lastseenat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwExternalPayments" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ExternalPayment"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "ExternalPaymentRef" = COALESCE(p_externalpaymentref, "ExternalPaymentRef"),
        "ExternalCustomerRef" = CASE WHEN p_externalcustomerref_clear = true THEN NULL ELSE COALESCE(p_externalcustomerref, "ExternalCustomerRef") END,
        "Amount" = COALESCE(p_amount, "Amount"),
        "UnappliedAmount" = COALESCE(p_unappliedamount, "UnappliedAmount"),
        "PaymentDate" = CASE WHEN p_paymentdate_clear = true THEN NULL ELSE COALESCE(p_paymentdate, "PaymentDate") END,
        "ExternalStatus" = CASE WHEN p_externalstatus_clear = true THEN NULL ELSE COALESCE(p_externalstatus, "ExternalStatus") END,
        "ExternalUpdatedAt" = CASE WHEN p_externalupdatedat_clear = true THEN NULL ELSE COALESCE(p_externalupdatedat, "ExternalUpdatedAt") END,
        "Disposition" = COALESCE(p_disposition, "Disposition"),
        "DispositionReason" = CASE WHEN p_dispositionreason_clear = true THEN NULL ELSE COALESCE(p_dispositionreason, "DispositionReason") END,
        "PaymentHeaderID" = CASE WHEN p_paymentheaderid_clear = true THEN NULL ELSE COALESCE(p_paymentheaderid, "PaymentHeaderID") END,
        "Payload" = CASE WHEN p_payload_clear = true THEN NULL ELSE COALESCE(p_payload, "Payload") END,
        "FirstSeenAt" = COALESCE(p_firstseenat, "FirstSeenAt"),
        "LastSeenAt" = COALESCE(p_lastseenat, "LastSeenAt"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwExternalPayments"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalPayment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateExternalPayment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteExternalPayment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteExternalPayment"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ExternalPayment"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalPayment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteExternalPayment" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Instalment Line Billings (InstalmentLineBilling)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateInstalmentLineBilling'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateInstalmentLineBilling"(
    p_id uuid DEFAULT NULL,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_part text DEFAULT NULL,
    p_chargetypeid_clear boolean DEFAULT false,
    p_chargetypeid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwInstalmentLineBillings" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."InstalmentLineBilling"
        (
            "ID",
            "OrderHeaderPaymentScheduleID",
            "OrderLineID",
            "Part",
            "ChargeTypeID",
            "Amount"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderpaymentscheduleid,
            p_orderlineid,
            p_part,
            CASE WHEN p_chargetypeid_clear = true THEN NULL ELSE p_chargetypeid END,
            p_amount
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwInstalmentLineBillings"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateInstalmentLineBilling" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateInstalmentLineBilling" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateInstalmentLineBilling'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateInstalmentLineBilling"(
    p_id uuid,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_part text DEFAULT NULL,
    p_chargetypeid_clear boolean DEFAULT false,
    p_chargetypeid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwInstalmentLineBillings" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."InstalmentLineBilling"
    SET
        "OrderHeaderPaymentScheduleID" = COALESCE(p_orderheaderpaymentscheduleid, "OrderHeaderPaymentScheduleID"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "Part" = COALESCE(p_part, "Part"),
        "ChargeTypeID" = CASE WHEN p_chargetypeid_clear = true THEN NULL ELSE COALESCE(p_chargetypeid, "ChargeTypeID") END,
        "Amount" = COALESCE(p_amount, "Amount"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwInstalmentLineBillings"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateInstalmentLineBilling" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateInstalmentLineBilling" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteInstalmentLineBilling'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteInstalmentLineBilling"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."InstalmentLineBilling"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteInstalmentLineBilling" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteInstalmentLineBilling" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Adjustments (OrderAdjustment)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderAdjustment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderAdjustment"(
    p_id uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_promotionid_clear boolean DEFAULT false,
    p_promotionid uuid DEFAULT NULL,
    p_promotioncodeid_clear boolean DEFAULT false,
    p_promotioncodeid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_reason_clear boolean DEFAULT false,
    p_reason text DEFAULT NULL,
    p_appliedbyuserid_clear boolean DEFAULT false,
    p_appliedbyuserid uuid DEFAULT NULL,
    p_appliedat timestamp with time zone DEFAULT NULL,
    p_authorizedbysalesauthorityid_clear boolean DEFAULT false,
    p_authorizedbysalesauthorityid uuid DEFAULT NULL,
    p_approvedbyuserid_clear boolean DEFAULT false,
    p_approvedbyuserid uuid DEFAULT NULL,
    p_approvedat_clear boolean DEFAULT false,
    p_approvedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderAdjustments" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderAdjustment"
        (
            "ID",
            "OrderHeaderID",
            "OrderLineID",
            "PromotionID",
            "PromotionCodeID",
            "Amount",
            "Sequence",
            "Reason",
            "AppliedByUserID",
            "AppliedAt",
            "AuthorizedBySalesAuthorityID",
            "ApprovedByUserID",
            "ApprovedAt"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
            CASE WHEN p_orderlineid_clear = true THEN NULL ELSE p_orderlineid END,
            CASE WHEN p_promotionid_clear = true THEN NULL ELSE p_promotionid END,
            CASE WHEN p_promotioncodeid_clear = true THEN NULL ELSE p_promotioncodeid END,
            p_amount,
            COALESCE(p_sequence, 0),
            CASE WHEN p_reason_clear = true THEN NULL ELSE p_reason END,
            CASE WHEN p_appliedbyuserid_clear = true THEN NULL ELSE p_appliedbyuserid END,
            COALESCE(p_appliedat, now()),
            CASE WHEN p_authorizedbysalesauthorityid_clear = true THEN NULL ELSE p_authorizedbysalesauthorityid END,
            CASE WHEN p_approvedbyuserid_clear = true THEN NULL ELSE p_approvedbyuserid END,
            CASE WHEN p_approvedat_clear = true THEN NULL ELSE p_approvedat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderAdjustments"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderAdjustment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderAdjustment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderAdjustment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderAdjustment"(
    p_id uuid,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_promotionid_clear boolean DEFAULT false,
    p_promotionid uuid DEFAULT NULL,
    p_promotioncodeid_clear boolean DEFAULT false,
    p_promotioncodeid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_reason_clear boolean DEFAULT false,
    p_reason text DEFAULT NULL,
    p_appliedbyuserid_clear boolean DEFAULT false,
    p_appliedbyuserid uuid DEFAULT NULL,
    p_appliedat timestamp with time zone DEFAULT NULL,
    p_authorizedbysalesauthorityid_clear boolean DEFAULT false,
    p_authorizedbysalesauthorityid uuid DEFAULT NULL,
    p_approvedbyuserid_clear boolean DEFAULT false,
    p_approvedbyuserid uuid DEFAULT NULL,
    p_approvedat_clear boolean DEFAULT false,
    p_approvedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderAdjustments" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderAdjustment"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "OrderLineID" = CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, "OrderLineID") END,
        "PromotionID" = CASE WHEN p_promotionid_clear = true THEN NULL ELSE COALESCE(p_promotionid, "PromotionID") END,
        "PromotionCodeID" = CASE WHEN p_promotioncodeid_clear = true THEN NULL ELSE COALESCE(p_promotioncodeid, "PromotionCodeID") END,
        "Amount" = COALESCE(p_amount, "Amount"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "Reason" = CASE WHEN p_reason_clear = true THEN NULL ELSE COALESCE(p_reason, "Reason") END,
        "AppliedByUserID" = CASE WHEN p_appliedbyuserid_clear = true THEN NULL ELSE COALESCE(p_appliedbyuserid, "AppliedByUserID") END,
        "AppliedAt" = COALESCE(p_appliedat, "AppliedAt"),
        "AuthorizedBySalesAuthorityID" = CASE WHEN p_authorizedbysalesauthorityid_clear = true THEN NULL ELSE COALESCE(p_authorizedbysalesauthorityid, "AuthorizedBySalesAuthorityID") END,
        "ApprovedByUserID" = CASE WHEN p_approvedbyuserid_clear = true THEN NULL ELSE COALESCE(p_approvedbyuserid, "ApprovedByUserID") END,
        "ApprovedAt" = CASE WHEN p_approvedat_clear = true THEN NULL ELSE COALESCE(p_approvedat, "ApprovedAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderAdjustments"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderAdjustment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderAdjustment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderAdjustment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderAdjustment"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderAdjustment"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderAdjustment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderAdjustment" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Adjustment Allocations (OrderAdjustmentAllocation)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderAdjustmentAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderAdjustmentAllocation"(
    p_id uuid DEFAULT NULL,
    p_orderadjustmentid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderAdjustmentAllocations" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderAdjustmentAllocation"
        (
            "ID",
            "OrderAdjustmentID",
            "OrderLineID",
            "Amount"
        )
    VALUES
        (
            v_new_id,
            p_orderadjustmentid,
            p_orderlineid,
            p_amount
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderAdjustmentAllocations"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderAdjustmentAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderAdjustmentAllocation" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderAdjustmentAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderAdjustmentAllocation"(
    p_id uuid,
    p_orderadjustmentid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderAdjustmentAllocations" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderAdjustmentAllocation"
    SET
        "OrderAdjustmentID" = COALESCE(p_orderadjustmentid, "OrderAdjustmentID"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderAdjustmentAllocations"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderAdjustmentAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderAdjustmentAllocation" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderAdjustmentAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderAdjustmentAllocation"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderAdjustmentAllocation"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderAdjustmentAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderAdjustmentAllocation" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Charges (OrderCharge)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderCharge'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderCharge"(
    p_id uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_chargetypeid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_basisamount_clear boolean DEFAULT false,
    p_basisamount numeric(19,4) DEFAULT NULL,
    p_rate_clear boolean DEFAULT false,
    p_rate numeric(9,6) DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_taxjurisdictionid_clear boolean DEFAULT false,
    p_taxjurisdictionid uuid DEFAULT NULL,
    p_taxrateid_clear boolean DEFAULT false,
    p_taxrateid uuid DEFAULT NULL,
    p_calculationsource text DEFAULT NULL,
    p_isoverridden boolean DEFAULT NULL,
    p_computedamount_clear boolean DEFAULT false,
    p_computedamount numeric(19,4) DEFAULT NULL,
    p_overridereason_clear boolean DEFAULT false,
    p_overridereason text DEFAULT NULL,
    p_overriddenbyuserid_clear boolean DEFAULT false,
    p_overriddenbyuserid uuid DEFAULT NULL,
    p_overriddenat_clear boolean DEFAULT false,
    p_overriddenat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCharges" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderCharge"
        (
            "ID",
            "OrderHeaderID",
            "ChargeTypeID",
            "Amount",
            "BasisAmount",
            "Rate",
            "Sequence",
            "TaxJurisdictionID",
            "TaxRateID",
            "CalculationSource",
            "IsOverridden",
            "ComputedAmount",
            "OverrideReason",
            "OverriddenByUserID",
            "OverriddenAt"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
            p_chargetypeid,
            p_amount,
            CASE WHEN p_basisamount_clear = true THEN NULL ELSE p_basisamount END,
            CASE WHEN p_rate_clear = true THEN NULL ELSE p_rate END,
            COALESCE(p_sequence, 0),
            CASE WHEN p_taxjurisdictionid_clear = true THEN NULL ELSE p_taxjurisdictionid END,
            CASE WHEN p_taxrateid_clear = true THEN NULL ELSE p_taxrateid END,
            COALESCE(p_calculationsource, 'Internal'::character varying),
            COALESCE(p_isoverridden, false),
            CASE WHEN p_computedamount_clear = true THEN NULL ELSE p_computedamount END,
            CASE WHEN p_overridereason_clear = true THEN NULL ELSE p_overridereason END,
            CASE WHEN p_overriddenbyuserid_clear = true THEN NULL ELSE p_overriddenbyuserid END,
            CASE WHEN p_overriddenat_clear = true THEN NULL ELSE p_overriddenat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCharges"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCharge" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCharge" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderCharge'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderCharge"(
    p_id uuid,
    p_orderheaderid uuid DEFAULT NULL,
    p_chargetypeid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_basisamount_clear boolean DEFAULT false,
    p_basisamount numeric(19,4) DEFAULT NULL,
    p_rate_clear boolean DEFAULT false,
    p_rate numeric(9,6) DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_taxjurisdictionid_clear boolean DEFAULT false,
    p_taxjurisdictionid uuid DEFAULT NULL,
    p_taxrateid_clear boolean DEFAULT false,
    p_taxrateid uuid DEFAULT NULL,
    p_calculationsource text DEFAULT NULL,
    p_isoverridden boolean DEFAULT NULL,
    p_computedamount_clear boolean DEFAULT false,
    p_computedamount numeric(19,4) DEFAULT NULL,
    p_overridereason_clear boolean DEFAULT false,
    p_overridereason text DEFAULT NULL,
    p_overriddenbyuserid_clear boolean DEFAULT false,
    p_overriddenbyuserid uuid DEFAULT NULL,
    p_overriddenat_clear boolean DEFAULT false,
    p_overriddenat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCharges" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderCharge"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "ChargeTypeID" = COALESCE(p_chargetypeid, "ChargeTypeID"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "BasisAmount" = CASE WHEN p_basisamount_clear = true THEN NULL ELSE COALESCE(p_basisamount, "BasisAmount") END,
        "Rate" = CASE WHEN p_rate_clear = true THEN NULL ELSE COALESCE(p_rate, "Rate") END,
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "TaxJurisdictionID" = CASE WHEN p_taxjurisdictionid_clear = true THEN NULL ELSE COALESCE(p_taxjurisdictionid, "TaxJurisdictionID") END,
        "TaxRateID" = CASE WHEN p_taxrateid_clear = true THEN NULL ELSE COALESCE(p_taxrateid, "TaxRateID") END,
        "CalculationSource" = COALESCE(p_calculationsource, "CalculationSource"),
        "IsOverridden" = COALESCE(p_isoverridden, "IsOverridden"),
        "ComputedAmount" = CASE WHEN p_computedamount_clear = true THEN NULL ELSE COALESCE(p_computedamount, "ComputedAmount") END,
        "OverrideReason" = CASE WHEN p_overridereason_clear = true THEN NULL ELSE COALESCE(p_overridereason, "OverrideReason") END,
        "OverriddenByUserID" = CASE WHEN p_overriddenbyuserid_clear = true THEN NULL ELSE COALESCE(p_overriddenbyuserid, "OverriddenByUserID") END,
        "OverriddenAt" = CASE WHEN p_overriddenat_clear = true THEN NULL ELSE COALESCE(p_overriddenat, "OverriddenAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCharges"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCharge" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCharge" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderCharge'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderCharge"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderCharge"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCharge" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCharge" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Charge Allocations (OrderChargeAllocation)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderChargeAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderChargeAllocation"(
    p_id uuid DEFAULT NULL,
    p_orderchargeid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderChargeAllocations" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderChargeAllocation"
        (
            "ID",
            "OrderChargeID",
            "OrderLineID",
            "Amount"
        )
    VALUES
        (
            v_new_id,
            p_orderchargeid,
            p_orderlineid,
            p_amount
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderChargeAllocations"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderChargeAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderChargeAllocation" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderChargeAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderChargeAllocation"(
    p_id uuid,
    p_orderchargeid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderChargeAllocations" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderChargeAllocation"
    SET
        "OrderChargeID" = COALESCE(p_orderchargeid, "OrderChargeID"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderChargeAllocations"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderChargeAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderChargeAllocation" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderChargeAllocation'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderChargeAllocation"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderChargeAllocation"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderChargeAllocation" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderChargeAllocation" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Checkout Answers (OrderCheckoutAnswer)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderCheckoutAnswer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderCheckoutAnswer"(
    p_id uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_questionkey text DEFAULT NULL,
    p_questionlabel text DEFAULT NULL,
    p_answer text DEFAULT NULL,
    p_othertext_clear boolean DEFAULT false,
    p_othertext text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCheckoutAnswers" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderCheckoutAnswer"
        (
            "ID",
            "OrderHeaderID",
            "QuestionKey",
            "QuestionLabel",
            "Answer",
            "OtherText"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
            p_questionkey,
            p_questionlabel,
            p_answer,
            CASE WHEN p_othertext_clear = true THEN NULL ELSE p_othertext END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCheckoutAnswers"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCheckoutAnswer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCheckoutAnswer" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderCheckoutAnswer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderCheckoutAnswer"(
    p_id uuid,
    p_orderheaderid uuid DEFAULT NULL,
    p_questionkey text DEFAULT NULL,
    p_questionlabel text DEFAULT NULL,
    p_answer text DEFAULT NULL,
    p_othertext_clear boolean DEFAULT false,
    p_othertext text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCheckoutAnswers" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderCheckoutAnswer"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "QuestionKey" = COALESCE(p_questionkey, "QuestionKey"),
        "QuestionLabel" = COALESCE(p_questionlabel, "QuestionLabel"),
        "Answer" = COALESCE(p_answer, "Answer"),
        "OtherText" = CASE WHEN p_othertext_clear = true THEN NULL ELSE COALESCE(p_othertext, "OtherText") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCheckoutAnswers"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCheckoutAnswer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCheckoutAnswer" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderCheckoutAnswer'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderCheckoutAnswer"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderCheckoutAnswer"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCheckoutAnswer" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCheckoutAnswer" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Company Policies (OrderCompanyPolicy)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderCompanyPolicy'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderCompanyPolicy"(
    p_id uuid DEFAULT NULL,
    p_allowpromotionstacking boolean DEFAULT NULL,
    p_stackingmode text DEFAULT NULL,
    p_refuseunpricedlines boolean DEFAULT NULL,
    p_defaultpricelistid_clear boolean DEFAULT false,
    p_defaultpricelistid uuid DEFAULT NULL,
    p_defaultpaymenttermstypeid_clear boolean DEFAULT false,
    p_defaultpaymenttermstypeid uuid DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCompanyPolicies" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderCompanyPolicy"
        (
            "ID",
            "AllowPromotionStacking",
            "StackingMode",
            "RefuseUnpricedLines",
            "DefaultPriceListID",
            "DefaultPaymentTermsTypeID",
            "PricingDriverClass",
            "RenewalIncreasePercent"
        )
    VALUES
        (
            v_new_id,
            COALESCE(p_allowpromotionstacking, false),
            COALESCE(p_stackingmode, 'Sequential'::character varying),
            COALESCE(p_refuseunpricedlines, true),
            CASE WHEN p_defaultpricelistid_clear = true THEN NULL ELSE p_defaultpricelistid END,
            CASE WHEN p_defaultpaymenttermstypeid_clear = true THEN NULL ELSE p_defaultpaymenttermstypeid END,
            CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE p_pricingdriverclass END,
            CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE p_renewalincreasepercent END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCompanyPolicies"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCompanyPolicy" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderCompanyPolicy" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderCompanyPolicy'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderCompanyPolicy"(
    p_id uuid,
    p_allowpromotionstacking boolean DEFAULT NULL,
    p_stackingmode text DEFAULT NULL,
    p_refuseunpricedlines boolean DEFAULT NULL,
    p_defaultpricelistid_clear boolean DEFAULT false,
    p_defaultpricelistid uuid DEFAULT NULL,
    p_defaultpaymenttermstypeid_clear boolean DEFAULT false,
    p_defaultpaymenttermstypeid uuid DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderCompanyPolicies" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderCompanyPolicy"
    SET
        "AllowPromotionStacking" = COALESCE(p_allowpromotionstacking, "AllowPromotionStacking"),
        "StackingMode" = COALESCE(p_stackingmode, "StackingMode"),
        "RefuseUnpricedLines" = COALESCE(p_refuseunpricedlines, "RefuseUnpricedLines"),
        "DefaultPriceListID" = CASE WHEN p_defaultpricelistid_clear = true THEN NULL ELSE COALESCE(p_defaultpricelistid, "DefaultPriceListID") END,
        "DefaultPaymentTermsTypeID" = CASE WHEN p_defaultpaymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_defaultpaymenttermstypeid, "DefaultPaymentTermsTypeID") END,
        "PricingDriverClass" = CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, "PricingDriverClass") END,
        "RenewalIncreasePercent" = CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, "RenewalIncreasePercent") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderCompanyPolicies"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCompanyPolicy" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderCompanyPolicy" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderCompanyPolicy'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderCompanyPolicy"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderCompanyPolicy"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCompanyPolicy" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderCompanyPolicy" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Concessions (OrderConcession)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderConcession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderConcession"(
    p_id uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptiontermid_clear boolean DEFAULT false,
    p_subscriptiontermid uuid DEFAULT NULL,
    p_deliveryform text DEFAULT NULL,
    p_reasoncategory text DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_addeddays_clear boolean DEFAULT false,
    p_addeddays integer DEFAULT NULL,
    p_addedquantity_clear boolean DEFAULT false,
    p_addedquantity numeric(18,4) DEFAULT NULL,
    p_computedvalue numeric(18,2) DEFAULT NULL,
    p_ordernettotal_clear boolean DEFAULT false,
    p_ordernettotal numeric(18,2) DEFAULT NULL,
    p_cumulativeshare_clear boolean DEFAULT false,
    p_cumulativeshare numeric(9,4) DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_authorizedbysalesauthorityid_clear boolean DEFAULT false,
    p_authorizedbysalesauthorityid uuid DEFAULT NULL,
    p_salesruleid_clear boolean DEFAULT false,
    p_salesruleid uuid DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL,
    p_priorpaymenttermstypeid_clear boolean DEFAULT false,
    p_priorpaymenttermstypeid uuid DEFAULT NULL,
    p_newpaymenttermstypeid_clear boolean DEFAULT false,
    p_newpaymenttermstypeid uuid DEFAULT NULL,
    p_signedamendmentreference_clear boolean DEFAULT false,
    p_signedamendmentreference text DEFAULT NULL,
    p_referralprogramid_clear boolean DEFAULT false,
    p_referralprogramid uuid DEFAULT NULL,
    p_priorstartdate_clear boolean DEFAULT false,
    p_priorstartdate date DEFAULT NULL,
    p_priorenddate_clear boolean DEFAULT false,
    p_priorenddate date DEFAULT NULL,
    p_newstartdate_clear boolean DEFAULT false,
    p_newstartdate date DEFAULT NULL,
    p_newenddate_clear boolean DEFAULT false,
    p_newenddate date DEFAULT NULL,
    p_newamount_clear boolean DEFAULT false,
    p_newamount numeric(18,2) DEFAULT NULL,
    p_appliestopaymentscheduleid_clear boolean DEFAULT false,
    p_appliestopaymentscheduleid uuid DEFAULT NULL,
    p_schedulereduction_clear boolean DEFAULT false,
    p_schedulereduction numeric(18,2) DEFAULT NULL,
    p_creditmemoamount_clear boolean DEFAULT false,
    p_creditmemoamount numeric(18,2) DEFAULT NULL,
    p_creditmemonumber_clear boolean DEFAULT false,
    p_creditmemonumber text DEFAULT NULL,
    p_refundrequested boolean DEFAULT NULL,
    p_withdrawnbyuserid_clear boolean DEFAULT false,
    p_withdrawnbyuserid uuid DEFAULT NULL,
    p_withdrawnat_clear boolean DEFAULT false,
    p_withdrawnat timestamp with time zone DEFAULT NULL,
    p_timingfacts_clear boolean DEFAULT false,
    p_timingfacts text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderConcessions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderConcession"
        (
            "ID",
            "OrderHeaderID",
            "OrderLineID",
            "SubscriptionTermID",
            "DeliveryForm",
            "ReasonCategory",
            "Reason",
            "AddedDays",
            "AddedQuantity",
            "ComputedValue",
            "OrderNetTotal",
            "CumulativeShare",
            "Status",
            "RequestedByUserID",
            "AuthorizedBySalesAuthorityID",
            "SalesRuleID",
            "DecidedByUserID",
            "DecidedAt",
            "DecisionNotes",
            "PriorPaymentTermsTypeID",
            "NewPaymentTermsTypeID",
            "SignedAmendmentReference",
            "ReferralProgramID",
            "PriorStartDate",
            "PriorEndDate",
            "NewStartDate",
            "NewEndDate",
            "NewAmount",
            "AppliesToPaymentScheduleID",
            "ScheduleReduction",
            "CreditMemoAmount",
            "CreditMemoNumber",
            "RefundRequested",
            "WithdrawnByUserID",
            "WithdrawnAt",
            "TimingFacts"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
            CASE WHEN p_orderlineid_clear = true THEN NULL ELSE p_orderlineid END,
            CASE WHEN p_subscriptiontermid_clear = true THEN NULL ELSE p_subscriptiontermid END,
            p_deliveryform,
            p_reasoncategory,
            p_reason,
            CASE WHEN p_addeddays_clear = true THEN NULL ELSE p_addeddays END,
            CASE WHEN p_addedquantity_clear = true THEN NULL ELSE p_addedquantity END,
            p_computedvalue,
            CASE WHEN p_ordernettotal_clear = true THEN NULL ELSE p_ordernettotal END,
            CASE WHEN p_cumulativeshare_clear = true THEN NULL ELSE p_cumulativeshare END,
            COALESCE(p_status, 'Pending'::character varying),
            p_requestedbyuserid,
            CASE WHEN p_authorizedbysalesauthorityid_clear = true THEN NULL ELSE p_authorizedbysalesauthorityid END,
            CASE WHEN p_salesruleid_clear = true THEN NULL ELSE p_salesruleid END,
            CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE p_decidedbyuserid END,
            CASE WHEN p_decidedat_clear = true THEN NULL ELSE p_decidedat END,
            CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE p_decisionnotes END,
            CASE WHEN p_priorpaymenttermstypeid_clear = true THEN NULL ELSE p_priorpaymenttermstypeid END,
            CASE WHEN p_newpaymenttermstypeid_clear = true THEN NULL ELSE p_newpaymenttermstypeid END,
            CASE WHEN p_signedamendmentreference_clear = true THEN NULL ELSE p_signedamendmentreference END,
            CASE WHEN p_referralprogramid_clear = true THEN NULL ELSE p_referralprogramid END,
            CASE WHEN p_priorstartdate_clear = true THEN NULL ELSE p_priorstartdate END,
            CASE WHEN p_priorenddate_clear = true THEN NULL ELSE p_priorenddate END,
            CASE WHEN p_newstartdate_clear = true THEN NULL ELSE p_newstartdate END,
            CASE WHEN p_newenddate_clear = true THEN NULL ELSE p_newenddate END,
            CASE WHEN p_newamount_clear = true THEN NULL ELSE p_newamount END,
            CASE WHEN p_appliestopaymentscheduleid_clear = true THEN NULL ELSE p_appliestopaymentscheduleid END,
            CASE WHEN p_schedulereduction_clear = true THEN NULL ELSE p_schedulereduction END,
            CASE WHEN p_creditmemoamount_clear = true THEN NULL ELSE p_creditmemoamount END,
            CASE WHEN p_creditmemonumber_clear = true THEN NULL ELSE p_creditmemonumber END,
            COALESCE(p_refundrequested, false),
            CASE WHEN p_withdrawnbyuserid_clear = true THEN NULL ELSE p_withdrawnbyuserid END,
            CASE WHEN p_withdrawnat_clear = true THEN NULL ELSE p_withdrawnat END,
            CASE WHEN p_timingfacts_clear = true THEN NULL ELSE p_timingfacts END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderConcessions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderConcession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderConcession" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderConcession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderConcession"(
    p_id uuid,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptiontermid_clear boolean DEFAULT false,
    p_subscriptiontermid uuid DEFAULT NULL,
    p_deliveryform text DEFAULT NULL,
    p_reasoncategory text DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_addeddays_clear boolean DEFAULT false,
    p_addeddays integer DEFAULT NULL,
    p_addedquantity_clear boolean DEFAULT false,
    p_addedquantity numeric(18,4) DEFAULT NULL,
    p_computedvalue numeric(18,2) DEFAULT NULL,
    p_ordernettotal_clear boolean DEFAULT false,
    p_ordernettotal numeric(18,2) DEFAULT NULL,
    p_cumulativeshare_clear boolean DEFAULT false,
    p_cumulativeshare numeric(9,4) DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_authorizedbysalesauthorityid_clear boolean DEFAULT false,
    p_authorizedbysalesauthorityid uuid DEFAULT NULL,
    p_salesruleid_clear boolean DEFAULT false,
    p_salesruleid uuid DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL,
    p_priorpaymenttermstypeid_clear boolean DEFAULT false,
    p_priorpaymenttermstypeid uuid DEFAULT NULL,
    p_newpaymenttermstypeid_clear boolean DEFAULT false,
    p_newpaymenttermstypeid uuid DEFAULT NULL,
    p_signedamendmentreference_clear boolean DEFAULT false,
    p_signedamendmentreference text DEFAULT NULL,
    p_referralprogramid_clear boolean DEFAULT false,
    p_referralprogramid uuid DEFAULT NULL,
    p_priorstartdate_clear boolean DEFAULT false,
    p_priorstartdate date DEFAULT NULL,
    p_priorenddate_clear boolean DEFAULT false,
    p_priorenddate date DEFAULT NULL,
    p_newstartdate_clear boolean DEFAULT false,
    p_newstartdate date DEFAULT NULL,
    p_newenddate_clear boolean DEFAULT false,
    p_newenddate date DEFAULT NULL,
    p_newamount_clear boolean DEFAULT false,
    p_newamount numeric(18,2) DEFAULT NULL,
    p_appliestopaymentscheduleid_clear boolean DEFAULT false,
    p_appliestopaymentscheduleid uuid DEFAULT NULL,
    p_schedulereduction_clear boolean DEFAULT false,
    p_schedulereduction numeric(18,2) DEFAULT NULL,
    p_creditmemoamount_clear boolean DEFAULT false,
    p_creditmemoamount numeric(18,2) DEFAULT NULL,
    p_creditmemonumber_clear boolean DEFAULT false,
    p_creditmemonumber text DEFAULT NULL,
    p_refundrequested boolean DEFAULT NULL,
    p_withdrawnbyuserid_clear boolean DEFAULT false,
    p_withdrawnbyuserid uuid DEFAULT NULL,
    p_withdrawnat_clear boolean DEFAULT false,
    p_withdrawnat timestamp with time zone DEFAULT NULL,
    p_timingfacts_clear boolean DEFAULT false,
    p_timingfacts text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderConcessions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderConcession"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "OrderLineID" = CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, "OrderLineID") END,
        "SubscriptionTermID" = CASE WHEN p_subscriptiontermid_clear = true THEN NULL ELSE COALESCE(p_subscriptiontermid, "SubscriptionTermID") END,
        "DeliveryForm" = COALESCE(p_deliveryform, "DeliveryForm"),
        "ReasonCategory" = COALESCE(p_reasoncategory, "ReasonCategory"),
        "Reason" = COALESCE(p_reason, "Reason"),
        "AddedDays" = CASE WHEN p_addeddays_clear = true THEN NULL ELSE COALESCE(p_addeddays, "AddedDays") END,
        "AddedQuantity" = CASE WHEN p_addedquantity_clear = true THEN NULL ELSE COALESCE(p_addedquantity, "AddedQuantity") END,
        "ComputedValue" = COALESCE(p_computedvalue, "ComputedValue"),
        "OrderNetTotal" = CASE WHEN p_ordernettotal_clear = true THEN NULL ELSE COALESCE(p_ordernettotal, "OrderNetTotal") END,
        "CumulativeShare" = CASE WHEN p_cumulativeshare_clear = true THEN NULL ELSE COALESCE(p_cumulativeshare, "CumulativeShare") END,
        "Status" = COALESCE(p_status, "Status"),
        "RequestedByUserID" = COALESCE(p_requestedbyuserid, "RequestedByUserID"),
        "AuthorizedBySalesAuthorityID" = CASE WHEN p_authorizedbysalesauthorityid_clear = true THEN NULL ELSE COALESCE(p_authorizedbysalesauthorityid, "AuthorizedBySalesAuthorityID") END,
        "SalesRuleID" = CASE WHEN p_salesruleid_clear = true THEN NULL ELSE COALESCE(p_salesruleid, "SalesRuleID") END,
        "DecidedByUserID" = CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE COALESCE(p_decidedbyuserid, "DecidedByUserID") END,
        "DecidedAt" = CASE WHEN p_decidedat_clear = true THEN NULL ELSE COALESCE(p_decidedat, "DecidedAt") END,
        "DecisionNotes" = CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE COALESCE(p_decisionnotes, "DecisionNotes") END,
        "PriorPaymentTermsTypeID" = CASE WHEN p_priorpaymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_priorpaymenttermstypeid, "PriorPaymentTermsTypeID") END,
        "NewPaymentTermsTypeID" = CASE WHEN p_newpaymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_newpaymenttermstypeid, "NewPaymentTermsTypeID") END,
        "SignedAmendmentReference" = CASE WHEN p_signedamendmentreference_clear = true THEN NULL ELSE COALESCE(p_signedamendmentreference, "SignedAmendmentReference") END,
        "ReferralProgramID" = CASE WHEN p_referralprogramid_clear = true THEN NULL ELSE COALESCE(p_referralprogramid, "ReferralProgramID") END,
        "PriorStartDate" = CASE WHEN p_priorstartdate_clear = true THEN NULL ELSE COALESCE(p_priorstartdate, "PriorStartDate") END,
        "PriorEndDate" = CASE WHEN p_priorenddate_clear = true THEN NULL ELSE COALESCE(p_priorenddate, "PriorEndDate") END,
        "NewStartDate" = CASE WHEN p_newstartdate_clear = true THEN NULL ELSE COALESCE(p_newstartdate, "NewStartDate") END,
        "NewEndDate" = CASE WHEN p_newenddate_clear = true THEN NULL ELSE COALESCE(p_newenddate, "NewEndDate") END,
        "NewAmount" = CASE WHEN p_newamount_clear = true THEN NULL ELSE COALESCE(p_newamount, "NewAmount") END,
        "AppliesToPaymentScheduleID" = CASE WHEN p_appliestopaymentscheduleid_clear = true THEN NULL ELSE COALESCE(p_appliestopaymentscheduleid, "AppliesToPaymentScheduleID") END,
        "ScheduleReduction" = CASE WHEN p_schedulereduction_clear = true THEN NULL ELSE COALESCE(p_schedulereduction, "ScheduleReduction") END,
        "CreditMemoAmount" = CASE WHEN p_creditmemoamount_clear = true THEN NULL ELSE COALESCE(p_creditmemoamount, "CreditMemoAmount") END,
        "CreditMemoNumber" = CASE WHEN p_creditmemonumber_clear = true THEN NULL ELSE COALESCE(p_creditmemonumber, "CreditMemoNumber") END,
        "RefundRequested" = COALESCE(p_refundrequested, "RefundRequested"),
        "WithdrawnByUserID" = CASE WHEN p_withdrawnbyuserid_clear = true THEN NULL ELSE COALESCE(p_withdrawnbyuserid, "WithdrawnByUserID") END,
        "WithdrawnAt" = CASE WHEN p_withdrawnat_clear = true THEN NULL ELSE COALESCE(p_withdrawnat, "WithdrawnAt") END,
        "TimingFacts" = CASE WHEN p_timingfacts_clear = true THEN NULL ELSE COALESCE(p_timingfacts, "TimingFacts") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderConcessions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderConcession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderConcession" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderConcession'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderConcession"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderConcession"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderConcession" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderConcession" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Headers (OrderHeader)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderHeader"(
    p_id uuid DEFAULT NULL,
    p_ordernumber text DEFAULT NULL,
    p_ordertype text DEFAULT NULL,
    p_orderdate date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid uuid DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid uuid DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid uuid DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid uuid DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid uuid DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid uuid DEFAULT NULL,
    p_totalgross_clear boolean DEFAULT false,
    p_totalgross numeric(18,2) DEFAULT NULL,
    p_amountpaid numeric(18,2) DEFAULT NULL,
    p_balance_clear boolean DEFAULT false,
    p_balance numeric(18,2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_paymentstatus text DEFAULT NULL,
    p_externaldocumentnumber_clear boolean DEFAULT false,
    p_externaldocumentnumber text DEFAULT NULL,
    p_initialpaymenttypeid_clear boolean DEFAULT false,
    p_initialpaymenttypeid uuid DEFAULT NULL,
    p_initialpaymentamount numeric(18,2) DEFAULT NULL,
    p_initialpaymentdetailid_clear boolean DEFAULT false,
    p_initialpaymentdetailid uuid DEFAULT NULL,
    p_postedat_clear boolean DEFAULT false,
    p_postedat timestamp with time zone DEFAULT NULL,
    p_postedbyuserid_clear boolean DEFAULT false,
    p_postedbyuserid uuid DEFAULT NULL,
    p_reversesorderheaderid_clear boolean DEFAULT false,
    p_reversesorderheaderid uuid DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason text DEFAULT NULL,
    p_requesteddeliverydate_clear boolean DEFAULT false,
    p_requesteddeliverydate date DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_confirmedat_clear boolean DEFAULT false,
    p_confirmedat timestamp with time zone DEFAULT NULL,
    p_origin text DEFAULT NULL,
    p_sourcecheckoutwidgetid_clear boolean DEFAULT false,
    p_sourcecheckoutwidgetid uuid DEFAULT NULL,
    p_fulfillmentstatus text DEFAULT NULL,
    p_billtoaddresssnapshot_clear boolean DEFAULT false,
    p_billtoaddresssnapshot text DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot text DEFAULT NULL,
    p_confirmedbyuserid_clear boolean DEFAULT false,
    p_confirmedbyuserid uuid DEFAULT NULL,
    p_ipcountry_clear boolean DEFAULT false,
    p_ipcountry character(2) DEFAULT NULL,
    p_cardissuingcountry_clear boolean DEFAULT false,
    p_cardissuingcountry character(2) DEFAULT NULL,
    p_initialpaymentreceiveddate_clear boolean DEFAULT false,
    p_initialpaymentreceiveddate date DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderHeaders" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderHeader"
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
            "PaymentStatus",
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
            "InitialPaymentReceivedDate"
        )
    VALUES
        (
            v_new_id,
            p_ordernumber,
            COALESCE(p_ordertype, 'Sale'::character varying),
            p_orderdate,
            COALESCE(p_status, 'Draft'::character varying),
            p_companyid,
            CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE p_billtopersonid END,
            CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE p_billtoorganizationid END,
            CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE p_salesrepuserid END,
            CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE p_billtoaddressid END,
            CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE p_shiptoaddressid END,
            CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE p_shiptoorganizationid END,
            CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE p_shiptopersonid END,
            CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE p_paymenttermstypeid END,
            CASE WHEN p_totalgross_clear = true THEN NULL ELSE p_totalgross END,
            COALESCE(p_amountpaid, 0),
            CASE WHEN p_balance_clear = true THEN NULL ELSE p_balance END,
            CASE WHEN p_duedate_clear = true THEN NULL ELSE p_duedate END,
            p_paymentstatus,
            CASE WHEN p_externaldocumentnumber_clear = true THEN NULL ELSE p_externaldocumentnumber END,
            CASE WHEN p_initialpaymenttypeid_clear = true THEN NULL ELSE p_initialpaymenttypeid END,
            COALESCE(p_initialpaymentamount, 0),
            CASE WHEN p_initialpaymentdetailid_clear = true THEN NULL ELSE p_initialpaymentdetailid END,
            CASE WHEN p_postedat_clear = true THEN NULL ELSE p_postedat END,
            CASE WHEN p_postedbyuserid_clear = true THEN NULL ELSE p_postedbyuserid END,
            CASE WHEN p_reversesorderheaderid_clear = true THEN NULL ELSE p_reversesorderheaderid END,
            CASE WHEN p_reversalreason_clear = true THEN NULL ELSE p_reversalreason END,
            CASE WHEN p_requesteddeliverydate_clear = true THEN NULL ELSE p_requesteddeliverydate END,
            CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE p_approvaltaskid END,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_notes_clear = true THEN NULL ELSE p_notes END,
            CASE WHEN p_confirmedat_clear = true THEN NULL ELSE p_confirmedat END,
            COALESCE(p_origin, 'Direct'::character varying),
            CASE WHEN p_sourcecheckoutwidgetid_clear = true THEN NULL ELSE p_sourcecheckoutwidgetid END,
            COALESCE(p_fulfillmentstatus, 'Pending'::character varying),
            CASE WHEN p_billtoaddresssnapshot_clear = true THEN NULL ELSE p_billtoaddresssnapshot END,
            CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE p_shiptoaddresssnapshot END,
            CASE WHEN p_confirmedbyuserid_clear = true THEN NULL ELSE p_confirmedbyuserid END,
            CASE WHEN p_ipcountry_clear = true THEN NULL ELSE p_ipcountry END,
            CASE WHEN p_cardissuingcountry_clear = true THEN NULL ELSE p_cardissuingcountry END,
            CASE WHEN p_initialpaymentreceiveddate_clear = true THEN NULL ELSE p_initialpaymentreceiveddate END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderHeaders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderHeader" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderHeader"(
    p_id uuid,
    p_ordernumber text DEFAULT NULL,
    p_ordertype text DEFAULT NULL,
    p_orderdate date DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid uuid DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid uuid DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid uuid DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid uuid DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid uuid DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid uuid DEFAULT NULL,
    p_totalgross_clear boolean DEFAULT false,
    p_totalgross numeric(18,2) DEFAULT NULL,
    p_amountpaid numeric(18,2) DEFAULT NULL,
    p_balance_clear boolean DEFAULT false,
    p_balance numeric(18,2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_paymentstatus text DEFAULT NULL,
    p_externaldocumentnumber_clear boolean DEFAULT false,
    p_externaldocumentnumber text DEFAULT NULL,
    p_initialpaymenttypeid_clear boolean DEFAULT false,
    p_initialpaymenttypeid uuid DEFAULT NULL,
    p_initialpaymentamount numeric(18,2) DEFAULT NULL,
    p_initialpaymentdetailid_clear boolean DEFAULT false,
    p_initialpaymentdetailid uuid DEFAULT NULL,
    p_postedat_clear boolean DEFAULT false,
    p_postedat timestamp with time zone DEFAULT NULL,
    p_postedbyuserid_clear boolean DEFAULT false,
    p_postedbyuserid uuid DEFAULT NULL,
    p_reversesorderheaderid_clear boolean DEFAULT false,
    p_reversesorderheaderid uuid DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason text DEFAULT NULL,
    p_requesteddeliverydate_clear boolean DEFAULT false,
    p_requesteddeliverydate date DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_confirmedat_clear boolean DEFAULT false,
    p_confirmedat timestamp with time zone DEFAULT NULL,
    p_origin text DEFAULT NULL,
    p_sourcecheckoutwidgetid_clear boolean DEFAULT false,
    p_sourcecheckoutwidgetid uuid DEFAULT NULL,
    p_fulfillmentstatus text DEFAULT NULL,
    p_billtoaddresssnapshot_clear boolean DEFAULT false,
    p_billtoaddresssnapshot text DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot text DEFAULT NULL,
    p_confirmedbyuserid_clear boolean DEFAULT false,
    p_confirmedbyuserid uuid DEFAULT NULL,
    p_ipcountry_clear boolean DEFAULT false,
    p_ipcountry character(2) DEFAULT NULL,
    p_cardissuingcountry_clear boolean DEFAULT false,
    p_cardissuingcountry character(2) DEFAULT NULL,
    p_initialpaymentreceiveddate_clear boolean DEFAULT false,
    p_initialpaymentreceiveddate date DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderHeaders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderHeader"
    SET
        "OrderNumber" = COALESCE(p_ordernumber, "OrderNumber"),
        "OrderType" = COALESCE(p_ordertype, "OrderType"),
        "OrderDate" = COALESCE(p_orderdate, "OrderDate"),
        "Status" = COALESCE(p_status, "Status"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "SalesRepUserID" = CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE COALESCE(p_salesrepuserid, "SalesRepUserID") END,
        "BillToAddressID" = CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE COALESCE(p_billtoaddressid, "BillToAddressID") END,
        "ShipToAddressID" = CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, "ShipToPersonID") END,
        "PaymentTermsTypeID" = CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_paymenttermstypeid, "PaymentTermsTypeID") END,
        "TotalGross" = CASE WHEN p_totalgross_clear = true THEN NULL ELSE COALESCE(p_totalgross, "TotalGross") END,
        "AmountPaid" = COALESCE(p_amountpaid, "AmountPaid"),
        "Balance" = CASE WHEN p_balance_clear = true THEN NULL ELSE COALESCE(p_balance, "Balance") END,
        "DueDate" = CASE WHEN p_duedate_clear = true THEN NULL ELSE COALESCE(p_duedate, "DueDate") END,
        "PaymentStatus" = COALESCE(p_paymentstatus, "PaymentStatus"),
        "ExternalDocumentNumber" = CASE WHEN p_externaldocumentnumber_clear = true THEN NULL ELSE COALESCE(p_externaldocumentnumber, "ExternalDocumentNumber") END,
        "InitialPaymentTypeID" = CASE WHEN p_initialpaymenttypeid_clear = true THEN NULL ELSE COALESCE(p_initialpaymenttypeid, "InitialPaymentTypeID") END,
        "InitialPaymentAmount" = COALESCE(p_initialpaymentamount, "InitialPaymentAmount"),
        "InitialPaymentDetailID" = CASE WHEN p_initialpaymentdetailid_clear = true THEN NULL ELSE COALESCE(p_initialpaymentdetailid, "InitialPaymentDetailID") END,
        "PostedAt" = CASE WHEN p_postedat_clear = true THEN NULL ELSE COALESCE(p_postedat, "PostedAt") END,
        "PostedByUserID" = CASE WHEN p_postedbyuserid_clear = true THEN NULL ELSE COALESCE(p_postedbyuserid, "PostedByUserID") END,
        "ReversesOrderHeaderID" = CASE WHEN p_reversesorderheaderid_clear = true THEN NULL ELSE COALESCE(p_reversesorderheaderid, "ReversesOrderHeaderID") END,
        "ReversalReason" = CASE WHEN p_reversalreason_clear = true THEN NULL ELSE COALESCE(p_reversalreason, "ReversalReason") END,
        "RequestedDeliveryDate" = CASE WHEN p_requesteddeliverydate_clear = true THEN NULL ELSE COALESCE(p_requesteddeliverydate, "RequestedDeliveryDate") END,
        "ApprovalTaskID" = CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE COALESCE(p_approvaltaskid, "ApprovalTaskID") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "ConfirmedAt" = CASE WHEN p_confirmedat_clear = true THEN NULL ELSE COALESCE(p_confirmedat, "ConfirmedAt") END,
        "Origin" = COALESCE(p_origin, "Origin"),
        "SourceCheckoutWidgetID" = CASE WHEN p_sourcecheckoutwidgetid_clear = true THEN NULL ELSE COALESCE(p_sourcecheckoutwidgetid, "SourceCheckoutWidgetID") END,
        "FulfillmentStatus" = COALESCE(p_fulfillmentstatus, "FulfillmentStatus"),
        "BillToAddressSnapshot" = CASE WHEN p_billtoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_billtoaddresssnapshot, "BillToAddressSnapshot") END,
        "ShipToAddressSnapshot" = CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_shiptoaddresssnapshot, "ShipToAddressSnapshot") END,
        "ConfirmedByUserID" = CASE WHEN p_confirmedbyuserid_clear = true THEN NULL ELSE COALESCE(p_confirmedbyuserid, "ConfirmedByUserID") END,
        "IPCountry" = CASE WHEN p_ipcountry_clear = true THEN NULL ELSE COALESCE(p_ipcountry, "IPCountry") END,
        "CardIssuingCountry" = CASE WHEN p_cardissuingcountry_clear = true THEN NULL ELSE COALESCE(p_cardissuingcountry, "CardIssuingCountry") END,
        "InitialPaymentReceivedDate" = CASE WHEN p_initialpaymentreceiveddate_clear = true THEN NULL ELSE COALESCE(p_initialpaymentreceiveddate, "InitialPaymentReceivedDate") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderHeaders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderHeader" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderHeader"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderHeader"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderHeader" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Header Payment Schedules (OrderHeaderPaymentSchedule)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderHeaderPaymentSchedule'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderHeaderPaymentSchedule"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderHeaderPaymentSchedule"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderHeaderPaymentSchedule" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Lines (OrderLine)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderLine"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLine" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLine" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Line Choices (OrderLineChoice)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderLineChoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderLineChoice"(
    p_id uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_groupkey text DEFAULT NULL,
    p_grouplabel text DEFAULT NULL,
    p_optionvalue text DEFAULT NULL,
    p_optionlabel text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineChoices" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderLineChoice"
        (
            "ID",
            "OrderLineID",
            "GroupKey",
            "GroupLabel",
            "OptionValue",
            "OptionLabel"
        )
    VALUES
        (
            v_new_id,
            p_orderlineid,
            p_groupkey,
            p_grouplabel,
            p_optionvalue,
            p_optionlabel
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineChoices"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineChoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineChoice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderLineChoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderLineChoice"(
    p_id uuid,
    p_orderlineid uuid DEFAULT NULL,
    p_groupkey text DEFAULT NULL,
    p_grouplabel text DEFAULT NULL,
    p_optionvalue text DEFAULT NULL,
    p_optionlabel text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineChoices" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderLineChoice"
    SET
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "GroupKey" = COALESCE(p_groupkey, "GroupKey"),
        "GroupLabel" = COALESCE(p_grouplabel, "GroupLabel"),
        "OptionValue" = COALESCE(p_optionvalue, "OptionValue"),
        "OptionLabel" = COALESCE(p_optionlabel, "OptionLabel"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineChoices"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineChoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineChoice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLineChoice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderLineChoice"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderLineChoice"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineChoice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineChoice" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Line Dimensions (OrderLineDimension)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderLineDimension'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderLineDimension"(
    p_id uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_dimensionid uuid DEFAULT NULL,
    p_dimensionvalueid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineDimensions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderLineDimension"
        (
            "ID",
            "OrderLineID",
            "DimensionID",
            "DimensionValueID"
        )
    VALUES
        (
            v_new_id,
            p_orderlineid,
            p_dimensionid,
            p_dimensionvalueid
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineDimensions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineDimension" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineDimension" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderLineDimension'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderLineDimension"(
    p_id uuid,
    p_orderlineid uuid DEFAULT NULL,
    p_dimensionid uuid DEFAULT NULL,
    p_dimensionvalueid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineDimensions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderLineDimension"
    SET
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "DimensionID" = COALESCE(p_dimensionid, "DimensionID"),
        "DimensionValueID" = COALESCE(p_dimensionvalueid, "DimensionValueID"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineDimensions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineDimension" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineDimension" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLineDimension'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderLineDimension"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderLineDimension"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineDimension" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineDimension" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Line Price Components (OrderLinePriceComponent)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderLinePriceComponent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderLinePriceComponent"(
    p_id uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_componenttype text DEFAULT NULL,
    p_label text DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_runningtotal numeric(19,4) DEFAULT NULL,
    p_sourceentityid_clear boolean DEFAULT false,
    p_sourceentityid uuid DEFAULT NULL,
    p_sourcerecordid_clear boolean DEFAULT false,
    p_sourcerecordid text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLinePriceComponents" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderLinePriceComponent"
        (
            "ID",
            "OrderLineID",
            "Sequence",
            "ComponentType",
            "Label",
            "Amount",
            "RunningTotal",
            "SourceEntityID",
            "SourceRecordID"
        )
    VALUES
        (
            v_new_id,
            p_orderlineid,
            p_sequence,
            p_componenttype,
            p_label,
            p_amount,
            p_runningtotal,
            CASE WHEN p_sourceentityid_clear = true THEN NULL ELSE p_sourceentityid END,
            CASE WHEN p_sourcerecordid_clear = true THEN NULL ELSE p_sourcerecordid END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLinePriceComponents"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLinePriceComponent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLinePriceComponent" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderLinePriceComponent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderLinePriceComponent"(
    p_id uuid,
    p_orderlineid uuid DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_componenttype text DEFAULT NULL,
    p_label text DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_runningtotal numeric(19,4) DEFAULT NULL,
    p_sourceentityid_clear boolean DEFAULT false,
    p_sourceentityid uuid DEFAULT NULL,
    p_sourcerecordid_clear boolean DEFAULT false,
    p_sourcerecordid text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLinePriceComponents" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderLinePriceComponent"
    SET
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "ComponentType" = COALESCE(p_componenttype, "ComponentType"),
        "Label" = COALESCE(p_label, "Label"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "RunningTotal" = COALESCE(p_runningtotal, "RunningTotal"),
        "SourceEntityID" = CASE WHEN p_sourceentityid_clear = true THEN NULL ELSE COALESCE(p_sourceentityid, "SourceEntityID") END,
        "SourceRecordID" = CASE WHEN p_sourcerecordid_clear = true THEN NULL ELSE COALESCE(p_sourcerecordid, "SourceRecordID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLinePriceComponents"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLinePriceComponent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLinePriceComponent" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLinePriceComponent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderLinePriceComponent"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderLinePriceComponent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLinePriceComponent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLinePriceComponent" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Line Progress Measurements (OrderLineProgressMeasurement)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderLineProgressMeasurement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderLineProgressMeasurement"(
    p_id uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_measurementdate date DEFAULT NULL,
    p_percentcomplete numeric(7,4) DEFAULT NULL,
    p_methodcode text DEFAULT NULL,
    p_measurenumerator_clear boolean DEFAULT false,
    p_measurenumerator numeric(18,4) DEFAULT NULL,
    p_measuredenominator_clear boolean DEFAULT false,
    p_measuredenominator numeric(18,4) DEFAULT NULL,
    p_attestedbyuserid_clear boolean DEFAULT false,
    p_attestedbyuserid uuid DEFAULT NULL,
    p_sourceentityid_clear boolean DEFAULT false,
    p_sourceentityid uuid DEFAULT NULL,
    p_sourcerecordid_clear boolean DEFAULT false,
    p_sourcerecordid text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_recognizedtodatebefore_clear boolean DEFAULT false,
    p_recognizedtodatebefore numeric(18,2) DEFAULT NULL,
    p_recognizedtodateafter_clear boolean DEFAULT false,
    p_recognizedtodateafter numeric(18,2) DEFAULT NULL,
    p_recognitionamount_clear boolean DEFAULT false,
    p_recognitionamount numeric(18,2) DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_supersedesmeasurementid_clear boolean DEFAULT false,
    p_supersedesmeasurementid uuid DEFAULT NULL,
    p_reversaljournalentryid_clear boolean DEFAULT false,
    p_reversaljournalentryid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineProgressMeasurements" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."OrderLineProgressMeasurement"
        (
            "ID",
            "OrderLineID",
            "MeasurementDate",
            "PercentComplete",
            "MethodCode",
            "MeasureNumerator",
            "MeasureDenominator",
            "AttestedByUserID",
            "SourceEntityID",
            "SourceRecordID",
            "Notes",
            "RecognizedToDateBefore",
            "RecognizedToDateAfter",
            "RecognitionAmount",
            "JournalEntryID",
            "Status",
            "SupersedesMeasurementID",
            "ReversalJournalEntryID"
        )
    VALUES
        (
            v_new_id,
            p_orderlineid,
            p_measurementdate,
            p_percentcomplete,
            p_methodcode,
            CASE WHEN p_measurenumerator_clear = true THEN NULL ELSE p_measurenumerator END,
            CASE WHEN p_measuredenominator_clear = true THEN NULL ELSE p_measuredenominator END,
            CASE WHEN p_attestedbyuserid_clear = true THEN NULL ELSE p_attestedbyuserid END,
            CASE WHEN p_sourceentityid_clear = true THEN NULL ELSE p_sourceentityid END,
            CASE WHEN p_sourcerecordid_clear = true THEN NULL ELSE p_sourcerecordid END,
            CASE WHEN p_notes_clear = true THEN NULL ELSE p_notes END,
            CASE WHEN p_recognizedtodatebefore_clear = true THEN NULL ELSE p_recognizedtodatebefore END,
            CASE WHEN p_recognizedtodateafter_clear = true THEN NULL ELSE p_recognizedtodateafter END,
            CASE WHEN p_recognitionamount_clear = true THEN NULL ELSE p_recognitionamount END,
            CASE WHEN p_journalentryid_clear = true THEN NULL ELSE p_journalentryid END,
            COALESCE(p_status, 'Draft'::character varying),
            CASE WHEN p_supersedesmeasurementid_clear = true THEN NULL ELSE p_supersedesmeasurementid END,
            CASE WHEN p_reversaljournalentryid_clear = true THEN NULL ELSE p_reversaljournalentryid END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineProgressMeasurements"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineProgressMeasurement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderLineProgressMeasurement" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderLineProgressMeasurement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderLineProgressMeasurement"(
    p_id uuid,
    p_orderlineid uuid DEFAULT NULL,
    p_measurementdate date DEFAULT NULL,
    p_percentcomplete numeric(7,4) DEFAULT NULL,
    p_methodcode text DEFAULT NULL,
    p_measurenumerator_clear boolean DEFAULT false,
    p_measurenumerator numeric(18,4) DEFAULT NULL,
    p_measuredenominator_clear boolean DEFAULT false,
    p_measuredenominator numeric(18,4) DEFAULT NULL,
    p_attestedbyuserid_clear boolean DEFAULT false,
    p_attestedbyuserid uuid DEFAULT NULL,
    p_sourceentityid_clear boolean DEFAULT false,
    p_sourceentityid uuid DEFAULT NULL,
    p_sourcerecordid_clear boolean DEFAULT false,
    p_sourcerecordid text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_recognizedtodatebefore_clear boolean DEFAULT false,
    p_recognizedtodatebefore numeric(18,2) DEFAULT NULL,
    p_recognizedtodateafter_clear boolean DEFAULT false,
    p_recognizedtodateafter numeric(18,2) DEFAULT NULL,
    p_recognitionamount_clear boolean DEFAULT false,
    p_recognitionamount numeric(18,2) DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_supersedesmeasurementid_clear boolean DEFAULT false,
    p_supersedesmeasurementid uuid DEFAULT NULL,
    p_reversaljournalentryid_clear boolean DEFAULT false,
    p_reversaljournalentryid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderLineProgressMeasurements" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderLineProgressMeasurement"
    SET
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "MeasurementDate" = COALESCE(p_measurementdate, "MeasurementDate"),
        "PercentComplete" = COALESCE(p_percentcomplete, "PercentComplete"),
        "MethodCode" = COALESCE(p_methodcode, "MethodCode"),
        "MeasureNumerator" = CASE WHEN p_measurenumerator_clear = true THEN NULL ELSE COALESCE(p_measurenumerator, "MeasureNumerator") END,
        "MeasureDenominator" = CASE WHEN p_measuredenominator_clear = true THEN NULL ELSE COALESCE(p_measuredenominator, "MeasureDenominator") END,
        "AttestedByUserID" = CASE WHEN p_attestedbyuserid_clear = true THEN NULL ELSE COALESCE(p_attestedbyuserid, "AttestedByUserID") END,
        "SourceEntityID" = CASE WHEN p_sourceentityid_clear = true THEN NULL ELSE COALESCE(p_sourceentityid, "SourceEntityID") END,
        "SourceRecordID" = CASE WHEN p_sourcerecordid_clear = true THEN NULL ELSE COALESCE(p_sourcerecordid, "SourceRecordID") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "RecognizedToDateBefore" = CASE WHEN p_recognizedtodatebefore_clear = true THEN NULL ELSE COALESCE(p_recognizedtodatebefore, "RecognizedToDateBefore") END,
        "RecognizedToDateAfter" = CASE WHEN p_recognizedtodateafter_clear = true THEN NULL ELSE COALESCE(p_recognizedtodateafter, "RecognizedToDateAfter") END,
        "RecognitionAmount" = CASE WHEN p_recognitionamount_clear = true THEN NULL ELSE COALESCE(p_recognitionamount, "RecognitionAmount") END,
        "JournalEntryID" = CASE WHEN p_journalentryid_clear = true THEN NULL ELSE COALESCE(p_journalentryid, "JournalEntryID") END,
        "Status" = COALESCE(p_status, "Status"),
        "SupersedesMeasurementID" = CASE WHEN p_supersedesmeasurementid_clear = true THEN NULL ELSE COALESCE(p_supersedesmeasurementid, "SupersedesMeasurementID") END,
        "ReversalJournalEntryID" = CASE WHEN p_reversaljournalentryid_clear = true THEN NULL ELSE COALESCE(p_reversaljournalentryid, "ReversalJournalEntryID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderLineProgressMeasurements"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineProgressMeasurement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderLineProgressMeasurement" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLineProgressMeasurement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderLineProgressMeasurement"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderLineProgressMeasurement"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineProgressMeasurement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderLineProgressMeasurement" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Order Sequences (OrderSequence)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateOrderSequence"(
    p_id integer DEFAULT NULL,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderSequences" AS $$
BEGIN
    INSERT INTO __mj_bizappsorders."OrderSequence"
        (
            "ID",
            "NextSequenceNumber"
        )
    VALUES
        (
            p_id,
            COALESCE(p_nextsequencenumber, 1)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateOrderSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateOrderSequence"(
    p_id integer,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwOrderSequences" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."OrderSequence"
    SET
        "NextSequenceNumber" = COALESCE(p_nextsequencenumber, "NextSequenceNumber"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwOrderSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateOrderSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOrderSequence"(
    p_id integer
) RETURNS TABLE("ID" integer) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OrderSequence"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::integer AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOrderSequence" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Outbound Deliveries (OutboundDelivery)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOutboundDelivery'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOutboundDelivery"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OutboundDelivery"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOutboundDelivery" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOutboundDelivery" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Outbound Events (OutboundEvent)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOutboundEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteOutboundEvent"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."OutboundEvent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOutboundEvent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteOutboundEvent" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Details (PaymentDetail)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentDetail'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentDetail"(
    p_id uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_paymenttypeid uuid DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_sourcecustomerpaymentmethodid_clear boolean DEFAULT false,
    p_sourcecustomerpaymentmethodid uuid DEFAULT NULL,
    p_providercustomerref_clear boolean DEFAULT false,
    p_providercustomerref text DEFAULT NULL,
    p_providerinstrumentref_clear boolean DEFAULT false,
    p_providerinstrumentref text DEFAULT NULL,
    p_brand_clear boolean DEFAULT false,
    p_brand text DEFAULT NULL,
    p_last4_clear boolean DEFAULT false,
    p_last4 character(4) DEFAULT NULL,
    p_expirymonth_clear boolean DEFAULT false,
    p_expirymonth integer DEFAULT NULL,
    p_expiryyear_clear boolean DEFAULT false,
    p_expiryyear integer DEFAULT NULL,
    p_holdername_clear boolean DEFAULT false,
    p_holdername text DEFAULT NULL,
    p_bankname_clear boolean DEFAULT false,
    p_bankname text DEFAULT NULL,
    p_routinglast4_clear boolean DEFAULT false,
    p_routinglast4 character(4) DEFAULT NULL,
    p_accountlast4_clear boolean DEFAULT false,
    p_accountlast4 character(4) DEFAULT NULL,
    p_bankaccounttype_clear boolean DEFAULT false,
    p_bankaccounttype text DEFAULT NULL,
    p_referencenumber_clear boolean DEFAULT false,
    p_referencenumber text DEFAULT NULL,
    p_instrumentdate_clear boolean DEFAULT false,
    p_instrumentdate date DEFAULT NULL,
    p_storedvalueaccountid_clear boolean DEFAULT false,
    p_storedvalueaccountid uuid DEFAULT NULL,
    p_sourceorderheaderid_clear boolean DEFAULT false,
    p_sourceorderheaderid uuid DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentDetails" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentDetail"
        (
            "ID",
            "CompanyID",
            "PaymentTypeID",
            "PaymentProviderID",
            "SourceCustomerPaymentMethodID",
            "ProviderCustomerRef",
            "ProviderInstrumentRef",
            "Brand",
            "Last4",
            "ExpiryMonth",
            "ExpiryYear",
            "HolderName",
            "BankName",
            "RoutingLast4",
            "AccountLast4",
            "BankAccountType",
            "ReferenceNumber",
            "InstrumentDate",
            "StoredValueAccountID",
            "SourceOrderHeaderID",
            "Notes"
        )
    VALUES
        (
            v_new_id,
            p_companyid,
            p_paymenttypeid,
            CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE p_paymentproviderid END,
            CASE WHEN p_sourcecustomerpaymentmethodid_clear = true THEN NULL ELSE p_sourcecustomerpaymentmethodid END,
            CASE WHEN p_providercustomerref_clear = true THEN NULL ELSE p_providercustomerref END,
            CASE WHEN p_providerinstrumentref_clear = true THEN NULL ELSE p_providerinstrumentref END,
            CASE WHEN p_brand_clear = true THEN NULL ELSE p_brand END,
            CASE WHEN p_last4_clear = true THEN NULL ELSE p_last4 END,
            CASE WHEN p_expirymonth_clear = true THEN NULL ELSE p_expirymonth END,
            CASE WHEN p_expiryyear_clear = true THEN NULL ELSE p_expiryyear END,
            CASE WHEN p_holdername_clear = true THEN NULL ELSE p_holdername END,
            CASE WHEN p_bankname_clear = true THEN NULL ELSE p_bankname END,
            CASE WHEN p_routinglast4_clear = true THEN NULL ELSE p_routinglast4 END,
            CASE WHEN p_accountlast4_clear = true THEN NULL ELSE p_accountlast4 END,
            CASE WHEN p_bankaccounttype_clear = true THEN NULL ELSE p_bankaccounttype END,
            CASE WHEN p_referencenumber_clear = true THEN NULL ELSE p_referencenumber END,
            CASE WHEN p_instrumentdate_clear = true THEN NULL ELSE p_instrumentdate END,
            CASE WHEN p_storedvalueaccountid_clear = true THEN NULL ELSE p_storedvalueaccountid END,
            CASE WHEN p_sourceorderheaderid_clear = true THEN NULL ELSE p_sourceorderheaderid END,
            CASE WHEN p_notes_clear = true THEN NULL ELSE p_notes END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentDetails"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentDetail" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentDetail" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentDetail'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentDetail"(
    p_id uuid,
    p_companyid uuid DEFAULT NULL,
    p_paymenttypeid uuid DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_sourcecustomerpaymentmethodid_clear boolean DEFAULT false,
    p_sourcecustomerpaymentmethodid uuid DEFAULT NULL,
    p_providercustomerref_clear boolean DEFAULT false,
    p_providercustomerref text DEFAULT NULL,
    p_providerinstrumentref_clear boolean DEFAULT false,
    p_providerinstrumentref text DEFAULT NULL,
    p_brand_clear boolean DEFAULT false,
    p_brand text DEFAULT NULL,
    p_last4_clear boolean DEFAULT false,
    p_last4 character(4) DEFAULT NULL,
    p_expirymonth_clear boolean DEFAULT false,
    p_expirymonth integer DEFAULT NULL,
    p_expiryyear_clear boolean DEFAULT false,
    p_expiryyear integer DEFAULT NULL,
    p_holdername_clear boolean DEFAULT false,
    p_holdername text DEFAULT NULL,
    p_bankname_clear boolean DEFAULT false,
    p_bankname text DEFAULT NULL,
    p_routinglast4_clear boolean DEFAULT false,
    p_routinglast4 character(4) DEFAULT NULL,
    p_accountlast4_clear boolean DEFAULT false,
    p_accountlast4 character(4) DEFAULT NULL,
    p_bankaccounttype_clear boolean DEFAULT false,
    p_bankaccounttype text DEFAULT NULL,
    p_referencenumber_clear boolean DEFAULT false,
    p_referencenumber text DEFAULT NULL,
    p_instrumentdate_clear boolean DEFAULT false,
    p_instrumentdate date DEFAULT NULL,
    p_storedvalueaccountid_clear boolean DEFAULT false,
    p_storedvalueaccountid uuid DEFAULT NULL,
    p_sourceorderheaderid_clear boolean DEFAULT false,
    p_sourceorderheaderid uuid DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentDetails" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentDetail"
    SET
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "PaymentTypeID" = COALESCE(p_paymenttypeid, "PaymentTypeID"),
        "PaymentProviderID" = CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE COALESCE(p_paymentproviderid, "PaymentProviderID") END,
        "SourceCustomerPaymentMethodID" = CASE WHEN p_sourcecustomerpaymentmethodid_clear = true THEN NULL ELSE COALESCE(p_sourcecustomerpaymentmethodid, "SourceCustomerPaymentMethodID") END,
        "ProviderCustomerRef" = CASE WHEN p_providercustomerref_clear = true THEN NULL ELSE COALESCE(p_providercustomerref, "ProviderCustomerRef") END,
        "ProviderInstrumentRef" = CASE WHEN p_providerinstrumentref_clear = true THEN NULL ELSE COALESCE(p_providerinstrumentref, "ProviderInstrumentRef") END,
        "Brand" = CASE WHEN p_brand_clear = true THEN NULL ELSE COALESCE(p_brand, "Brand") END,
        "Last4" = CASE WHEN p_last4_clear = true THEN NULL ELSE COALESCE(p_last4, "Last4") END,
        "ExpiryMonth" = CASE WHEN p_expirymonth_clear = true THEN NULL ELSE COALESCE(p_expirymonth, "ExpiryMonth") END,
        "ExpiryYear" = CASE WHEN p_expiryyear_clear = true THEN NULL ELSE COALESCE(p_expiryyear, "ExpiryYear") END,
        "HolderName" = CASE WHEN p_holdername_clear = true THEN NULL ELSE COALESCE(p_holdername, "HolderName") END,
        "BankName" = CASE WHEN p_bankname_clear = true THEN NULL ELSE COALESCE(p_bankname, "BankName") END,
        "RoutingLast4" = CASE WHEN p_routinglast4_clear = true THEN NULL ELSE COALESCE(p_routinglast4, "RoutingLast4") END,
        "AccountLast4" = CASE WHEN p_accountlast4_clear = true THEN NULL ELSE COALESCE(p_accountlast4, "AccountLast4") END,
        "BankAccountType" = CASE WHEN p_bankaccounttype_clear = true THEN NULL ELSE COALESCE(p_bankaccounttype, "BankAccountType") END,
        "ReferenceNumber" = CASE WHEN p_referencenumber_clear = true THEN NULL ELSE COALESCE(p_referencenumber, "ReferenceNumber") END,
        "InstrumentDate" = CASE WHEN p_instrumentdate_clear = true THEN NULL ELSE COALESCE(p_instrumentdate, "InstrumentDate") END,
        "StoredValueAccountID" = CASE WHEN p_storedvalueaccountid_clear = true THEN NULL ELSE COALESCE(p_storedvalueaccountid, "StoredValueAccountID") END,
        "SourceOrderHeaderID" = CASE WHEN p_sourceorderheaderid_clear = true THEN NULL ELSE COALESCE(p_sourceorderheaderid, "SourceOrderHeaderID") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentDetails"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentDetail" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentDetail" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentDetail'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentDetail"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentDetail"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentDetail" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentDetail" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Headers (PaymentHeader)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentHeader"(
    p_id uuid DEFAULT NULL,
    p_paymentnumber text DEFAULT NULL,
    p_receivingcompanyid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_paymentdate date DEFAULT NULL,
    p_paymenttypeid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_processingfeeamount numeric(18,2) DEFAULT NULL,
    p_netamount_clear boolean DEFAULT false,
    p_netamount numeric(18,2) DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_paymentintentid_clear boolean DEFAULT false,
    p_paymentintentid uuid DEFAULT NULL,
    p_paymentdetailid_clear boolean DEFAULT false,
    p_paymentdetailid uuid DEFAULT NULL,
    p_providerchargeid_clear boolean DEFAULT false,
    p_providerchargeid text DEFAULT NULL,
    p_providerrefundid_clear boolean DEFAULT false,
    p_providerrefundid text DEFAULT NULL,
    p_reversespaymentheaderid_clear boolean DEFAULT false,
    p_reversespaymentheaderid uuid DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_idempotencykey_clear boolean DEFAULT false,
    p_idempotencykey text DEFAULT NULL,
    p_reversalsource_clear boolean DEFAULT false,
    p_reversalsource text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentHeaders" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentHeader"
        (
            "ID",
            "PaymentNumber",
            "ReceivingCompanyID",
            "BillToPersonID",
            "BillToOrganizationID",
            "PaymentDate",
            "PaymentTypeID",
            "Amount",
            "ProcessingFeeAmount",
            "NetAmount",
            "PaymentProviderID",
            "PaymentIntentID",
            "PaymentDetailID",
            "ProviderChargeID",
            "ProviderRefundID",
            "ReversesPaymentHeaderID",
            "ReversalReason",
            "Status",
            "JournalEntryID",
            "Description",
            "Notes",
            "IdempotencyKey",
            "ReversalSource"
        )
    VALUES
        (
            v_new_id,
            p_paymentnumber,
            p_receivingcompanyid,
            CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE p_billtopersonid END,
            CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE p_billtoorganizationid END,
            p_paymentdate,
            p_paymenttypeid,
            p_amount,
            COALESCE(p_processingfeeamount, 0),
            CASE WHEN p_netamount_clear = true THEN NULL ELSE p_netamount END,
            CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE p_paymentproviderid END,
            CASE WHEN p_paymentintentid_clear = true THEN NULL ELSE p_paymentintentid END,
            CASE WHEN p_paymentdetailid_clear = true THEN NULL ELSE p_paymentdetailid END,
            CASE WHEN p_providerchargeid_clear = true THEN NULL ELSE p_providerchargeid END,
            CASE WHEN p_providerrefundid_clear = true THEN NULL ELSE p_providerrefundid END,
            CASE WHEN p_reversespaymentheaderid_clear = true THEN NULL ELSE p_reversespaymentheaderid END,
            CASE WHEN p_reversalreason_clear = true THEN NULL ELSE p_reversalreason END,
            COALESCE(p_status, 'Pending'::character varying),
            CASE WHEN p_journalentryid_clear = true THEN NULL ELSE p_journalentryid END,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_notes_clear = true THEN NULL ELSE p_notes END,
            CASE WHEN p_idempotencykey_clear = true THEN NULL ELSE p_idempotencykey END,
            CASE WHEN p_reversalsource_clear = true THEN NULL ELSE p_reversalsource END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentHeaders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentHeader" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentHeader"(
    p_id uuid,
    p_paymentnumber text DEFAULT NULL,
    p_receivingcompanyid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_paymentdate date DEFAULT NULL,
    p_paymenttypeid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_processingfeeamount numeric(18,2) DEFAULT NULL,
    p_netamount_clear boolean DEFAULT false,
    p_netamount numeric(18,2) DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_paymentintentid_clear boolean DEFAULT false,
    p_paymentintentid uuid DEFAULT NULL,
    p_paymentdetailid_clear boolean DEFAULT false,
    p_paymentdetailid uuid DEFAULT NULL,
    p_providerchargeid_clear boolean DEFAULT false,
    p_providerchargeid text DEFAULT NULL,
    p_providerrefundid_clear boolean DEFAULT false,
    p_providerrefundid text DEFAULT NULL,
    p_reversespaymentheaderid_clear boolean DEFAULT false,
    p_reversespaymentheaderid uuid DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes text DEFAULT NULL,
    p_idempotencykey_clear boolean DEFAULT false,
    p_idempotencykey text DEFAULT NULL,
    p_reversalsource_clear boolean DEFAULT false,
    p_reversalsource text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentHeaders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentHeader"
    SET
        "PaymentNumber" = COALESCE(p_paymentnumber, "PaymentNumber"),
        "ReceivingCompanyID" = COALESCE(p_receivingcompanyid, "ReceivingCompanyID"),
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "PaymentDate" = COALESCE(p_paymentdate, "PaymentDate"),
        "PaymentTypeID" = COALESCE(p_paymenttypeid, "PaymentTypeID"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "ProcessingFeeAmount" = COALESCE(p_processingfeeamount, "ProcessingFeeAmount"),
        "NetAmount" = CASE WHEN p_netamount_clear = true THEN NULL ELSE COALESCE(p_netamount, "NetAmount") END,
        "PaymentProviderID" = CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE COALESCE(p_paymentproviderid, "PaymentProviderID") END,
        "PaymentIntentID" = CASE WHEN p_paymentintentid_clear = true THEN NULL ELSE COALESCE(p_paymentintentid, "PaymentIntentID") END,
        "PaymentDetailID" = CASE WHEN p_paymentdetailid_clear = true THEN NULL ELSE COALESCE(p_paymentdetailid, "PaymentDetailID") END,
        "ProviderChargeID" = CASE WHEN p_providerchargeid_clear = true THEN NULL ELSE COALESCE(p_providerchargeid, "ProviderChargeID") END,
        "ProviderRefundID" = CASE WHEN p_providerrefundid_clear = true THEN NULL ELSE COALESCE(p_providerrefundid, "ProviderRefundID") END,
        "ReversesPaymentHeaderID" = CASE WHEN p_reversespaymentheaderid_clear = true THEN NULL ELSE COALESCE(p_reversespaymentheaderid, "ReversesPaymentHeaderID") END,
        "ReversalReason" = CASE WHEN p_reversalreason_clear = true THEN NULL ELSE COALESCE(p_reversalreason, "ReversalReason") END,
        "Status" = COALESCE(p_status, "Status"),
        "JournalEntryID" = CASE WHEN p_journalentryid_clear = true THEN NULL ELSE COALESCE(p_journalentryid, "JournalEntryID") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "IdempotencyKey" = CASE WHEN p_idempotencykey_clear = true THEN NULL ELSE COALESCE(p_idempotencykey, "IdempotencyKey") END,
        "ReversalSource" = CASE WHEN p_reversalsource_clear = true THEN NULL ELSE COALESCE(p_reversalsource, "ReversalSource") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentHeaders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentHeader" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentHeader"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentHeader"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentHeader" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentHeader" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Intents (PaymentIntent)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentIntent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentIntent"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providerintentid text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_providereventid_clear boolean DEFAULT false,
    p_providereventid text DEFAULT NULL,
    p_lasteventat_clear boolean DEFAULT false,
    p_lasteventat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentIntents" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentIntent"
        (
            "ID",
            "PaymentProviderID",
            "ProviderIntentID",
            "Status",
            "Amount",
            "OrderHeaderID",
            "BillToPersonID",
            "BillToOrganizationID",
            "ProviderEventID",
            "LastEventAt"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            p_providerintentid,
            p_status,
            p_amount,
            CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE p_orderheaderid END,
            CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE p_billtopersonid END,
            CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE p_billtoorganizationid END,
            CASE WHEN p_providereventid_clear = true THEN NULL ELSE p_providereventid END,
            CASE WHEN p_lasteventat_clear = true THEN NULL ELSE p_lasteventat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentIntents"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentIntent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentIntent" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentIntent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentIntent"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providerintentid text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid uuid DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid uuid DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid uuid DEFAULT NULL,
    p_providereventid_clear boolean DEFAULT false,
    p_providereventid text DEFAULT NULL,
    p_lasteventat_clear boolean DEFAULT false,
    p_lasteventat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentIntents" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentIntent"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "ProviderIntentID" = COALESCE(p_providerintentid, "ProviderIntentID"),
        "Status" = COALESCE(p_status, "Status"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "OrderHeaderID" = CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE COALESCE(p_orderheaderid, "OrderHeaderID") END,
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "ProviderEventID" = CASE WHEN p_providereventid_clear = true THEN NULL ELSE COALESCE(p_providereventid, "ProviderEventID") END,
        "LastEventAt" = CASE WHEN p_lasteventat_clear = true THEN NULL ELSE COALESCE(p_lasteventat, "LastEventAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentIntents"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentIntent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentIntent" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentIntent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentIntent"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentIntent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentIntent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentIntent" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Lines (PaymentLine)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentLine"(
    p_id uuid DEFAULT NULL,
    p_paymentheaderid uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_allocatedat timestamp with time zone DEFAULT NULL,
    p_allocatedbyuserid_clear boolean DEFAULT false,
    p_allocatedbyuserid uuid DEFAULT NULL,
    p_bookedat_clear boolean DEFAULT false,
    p_bookedat timestamp with time zone DEFAULT NULL,
    p_orderheaderpaymentscheduleid_clear boolean DEFAULT false,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentLines" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentLine"
        (
            "ID",
            "PaymentHeaderID",
            "OrderHeaderID",
            "OrderLineID",
            "Amount",
            "AllocatedAt",
            "AllocatedByUserID",
            "BookedAt",
            "OrderHeaderPaymentScheduleID"
        )
    VALUES
        (
            v_new_id,
            p_paymentheaderid,
            p_orderheaderid,
            CASE WHEN p_orderlineid_clear = true THEN NULL ELSE p_orderlineid END,
            p_amount,
            p_allocatedat,
            CASE WHEN p_allocatedbyuserid_clear = true THEN NULL ELSE p_allocatedbyuserid END,
            CASE WHEN p_bookedat_clear = true THEN NULL ELSE p_bookedat END,
            CASE WHEN p_orderheaderpaymentscheduleid_clear = true THEN NULL ELSE p_orderheaderpaymentscheduleid END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentLines"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentLine" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentLine" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentLine"(
    p_id uuid,
    p_paymentheaderid uuid DEFAULT NULL,
    p_orderheaderid uuid DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_allocatedat timestamp with time zone DEFAULT NULL,
    p_allocatedbyuserid_clear boolean DEFAULT false,
    p_allocatedbyuserid uuid DEFAULT NULL,
    p_bookedat_clear boolean DEFAULT false,
    p_bookedat timestamp with time zone DEFAULT NULL,
    p_orderheaderpaymentscheduleid_clear boolean DEFAULT false,
    p_orderheaderpaymentscheduleid uuid DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentLines" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentLine"
    SET
        "PaymentHeaderID" = COALESCE(p_paymentheaderid, "PaymentHeaderID"),
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "OrderLineID" = CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, "OrderLineID") END,
        "Amount" = COALESCE(p_amount, "Amount"),
        "AllocatedAt" = COALESCE(p_allocatedat, "AllocatedAt"),
        "AllocatedByUserID" = CASE WHEN p_allocatedbyuserid_clear = true THEN NULL ELSE COALESCE(p_allocatedbyuserid, "AllocatedByUserID") END,
        "BookedAt" = CASE WHEN p_bookedat_clear = true THEN NULL ELSE COALESCE(p_bookedat, "BookedAt") END,
        "OrderHeaderPaymentScheduleID" = CASE WHEN p_orderheaderpaymentscheduleid_clear = true THEN NULL ELSE COALESCE(p_orderheaderpaymentscheduleid, "OrderHeaderPaymentScheduleID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentLines"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentLine" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentLine" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentLine"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentLine" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentLine" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Providers (PaymentProvider)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentProvider"(
    p_id uuid DEFAULT NULL,
    p_paymentprovidertypeid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_credentialsref_clear boolean DEFAULT false,
    p_credentialsref text DEFAULT NULL,
    p_islivemode boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_companyintegrationid_clear boolean DEFAULT false,
    p_companyintegrationid uuid DEFAULT NULL,
    p_billssubscriptions boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviders" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentProvider"
        (
            "ID",
            "PaymentProviderTypeID",
            "CompanyID",
            "Name",
            "CredentialsRef",
            "IsLiveMode",
            "IsActive",
            "CompanyIntegrationID",
            "BillsSubscriptions"
        )
    VALUES
        (
            v_new_id,
            p_paymentprovidertypeid,
            p_companyid,
            p_name,
            CASE WHEN p_credentialsref_clear = true THEN NULL ELSE p_credentialsref END,
            COALESCE(p_islivemode, false),
            COALESCE(p_isactive, true),
            CASE WHEN p_companyintegrationid_clear = true THEN NULL ELSE p_companyintegrationid END,
            COALESCE(p_billssubscriptions, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProvider" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProvider" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentProvider"(
    p_id uuid,
    p_paymentprovidertypeid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_credentialsref_clear boolean DEFAULT false,
    p_credentialsref text DEFAULT NULL,
    p_islivemode boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_companyintegrationid_clear boolean DEFAULT false,
    p_companyintegrationid uuid DEFAULT NULL,
    p_billssubscriptions boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentProvider"
    SET
        "PaymentProviderTypeID" = COALESCE(p_paymentprovidertypeid, "PaymentProviderTypeID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Name" = COALESCE(p_name, "Name"),
        "CredentialsRef" = CASE WHEN p_credentialsref_clear = true THEN NULL ELSE COALESCE(p_credentialsref, "CredentialsRef") END,
        "IsLiveMode" = COALESCE(p_islivemode, "IsLiveMode"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "CompanyIntegrationID" = CASE WHEN p_companyintegrationid_clear = true THEN NULL ELSE COALESCE(p_companyintegrationid, "CompanyIntegrationID") END,
        "BillsSubscriptions" = COALESCE(p_billssubscriptions, "BillsSubscriptions"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProvider" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProvider" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentProvider"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentProvider"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProvider" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProvider" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Provider Prices (PaymentProviderPrice)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentProviderPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentProviderPrice"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providerpriceid text DEFAULT NULL,
    p_productid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_usefornewsubscriptions boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderPrices" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentProviderPrice"
        (
            "ID",
            "PaymentProviderID",
            "ProviderPriceID",
            "ProductID",
            "Description",
            "IsActive",
            "UseForNewSubscriptions"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            p_providerpriceid,
            p_productid,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_isactive, true),
            COALESCE(p_usefornewsubscriptions, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderPrices"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderPrice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentProviderPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentProviderPrice"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providerpriceid text DEFAULT NULL,
    p_productid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_usefornewsubscriptions boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderPrices" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentProviderPrice"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "ProviderPriceID" = COALESCE(p_providerpriceid, "ProviderPriceID"),
        "ProductID" = COALESCE(p_productid, "ProductID"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "UseForNewSubscriptions" = COALESCE(p_usefornewsubscriptions, "UseForNewSubscriptions"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderPrices"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderPrice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentProviderPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentProviderPrice"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentProviderPrice"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderPrice" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Provider Sync States (PaymentProviderSyncState)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentProviderSyncState'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentProviderSyncState"(
    p_id uuid DEFAULT NULL,
    p_paymentproviderid uuid DEFAULT NULL,
    p_objectname text DEFAULT NULL,
    p_watermark_clear boolean DEFAULT false,
    p_watermark text DEFAULT NULL,
    p_lastpolledat_clear boolean DEFAULT false,
    p_lastpolledat timestamp with time zone DEFAULT NULL,
    p_lastsucceededat_clear boolean DEFAULT false,
    p_lastsucceededat timestamp with time zone DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderSyncStates" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentProviderSyncState"
        (
            "ID",
            "PaymentProviderID",
            "ObjectName",
            "Watermark",
            "LastPolledAt",
            "LastSucceededAt",
            "LastError"
        )
    VALUES
        (
            v_new_id,
            p_paymentproviderid,
            p_objectname,
            CASE WHEN p_watermark_clear = true THEN NULL ELSE p_watermark END,
            CASE WHEN p_lastpolledat_clear = true THEN NULL ELSE p_lastpolledat END,
            CASE WHEN p_lastsucceededat_clear = true THEN NULL ELSE p_lastsucceededat END,
            CASE WHEN p_lasterror_clear = true THEN NULL ELSE p_lasterror END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderSyncStates"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderSyncState" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderSyncState" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentProviderSyncState'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentProviderSyncState"(
    p_id uuid,
    p_paymentproviderid uuid DEFAULT NULL,
    p_objectname text DEFAULT NULL,
    p_watermark_clear boolean DEFAULT false,
    p_watermark text DEFAULT NULL,
    p_lastpolledat_clear boolean DEFAULT false,
    p_lastpolledat timestamp with time zone DEFAULT NULL,
    p_lastsucceededat_clear boolean DEFAULT false,
    p_lastsucceededat timestamp with time zone DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderSyncStates" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentProviderSyncState"
    SET
        "PaymentProviderID" = COALESCE(p_paymentproviderid, "PaymentProviderID"),
        "ObjectName" = COALESCE(p_objectname, "ObjectName"),
        "Watermark" = CASE WHEN p_watermark_clear = true THEN NULL ELSE COALESCE(p_watermark, "Watermark") END,
        "LastPolledAt" = CASE WHEN p_lastpolledat_clear = true THEN NULL ELSE COALESCE(p_lastpolledat, "LastPolledAt") END,
        "LastSucceededAt" = CASE WHEN p_lastsucceededat_clear = true THEN NULL ELSE COALESCE(p_lastsucceededat, "LastSucceededAt") END,
        "LastError" = CASE WHEN p_lasterror_clear = true THEN NULL ELSE COALESCE(p_lasterror, "LastError") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderSyncStates"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderSyncState" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderSyncState" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentProviderSyncState'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentProviderSyncState"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentProviderSyncState"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderSyncState" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderSyncState" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Provider Types (PaymentProviderType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentProviderType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentProviderType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass_clear boolean DEFAULT false,
    p_driverclass text DEFAULT NULL,
    p_supportstokenization boolean DEFAULT NULL,
    p_supportsrefund boolean DEFAULT NULL,
    p_supportswebhooks boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_supportssubscriptionbilling boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentProviderType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "DriverClass" = CASE WHEN p_driverclass_clear = true THEN NULL ELSE COALESCE(p_driverclass, "DriverClass") END,
        "SupportsTokenization" = COALESCE(p_supportstokenization, "SupportsTokenization"),
        "SupportsRefund" = COALESCE(p_supportsrefund, "SupportsRefund"),
        "SupportsWebhooks" = COALESCE(p_supportswebhooks, "SupportsWebhooks"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "SupportsSubscriptionBilling" = COALESCE(p_supportssubscriptionbilling, "SupportsSubscriptionBilling"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentProviderType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentProviderType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentProviderType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentProviderType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentProviderType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Sequences (PaymentSequence)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentSequence"(
    p_id integer DEFAULT NULL,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentSequences" AS $$
BEGIN
    INSERT INTO __mj_bizappsorders."PaymentSequence"
        (
            "ID",
            "NextSequenceNumber"
        )
    VALUES
        (
            p_id,
            COALESCE(p_nextsequencenumber, 1)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentSequence"(
    p_id integer,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentSequences" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentSequence"
    SET
        "NextSequenceNumber" = COALESCE(p_nextsequencenumber, "NextSequenceNumber"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentSequence"(
    p_id integer
) RETURNS TABLE("ID" integer) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentSequence"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::integer AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentSequence" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Terms Types (PaymentTermsType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentTermsType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentTermsType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_netdays integer DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentTermsTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentTermsType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "NetDays" = COALESCE(p_netdays, "NetDays"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentTermsTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentTermsType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentTermsType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentTermsType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentTermsType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentTermsType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentTermsType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentTermsType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Types (PaymentType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePaymentType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePaymentType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isreversal boolean DEFAULT NULL,
    p_requiresprovider boolean DEFAULT NULL,
    p_requiresinstrument boolean DEFAULT NULL,
    p_requiresreference boolean DEFAULT NULL,
    p_detailextensionentity_clear boolean DEFAULT false,
    p_detailextensionentity text DEFAULT NULL,
    p_bookprocessingfeeinline boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PaymentType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "IsReversal" = COALESCE(p_isreversal, "IsReversal"),
        "RequiresProvider" = COALESCE(p_requiresprovider, "RequiresProvider"),
        "RequiresInstrument" = COALESCE(p_requiresinstrument, "RequiresInstrument"),
        "RequiresReference" = COALESCE(p_requiresreference, "RequiresReference"),
        "DetailExtensionEntity" = CASE WHEN p_detailextensionentity_clear = true THEN NULL ELSE COALESCE(p_detailextensionentity, "DetailExtensionEntity") END,
        "BookProcessingFeeInline" = COALESCE(p_bookprocessingfeeinline, "BookProcessingFeeInline"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePaymentType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Webhook Deliveries (PaymentWebhookDelivery)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePaymentWebhookDelivery'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePaymentWebhookDelivery"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PaymentWebhookDelivery"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentWebhookDelivery" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePaymentWebhookDelivery" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Price Lists (PriceList)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePriceList'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePriceList"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom date DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto date DEFAULT NULL,
    p_status text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceLists" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PriceList"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "EffectiveFrom",
            "EffectiveTo",
            "Status"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE p_effectivefrom END,
            CASE WHEN p_effectiveto_clear = true THEN NULL ELSE p_effectiveto END,
            COALESCE(p_status, 'Active'::character varying)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceLists"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceList" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceList" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePriceList'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePriceList"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom date DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto date DEFAULT NULL,
    p_status text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceLists" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PriceList"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "EffectiveFrom" = CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE COALESCE(p_effectivefrom, "EffectiveFrom") END,
        "EffectiveTo" = CASE WHEN p_effectiveto_clear = true THEN NULL ELSE COALESCE(p_effectiveto, "EffectiveTo") END,
        "Status" = COALESCE(p_status, "Status"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceLists"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceList" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceList" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePriceList'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePriceList"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PriceList"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceList" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceList" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Price List Assignments (PriceListAssignment)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePriceListAssignment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePriceListAssignment"(
    p_id uuid DEFAULT NULL,
    p_pricelistid uuid DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_priority integer DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceListAssignments" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PriceListAssignment"
        (
            "ID",
            "PriceListID",
            "OrganizationID",
            "PersonID",
            "Priority",
            "StartedAt",
            "EndedAt",
            "Status",
            "Comments"
        )
    VALUES
        (
            v_new_id,
            p_pricelistid,
            CASE WHEN p_organizationid_clear = true THEN NULL ELSE p_organizationid END,
            CASE WHEN p_personid_clear = true THEN NULL ELSE p_personid END,
            COALESCE(p_priority, 0),
            CASE WHEN p_startedat_clear = true THEN NULL ELSE p_startedat END,
            CASE WHEN p_endedat_clear = true THEN NULL ELSE p_endedat END,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_comments_clear = true THEN NULL ELSE p_comments END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceListAssignments"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceListAssignment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceListAssignment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePriceListAssignment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePriceListAssignment"(
    p_id uuid,
    p_pricelistid uuid DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid uuid DEFAULT NULL,
    p_personid_clear boolean DEFAULT false,
    p_personid uuid DEFAULT NULL,
    p_priority integer DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat timestamp with time zone DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceListAssignments" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PriceListAssignment"
    SET
        "PriceListID" = COALESCE(p_pricelistid, "PriceListID"),
        "OrganizationID" = CASE WHEN p_organizationid_clear = true THEN NULL ELSE COALESCE(p_organizationid, "OrganizationID") END,
        "PersonID" = CASE WHEN p_personid_clear = true THEN NULL ELSE COALESCE(p_personid, "PersonID") END,
        "Priority" = COALESCE(p_priority, "Priority"),
        "StartedAt" = CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, "StartedAt") END,
        "EndedAt" = CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, "EndedAt") END,
        "Status" = COALESCE(p_status, "Status"),
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceListAssignments"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceListAssignment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceListAssignment" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePriceListAssignment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePriceListAssignment"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PriceListAssignment"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceListAssignment" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceListAssignment" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Price Tiers (PriceTier)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePriceTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePriceTier"(
    p_id uuid DEFAULT NULL,
    p_productpriceid uuid DEFAULT NULL,
    p_minquantity numeric(18,4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity numeric(18,4) DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_sortorder integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceTiers" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PriceTier"
        (
            "ID",
            "ProductPriceID",
            "MinQuantity",
            "MaxQuantity",
            "Amount",
            "SortOrder"
        )
    VALUES
        (
            v_new_id,
            p_productpriceid,
            p_minquantity,
            CASE WHEN p_maxquantity_clear = true THEN NULL ELSE p_maxquantity END,
            p_amount,
            COALESCE(p_sortorder, 0)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceTiers"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePriceTier" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePriceTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePriceTier"(
    p_id uuid,
    p_productpriceid uuid DEFAULT NULL,
    p_minquantity numeric(18,4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity numeric(18,4) DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_sortorder integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPriceTiers" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PriceTier"
    SET
        "ProductPriceID" = COALESCE(p_productpriceid, "ProductPriceID"),
        "MinQuantity" = COALESCE(p_minquantity, "MinQuantity"),
        "MaxQuantity" = CASE WHEN p_maxquantity_clear = true THEN NULL ELSE COALESCE(p_maxquantity, "MaxQuantity") END,
        "Amount" = COALESCE(p_amount, "Amount"),
        "SortOrder" = COALESCE(p_sortorder, "SortOrder"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPriceTiers"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePriceTier" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePriceTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePriceTier"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PriceTier"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePriceTier" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Products (Product)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProduct"(
    p_id uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_sku_clear boolean DEFAULT false,
    p_sku text DEFAULT NULL,
    p_producttypeid uuid DEFAULT NULL,
    p_productcategoryid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_successorproductid_clear boolean DEFAULT false,
    p_successorproductid uuid DEFAULT NULL,
    p_availablefrom_clear boolean DEFAULT false,
    p_availablefrom date DEFAULT NULL,
    p_availableto_clear boolean DEFAULT false,
    p_availableto date DEFAULT NULL,
    p_revenuerecognitiontypeid uuid DEFAULT NULL,
    p_standalonesellingprice_clear boolean DEFAULT false,
    p_standalonesellingprice numeric(19,4) DEFAULT NULL,
    p_subscriptiontypeid_clear boolean DEFAULT false,
    p_subscriptiontypeid uuid DEFAULT NULL,
    p_istaxable_clear boolean DEFAULT false,
    p_istaxable boolean DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory text DEFAULT NULL,
    p_entitlementgranttiming_clear boolean DEFAULT false,
    p_entitlementgranttiming text DEFAULT NULL,
    p_entitlementquantitymode_clear boolean DEFAULT false,
    p_entitlementquantitymode text DEFAULT NULL,
    p_entitlementvaliditymode_clear boolean DEFAULT false,
    p_entitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_maxquantityperline_clear boolean DEFAULT false,
    p_maxquantityperline numeric(18,4) DEFAULT NULL,
    p_subscriptionfamilyid_clear boolean DEFAULT false,
    p_subscriptionfamilyid uuid DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL,
    p_issellablenew boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProducts" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."Product"
        (
            "ID",
            "Name",
            "SKU",
            "ProductTypeID",
            "ProductCategoryID",
            "CompanyID",
            "Status",
            "SuccessorProductID",
            "AvailableFrom",
            "AvailableTo",
            "RevenueRecognitionTypeID",
            "StandaloneSellingPrice",
            "SubscriptionTypeID",
            "IsTaxable",
            "Description",
            "TaxCategory",
            "EntitlementGrantTiming",
            "EntitlementQuantityMode",
            "EntitlementValidityMode",
            "PricingDriverClass",
            "MaxQuantityPerLine",
            "SubscriptionFamilyID",
            "RenewalIncreasePercent",
            "RequiresSaleApproval",
            "IsSellableNew"
        )
    VALUES
        (
            v_new_id,
            p_name,
            CASE WHEN p_sku_clear = true THEN NULL ELSE p_sku END,
            p_producttypeid,
            p_productcategoryid,
            p_companyid,
            COALESCE(p_status, 'Draft'::character varying),
            CASE WHEN p_successorproductid_clear = true THEN NULL ELSE p_successorproductid END,
            CASE WHEN p_availablefrom_clear = true THEN NULL ELSE p_availablefrom END,
            CASE WHEN p_availableto_clear = true THEN NULL ELSE p_availableto END,
            p_revenuerecognitiontypeid,
            CASE WHEN p_standalonesellingprice_clear = true THEN NULL ELSE p_standalonesellingprice END,
            CASE WHEN p_subscriptiontypeid_clear = true THEN NULL ELSE p_subscriptiontypeid END,
            CASE WHEN p_istaxable_clear = true THEN NULL ELSE p_istaxable END,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_taxcategory_clear = true THEN NULL ELSE p_taxcategory END,
            CASE WHEN p_entitlementgranttiming_clear = true THEN NULL ELSE p_entitlementgranttiming END,
            CASE WHEN p_entitlementquantitymode_clear = true THEN NULL ELSE p_entitlementquantitymode END,
            CASE WHEN p_entitlementvaliditymode_clear = true THEN NULL ELSE p_entitlementvaliditymode END,
            CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE p_pricingdriverclass END,
            CASE WHEN p_maxquantityperline_clear = true THEN NULL ELSE p_maxquantityperline END,
            CASE WHEN p_subscriptionfamilyid_clear = true THEN NULL ELSE p_subscriptionfamilyid END,
            CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE p_renewalincreasepercent END,
            CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE p_requiressaleapproval END,
            COALESCE(p_issellablenew, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProducts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProduct" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProduct"(
    p_id uuid,
    p_name text DEFAULT NULL,
    p_sku_clear boolean DEFAULT false,
    p_sku text DEFAULT NULL,
    p_producttypeid uuid DEFAULT NULL,
    p_productcategoryid uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_successorproductid_clear boolean DEFAULT false,
    p_successorproductid uuid DEFAULT NULL,
    p_availablefrom_clear boolean DEFAULT false,
    p_availablefrom date DEFAULT NULL,
    p_availableto_clear boolean DEFAULT false,
    p_availableto date DEFAULT NULL,
    p_revenuerecognitiontypeid uuid DEFAULT NULL,
    p_standalonesellingprice_clear boolean DEFAULT false,
    p_standalonesellingprice numeric(19,4) DEFAULT NULL,
    p_subscriptiontypeid_clear boolean DEFAULT false,
    p_subscriptiontypeid uuid DEFAULT NULL,
    p_istaxable_clear boolean DEFAULT false,
    p_istaxable boolean DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory text DEFAULT NULL,
    p_entitlementgranttiming_clear boolean DEFAULT false,
    p_entitlementgranttiming text DEFAULT NULL,
    p_entitlementquantitymode_clear boolean DEFAULT false,
    p_entitlementquantitymode text DEFAULT NULL,
    p_entitlementvaliditymode_clear boolean DEFAULT false,
    p_entitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_maxquantityperline_clear boolean DEFAULT false,
    p_maxquantityperline numeric(18,4) DEFAULT NULL,
    p_subscriptionfamilyid_clear boolean DEFAULT false,
    p_subscriptionfamilyid uuid DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL,
    p_issellablenew boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProducts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."Product"
    SET
        "Name" = COALESCE(p_name, "Name"),
        "SKU" = CASE WHEN p_sku_clear = true THEN NULL ELSE COALESCE(p_sku, "SKU") END,
        "ProductTypeID" = COALESCE(p_producttypeid, "ProductTypeID"),
        "ProductCategoryID" = COALESCE(p_productcategoryid, "ProductCategoryID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Status" = COALESCE(p_status, "Status"),
        "SuccessorProductID" = CASE WHEN p_successorproductid_clear = true THEN NULL ELSE COALESCE(p_successorproductid, "SuccessorProductID") END,
        "AvailableFrom" = CASE WHEN p_availablefrom_clear = true THEN NULL ELSE COALESCE(p_availablefrom, "AvailableFrom") END,
        "AvailableTo" = CASE WHEN p_availableto_clear = true THEN NULL ELSE COALESCE(p_availableto, "AvailableTo") END,
        "RevenueRecognitionTypeID" = COALESCE(p_revenuerecognitiontypeid, "RevenueRecognitionTypeID"),
        "StandaloneSellingPrice" = CASE WHEN p_standalonesellingprice_clear = true THEN NULL ELSE COALESCE(p_standalonesellingprice, "StandaloneSellingPrice") END,
        "SubscriptionTypeID" = CASE WHEN p_subscriptiontypeid_clear = true THEN NULL ELSE COALESCE(p_subscriptiontypeid, "SubscriptionTypeID") END,
        "IsTaxable" = CASE WHEN p_istaxable_clear = true THEN NULL ELSE COALESCE(p_istaxable, "IsTaxable") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "TaxCategory" = CASE WHEN p_taxcategory_clear = true THEN NULL ELSE COALESCE(p_taxcategory, "TaxCategory") END,
        "EntitlementGrantTiming" = CASE WHEN p_entitlementgranttiming_clear = true THEN NULL ELSE COALESCE(p_entitlementgranttiming, "EntitlementGrantTiming") END,
        "EntitlementQuantityMode" = CASE WHEN p_entitlementquantitymode_clear = true THEN NULL ELSE COALESCE(p_entitlementquantitymode, "EntitlementQuantityMode") END,
        "EntitlementValidityMode" = CASE WHEN p_entitlementvaliditymode_clear = true THEN NULL ELSE COALESCE(p_entitlementvaliditymode, "EntitlementValidityMode") END,
        "PricingDriverClass" = CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, "PricingDriverClass") END,
        "MaxQuantityPerLine" = CASE WHEN p_maxquantityperline_clear = true THEN NULL ELSE COALESCE(p_maxquantityperline, "MaxQuantityPerLine") END,
        "SubscriptionFamilyID" = CASE WHEN p_subscriptionfamilyid_clear = true THEN NULL ELSE COALESCE(p_subscriptionfamilyid, "SubscriptionFamilyID") END,
        "RenewalIncreasePercent" = CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, "RenewalIncreasePercent") END,
        "RequiresSaleApproval" = CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE COALESCE(p_requiressaleapproval, "RequiresSaleApproval") END,
        "IsSellableNew" = COALESCE(p_issellablenew, "IsSellableNew"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProducts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProduct" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProduct"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."Product"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProduct" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProduct" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Bundle Items (ProductBundleItem)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProductBundleItem'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProductBundleItem"(
    p_id uuid DEFAULT NULL,
    p_bundleproductid uuid DEFAULT NULL,
    p_componentproductid uuid DEFAULT NULL,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_pricingmode text DEFAULT NULL,
    p_sortorder integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductBundleItems" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ProductBundleItem"
        (
            "ID",
            "BundleProductID",
            "ComponentProductID",
            "Quantity",
            "PricingMode",
            "SortOrder"
        )
    VALUES
        (
            v_new_id,
            p_bundleproductid,
            p_componentproductid,
            COALESCE(p_quantity, 1),
            COALESCE(p_pricingmode, 'Bundled'::character varying),
            COALESCE(p_sortorder, 0)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductBundleItems"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductBundleItem" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductBundleItem" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProductBundleItem'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProductBundleItem"(
    p_id uuid,
    p_bundleproductid uuid DEFAULT NULL,
    p_componentproductid uuid DEFAULT NULL,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_pricingmode text DEFAULT NULL,
    p_sortorder integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductBundleItems" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ProductBundleItem"
    SET
        "BundleProductID" = COALESCE(p_bundleproductid, "BundleProductID"),
        "ComponentProductID" = COALESCE(p_componentproductid, "ComponentProductID"),
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "PricingMode" = COALESCE(p_pricingmode, "PricingMode"),
        "SortOrder" = COALESCE(p_sortorder, "SortOrder"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductBundleItems"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductBundleItem" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductBundleItem" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProductBundleItem'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProductBundleItem"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ProductBundleItem"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductBundleItem" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductBundleItem" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Categories (ProductCategory)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProductCategory'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProductCategory"(
    p_id uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_code_clear boolean DEFAULT false,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_parentproductcategoryid_clear boolean DEFAULT false,
    p_parentproductcategoryid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_defaultistaxable_clear boolean DEFAULT false,
    p_defaultistaxable boolean DEFAULT NULL,
    p_defaulttaxcategory_clear boolean DEFAULT false,
    p_defaulttaxcategory text DEFAULT NULL,
    p_defaultentitlementgranttiming_clear boolean DEFAULT false,
    p_defaultentitlementgranttiming text DEFAULT NULL,
    p_defaultentitlementquantitymode_clear boolean DEFAULT false,
    p_defaultentitlementquantitymode text DEFAULT NULL,
    p_defaultentitlementvaliditymode_clear boolean DEFAULT false,
    p_defaultentitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductCategories" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ProductCategory"
        (
            "ID",
            "CompanyID",
            "Code",
            "Name",
            "ParentProductCategoryID",
            "Description",
            "IsActive",
            "DefaultIsTaxable",
            "DefaultTaxCategory",
            "DefaultEntitlementGrantTiming",
            "DefaultEntitlementQuantityMode",
            "DefaultEntitlementValidityMode",
            "PricingDriverClass",
            "RenewalIncreasePercent",
            "RequiresSaleApproval"
        )
    VALUES
        (
            v_new_id,
            p_companyid,
            CASE WHEN p_code_clear = true THEN NULL ELSE p_code END,
            p_name,
            CASE WHEN p_parentproductcategoryid_clear = true THEN NULL ELSE p_parentproductcategoryid END,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_isactive, true),
            CASE WHEN p_defaultistaxable_clear = true THEN NULL ELSE p_defaultistaxable END,
            CASE WHEN p_defaulttaxcategory_clear = true THEN NULL ELSE p_defaulttaxcategory END,
            CASE WHEN p_defaultentitlementgranttiming_clear = true THEN NULL ELSE p_defaultentitlementgranttiming END,
            CASE WHEN p_defaultentitlementquantitymode_clear = true THEN NULL ELSE p_defaultentitlementquantitymode END,
            CASE WHEN p_defaultentitlementvaliditymode_clear = true THEN NULL ELSE p_defaultentitlementvaliditymode END,
            CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE p_pricingdriverclass END,
            CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE p_renewalincreasepercent END,
            CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE p_requiressaleapproval END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductCategories"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductCategory" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductCategory" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProductCategory'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProductCategory"(
    p_id uuid,
    p_companyid uuid DEFAULT NULL,
    p_code_clear boolean DEFAULT false,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_parentproductcategoryid_clear boolean DEFAULT false,
    p_parentproductcategoryid uuid DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_defaultistaxable_clear boolean DEFAULT false,
    p_defaultistaxable boolean DEFAULT NULL,
    p_defaulttaxcategory_clear boolean DEFAULT false,
    p_defaulttaxcategory text DEFAULT NULL,
    p_defaultentitlementgranttiming_clear boolean DEFAULT false,
    p_defaultentitlementgranttiming text DEFAULT NULL,
    p_defaultentitlementquantitymode_clear boolean DEFAULT false,
    p_defaultentitlementquantitymode text DEFAULT NULL,
    p_defaultentitlementvaliditymode_clear boolean DEFAULT false,
    p_defaultentitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductCategories" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ProductCategory"
    SET
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Code" = CASE WHEN p_code_clear = true THEN NULL ELSE COALESCE(p_code, "Code") END,
        "Name" = COALESCE(p_name, "Name"),
        "ParentProductCategoryID" = CASE WHEN p_parentproductcategoryid_clear = true THEN NULL ELSE COALESCE(p_parentproductcategoryid, "ParentProductCategoryID") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "DefaultIsTaxable" = CASE WHEN p_defaultistaxable_clear = true THEN NULL ELSE COALESCE(p_defaultistaxable, "DefaultIsTaxable") END,
        "DefaultTaxCategory" = CASE WHEN p_defaulttaxcategory_clear = true THEN NULL ELSE COALESCE(p_defaulttaxcategory, "DefaultTaxCategory") END,
        "DefaultEntitlementGrantTiming" = CASE WHEN p_defaultentitlementgranttiming_clear = true THEN NULL ELSE COALESCE(p_defaultentitlementgranttiming, "DefaultEntitlementGrantTiming") END,
        "DefaultEntitlementQuantityMode" = CASE WHEN p_defaultentitlementquantitymode_clear = true THEN NULL ELSE COALESCE(p_defaultentitlementquantitymode, "DefaultEntitlementQuantityMode") END,
        "DefaultEntitlementValidityMode" = CASE WHEN p_defaultentitlementvaliditymode_clear = true THEN NULL ELSE COALESCE(p_defaultentitlementvaliditymode, "DefaultEntitlementValidityMode") END,
        "PricingDriverClass" = CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, "PricingDriverClass") END,
        "RenewalIncreasePercent" = CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, "RenewalIncreasePercent") END,
        "RequiresSaleApproval" = CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE COALESCE(p_requiressaleapproval, "RequiresSaleApproval") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductCategories"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductCategory" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductCategory" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProductCategory'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProductCategory"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ProductCategory"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductCategory" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductCategory" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Entitlements (ProductEntitlement)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProductEntitlement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProductEntitlement"(
    p_id uuid DEFAULT NULL,
    p_productid uuid DEFAULT NULL,
    p_entitlementtype text DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name_clear boolean DEFAULT false,
    p_name text DEFAULT NULL,
    p_quantity_clear boolean DEFAULT false,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_validitymode_clear boolean DEFAULT false,
    p_validitymode text DEFAULT NULL,
    p_validitydurationdays_clear boolean DEFAULT false,
    p_validitydurationdays integer DEFAULT NULL,
    p_accessleadhours_clear boolean DEFAULT false,
    p_accessleadhours integer DEFAULT NULL,
    p_accesslaghours_clear boolean DEFAULT false,
    p_accesslaghours integer DEFAULT NULL,
    p_choicegroupkey_clear boolean DEFAULT false,
    p_choicegroupkey text DEFAULT NULL,
    p_choiceoptionvalue_clear boolean DEFAULT false,
    p_choiceoptionvalue text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductEntitlements" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ProductEntitlement"
        (
            "ID",
            "ProductID",
            "EntitlementType",
            "Code",
            "Name",
            "Quantity",
            "UnitOfMeasure",
            "IsActive",
            "ValidityMode",
            "ValidityDurationDays",
            "AccessLeadHours",
            "AccessLagHours",
            "ChoiceGroupKey",
            "ChoiceOptionValue"
        )
    VALUES
        (
            v_new_id,
            p_productid,
            p_entitlementtype,
            p_code,
            CASE WHEN p_name_clear = true THEN NULL ELSE p_name END,
            CASE WHEN p_quantity_clear = true THEN NULL ELSE p_quantity END,
            CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE p_unitofmeasure END,
            COALESCE(p_isactive, true),
            CASE WHEN p_validitymode_clear = true THEN NULL ELSE p_validitymode END,
            CASE WHEN p_validitydurationdays_clear = true THEN NULL ELSE p_validitydurationdays END,
            CASE WHEN p_accessleadhours_clear = true THEN NULL ELSE p_accessleadhours END,
            CASE WHEN p_accesslaghours_clear = true THEN NULL ELSE p_accesslaghours END,
            CASE WHEN p_choicegroupkey_clear = true THEN NULL ELSE p_choicegroupkey END,
            CASE WHEN p_choiceoptionvalue_clear = true THEN NULL ELSE p_choiceoptionvalue END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductEntitlements"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductEntitlement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductEntitlement" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProductEntitlement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProductEntitlement"(
    p_id uuid,
    p_productid uuid DEFAULT NULL,
    p_entitlementtype text DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name_clear boolean DEFAULT false,
    p_name text DEFAULT NULL,
    p_quantity_clear boolean DEFAULT false,
    p_quantity numeric(18,4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_validitymode_clear boolean DEFAULT false,
    p_validitymode text DEFAULT NULL,
    p_validitydurationdays_clear boolean DEFAULT false,
    p_validitydurationdays integer DEFAULT NULL,
    p_accessleadhours_clear boolean DEFAULT false,
    p_accessleadhours integer DEFAULT NULL,
    p_accesslaghours_clear boolean DEFAULT false,
    p_accesslaghours integer DEFAULT NULL,
    p_choicegroupkey_clear boolean DEFAULT false,
    p_choicegroupkey text DEFAULT NULL,
    p_choiceoptionvalue_clear boolean DEFAULT false,
    p_choiceoptionvalue text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductEntitlements" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ProductEntitlement"
    SET
        "ProductID" = COALESCE(p_productid, "ProductID"),
        "EntitlementType" = COALESCE(p_entitlementtype, "EntitlementType"),
        "Code" = COALESCE(p_code, "Code"),
        "Name" = CASE WHEN p_name_clear = true THEN NULL ELSE COALESCE(p_name, "Name") END,
        "Quantity" = CASE WHEN p_quantity_clear = true THEN NULL ELSE COALESCE(p_quantity, "Quantity") END,
        "UnitOfMeasure" = CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE COALESCE(p_unitofmeasure, "UnitOfMeasure") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "ValidityMode" = CASE WHEN p_validitymode_clear = true THEN NULL ELSE COALESCE(p_validitymode, "ValidityMode") END,
        "ValidityDurationDays" = CASE WHEN p_validitydurationdays_clear = true THEN NULL ELSE COALESCE(p_validitydurationdays, "ValidityDurationDays") END,
        "AccessLeadHours" = CASE WHEN p_accessleadhours_clear = true THEN NULL ELSE COALESCE(p_accessleadhours, "AccessLeadHours") END,
        "AccessLagHours" = CASE WHEN p_accesslaghours_clear = true THEN NULL ELSE COALESCE(p_accesslaghours, "AccessLagHours") END,
        "ChoiceGroupKey" = CASE WHEN p_choicegroupkey_clear = true THEN NULL ELSE COALESCE(p_choicegroupkey, "ChoiceGroupKey") END,
        "ChoiceOptionValue" = CASE WHEN p_choiceoptionvalue_clear = true THEN NULL ELSE COALESCE(p_choiceoptionvalue, "ChoiceOptionValue") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductEntitlements"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductEntitlement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductEntitlement" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProductEntitlement'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProductEntitlement"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ProductEntitlement"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductEntitlement" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductEntitlement" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Prices (ProductPrice)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProductPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProductPrice"(
    p_id uuid DEFAULT NULL,
    p_productid_clear boolean DEFAULT false,
    p_productid uuid DEFAULT NULL,
    p_pricelistid_clear boolean DEFAULT false,
    p_pricelistid uuid DEFAULT NULL,
    p_pricingmodel text DEFAULT NULL,
    p_feetype text DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure text DEFAULT NULL,
    p_packagequantity_clear boolean DEFAULT false,
    p_packagequantity numeric(18,4) DEFAULT NULL,
    p_minquantity_clear boolean DEFAULT false,
    p_minquantity numeric(18,4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity numeric(18,4) DEFAULT NULL,
    p_effectivefrom date DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto date DEFAULT NULL,
    p_recurrencemonths_clear boolean DEFAULT false,
    p_recurrencemonths text DEFAULT NULL,
    p_recurrencedaysofweek_clear boolean DEFAULT false,
    p_recurrencedaysofweek text DEFAULT NULL,
    p_recurrencedayofmonthmin_clear boolean DEFAULT false,
    p_recurrencedayofmonthmin smallint DEFAULT NULL,
    p_recurrencedayofmonthmax_clear boolean DEFAULT false,
    p_recurrencedayofmonthmax smallint DEFAULT NULL,
    p_timeofdaystart_clear boolean DEFAULT false,
    p_timeofdaystart time without time zone DEFAULT NULL,
    p_timeofdayend_clear boolean DEFAULT false,
    p_timeofdayend time without time zone DEFAULT NULL,
    p_priority integer DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_productcategoryid_clear boolean DEFAULT false,
    p_productcategoryid uuid DEFAULT NULL,
    p_applicability_clear boolean DEFAULT false,
    p_applicability text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductPrices" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ProductPrice"
        (
            "ID",
            "ProductID",
            "PriceListID",
            "PricingModel",
            "FeeType",
            "Amount",
            "UnitOfMeasure",
            "PackageQuantity",
            "MinQuantity",
            "MaxQuantity",
            "EffectiveFrom",
            "EffectiveTo",
            "RecurrenceMonths",
            "RecurrenceDaysOfWeek",
            "RecurrenceDayOfMonthMin",
            "RecurrenceDayOfMonthMax",
            "TimeOfDayStart",
            "TimeOfDayEnd",
            "Priority",
            "Status",
            "Description",
            "Name",
            "ProductCategoryID",
            "Applicability"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_productid_clear = true THEN NULL ELSE p_productid END,
            CASE WHEN p_pricelistid_clear = true THEN NULL ELSE p_pricelistid END,
            COALESCE(p_pricingmodel, 'Flat'::character varying),
            COALESCE(p_feetype, 'Standard'::character varying),
            p_amount,
            CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE p_unitofmeasure END,
            CASE WHEN p_packagequantity_clear = true THEN NULL ELSE p_packagequantity END,
            CASE WHEN p_minquantity_clear = true THEN NULL ELSE p_minquantity END,
            CASE WHEN p_maxquantity_clear = true THEN NULL ELSE p_maxquantity END,
            p_effectivefrom,
            CASE WHEN p_effectiveto_clear = true THEN NULL ELSE p_effectiveto END,
            CASE WHEN p_recurrencemonths_clear = true THEN NULL ELSE p_recurrencemonths END,
            CASE WHEN p_recurrencedaysofweek_clear = true THEN NULL ELSE p_recurrencedaysofweek END,
            CASE WHEN p_recurrencedayofmonthmin_clear = true THEN NULL ELSE p_recurrencedayofmonthmin END,
            CASE WHEN p_recurrencedayofmonthmax_clear = true THEN NULL ELSE p_recurrencedayofmonthmax END,
            CASE WHEN p_timeofdaystart_clear = true THEN NULL ELSE p_timeofdaystart END,
            CASE WHEN p_timeofdayend_clear = true THEN NULL ELSE p_timeofdayend END,
            COALESCE(p_priority, 0),
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_name,
            CASE WHEN p_productcategoryid_clear = true THEN NULL ELSE p_productcategoryid END,
            CASE WHEN p_applicability_clear = true THEN NULL ELSE p_applicability END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductPrices"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductPrice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProductPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProductPrice"(
    p_id uuid,
    p_productid_clear boolean DEFAULT false,
    p_productid uuid DEFAULT NULL,
    p_pricelistid_clear boolean DEFAULT false,
    p_pricelistid uuid DEFAULT NULL,
    p_pricingmodel text DEFAULT NULL,
    p_feetype text DEFAULT NULL,
    p_amount numeric(19,4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure text DEFAULT NULL,
    p_packagequantity_clear boolean DEFAULT false,
    p_packagequantity numeric(18,4) DEFAULT NULL,
    p_minquantity_clear boolean DEFAULT false,
    p_minquantity numeric(18,4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity numeric(18,4) DEFAULT NULL,
    p_effectivefrom date DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto date DEFAULT NULL,
    p_recurrencemonths_clear boolean DEFAULT false,
    p_recurrencemonths text DEFAULT NULL,
    p_recurrencedaysofweek_clear boolean DEFAULT false,
    p_recurrencedaysofweek text DEFAULT NULL,
    p_recurrencedayofmonthmin_clear boolean DEFAULT false,
    p_recurrencedayofmonthmin smallint DEFAULT NULL,
    p_recurrencedayofmonthmax_clear boolean DEFAULT false,
    p_recurrencedayofmonthmax smallint DEFAULT NULL,
    p_timeofdaystart_clear boolean DEFAULT false,
    p_timeofdaystart time without time zone DEFAULT NULL,
    p_timeofdayend_clear boolean DEFAULT false,
    p_timeofdayend time without time zone DEFAULT NULL,
    p_priority integer DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_productcategoryid_clear boolean DEFAULT false,
    p_productcategoryid uuid DEFAULT NULL,
    p_applicability_clear boolean DEFAULT false,
    p_applicability text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductPrices" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ProductPrice"
    SET
        "ProductID" = CASE WHEN p_productid_clear = true THEN NULL ELSE COALESCE(p_productid, "ProductID") END,
        "PriceListID" = CASE WHEN p_pricelistid_clear = true THEN NULL ELSE COALESCE(p_pricelistid, "PriceListID") END,
        "PricingModel" = COALESCE(p_pricingmodel, "PricingModel"),
        "FeeType" = COALESCE(p_feetype, "FeeType"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "UnitOfMeasure" = CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE COALESCE(p_unitofmeasure, "UnitOfMeasure") END,
        "PackageQuantity" = CASE WHEN p_packagequantity_clear = true THEN NULL ELSE COALESCE(p_packagequantity, "PackageQuantity") END,
        "MinQuantity" = CASE WHEN p_minquantity_clear = true THEN NULL ELSE COALESCE(p_minquantity, "MinQuantity") END,
        "MaxQuantity" = CASE WHEN p_maxquantity_clear = true THEN NULL ELSE COALESCE(p_maxquantity, "MaxQuantity") END,
        "EffectiveFrom" = COALESCE(p_effectivefrom, "EffectiveFrom"),
        "EffectiveTo" = CASE WHEN p_effectiveto_clear = true THEN NULL ELSE COALESCE(p_effectiveto, "EffectiveTo") END,
        "RecurrenceMonths" = CASE WHEN p_recurrencemonths_clear = true THEN NULL ELSE COALESCE(p_recurrencemonths, "RecurrenceMonths") END,
        "RecurrenceDaysOfWeek" = CASE WHEN p_recurrencedaysofweek_clear = true THEN NULL ELSE COALESCE(p_recurrencedaysofweek, "RecurrenceDaysOfWeek") END,
        "RecurrenceDayOfMonthMin" = CASE WHEN p_recurrencedayofmonthmin_clear = true THEN NULL ELSE COALESCE(p_recurrencedayofmonthmin, "RecurrenceDayOfMonthMin") END,
        "RecurrenceDayOfMonthMax" = CASE WHEN p_recurrencedayofmonthmax_clear = true THEN NULL ELSE COALESCE(p_recurrencedayofmonthmax, "RecurrenceDayOfMonthMax") END,
        "TimeOfDayStart" = CASE WHEN p_timeofdaystart_clear = true THEN NULL ELSE COALESCE(p_timeofdaystart, "TimeOfDayStart") END,
        "TimeOfDayEnd" = CASE WHEN p_timeofdayend_clear = true THEN NULL ELSE COALESCE(p_timeofdayend, "TimeOfDayEnd") END,
        "Priority" = COALESCE(p_priority, "Priority"),
        "Status" = COALESCE(p_status, "Status"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Name" = COALESCE(p_name, "Name"),
        "ProductCategoryID" = CASE WHEN p_productcategoryid_clear = true THEN NULL ELSE COALESCE(p_productcategoryid, "ProductCategoryID") END,
        "Applicability" = CASE WHEN p_applicability_clear = true THEN NULL ELSE COALESCE(p_applicability, "Applicability") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductPrices"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductPrice" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProductPrice'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProductPrice"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ProductPrice"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductPrice" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductPrice" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Types (ProductType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProductType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteProductType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ProductType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteProductType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Promotions (Promotion)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePromotion'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePromotion"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_promotiontypeid uuid DEFAULT NULL,
    p_companyid_clear boolean DEFAULT false,
    p_companyid uuid DEFAULT NULL,
    p_value numeric(19,4) DEFAULT NULL,
    p_appliesat text DEFAULT NULL,
    p_allowsstacking boolean DEFAULT NULL,
    p_stacksequence integer DEFAULT NULL,
    p_maxredemptions_clear boolean DEFAULT false,
    p_maxredemptions integer DEFAULT NULL,
    p_maxredemptionspercustomer_clear boolean DEFAULT false,
    p_maxredemptionspercustomer integer DEFAULT NULL,
    p_minimumorderamount_clear boolean DEFAULT false,
    p_minimumorderamount numeric(19,4) DEFAULT NULL,
    p_minimumquantity_clear boolean DEFAULT false,
    p_minimumquantity numeric(18,4) DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom timestamp with time zone DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto timestamp with time zone DEFAULT NULL,
    p_recurrencemonths_clear boolean DEFAULT false,
    p_recurrencemonths text DEFAULT NULL,
    p_recurrencedaysofweek_clear boolean DEFAULT false,
    p_recurrencedaysofweek text DEFAULT NULL,
    p_timeofdaystart_clear boolean DEFAULT false,
    p_timeofdaystart time without time zone DEFAULT NULL,
    p_timeofdayend_clear boolean DEFAULT false,
    p_timeofdayend time without time zone DEFAULT NULL,
    p_qualifierkey_clear boolean DEFAULT false,
    p_qualifierkey text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_appliestorenewals boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."Promotion"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "PromotionTypeID",
            "CompanyID",
            "Value",
            "AppliesAt",
            "AllowsStacking",
            "StackSequence",
            "MaxRedemptions",
            "MaxRedemptionsPerCustomer",
            "MinimumOrderAmount",
            "MinimumQuantity",
            "EffectiveFrom",
            "EffectiveTo",
            "RecurrenceMonths",
            "RecurrenceDaysOfWeek",
            "TimeOfDayStart",
            "TimeOfDayEnd",
            "QualifierKey",
            "Status",
            "AppliesToRenewals"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_promotiontypeid,
            CASE WHEN p_companyid_clear = true THEN NULL ELSE p_companyid END,
            p_value,
            COALESCE(p_appliesat, 'Either'::character varying),
            COALESCE(p_allowsstacking, false),
            COALESCE(p_stacksequence, 0),
            CASE WHEN p_maxredemptions_clear = true THEN NULL ELSE p_maxredemptions END,
            CASE WHEN p_maxredemptionspercustomer_clear = true THEN NULL ELSE p_maxredemptionspercustomer END,
            CASE WHEN p_minimumorderamount_clear = true THEN NULL ELSE p_minimumorderamount END,
            CASE WHEN p_minimumquantity_clear = true THEN NULL ELSE p_minimumquantity END,
            CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE p_effectivefrom END,
            CASE WHEN p_effectiveto_clear = true THEN NULL ELSE p_effectiveto END,
            CASE WHEN p_recurrencemonths_clear = true THEN NULL ELSE p_recurrencemonths END,
            CASE WHEN p_recurrencedaysofweek_clear = true THEN NULL ELSE p_recurrencedaysofweek END,
            CASE WHEN p_timeofdaystart_clear = true THEN NULL ELSE p_timeofdaystart END,
            CASE WHEN p_timeofdayend_clear = true THEN NULL ELSE p_timeofdayend END,
            CASE WHEN p_qualifierkey_clear = true THEN NULL ELSE p_qualifierkey END,
            COALESCE(p_status, 'Draft'::character varying),
            COALESCE(p_appliestorenewals, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotion" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotion" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePromotion'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePromotion"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_promotiontypeid uuid DEFAULT NULL,
    p_companyid_clear boolean DEFAULT false,
    p_companyid uuid DEFAULT NULL,
    p_value numeric(19,4) DEFAULT NULL,
    p_appliesat text DEFAULT NULL,
    p_allowsstacking boolean DEFAULT NULL,
    p_stacksequence integer DEFAULT NULL,
    p_maxredemptions_clear boolean DEFAULT false,
    p_maxredemptions integer DEFAULT NULL,
    p_maxredemptionspercustomer_clear boolean DEFAULT false,
    p_maxredemptionspercustomer integer DEFAULT NULL,
    p_minimumorderamount_clear boolean DEFAULT false,
    p_minimumorderamount numeric(19,4) DEFAULT NULL,
    p_minimumquantity_clear boolean DEFAULT false,
    p_minimumquantity numeric(18,4) DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom timestamp with time zone DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto timestamp with time zone DEFAULT NULL,
    p_recurrencemonths_clear boolean DEFAULT false,
    p_recurrencemonths text DEFAULT NULL,
    p_recurrencedaysofweek_clear boolean DEFAULT false,
    p_recurrencedaysofweek text DEFAULT NULL,
    p_timeofdaystart_clear boolean DEFAULT false,
    p_timeofdaystart time without time zone DEFAULT NULL,
    p_timeofdayend_clear boolean DEFAULT false,
    p_timeofdayend time without time zone DEFAULT NULL,
    p_qualifierkey_clear boolean DEFAULT false,
    p_qualifierkey text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_appliestorenewals boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."Promotion"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "PromotionTypeID" = COALESCE(p_promotiontypeid, "PromotionTypeID"),
        "CompanyID" = CASE WHEN p_companyid_clear = true THEN NULL ELSE COALESCE(p_companyid, "CompanyID") END,
        "Value" = COALESCE(p_value, "Value"),
        "AppliesAt" = COALESCE(p_appliesat, "AppliesAt"),
        "AllowsStacking" = COALESCE(p_allowsstacking, "AllowsStacking"),
        "StackSequence" = COALESCE(p_stacksequence, "StackSequence"),
        "MaxRedemptions" = CASE WHEN p_maxredemptions_clear = true THEN NULL ELSE COALESCE(p_maxredemptions, "MaxRedemptions") END,
        "MaxRedemptionsPerCustomer" = CASE WHEN p_maxredemptionspercustomer_clear = true THEN NULL ELSE COALESCE(p_maxredemptionspercustomer, "MaxRedemptionsPerCustomer") END,
        "MinimumOrderAmount" = CASE WHEN p_minimumorderamount_clear = true THEN NULL ELSE COALESCE(p_minimumorderamount, "MinimumOrderAmount") END,
        "MinimumQuantity" = CASE WHEN p_minimumquantity_clear = true THEN NULL ELSE COALESCE(p_minimumquantity, "MinimumQuantity") END,
        "EffectiveFrom" = CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE COALESCE(p_effectivefrom, "EffectiveFrom") END,
        "EffectiveTo" = CASE WHEN p_effectiveto_clear = true THEN NULL ELSE COALESCE(p_effectiveto, "EffectiveTo") END,
        "RecurrenceMonths" = CASE WHEN p_recurrencemonths_clear = true THEN NULL ELSE COALESCE(p_recurrencemonths, "RecurrenceMonths") END,
        "RecurrenceDaysOfWeek" = CASE WHEN p_recurrencedaysofweek_clear = true THEN NULL ELSE COALESCE(p_recurrencedaysofweek, "RecurrenceDaysOfWeek") END,
        "TimeOfDayStart" = CASE WHEN p_timeofdaystart_clear = true THEN NULL ELSE COALESCE(p_timeofdaystart, "TimeOfDayStart") END,
        "TimeOfDayEnd" = CASE WHEN p_timeofdayend_clear = true THEN NULL ELSE COALESCE(p_timeofdayend, "TimeOfDayEnd") END,
        "QualifierKey" = CASE WHEN p_qualifierkey_clear = true THEN NULL ELSE COALESCE(p_qualifierkey, "QualifierKey") END,
        "Status" = COALESCE(p_status, "Status"),
        "AppliesToRenewals" = COALESCE(p_appliestorenewals, "AppliesToRenewals"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotion" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotion" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePromotion'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePromotion"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."Promotion"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotion" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotion" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Promotion Codes (PromotionCode)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePromotionCode'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePromotionCode"(
    p_id uuid DEFAULT NULL,
    p_promotionid uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_maxredemptions_clear boolean DEFAULT false,
    p_maxredemptions integer DEFAULT NULL,
    p_assignedorganizationid_clear boolean DEFAULT false,
    p_assignedorganizationid uuid DEFAULT NULL,
    p_assignedpersonid_clear boolean DEFAULT false,
    p_assignedpersonid uuid DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom timestamp with time zone DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionCodes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PromotionCode"
        (
            "ID",
            "PromotionID",
            "Code",
            "MaxRedemptions",
            "AssignedOrganizationID",
            "AssignedPersonID",
            "EffectiveFrom",
            "EffectiveTo",
            "Status"
        )
    VALUES
        (
            v_new_id,
            p_promotionid,
            p_code,
            CASE WHEN p_maxredemptions_clear = true THEN NULL ELSE p_maxredemptions END,
            CASE WHEN p_assignedorganizationid_clear = true THEN NULL ELSE p_assignedorganizationid END,
            CASE WHEN p_assignedpersonid_clear = true THEN NULL ELSE p_assignedpersonid END,
            CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE p_effectivefrom END,
            CASE WHEN p_effectiveto_clear = true THEN NULL ELSE p_effectiveto END,
            COALESCE(p_status, 'Active'::character varying)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionCodes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionCode" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionCode" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePromotionCode'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePromotionCode"(
    p_id uuid,
    p_promotionid uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_maxredemptions_clear boolean DEFAULT false,
    p_maxredemptions integer DEFAULT NULL,
    p_assignedorganizationid_clear boolean DEFAULT false,
    p_assignedorganizationid uuid DEFAULT NULL,
    p_assignedpersonid_clear boolean DEFAULT false,
    p_assignedpersonid uuid DEFAULT NULL,
    p_effectivefrom_clear boolean DEFAULT false,
    p_effectivefrom timestamp with time zone DEFAULT NULL,
    p_effectiveto_clear boolean DEFAULT false,
    p_effectiveto timestamp with time zone DEFAULT NULL,
    p_status text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionCodes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PromotionCode"
    SET
        "PromotionID" = COALESCE(p_promotionid, "PromotionID"),
        "Code" = COALESCE(p_code, "Code"),
        "MaxRedemptions" = CASE WHEN p_maxredemptions_clear = true THEN NULL ELSE COALESCE(p_maxredemptions, "MaxRedemptions") END,
        "AssignedOrganizationID" = CASE WHEN p_assignedorganizationid_clear = true THEN NULL ELSE COALESCE(p_assignedorganizationid, "AssignedOrganizationID") END,
        "AssignedPersonID" = CASE WHEN p_assignedpersonid_clear = true THEN NULL ELSE COALESCE(p_assignedpersonid, "AssignedPersonID") END,
        "EffectiveFrom" = CASE WHEN p_effectivefrom_clear = true THEN NULL ELSE COALESCE(p_effectivefrom, "EffectiveFrom") END,
        "EffectiveTo" = CASE WHEN p_effectiveto_clear = true THEN NULL ELSE COALESCE(p_effectiveto, "EffectiveTo") END,
        "Status" = COALESCE(p_status, "Status"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionCodes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionCode" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionCode" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePromotionCode'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePromotionCode"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PromotionCode"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionCode" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionCode" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Promotion Targets (PromotionTarget)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePromotionTarget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePromotionTarget"(
    p_id uuid DEFAULT NULL,
    p_promotionid uuid DEFAULT NULL,
    p_productid_clear boolean DEFAULT false,
    p_productid uuid DEFAULT NULL,
    p_productcategoryid_clear boolean DEFAULT false,
    p_productcategoryid uuid DEFAULT NULL,
    p_includedescendants boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionTargets" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PromotionTarget"
        (
            "ID",
            "PromotionID",
            "ProductID",
            "ProductCategoryID",
            "IncludeDescendants"
        )
    VALUES
        (
            v_new_id,
            p_promotionid,
            CASE WHEN p_productid_clear = true THEN NULL ELSE p_productid END,
            CASE WHEN p_productcategoryid_clear = true THEN NULL ELSE p_productcategoryid END,
            COALESCE(p_includedescendants, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionTargets"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionTarget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionTarget" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePromotionTarget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePromotionTarget"(
    p_id uuid,
    p_promotionid uuid DEFAULT NULL,
    p_productid_clear boolean DEFAULT false,
    p_productid uuid DEFAULT NULL,
    p_productcategoryid_clear boolean DEFAULT false,
    p_productcategoryid uuid DEFAULT NULL,
    p_includedescendants boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionTargets" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PromotionTarget"
    SET
        "PromotionID" = COALESCE(p_promotionid, "PromotionID"),
        "ProductID" = CASE WHEN p_productid_clear = true THEN NULL ELSE COALESCE(p_productid, "ProductID") END,
        "ProductCategoryID" = CASE WHEN p_productcategoryid_clear = true THEN NULL ELSE COALESCE(p_productcategoryid, "ProductCategoryID") END,
        "IncludeDescendants" = COALESCE(p_includedescendants, "IncludeDescendants"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionTargets"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionTarget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionTarget" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePromotionTarget'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePromotionTarget"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PromotionTarget"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionTarget" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionTarget" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Promotion Types (PromotionType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdatePromotionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdatePromotionType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."PromotionType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdatePromotionType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeletePromotionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeletePromotionType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."PromotionType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeletePromotionType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Referral Programs (ReferralProgram)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateReferralProgram'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateReferralProgram"(
    p_id uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_daysperreferral integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwReferralPrograms" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ReferralProgram"
        (
            "ID",
            "CompanyID",
            "Name",
            "Description",
            "DaysPerReferral",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_companyid,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_daysperreferral,
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwReferralPrograms"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateReferralProgram" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateReferralProgram" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateReferralProgram'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateReferralProgram"(
    p_id uuid,
    p_companyid uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_daysperreferral integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwReferralPrograms" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ReferralProgram"
    SET
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "DaysPerReferral" = COALESCE(p_daysperreferral, "DaysPerReferral"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwReferralPrograms"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateReferralProgram" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateReferralProgram" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteReferralProgram'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteReferralProgram"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."ReferralProgram"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteReferralProgram" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteReferralProgram" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Refund Requests (RefundRequest)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateRefundRequest'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateRefundRequest"(
    p_id uuid DEFAULT NULL,
    p_paymentheaderid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_requestedat timestamp with time zone DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_approvaltaskraisedat_clear boolean DEFAULT false,
    p_approvaltaskraisedat timestamp with time zone DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL,
    p_refundpaymentheaderid_clear boolean DEFAULT false,
    p_refundpaymentheaderid uuid DEFAULT NULL,
    p_issuedat_clear boolean DEFAULT false,
    p_issuedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwRefundRequests" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."RefundRequest"
        (
            "ID",
            "PaymentHeaderID",
            "Amount",
            "Reason",
            "Status",
            "RequestedByUserID",
            "RequestedAt",
            "ApprovalTaskID",
            "ApprovalTaskRaisedAt",
            "DecidedByUserID",
            "DecidedAt",
            "DecisionNotes",
            "RefundPaymentHeaderID",
            "IssuedAt"
        )
    VALUES
        (
            v_new_id,
            p_paymentheaderid,
            p_amount,
            p_reason,
            COALESCE(p_status, 'Requested'::character varying),
            p_requestedbyuserid,
            COALESCE(p_requestedat, now()),
            CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE p_approvaltaskid END,
            CASE WHEN p_approvaltaskraisedat_clear = true THEN NULL ELSE p_approvaltaskraisedat END,
            CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE p_decidedbyuserid END,
            CASE WHEN p_decidedat_clear = true THEN NULL ELSE p_decidedat END,
            CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE p_decisionnotes END,
            CASE WHEN p_refundpaymentheaderid_clear = true THEN NULL ELSE p_refundpaymentheaderid END,
            CASE WHEN p_issuedat_clear = true THEN NULL ELSE p_issuedat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwRefundRequests"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateRefundRequest" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateRefundRequest" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateRefundRequest'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateRefundRequest"(
    p_id uuid,
    p_paymentheaderid uuid DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_reason text DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_requestedbyuserid uuid DEFAULT NULL,
    p_requestedat timestamp with time zone DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid uuid DEFAULT NULL,
    p_approvaltaskraisedat_clear boolean DEFAULT false,
    p_approvaltaskraisedat timestamp with time zone DEFAULT NULL,
    p_decidedbyuserid_clear boolean DEFAULT false,
    p_decidedbyuserid uuid DEFAULT NULL,
    p_decidedat_clear boolean DEFAULT false,
    p_decidedat timestamp with time zone DEFAULT NULL,
    p_decisionnotes_clear boolean DEFAULT false,
    p_decisionnotes text DEFAULT NULL,
    p_refundpaymentheaderid_clear boolean DEFAULT false,
    p_refundpaymentheaderid uuid DEFAULT NULL,
    p_issuedat_clear boolean DEFAULT false,
    p_issuedat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwRefundRequests" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."RefundRequest"
    SET
        "PaymentHeaderID" = COALESCE(p_paymentheaderid, "PaymentHeaderID"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "Reason" = COALESCE(p_reason, "Reason"),
        "Status" = COALESCE(p_status, "Status"),
        "RequestedByUserID" = COALESCE(p_requestedbyuserid, "RequestedByUserID"),
        "RequestedAt" = COALESCE(p_requestedat, "RequestedAt"),
        "ApprovalTaskID" = CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE COALESCE(p_approvaltaskid, "ApprovalTaskID") END,
        "ApprovalTaskRaisedAt" = CASE WHEN p_approvaltaskraisedat_clear = true THEN NULL ELSE COALESCE(p_approvaltaskraisedat, "ApprovalTaskRaisedAt") END,
        "DecidedByUserID" = CASE WHEN p_decidedbyuserid_clear = true THEN NULL ELSE COALESCE(p_decidedbyuserid, "DecidedByUserID") END,
        "DecidedAt" = CASE WHEN p_decidedat_clear = true THEN NULL ELSE COALESCE(p_decidedat, "DecidedAt") END,
        "DecisionNotes" = CASE WHEN p_decisionnotes_clear = true THEN NULL ELSE COALESCE(p_decisionnotes, "DecisionNotes") END,
        "RefundPaymentHeaderID" = CASE WHEN p_refundpaymentheaderid_clear = true THEN NULL ELSE COALESCE(p_refundpaymentheaderid, "RefundPaymentHeaderID") END,
        "IssuedAt" = CASE WHEN p_issuedat_clear = true THEN NULL ELSE COALESCE(p_issuedat, "IssuedAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwRefundRequests"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateRefundRequest" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateRefundRequest" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteRefundRequest'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteRefundRequest"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."RefundRequest"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteRefundRequest" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteRefundRequest" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Revenue Recognition Types (RevenueRecognitionType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteRevenueRecognitionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteRevenueRecognitionType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."RevenueRecognitionType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteRevenueRecognitionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteRevenueRecognitionType" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Sales Authorities (SalesAuthority)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSalesAuthority'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSalesAuthority"(
    p_id uuid DEFAULT NULL,
    p_salesrepuserid uuid DEFAULT NULL,
    p_maxdiscountpct_clear boolean DEFAULT false,
    p_maxdiscountpct numeric(7,4) DEFAULT NULL,
    p_maxordervalue_clear boolean DEFAULT false,
    p_maxordervalue numeric(18,2) DEFAULT NULL,
    p_allowedpaymenttermstypeids_clear boolean DEFAULT false,
    p_allowedpaymenttermstypeids text DEFAULT NULL,
    p_allowedproductcategoryids_clear boolean DEFAULT false,
    p_allowedproductcategoryids text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_maxconcessionvalue_clear boolean DEFAULT false,
    p_maxconcessionvalue numeric(18,2) DEFAULT NULL,
    p_maxtermextensiondays_clear boolean DEFAULT false,
    p_maxtermextensiondays integer DEFAULT NULL,
    p_maxconcessionpctofcontract_clear boolean DEFAULT false,
    p_maxconcessionpctofcontract numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesAuthorities" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SalesAuthority"
        (
            "ID",
            "SalesRepUserID",
            "MaxDiscountPct",
            "MaxOrderValue",
            "AllowedPaymentTermsTypeIDs",
            "AllowedProductCategoryIDs",
            "IsActive",
            "MaxConcessionValue",
            "MaxTermExtensionDays",
            "MaxConcessionPctOfContract"
        )
    VALUES
        (
            v_new_id,
            p_salesrepuserid,
            CASE WHEN p_maxdiscountpct_clear = true THEN NULL ELSE p_maxdiscountpct END,
            CASE WHEN p_maxordervalue_clear = true THEN NULL ELSE p_maxordervalue END,
            CASE WHEN p_allowedpaymenttermstypeids_clear = true THEN NULL ELSE p_allowedpaymenttermstypeids END,
            CASE WHEN p_allowedproductcategoryids_clear = true THEN NULL ELSE p_allowedproductcategoryids END,
            COALESCE(p_isactive, true),
            CASE WHEN p_maxconcessionvalue_clear = true THEN NULL ELSE p_maxconcessionvalue END,
            CASE WHEN p_maxtermextensiondays_clear = true THEN NULL ELSE p_maxtermextensiondays END,
            CASE WHEN p_maxconcessionpctofcontract_clear = true THEN NULL ELSE p_maxconcessionpctofcontract END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesAuthorities"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesAuthority" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesAuthority" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSalesAuthority'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSalesAuthority"(
    p_id uuid,
    p_salesrepuserid uuid DEFAULT NULL,
    p_maxdiscountpct_clear boolean DEFAULT false,
    p_maxdiscountpct numeric(7,4) DEFAULT NULL,
    p_maxordervalue_clear boolean DEFAULT false,
    p_maxordervalue numeric(18,2) DEFAULT NULL,
    p_allowedpaymenttermstypeids_clear boolean DEFAULT false,
    p_allowedpaymenttermstypeids text DEFAULT NULL,
    p_allowedproductcategoryids_clear boolean DEFAULT false,
    p_allowedproductcategoryids text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_maxconcessionvalue_clear boolean DEFAULT false,
    p_maxconcessionvalue numeric(18,2) DEFAULT NULL,
    p_maxtermextensiondays_clear boolean DEFAULT false,
    p_maxtermextensiondays integer DEFAULT NULL,
    p_maxconcessionpctofcontract_clear boolean DEFAULT false,
    p_maxconcessionpctofcontract numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesAuthorities" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SalesAuthority"
    SET
        "SalesRepUserID" = COALESCE(p_salesrepuserid, "SalesRepUserID"),
        "MaxDiscountPct" = CASE WHEN p_maxdiscountpct_clear = true THEN NULL ELSE COALESCE(p_maxdiscountpct, "MaxDiscountPct") END,
        "MaxOrderValue" = CASE WHEN p_maxordervalue_clear = true THEN NULL ELSE COALESCE(p_maxordervalue, "MaxOrderValue") END,
        "AllowedPaymentTermsTypeIDs" = CASE WHEN p_allowedpaymenttermstypeids_clear = true THEN NULL ELSE COALESCE(p_allowedpaymenttermstypeids, "AllowedPaymentTermsTypeIDs") END,
        "AllowedProductCategoryIDs" = CASE WHEN p_allowedproductcategoryids_clear = true THEN NULL ELSE COALESCE(p_allowedproductcategoryids, "AllowedProductCategoryIDs") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "MaxConcessionValue" = CASE WHEN p_maxconcessionvalue_clear = true THEN NULL ELSE COALESCE(p_maxconcessionvalue, "MaxConcessionValue") END,
        "MaxTermExtensionDays" = CASE WHEN p_maxtermextensiondays_clear = true THEN NULL ELSE COALESCE(p_maxtermextensiondays, "MaxTermExtensionDays") END,
        "MaxConcessionPctOfContract" = CASE WHEN p_maxconcessionpctofcontract_clear = true THEN NULL ELSE COALESCE(p_maxconcessionpctofcontract, "MaxConcessionPctOfContract") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesAuthorities"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesAuthority" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesAuthority" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSalesAuthority'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSalesAuthority"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SalesAuthority"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesAuthority" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesAuthority" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Sales Authority Mix Tiers (SalesAuthorityMixTier)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSalesAuthorityMixTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSalesAuthorityMixTier"(
    p_id uuid DEFAULT NULL,
    p_salesauthorityid uuid DEFAULT NULL,
    p_minproducttypes integer DEFAULT NULL,
    p_maxconcessionpctofcontract numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesAuthorityMixTiers" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SalesAuthorityMixTier"
        (
            "ID",
            "SalesAuthorityID",
            "MinProductTypes",
            "MaxConcessionPctOfContract"
        )
    VALUES
        (
            v_new_id,
            p_salesauthorityid,
            p_minproducttypes,
            p_maxconcessionpctofcontract
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesAuthorityMixTiers"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesAuthorityMixTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesAuthorityMixTier" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSalesAuthorityMixTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSalesAuthorityMixTier"(
    p_id uuid,
    p_salesauthorityid uuid DEFAULT NULL,
    p_minproducttypes integer DEFAULT NULL,
    p_maxconcessionpctofcontract numeric(7,4) DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesAuthorityMixTiers" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SalesAuthorityMixTier"
    SET
        "SalesAuthorityID" = COALESCE(p_salesauthorityid, "SalesAuthorityID"),
        "MinProductTypes" = COALESCE(p_minproducttypes, "MinProductTypes"),
        "MaxConcessionPctOfContract" = COALESCE(p_maxconcessionpctofcontract, "MaxConcessionPctOfContract"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesAuthorityMixTiers"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesAuthorityMixTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesAuthorityMixTier" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSalesAuthorityMixTier'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSalesAuthorityMixTier"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SalesAuthorityMixTier"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesAuthorityMixTier" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesAuthorityMixTier" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Sales Rules (SalesRule)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSalesRule'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSalesRule"(
    p_id uuid DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_ruletype text DEFAULT NULL,
    p_scope text DEFAULT NULL,
    p_scopereferenceid_clear boolean DEFAULT false,
    p_scopereferenceid uuid DEFAULT NULL,
    p_predicatejson_clear boolean DEFAULT false,
    p_predicatejson text DEFAULT NULL,
    p_approvalrequiredroleid_clear boolean DEFAULT false,
    p_approvalrequiredroleid uuid DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_concessiontier_clear boolean DEFAULT false,
    p_concessiontier integer DEFAULT NULL,
    p_minconcessionvalue_clear boolean DEFAULT false,
    p_minconcessionvalue numeric(18,2) DEFAULT NULL,
    p_minconcessionpctofcontract_clear boolean DEFAULT false,
    p_minconcessionpctofcontract numeric(7,4) DEFAULT NULL,
    p_mintermextensiondays_clear boolean DEFAULT false,
    p_mintermextensiondays integer DEFAULT NULL,
    p_requiresdecisionwithinauthority boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesRules" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SalesRule"
        (
            "ID",
            "Name",
            "RuleType",
            "Scope",
            "ScopeReferenceID",
            "PredicateJson",
            "ApprovalRequiredRoleID",
            "IsActive",
            "ConcessionTier",
            "MinConcessionValue",
            "MinConcessionPctOfContract",
            "MinTermExtensionDays",
            "RequiresDecisionWithinAuthority"
        )
    VALUES
        (
            v_new_id,
            p_name,
            p_ruletype,
            COALESCE(p_scope, 'Global'::character varying),
            CASE WHEN p_scopereferenceid_clear = true THEN NULL ELSE p_scopereferenceid END,
            CASE WHEN p_predicatejson_clear = true THEN NULL ELSE p_predicatejson END,
            CASE WHEN p_approvalrequiredroleid_clear = true THEN NULL ELSE p_approvalrequiredroleid END,
            COALESCE(p_isactive, true),
            CASE WHEN p_concessiontier_clear = true THEN NULL ELSE p_concessiontier END,
            CASE WHEN p_minconcessionvalue_clear = true THEN NULL ELSE p_minconcessionvalue END,
            CASE WHEN p_minconcessionpctofcontract_clear = true THEN NULL ELSE p_minconcessionpctofcontract END,
            CASE WHEN p_mintermextensiondays_clear = true THEN NULL ELSE p_mintermextensiondays END,
            COALESCE(p_requiresdecisionwithinauthority, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesRules"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesRule" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSalesRule" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSalesRule'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSalesRule"(
    p_id uuid,
    p_name text DEFAULT NULL,
    p_ruletype text DEFAULT NULL,
    p_scope text DEFAULT NULL,
    p_scopereferenceid_clear boolean DEFAULT false,
    p_scopereferenceid uuid DEFAULT NULL,
    p_predicatejson_clear boolean DEFAULT false,
    p_predicatejson text DEFAULT NULL,
    p_approvalrequiredroleid_clear boolean DEFAULT false,
    p_approvalrequiredroleid uuid DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_concessiontier_clear boolean DEFAULT false,
    p_concessiontier integer DEFAULT NULL,
    p_minconcessionvalue_clear boolean DEFAULT false,
    p_minconcessionvalue numeric(18,2) DEFAULT NULL,
    p_minconcessionpctofcontract_clear boolean DEFAULT false,
    p_minconcessionpctofcontract numeric(7,4) DEFAULT NULL,
    p_mintermextensiondays_clear boolean DEFAULT false,
    p_mintermextensiondays integer DEFAULT NULL,
    p_requiresdecisionwithinauthority boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSalesRules" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SalesRule"
    SET
        "Name" = COALESCE(p_name, "Name"),
        "RuleType" = COALESCE(p_ruletype, "RuleType"),
        "Scope" = COALESCE(p_scope, "Scope"),
        "ScopeReferenceID" = CASE WHEN p_scopereferenceid_clear = true THEN NULL ELSE COALESCE(p_scopereferenceid, "ScopeReferenceID") END,
        "PredicateJson" = CASE WHEN p_predicatejson_clear = true THEN NULL ELSE COALESCE(p_predicatejson, "PredicateJson") END,
        "ApprovalRequiredRoleID" = CASE WHEN p_approvalrequiredroleid_clear = true THEN NULL ELSE COALESCE(p_approvalrequiredroleid, "ApprovalRequiredRoleID") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "ConcessionTier" = CASE WHEN p_concessiontier_clear = true THEN NULL ELSE COALESCE(p_concessiontier, "ConcessionTier") END,
        "MinConcessionValue" = CASE WHEN p_minconcessionvalue_clear = true THEN NULL ELSE COALESCE(p_minconcessionvalue, "MinConcessionValue") END,
        "MinConcessionPctOfContract" = CASE WHEN p_minconcessionpctofcontract_clear = true THEN NULL ELSE COALESCE(p_minconcessionpctofcontract, "MinConcessionPctOfContract") END,
        "MinTermExtensionDays" = CASE WHEN p_mintermextensiondays_clear = true THEN NULL ELSE COALESCE(p_mintermextensiondays, "MinTermExtensionDays") END,
        "RequiresDecisionWithinAuthority" = COALESCE(p_requiresdecisionwithinauthority, "RequiresDecisionWithinAuthority"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSalesRules"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesRule" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSalesRule" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSalesRule'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSalesRule"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SalesRule"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesRule" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSalesRule" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Stored Value Accounts (StoredValueAccount)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateStoredValueAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateStoredValueAccount"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_issuingcompanyid uuid DEFAULT NULL,
    p_initialamount numeric(18,2) DEFAULT NULL,
    p_currentbalance numeric(18,2) DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_issuedfromorderlineid_clear boolean DEFAULT false,
    p_issuedfromorderlineid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_beneficiaryorganizationid_clear boolean DEFAULT false,
    p_beneficiaryorganizationid uuid DEFAULT NULL,
    p_expiresat_clear boolean DEFAULT false,
    p_expiresat date DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwStoredValueAccounts" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."StoredValueAccount"
        (
            "ID",
            "Code",
            "IssuingCompanyID",
            "InitialAmount",
            "CurrentBalance",
            "Status",
            "IssuedFromOrderLineID",
            "BeneficiaryPersonID",
            "BeneficiaryOrganizationID",
            "ExpiresAt"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_issuingcompanyid,
            p_initialamount,
            p_currentbalance,
            COALESCE(p_status, 'Active'::character varying),
            CASE WHEN p_issuedfromorderlineid_clear = true THEN NULL ELSE p_issuedfromorderlineid END,
            CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE p_beneficiarypersonid END,
            CASE WHEN p_beneficiaryorganizationid_clear = true THEN NULL ELSE p_beneficiaryorganizationid END,
            CASE WHEN p_expiresat_clear = true THEN NULL ELSE p_expiresat END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwStoredValueAccounts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateStoredValueAccount" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateStoredValueAccount" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateStoredValueAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateStoredValueAccount"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_issuingcompanyid uuid DEFAULT NULL,
    p_initialamount numeric(18,2) DEFAULT NULL,
    p_currentbalance numeric(18,2) DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_issuedfromorderlineid_clear boolean DEFAULT false,
    p_issuedfromorderlineid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_beneficiaryorganizationid_clear boolean DEFAULT false,
    p_beneficiaryorganizationid uuid DEFAULT NULL,
    p_expiresat_clear boolean DEFAULT false,
    p_expiresat date DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwStoredValueAccounts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."StoredValueAccount"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "IssuingCompanyID" = COALESCE(p_issuingcompanyid, "IssuingCompanyID"),
        "InitialAmount" = COALESCE(p_initialamount, "InitialAmount"),
        "CurrentBalance" = COALESCE(p_currentbalance, "CurrentBalance"),
        "Status" = COALESCE(p_status, "Status"),
        "IssuedFromOrderLineID" = CASE WHEN p_issuedfromorderlineid_clear = true THEN NULL ELSE COALESCE(p_issuedfromorderlineid, "IssuedFromOrderLineID") END,
        "BeneficiaryPersonID" = CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE COALESCE(p_beneficiarypersonid, "BeneficiaryPersonID") END,
        "BeneficiaryOrganizationID" = CASE WHEN p_beneficiaryorganizationid_clear = true THEN NULL ELSE COALESCE(p_beneficiaryorganizationid, "BeneficiaryOrganizationID") END,
        "ExpiresAt" = CASE WHEN p_expiresat_clear = true THEN NULL ELSE COALESCE(p_expiresat, "ExpiresAt") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwStoredValueAccounts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateStoredValueAccount" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateStoredValueAccount" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteStoredValueAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteStoredValueAccount"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."StoredValueAccount"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteStoredValueAccount" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteStoredValueAccount" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Stored Value Transactions (StoredValueTransaction)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateStoredValueTransaction'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateStoredValueTransaction"(
    p_id uuid DEFAULT NULL,
    p_storedvalueaccountid uuid DEFAULT NULL,
    p_transactiontype text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_balanceafter numeric(18,2) DEFAULT NULL,
    p_relatedpaymentid_clear boolean DEFAULT false,
    p_relatedpaymentid uuid DEFAULT NULL,
    p_relatedorderheaderid_clear boolean DEFAULT false,
    p_relatedorderheaderid uuid DEFAULT NULL,
    p_occurredat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwStoredValueTransactions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."StoredValueTransaction"
        (
            "ID",
            "StoredValueAccountID",
            "TransactionType",
            "Amount",
            "BalanceAfter",
            "RelatedPaymentID",
            "RelatedOrderHeaderID",
            "OccurredAt"
        )
    VALUES
        (
            v_new_id,
            p_storedvalueaccountid,
            p_transactiontype,
            p_amount,
            p_balanceafter,
            CASE WHEN p_relatedpaymentid_clear = true THEN NULL ELSE p_relatedpaymentid END,
            CASE WHEN p_relatedorderheaderid_clear = true THEN NULL ELSE p_relatedorderheaderid END,
            p_occurredat
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwStoredValueTransactions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateStoredValueTransaction" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateStoredValueTransaction" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateStoredValueTransaction'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateStoredValueTransaction"(
    p_id uuid,
    p_storedvalueaccountid uuid DEFAULT NULL,
    p_transactiontype text DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_balanceafter numeric(18,2) DEFAULT NULL,
    p_relatedpaymentid_clear boolean DEFAULT false,
    p_relatedpaymentid uuid DEFAULT NULL,
    p_relatedorderheaderid_clear boolean DEFAULT false,
    p_relatedorderheaderid uuid DEFAULT NULL,
    p_occurredat timestamp with time zone DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwStoredValueTransactions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."StoredValueTransaction"
    SET
        "StoredValueAccountID" = COALESCE(p_storedvalueaccountid, "StoredValueAccountID"),
        "TransactionType" = COALESCE(p_transactiontype, "TransactionType"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "BalanceAfter" = COALESCE(p_balanceafter, "BalanceAfter"),
        "RelatedPaymentID" = CASE WHEN p_relatedpaymentid_clear = true THEN NULL ELSE COALESCE(p_relatedpaymentid, "RelatedPaymentID") END,
        "RelatedOrderHeaderID" = CASE WHEN p_relatedorderheaderid_clear = true THEN NULL ELSE COALESCE(p_relatedorderheaderid, "RelatedOrderHeaderID") END,
        "OccurredAt" = COALESCE(p_occurredat, "OccurredAt"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwStoredValueTransactions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateStoredValueTransaction" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateStoredValueTransaction" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteStoredValueTransaction'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteStoredValueTransaction"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."StoredValueTransaction"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteStoredValueTransaction" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteStoredValueTransaction" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscriptions (Subscription)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSubscription'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSubscription"(
    p_id uuid DEFAULT NULL,
    p_subscriptionnumber text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptiontypeid uuid DEFAULT NULL,
    p_productid uuid DEFAULT NULL,
    p_holderorganizationid_clear boolean DEFAULT false,
    p_holderorganizationid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_trialenddate_clear boolean DEFAULT false,
    p_trialenddate date DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_autorenew boolean DEFAULT NULL,
    p_renewalleaddays_clear boolean DEFAULT false,
    p_renewalleaddays integer DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providersubscriptionid_clear boolean DEFAULT false,
    p_providersubscriptionid text DEFAULT NULL,
    p_migratesfromsubscriptionid_clear boolean DEFAULT false,
    p_migratesfromsubscriptionid uuid DEFAULT NULL,
    p_migratestosubscriptionid_clear boolean DEFAULT false,
    p_migratestosubscriptionid uuid DEFAULT NULL,
    p_defaultcustomerpaymentmethodid_clear boolean DEFAULT false,
    p_defaultcustomerpaymentmethodid uuid DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_carrydiscountonrenewal boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptions" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."Subscription"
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
            "CarryDiscountOnRenewal"
        )
    VALUES
        (
            v_new_id,
            p_subscriptionnumber,
            p_companyid,
            p_orderlineid,
            p_subscriptiontypeid,
            p_productid,
            CASE WHEN p_holderorganizationid_clear = true THEN NULL ELSE p_holderorganizationid END,
            CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE p_beneficiarypersonid END,
            p_status,
            p_startdate,
            CASE WHEN p_trialenddate_clear = true THEN NULL ELSE p_trialenddate END,
            CASE WHEN p_canceledat_clear = true THEN NULL ELSE p_canceledat END,
            CASE WHEN p_enddate_clear = true THEN NULL ELSE p_enddate END,
            COALESCE(p_autorenew, true),
            CASE WHEN p_renewalleaddays_clear = true THEN NULL ELSE p_renewalleaddays END,
            CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE p_paymentproviderid END,
            CASE WHEN p_providersubscriptionid_clear = true THEN NULL ELSE p_providersubscriptionid END,
            CASE WHEN p_migratesfromsubscriptionid_clear = true THEN NULL ELSE p_migratesfromsubscriptionid END,
            CASE WHEN p_migratestosubscriptionid_clear = true THEN NULL ELSE p_migratestosubscriptionid END,
            CASE WHEN p_defaultcustomerpaymentmethodid_clear = true THEN NULL ELSE p_defaultcustomerpaymentmethodid END,
            CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE p_renewalincreasepercent END,
            COALESCE(p_carrydiscountonrenewal, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptions"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscription" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscription" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSubscription'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSubscription"(
    p_id uuid,
    p_subscriptionnumber text DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_subscriptiontypeid uuid DEFAULT NULL,
    p_productid uuid DEFAULT NULL,
    p_holderorganizationid_clear boolean DEFAULT false,
    p_holderorganizationid uuid DEFAULT NULL,
    p_beneficiarypersonid_clear boolean DEFAULT false,
    p_beneficiarypersonid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_trialenddate_clear boolean DEFAULT false,
    p_trialenddate date DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_autorenew boolean DEFAULT NULL,
    p_renewalleaddays_clear boolean DEFAULT false,
    p_renewalleaddays integer DEFAULT NULL,
    p_paymentproviderid_clear boolean DEFAULT false,
    p_paymentproviderid uuid DEFAULT NULL,
    p_providersubscriptionid_clear boolean DEFAULT false,
    p_providersubscriptionid text DEFAULT NULL,
    p_migratesfromsubscriptionid_clear boolean DEFAULT false,
    p_migratesfromsubscriptionid uuid DEFAULT NULL,
    p_migratestosubscriptionid_clear boolean DEFAULT false,
    p_migratestosubscriptionid uuid DEFAULT NULL,
    p_defaultcustomerpaymentmethodid_clear boolean DEFAULT false,
    p_defaultcustomerpaymentmethodid uuid DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent numeric(7,4) DEFAULT NULL,
    p_carrydiscountonrenewal boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptions" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."Subscription"
    SET
        "SubscriptionNumber" = COALESCE(p_subscriptionnumber, "SubscriptionNumber"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "SubscriptionTypeID" = COALESCE(p_subscriptiontypeid, "SubscriptionTypeID"),
        "ProductID" = COALESCE(p_productid, "ProductID"),
        "HolderOrganizationID" = CASE WHEN p_holderorganizationid_clear = true THEN NULL ELSE COALESCE(p_holderorganizationid, "HolderOrganizationID") END,
        "BeneficiaryPersonID" = CASE WHEN p_beneficiarypersonid_clear = true THEN NULL ELSE COALESCE(p_beneficiarypersonid, "BeneficiaryPersonID") END,
        "Status" = COALESCE(p_status, "Status"),
        "StartDate" = COALESCE(p_startdate, "StartDate"),
        "TrialEndDate" = CASE WHEN p_trialenddate_clear = true THEN NULL ELSE COALESCE(p_trialenddate, "TrialEndDate") END,
        "CanceledAt" = CASE WHEN p_canceledat_clear = true THEN NULL ELSE COALESCE(p_canceledat, "CanceledAt") END,
        "EndDate" = CASE WHEN p_enddate_clear = true THEN NULL ELSE COALESCE(p_enddate, "EndDate") END,
        "AutoRenew" = COALESCE(p_autorenew, "AutoRenew"),
        "RenewalLeadDays" = CASE WHEN p_renewalleaddays_clear = true THEN NULL ELSE COALESCE(p_renewalleaddays, "RenewalLeadDays") END,
        "PaymentProviderID" = CASE WHEN p_paymentproviderid_clear = true THEN NULL ELSE COALESCE(p_paymentproviderid, "PaymentProviderID") END,
        "ProviderSubscriptionID" = CASE WHEN p_providersubscriptionid_clear = true THEN NULL ELSE COALESCE(p_providersubscriptionid, "ProviderSubscriptionID") END,
        "MigratesFromSubscriptionID" = CASE WHEN p_migratesfromsubscriptionid_clear = true THEN NULL ELSE COALESCE(p_migratesfromsubscriptionid, "MigratesFromSubscriptionID") END,
        "MigratesToSubscriptionID" = CASE WHEN p_migratestosubscriptionid_clear = true THEN NULL ELSE COALESCE(p_migratestosubscriptionid, "MigratesToSubscriptionID") END,
        "DefaultCustomerPaymentMethodID" = CASE WHEN p_defaultcustomerpaymentmethodid_clear = true THEN NULL ELSE COALESCE(p_defaultcustomerpaymentmethodid, "DefaultCustomerPaymentMethodID") END,
        "RenewalIncreasePercent" = CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, "RenewalIncreasePercent") END,
        "CarryDiscountOnRenewal" = COALESCE(p_carrydiscountonrenewal, "CarryDiscountOnRenewal"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptions"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscription" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscription" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscription'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscription"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."Subscription"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscription" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscription" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Events (SubscriptionEvent)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscriptionEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscriptionEvent"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SubscriptionEvent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionEvent" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionEvent" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Families (SubscriptionFamily)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSubscriptionFamily'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSubscriptionFamily"(
    p_id uuid DEFAULT NULL,
    p_companyid uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionFamilies" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SubscriptionFamily"
        (
            "ID",
            "CompanyID",
            "Code",
            "Name",
            "Description",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_companyid,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionFamilies"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionFamily" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionFamily" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSubscriptionFamily'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSubscriptionFamily"(
    p_id uuid,
    p_companyid uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionFamilies" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SubscriptionFamily"
    SET
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionFamilies"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionFamily" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionFamily" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscriptionFamily'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscriptionFamily"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SubscriptionFamily"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionFamily" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionFamily" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Sequences (SubscriptionSequence)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSubscriptionSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSubscriptionSequence"(
    p_id integer DEFAULT NULL,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionSequences" AS $$
BEGIN
    INSERT INTO __mj_bizappsorders."SubscriptionSequence"
        (
            "ID",
            "NextSequenceNumber"
        )
    VALUES
        (
            p_id,
            COALESCE(p_nextsequencenumber, 1)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSubscriptionSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSubscriptionSequence"(
    p_id integer,
    p_nextsequencenumber integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionSequences" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SubscriptionSequence"
    SET
        "NextSequenceNumber" = COALESCE(p_nextsequencenumber, "NextSequenceNumber"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionSequences"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionSequence" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscriptionSequence'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscriptionSequence"(
    p_id integer
) RETURNS TABLE("ID" integer) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SubscriptionSequence"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::integer AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionSequence" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionSequence" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Terms (SubscriptionTerm)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSubscriptionTerm'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSubscriptionTerm"(
    p_id uuid DEFAULT NULL,
    p_subscriptionid uuid DEFAULT NULL,
    p_termnumber integer DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_enddate date DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_isprorated boolean DEFAULT NULL,
    p_prorationfactor_clear boolean DEFAULT false,
    p_prorationfactor numeric(9,6) DEFAULT NULL,
    p_revenuerecognitiontypeid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_cancellationeffectivedate_clear boolean DEFAULT false,
    p_cancellationeffectivedate date DEFAULT NULL,
    p_quantity integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionTerms" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SubscriptionTerm"
        (
            "ID",
            "SubscriptionID",
            "TermNumber",
            "OrderLineID",
            "StartDate",
            "EndDate",
            "Amount",
            "IsProrated",
            "ProrationFactor",
            "RevenueRecognitionTypeID",
            "Status",
            "CanceledAt",
            "CancellationEffectiveDate",
            "Quantity"
        )
    VALUES
        (
            v_new_id,
            p_subscriptionid,
            p_termnumber,
            p_orderlineid,
            p_startdate,
            p_enddate,
            p_amount,
            COALESCE(p_isprorated, false),
            CASE WHEN p_prorationfactor_clear = true THEN NULL ELSE p_prorationfactor END,
            p_revenuerecognitiontypeid,
            COALESCE(p_status, 'Scheduled'::character varying),
            CASE WHEN p_canceledat_clear = true THEN NULL ELSE p_canceledat END,
            CASE WHEN p_cancellationeffectivedate_clear = true THEN NULL ELSE p_cancellationeffectivedate END,
            COALESCE(p_quantity, 1)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionTerms"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionTerm" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionTerm" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSubscriptionTerm'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSubscriptionTerm"(
    p_id uuid,
    p_subscriptionid uuid DEFAULT NULL,
    p_termnumber integer DEFAULT NULL,
    p_orderlineid uuid DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_enddate date DEFAULT NULL,
    p_amount numeric(18,2) DEFAULT NULL,
    p_isprorated boolean DEFAULT NULL,
    p_prorationfactor_clear boolean DEFAULT false,
    p_prorationfactor numeric(9,6) DEFAULT NULL,
    p_revenuerecognitiontypeid uuid DEFAULT NULL,
    p_status text DEFAULT NULL,
    p_canceledat_clear boolean DEFAULT false,
    p_canceledat timestamp with time zone DEFAULT NULL,
    p_cancellationeffectivedate_clear boolean DEFAULT false,
    p_cancellationeffectivedate date DEFAULT NULL,
    p_quantity integer DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionTerms" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SubscriptionTerm"
    SET
        "SubscriptionID" = COALESCE(p_subscriptionid, "SubscriptionID"),
        "TermNumber" = COALESCE(p_termnumber, "TermNumber"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "StartDate" = COALESCE(p_startdate, "StartDate"),
        "EndDate" = COALESCE(p_enddate, "EndDate"),
        "Amount" = COALESCE(p_amount, "Amount"),
        "IsProrated" = COALESCE(p_isprorated, "IsProrated"),
        "ProrationFactor" = CASE WHEN p_prorationfactor_clear = true THEN NULL ELSE COALESCE(p_prorationfactor, "ProrationFactor") END,
        "RevenueRecognitionTypeID" = COALESCE(p_revenuerecognitiontypeid, "RevenueRecognitionTypeID"),
        "Status" = COALESCE(p_status, "Status"),
        "CanceledAt" = CASE WHEN p_canceledat_clear = true THEN NULL ELSE COALESCE(p_canceledat, "CanceledAt") END,
        "CancellationEffectiveDate" = CASE WHEN p_cancellationeffectivedate_clear = true THEN NULL ELSE COALESCE(p_cancellationeffectivedate, "CancellationEffectiveDate") END,
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionTerms"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionTerm" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionTerm" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscriptionTerm'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscriptionTerm"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SubscriptionTerm"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionTerm" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionTerm" TO "cdp_Integration";

-- ============================================================
-- PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Types (SubscriptionType)
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateSubscriptionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateSubscriptionType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass_clear boolean DEFAULT false,
    p_driverclass text DEFAULT NULL,
    p_subscriberscope text DEFAULT NULL,
    p_benefitmodel text DEFAULT NULL,
    p_startmode text DEFAULT NULL,
    p_deferredstartdays_clear boolean DEFAULT false,
    p_deferredstartdays integer DEFAULT NULL,
    p_anchormonth_clear boolean DEFAULT false,
    p_anchormonth smallint DEFAULT NULL,
    p_anchorday_clear boolean DEFAULT false,
    p_anchorday smallint DEFAULT NULL,
    p_partialperiodmode_clear boolean DEFAULT false,
    p_partialperiodmode text DEFAULT NULL,
    p_defaulttermmonths_clear boolean DEFAULT false,
    p_defaulttermmonths integer DEFAULT NULL,
    p_billingcadence text DEFAULT NULL,
    p_recognitioncadence text DEFAULT NULL,
    p_customcycledays_clear boolean DEFAULT false,
    p_customcycledays integer DEFAULT NULL,
    p_trialdays integer DEFAULT NULL,
    p_concurrencymode text DEFAULT NULL,
    p_reactivationmode text DEFAULT NULL,
    p_reactivationwindowdays_clear boolean DEFAULT false,
    p_reactivationwindowdays integer DEFAULT NULL,
    p_autorenewdefault boolean DEFAULT NULL,
    p_renewalleaddays_clear boolean DEFAULT false,
    p_renewalleaddays integer DEFAULT NULL,
    p_cancellationmode text DEFAULT NULL,
    p_cancellationrefundmode text DEFAULT NULL,
    p_cancellationwindowdays_clear boolean DEFAULT false,
    p_cancellationwindowdays integer DEFAULT NULL,
    p_graceperioddays integer DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."SubscriptionType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "DriverClass" = CASE WHEN p_driverclass_clear = true THEN NULL ELSE COALESCE(p_driverclass, "DriverClass") END,
        "SubscriberScope" = COALESCE(p_subscriberscope, "SubscriberScope"),
        "BenefitModel" = COALESCE(p_benefitmodel, "BenefitModel"),
        "StartMode" = COALESCE(p_startmode, "StartMode"),
        "DeferredStartDays" = CASE WHEN p_deferredstartdays_clear = true THEN NULL ELSE COALESCE(p_deferredstartdays, "DeferredStartDays") END,
        "AnchorMonth" = CASE WHEN p_anchormonth_clear = true THEN NULL ELSE COALESCE(p_anchormonth, "AnchorMonth") END,
        "AnchorDay" = CASE WHEN p_anchorday_clear = true THEN NULL ELSE COALESCE(p_anchorday, "AnchorDay") END,
        "PartialPeriodMode" = CASE WHEN p_partialperiodmode_clear = true THEN NULL ELSE COALESCE(p_partialperiodmode, "PartialPeriodMode") END,
        "DefaultTermMonths" = CASE WHEN p_defaulttermmonths_clear = true THEN NULL ELSE COALESCE(p_defaulttermmonths, "DefaultTermMonths") END,
        "BillingCadence" = COALESCE(p_billingcadence, "BillingCadence"),
        "RecognitionCadence" = COALESCE(p_recognitioncadence, "RecognitionCadence"),
        "CustomCycleDays" = CASE WHEN p_customcycledays_clear = true THEN NULL ELSE COALESCE(p_customcycledays, "CustomCycleDays") END,
        "TrialDays" = COALESCE(p_trialdays, "TrialDays"),
        "ConcurrencyMode" = COALESCE(p_concurrencymode, "ConcurrencyMode"),
        "ReactivationMode" = COALESCE(p_reactivationmode, "ReactivationMode"),
        "ReactivationWindowDays" = CASE WHEN p_reactivationwindowdays_clear = true THEN NULL ELSE COALESCE(p_reactivationwindowdays, "ReactivationWindowDays") END,
        "AutoRenewDefault" = COALESCE(p_autorenewdefault, "AutoRenewDefault"),
        "RenewalLeadDays" = CASE WHEN p_renewalleaddays_clear = true THEN NULL ELSE COALESCE(p_renewalleaddays, "RenewalLeadDays") END,
        "CancellationMode" = COALESCE(p_cancellationmode, "CancellationMode"),
        "CancellationRefundMode" = COALESCE(p_cancellationrefundmode, "CancellationRefundMode"),
        "CancellationWindowDays" = CASE WHEN p_cancellationwindowdays_clear = true THEN NULL ELSE COALESCE(p_cancellationwindowdays, "CancellationWindowDays") END,
        "GracePeriodDays" = COALESCE(p_graceperioddays, "GracePeriodDays"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateSubscriptionType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteSubscriptionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spDeleteSubscriptionType"(
    p_id uuid
) RETURNS TABLE("ID" uuid) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN
    DELETE FROM __mj_bizappsorders."SubscriptionType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::uuid AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spDeleteSubscriptionType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Charge Types (ChargeType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateChargeType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateChargeType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_category text DEFAULT NULL,
    p_basis text DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_allowsoverride boolean DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwChargeTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ChargeType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "Category",
            "Basis",
            "Sequence",
            "AllowsOverride",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_category,
            COALESCE(p_basis, 'LineNet'::character varying),
            COALESCE(p_sequence, 0),
            COALESCE(p_allowsoverride, true),
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwChargeTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateChargeType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateChargeType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Provider Types (PaymentProviderType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentProviderType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentProviderType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass_clear boolean DEFAULT false,
    p_driverclass text DEFAULT NULL,
    p_supportstokenization boolean DEFAULT NULL,
    p_supportsrefund boolean DEFAULT NULL,
    p_supportswebhooks boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_supportssubscriptionbilling boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentProviderTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentProviderType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "DriverClass",
            "SupportsTokenization",
            "SupportsRefund",
            "SupportsWebhooks",
            "Sequence",
            "IsActive",
            "SupportsSubscriptionBilling"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_driverclass_clear = true THEN NULL ELSE p_driverclass END,
            COALESCE(p_supportstokenization, false),
            COALESCE(p_supportsrefund, false),
            COALESCE(p_supportswebhooks, false),
            COALESCE(p_sequence, 0),
            COALESCE(p_isactive, true),
            COALESCE(p_supportssubscriptionbilling, false)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentProviderTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentProviderType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Terms Types (PaymentTermsType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentTermsType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentTermsType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_netdays integer DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentTermsTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentTermsType"
        (
            "ID",
            "Code",
            "Name",
            "NetDays",
            "Description",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            COALESCE(p_netdays, 0),
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentTermsTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentTermsType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentTermsType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Payment Types (PaymentType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePaymentType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePaymentType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_isreversal boolean DEFAULT NULL,
    p_requiresprovider boolean DEFAULT NULL,
    p_requiresinstrument boolean DEFAULT NULL,
    p_requiresreference boolean DEFAULT NULL,
    p_detailextensionentity_clear boolean DEFAULT false,
    p_detailextensionentity text DEFAULT NULL,
    p_bookprocessingfeeinline boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPaymentTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PaymentType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "IsReversal",
            "RequiresProvider",
            "RequiresInstrument",
            "RequiresReference",
            "DetailExtensionEntity",
            "BookProcessingFeeInline",
            "Sequence",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_isreversal, false),
            COALESCE(p_requiresprovider, false),
            COALESCE(p_requiresinstrument, false),
            COALESCE(p_requiresreference, false),
            CASE WHEN p_detailextensionentity_clear = true THEN NULL ELSE p_detailextensionentity END,
            COALESCE(p_bookprocessingfeeinline, false),
            COALESCE(p_sequence, 0),
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPaymentTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePaymentType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Product Types (ProductType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProductType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateProductType"(
    p_id uuid DEFAULT NULL,
    p_code_clear boolean DEFAULT false,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_requiresfulfillment boolean DEFAULT NULL,
    p_defaultrevenuerecognitiontypeid_clear boolean DEFAULT false,
    p_defaultrevenuerecognitiontypeid uuid DEFAULT NULL,
    p_defaultistaxable boolean DEFAULT NULL,
    p_defaulttaxcategory_clear boolean DEFAULT false,
    p_defaulttaxcategory text DEFAULT NULL,
    p_defaultsubscriptiontypeid_clear boolean DEFAULT false,
    p_defaultsubscriptiontypeid uuid DEFAULT NULL,
    p_productextensionentity_clear boolean DEFAULT false,
    p_productextensionentity text DEFAULT NULL,
    p_orderlineextensionentity_clear boolean DEFAULT false,
    p_orderlineextensionentity text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_defaultentitlementgranttiming text DEFAULT NULL,
    p_defaultentitlementquantitymode text DEFAULT NULL,
    p_defaultentitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration text DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."ProductType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "RequiresFulfillment",
            "DefaultRevenueRecognitionTypeID",
            "DefaultIsTaxable",
            "DefaultTaxCategory",
            "DefaultSubscriptionTypeID",
            "ProductExtensionEntity",
            "OrderLineExtensionEntity",
            "IsActive",
            "DefaultEntitlementGrantTiming",
            "DefaultEntitlementQuantityMode",
            "DefaultEntitlementValidityMode",
            "PricingDriverClass",
            "Configuration",
            "RequiresSaleApproval"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_code_clear = true THEN NULL ELSE p_code END,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_requiresfulfillment, false),
            CASE WHEN p_defaultrevenuerecognitiontypeid_clear = true THEN NULL ELSE p_defaultrevenuerecognitiontypeid END,
            COALESCE(p_defaultistaxable, true),
            CASE WHEN p_defaulttaxcategory_clear = true THEN NULL ELSE p_defaulttaxcategory END,
            CASE WHEN p_defaultsubscriptiontypeid_clear = true THEN NULL ELSE p_defaultsubscriptiontypeid END,
            CASE WHEN p_productextensionentity_clear = true THEN NULL ELSE p_productextensionentity END,
            CASE WHEN p_orderlineextensionentity_clear = true THEN NULL ELSE p_orderlineextensionentity END,
            COALESCE(p_isactive, true),
            COALESCE(p_defaultentitlementgranttiming, 'OnConfirm'::character varying),
            COALESCE(p_defaultentitlementquantitymode, 'PerUnit'::character varying),
            COALESCE(p_defaultentitlementvaliditymode, 'Perpetual'::character varying),
            CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE p_pricingdriverclass END,
            CASE WHEN p_configuration_clear = true THEN NULL ELSE p_configuration END,
            CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE p_requiressaleapproval END
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateProductType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProductType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateProductType"(
    p_id uuid,
    p_code_clear boolean DEFAULT false,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_requiresfulfillment boolean DEFAULT NULL,
    p_defaultrevenuerecognitiontypeid_clear boolean DEFAULT false,
    p_defaultrevenuerecognitiontypeid uuid DEFAULT NULL,
    p_defaultistaxable boolean DEFAULT NULL,
    p_defaulttaxcategory_clear boolean DEFAULT false,
    p_defaulttaxcategory text DEFAULT NULL,
    p_defaultsubscriptiontypeid_clear boolean DEFAULT false,
    p_defaultsubscriptiontypeid uuid DEFAULT NULL,
    p_productextensionentity_clear boolean DEFAULT false,
    p_productextensionentity text DEFAULT NULL,
    p_orderlineextensionentity_clear boolean DEFAULT false,
    p_orderlineextensionentity text DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_defaultentitlementgranttiming text DEFAULT NULL,
    p_defaultentitlementquantitymode text DEFAULT NULL,
    p_defaultentitlementvaliditymode text DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass text DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration text DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwProductTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."ProductType"
    SET
        "Code" = CASE WHEN p_code_clear = true THEN NULL ELSE COALESCE(p_code, "Code") END,
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "RequiresFulfillment" = COALESCE(p_requiresfulfillment, "RequiresFulfillment"),
        "DefaultRevenueRecognitionTypeID" = CASE WHEN p_defaultrevenuerecognitiontypeid_clear = true THEN NULL ELSE COALESCE(p_defaultrevenuerecognitiontypeid, "DefaultRevenueRecognitionTypeID") END,
        "DefaultIsTaxable" = COALESCE(p_defaultistaxable, "DefaultIsTaxable"),
        "DefaultTaxCategory" = CASE WHEN p_defaulttaxcategory_clear = true THEN NULL ELSE COALESCE(p_defaulttaxcategory, "DefaultTaxCategory") END,
        "DefaultSubscriptionTypeID" = CASE WHEN p_defaultsubscriptiontypeid_clear = true THEN NULL ELSE COALESCE(p_defaultsubscriptiontypeid, "DefaultSubscriptionTypeID") END,
        "ProductExtensionEntity" = CASE WHEN p_productextensionentity_clear = true THEN NULL ELSE COALESCE(p_productextensionentity, "ProductExtensionEntity") END,
        "OrderLineExtensionEntity" = CASE WHEN p_orderlineextensionentity_clear = true THEN NULL ELSE COALESCE(p_orderlineextensionentity, "OrderLineExtensionEntity") END,
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "DefaultEntitlementGrantTiming" = COALESCE(p_defaultentitlementgranttiming, "DefaultEntitlementGrantTiming"),
        "DefaultEntitlementQuantityMode" = COALESCE(p_defaultentitlementquantitymode, "DefaultEntitlementQuantityMode"),
        "DefaultEntitlementValidityMode" = COALESCE(p_defaultentitlementvaliditymode, "DefaultEntitlementValidityMode"),
        "PricingDriverClass" = CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, "PricingDriverClass") END,
        "Configuration" = CASE WHEN p_configuration_clear = true THEN NULL ELSE COALESCE(p_configuration, "Configuration") END,
        "RequiresSaleApproval" = CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE COALESCE(p_requiressaleapproval, "RequiresSaleApproval") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwProductTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateProductType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Promotion Types (PromotionType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreatePromotionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreatePromotionType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwPromotionTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."PromotionType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "Sequence",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            COALESCE(p_sequence, 0),
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwPromotionTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreatePromotionType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Revenue Recognition Types (RevenueRecognitionType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateRevenueRecognitionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateRevenueRecognitionType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass text DEFAULT NULL,
    p_isdeferred boolean DEFAULT NULL,
    p_requiresserviceperiod boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_schedulebasis text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwRevenueRecognitionTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."RevenueRecognitionType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "DriverClass",
            "IsDeferred",
            "RequiresServicePeriod",
            "Sequence",
            "IsActive",
            "ScheduleBasis"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            p_driverclass,
            COALESCE(p_isdeferred, false),
            COALESCE(p_requiresserviceperiod, false),
            COALESCE(p_sequence, 0),
            COALESCE(p_isactive, true),
            COALESCE(p_schedulebasis, 'AtBooking'::character varying)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwRevenueRecognitionTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateRevenueRecognitionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateRevenueRecognitionType" TO "cdp_Integration";

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateRevenueRecognitionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spUpdateRevenueRecognitionType"(
    p_id uuid,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass text DEFAULT NULL,
    p_isdeferred boolean DEFAULT NULL,
    p_requiresserviceperiod boolean DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL,
    p_schedulebasis text DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwRevenueRecognitionTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE __mj_bizappsorders."RevenueRecognitionType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "DriverClass" = COALESCE(p_driverclass, "DriverClass"),
        "IsDeferred" = COALESCE(p_isdeferred, "IsDeferred"),
        "RequiresServicePeriod" = COALESCE(p_requiresserviceperiod, "RequiresServicePeriod"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "ScheduleBasis" = COALESCE(p_schedulebasis, "ScheduleBasis"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwRevenueRecognitionTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateRevenueRecognitionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spUpdateRevenueRecognitionType" TO "cdp_Integration";

-- ============================================================
-- Typed PostgreSQL CRUD Functions for MJ_BizApps_Orders: Subscription Types (SubscriptionType)
-- Replaces p_data jsonb/void seed stubs from V202607061432
-- ============================================================

DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateSubscriptionType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;
CREATE OR REPLACE FUNCTION __mj_bizappsorders."spCreateSubscriptionType"(
    p_id uuid DEFAULT NULL,
    p_code text DEFAULT NULL,
    p_name text DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description text DEFAULT NULL,
    p_driverclass_clear boolean DEFAULT false,
    p_driverclass text DEFAULT NULL,
    p_subscriberscope text DEFAULT NULL,
    p_benefitmodel text DEFAULT NULL,
    p_startmode text DEFAULT NULL,
    p_deferredstartdays_clear boolean DEFAULT false,
    p_deferredstartdays integer DEFAULT NULL,
    p_anchormonth_clear boolean DEFAULT false,
    p_anchormonth smallint DEFAULT NULL,
    p_anchorday_clear boolean DEFAULT false,
    p_anchorday smallint DEFAULT NULL,
    p_partialperiodmode_clear boolean DEFAULT false,
    p_partialperiodmode text DEFAULT NULL,
    p_defaulttermmonths_clear boolean DEFAULT false,
    p_defaulttermmonths integer DEFAULT NULL,
    p_billingcadence text DEFAULT NULL,
    p_recognitioncadence text DEFAULT NULL,
    p_customcycledays_clear boolean DEFAULT false,
    p_customcycledays integer DEFAULT NULL,
    p_trialdays integer DEFAULT NULL,
    p_concurrencymode text DEFAULT NULL,
    p_reactivationmode text DEFAULT NULL,
    p_reactivationwindowdays_clear boolean DEFAULT false,
    p_reactivationwindowdays integer DEFAULT NULL,
    p_autorenewdefault boolean DEFAULT NULL,
    p_renewalleaddays_clear boolean DEFAULT false,
    p_renewalleaddays integer DEFAULT NULL,
    p_cancellationmode text DEFAULT NULL,
    p_cancellationrefundmode text DEFAULT NULL,
    p_cancellationwindowdays_clear boolean DEFAULT false,
    p_cancellationwindowdays integer DEFAULT NULL,
    p_graceperioddays integer DEFAULT NULL,
    p_sequence integer DEFAULT NULL,
    p_isactive boolean DEFAULT NULL
) RETURNS SETOF __mj_bizappsorders."vwSubscriptionTypes" AS $$
DECLARE
    v_new_id uuid;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO __mj_bizappsorders."SubscriptionType"
        (
            "ID",
            "Code",
            "Name",
            "Description",
            "DriverClass",
            "SubscriberScope",
            "BenefitModel",
            "StartMode",
            "DeferredStartDays",
            "AnchorMonth",
            "AnchorDay",
            "PartialPeriodMode",
            "DefaultTermMonths",
            "BillingCadence",
            "RecognitionCadence",
            "CustomCycleDays",
            "TrialDays",
            "ConcurrencyMode",
            "ReactivationMode",
            "ReactivationWindowDays",
            "AutoRenewDefault",
            "RenewalLeadDays",
            "CancellationMode",
            "CancellationRefundMode",
            "CancellationWindowDays",
            "GracePeriodDays",
            "Sequence",
            "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
            p_name,
            CASE WHEN p_description_clear = true THEN NULL ELSE p_description END,
            CASE WHEN p_driverclass_clear = true THEN NULL ELSE p_driverclass END,
            COALESCE(p_subscriberscope, 'Either'::character varying),
            COALESCE(p_benefitmodel, 'Holder'::character varying),
            COALESCE(p_startmode, 'Immediate'::character varying),
            CASE WHEN p_deferredstartdays_clear = true THEN NULL ELSE p_deferredstartdays END,
            CASE WHEN p_anchormonth_clear = true THEN NULL ELSE p_anchormonth END,
            CASE WHEN p_anchorday_clear = true THEN NULL ELSE p_anchorday END,
            CASE WHEN p_partialperiodmode_clear = true THEN NULL ELSE p_partialperiodmode END,
            CASE WHEN p_defaulttermmonths_clear = true THEN NULL ELSE p_defaulttermmonths END,
            COALESCE(p_billingcadence, 'Annual'::character varying),
            COALESCE(p_recognitioncadence, 'MatchBilling'::character varying),
            CASE WHEN p_customcycledays_clear = true THEN NULL ELSE p_customcycledays END,
            COALESCE(p_trialdays, 0),
            COALESCE(p_concurrencymode, 'ExtendExisting'::character varying),
            COALESCE(p_reactivationmode, 'AlwaysCreateNew'::character varying),
            CASE WHEN p_reactivationwindowdays_clear = true THEN NULL ELSE p_reactivationwindowdays END,
            COALESCE(p_autorenewdefault, true),
            CASE WHEN p_renewalleaddays_clear = true THEN NULL ELSE p_renewalleaddays END,
            COALESCE(p_cancellationmode, 'EndOfTerm'::character varying),
            COALESCE(p_cancellationrefundmode, 'NoRefund'::character varying),
            CASE WHEN p_cancellationwindowdays_clear = true THEN NULL ELSE p_cancellationwindowdays END,
            COALESCE(p_graceperioddays, 0),
            COALESCE(p_sequence, 0),
            COALESCE(p_isactive, true)
        );

    RETURN QUERY
    SELECT * FROM __mj_bizappsorders."vwSubscriptionTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionType" TO "cdp_Developer";
GRANT EXECUTE ON FUNCTION __mj_bizappsorders."spCreateSubscriptionType" TO "cdp_Integration";

-- ============================================================================
-- BEFORE UPDATE Triggers for __mj_UpdatedAt across all Orders tables
-- ============================================================================
-- Ensures __mj_UpdatedAt advances on every UPDATE (via spUpdate* or direct
-- SQL), matching MJ PostgreSQL CodeGen conventions for cache invalidation.
CREATE OR REPLACE FUNCTION __mj_bizappsorders."fn_trg_update_mj_updated_at"()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW."__mj_UpdatedAt" := NOW();
    RETURN NEW;
END;
$$;

DO $trg$
DECLARE
    v_tbl TEXT;
BEGIN
    FOR v_tbl IN
        SELECT c.table_name
        FROM information_schema.columns c
        JOIN information_schema.tables t
          ON t.table_schema = c.table_schema
         AND t.table_name = c.table_name
        WHERE c.table_schema = '__mj_bizappsorders'
          AND t.table_type = 'BASE TABLE'
          AND c.column_name = '__mj_UpdatedAt'
        ORDER BY c.table_name
    LOOP
        EXECUTE format(
            'DROP TRIGGER IF EXISTS "trg_update_mj_updated_at" ON __mj_bizappsorders.%I',
            v_tbl
        );
        EXECUTE format(
            'CREATE TRIGGER "trg_update_mj_updated_at" BEFORE UPDATE ON __mj_bizappsorders.%I FOR EACH ROW EXECUTE FUNCTION __mj_bizappsorders."fn_trg_update_mj_updated_at"()',
            v_tbl
        );
    END LOOP;
END
$trg$;
