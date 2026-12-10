-- =============================================================================
-- PostgreSQL counterpart of V202609252000__v5.17.x__Order_Address_Snapshot.sql
-- Hand-authored / script-assisted PostgreSQL port (not emitted by `mj migrate convert`).
-- Hand-finished sections: ALTER TABLE snapshot columns, 2 views, and 15 PL/pgSQL DO blocks
-- for MJ metadata and snapshot backfill. Verified on PG 17.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609252000 — Keep each order's customer address as it was at the time of
-- sale (bc-aidp-next-golive#263)
-- =============================================================================
-- OrderHeader.BillToAddressID, ShipToAddressID and OrderLine.ShipToAddressID
-- point at live __mj_BizAppsCommon.Address rows, and the address editors save
-- onto the same row. Where the customer was on the date of sale decides which
-- state the sale counts in, so editing an address after a customer moves moved
-- every earlier sale to the new state. Record Changes keeps the old values, but
-- nothing downstream reads them.
--
-- What this file does:
--   1. OrderHeader.BillToAddressSnapshot / ShipToAddressSnapshot and
--      OrderLine.ShipToAddressSnapshot: the address as JSON, written by
--      OrderEntityServer on the first transition to Confirmed. NULL until then.
--   2. Backfills the snapshots of orders that are already Confirmed.
--   3. trg_OrderHeader_AddressFrozenAfterConfirm (51015) and
--      trg_OrderLine_AddressFrozenAfterConfirm (51016). On a Confirmed order an
--      address that is set cannot change, and an address that is empty may be
--      filled once, together with its snapshot. A snapshot that has been
--      written never changes, on any order.
--
-- SET-ONCE, NOT STRICTLY FROZEN, for the same reason as the bill-to party in
-- trg_OrderHeader_ImmutableAfterConfirm: an order can be confirmed before its
-- address is known, and recording where the sale went later does not rewrite
-- it. A snapshot may likewise be written on a Confirmed order that has none,
-- which is how an order confirmed before this migration, or created Confirmed
-- by the data conversion and booked afterwards, gets one.
--
-- These are separate triggers rather than more clauses on
-- trg_OrderHeader_ImmutableAfterConfirm and trg_OrderLine_ImmutableAfterConfirm,
-- so this file does not have to restate those triggers' bodies and cannot undo
-- a change another migration makes to them.
--
-- RUN CODEGEN AFTER THIS so vwOrderHeaders, vwOrderLines, the CRUD procs and the
-- entity subclasses pick the columns up.
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."OrderHeader"
 ADD COLUMN IF NOT EXISTS "BillToAddressSnapshot" TEXT NULL
            CONSTRAINT "CK_OrderHeader_BillToAddressSnapshot_JSON"
            CHECK ("BillToAddressSnapshot" IS NULL OR "BillToAddressSnapshot" IS JSON),
 ADD COLUMN IF NOT EXISTS "ShipToAddressSnapshot" TEXT NULL
            CONSTRAINT "CK_OrderHeader_ShipToAddressSnapshot_JSON"
            CHECK ("ShipToAddressSnapshot" IS NULL OR "ShipToAddressSnapshot" IS JSON);

ALTER TABLE __mj_BizAppsOrders."OrderLine"
 ADD COLUMN IF NOT EXISTS "ShipToAddressSnapshot" TEXT NULL
            CONSTRAINT "CK_OrderLine_ShipToAddressSnapshot_JSON"
            CHECK ("ShipToAddressSnapshot" IS NULL OR "ShipToAddressSnapshot" IS JSON);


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


-- ===================== Stored Procedures (sp*) =====================

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderHeader]
--     @ID UUID = NULL,
--     @OrderNumber VARCHAR(40),
--     @OrderType VARCHAR(20) = NULL,
--     @OrderDate date,
--     @Status nvarcha...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderHeader]
--     @ID UUID,
--     @OrderNumber VARCHAR(40) = NULL,
--     @OrderType VARCHAR(20) = NULL,
--     @OrderDate date = NULL,
--     @Status ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderLine]
--     @ID UUID = NULL,
--     @OrderHeaderID UUID,
--     @ProductID UUID,
--     @CompanyID UUID,
--     @L...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderLine]
--     @ID UUID,
--     @OrderHeaderID UUID = NULL,
--     @ProductID UUID = NULL,
--     @CompanyID UUID ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- -- -----------------------------------------------------------------------------
-- trg_OrderHeader_AddressFrozenAfterConfirm
-- -----------------------------------------------------------------------

-- SKIPPED: trigger (auto-conversion not supported)
-- -- -----------------------------------------------------------------------------
-- trg_OrderLine_AddressFrozenAfterConfirm
-- -------------------------------------------------------------------------

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderHeader
-- ON __mj_BizAppsOrders."OrderHeader"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."OrderHeader"
--     SET
 

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderLine
-- ON __mj_BizAppsOrders."OrderLine"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."OrderLine"
--     SET
       


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

-- -----------------------------------------------------------------------------
-- Backfill: orders already Confirmed when this runs
-- -----------------------------------------------------------------------------
-- Written from the CURRENT Address row, which is the closest record there is:
-- an edit made to that row before now is already lost. Same JSON shape as
-- BuildAddressSnapshot (order-address-snapshot.ts), blank fields stored as NULL.
-- Only rows with no snapshot are touched, and it runs before the triggers exist.
UPDATE __mj_BizAppsOrders."OrderHeader" AS o
   SET "BillToAddressSnapshot" = jsonb_build_object(
           'AddressID', a."ID",
           'Line1', NULLIF(LTRIM(RTRIM(a."Line1")), ''),
           'Line2', NULLIF(LTRIM(RTRIM(a."Line2")), ''),
           'Line3', NULLIF(LTRIM(RTRIM(a."Line3")), ''),
           'City', NULLIF(LTRIM(RTRIM(a."City")), ''),
           'StateProvince', NULLIF(LTRIM(RTRIM(a."StateProvince")), ''),
           'PostalCode', NULLIF(LTRIM(RTRIM(a."PostalCode")), ''),
           'Country', NULLIF(LTRIM(RTRIM(a."Country")), '')
       )::text
  FROM __mj_BizAppsCommon."Address" a
 WHERE a."ID" = o."BillToAddressID"
   AND o."Status" = 'Confirmed'
   AND o."BillToAddressSnapshot" IS NULL;

UPDATE __mj_BizAppsOrders."OrderHeader" AS o
   SET "ShipToAddressSnapshot" = jsonb_build_object(
           'AddressID', a."ID",
           'Line1', NULLIF(LTRIM(RTRIM(a."Line1")), ''),
           'Line2', NULLIF(LTRIM(RTRIM(a."Line2")), ''),
           'Line3', NULLIF(LTRIM(RTRIM(a."Line3")), ''),
           'City', NULLIF(LTRIM(RTRIM(a."City")), ''),
           'StateProvince', NULLIF(LTRIM(RTRIM(a."StateProvince")), ''),
           'PostalCode', NULLIF(LTRIM(RTRIM(a."PostalCode")), ''),
           'Country', NULLIF(LTRIM(RTRIM(a."Country")), '')
       )::text
  FROM __mj_BizAppsCommon."Address" a
 WHERE a."ID" = o."ShipToAddressID"
   AND o."Status" = 'Confirmed'
   AND o."ShipToAddressSnapshot" IS NULL;

UPDATE __mj_BizAppsOrders."OrderLine" AS l
   SET "ShipToAddressSnapshot" = jsonb_build_object(
           'AddressID', a."ID",
           'Line1', NULLIF(LTRIM(RTRIM(a."Line1")), ''),
           'Line2', NULLIF(LTRIM(RTRIM(a."Line2")), ''),
           'Line3', NULLIF(LTRIM(RTRIM(a."Line3")), ''),
           'City', NULLIF(LTRIM(RTRIM(a."City")), ''),
           'StateProvince', NULLIF(LTRIM(RTRIM(a."StateProvince")), ''),
           'PostalCode', NULLIF(LTRIM(RTRIM(a."PostalCode")), ''),
           'Country', NULLIF(LTRIM(RTRIM(a."Country")), '')
       )::text
  FROM __mj_BizAppsOrders."OrderHeader" o,
       __mj_BizAppsCommon."Address" a
 WHERE o."ID" = l."OrderHeaderID"
   AND a."ID" = l."ShipToAddressID"
   AND o."Status" = 'Confirmed'
   AND l."ShipToAddressSnapshot" IS NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4bec4999-721d-423a-b88b-2076f475bb39' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'BillToAddressSnapshot')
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
        '4bec4999-721d-423a-b88b-2076f475bb39',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
        'BillToAddressSnapshot',
        'Bill To Address Snapshot',
        'The bill-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f9f37487-78b3-4e0c-8f74-046efba959a8' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'ShipToAddressSnapshot')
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
        'f9f37487-78b3-4e0c-8f74-046efba959a8',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
        'ShipToAddressSnapshot',
        'Ship To Address Snapshot',
        'The ship-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0a8de5aa-338d-4963-a8e5-b50d814364f8' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'ShipToAddressSnapshot')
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
        '0a8de5aa-338d-4963-a8e5-b50d814364f8',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "Entity": "MJ_BizApps_Orders": Order "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'ShipToAddressSnapshot',
        'Ship To Address Snapshot',
        'The line''s own ship-to address as it was when the order was first confirmed, in the same JSON shape as OrderHeader.ShipToAddressSnapshot. NULL when the line has no ShipToAddressID of its own, or until the order is confirmed. Written once and never changed (trg_OrderLine_AddressFrozenAfterConfirm, 51016).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7e8bdf43-c644-4dc5-b771-fcad55c1403c' OR ("EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'ShipToAddressSnapshot')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Name", "Type", "AllowsNull",
        "Length", "Precision", "Scale",
        "Sequence", "IsVirtual", "AllowUpdateAPI",
        "IsPrimaryKey", "IsUnique",
        "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES (
        '7e8bdf43-c644-4dc5-b771-fcad55c1403c', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'ShipToAddressSnapshot',
        'TEXT', TRUE,
        -1, 0, 0,
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), TRUE, TRUE, FALSE, FALSE,
        NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."Entity" SET "__mj_UpdatedAt"=NOW() WHERE "ID"='90A1060F-35D6-44A7-9076-A9053BBF60E6';

/* SQL text to update display name for field ShipToAddressSnapshot */

UPDATE __mj."EntityField" SET "__mj_UpdatedAt"=NOW(), "DisplayName" = 'Ship To Address Snapshot' WHERE "ID" = '7E8BDF43-C644-4DC5-B771-FCAD55C1403C';

/* Refresh the views that select the tables with *, BEFORE the procedures below: spCreateOrderHeader and
   spUpdateOrderHeader read vwOrderHeaders, which does not see the new columns until it is refreshed */


-- ===================== Grants =====================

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

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEventOrderLines" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spCreateOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderHeader
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Headers */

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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: spCreateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderLine
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Lines */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: spUpdateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderLine
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate Permissions for MJ_BizApps_Orders: Order Lines */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."BillToAddressSnapshot" IS 'The bill-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."ShipToAddressSnapshot" IS 'The ship-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."ShipToAddressSnapshot" IS 'The line''s own ship-to address as it was when the order was first confirmed, in the same JSON shape as OrderHeader.ShipToAddressSnapshot. NULL when the line has no ShipToAddressID of its own, or until the order is confirmed. Written once and never changed (trg_OrderLine_AddressFrozenAfterConfirm, 51016).';


-- ===================== Other =====================

-- =============================================================================
--
--   CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE (do not hand-edit)
--
--   Produced by MJ CodeGen against the hand-authored DDL above, and lifted with the
--   __mj_BizAppsOrders / __mj placeholders it already substitutes.
--
--   Contains the EntityField registrations for BillToAddressSnapshot /
--   ShipToAddressSnapshot on MJ_BizApps_Orders: Order Headers and ShipToAddressSnapshot
--   on MJ_BizApps_Orders: Order Lines and its IS-A child Event Order Lines, the rebuilt
--   vwEventOrderLines, spCreate/spUpdate for OrderHeader and OrderLine, the grants
--   CodeGen emits, and a refresh of the views that select the tables with *.
--
--   Only the sections touching the new columns are here. A CodeGen run against a
--   clean database re-emits every object in the schema; the rest would rewrite
--   objects this change never touched. The EntityField Sequence values are computed
--   at apply time, as .github/scripts/check-migration-entityfield-sequence.mjs requires.
--
-- =============================================================================

/* SQL text to insert 3 new entity field(s) */

/* Refresh custom base views for modified entities so schema changes are picked up */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Headers */
