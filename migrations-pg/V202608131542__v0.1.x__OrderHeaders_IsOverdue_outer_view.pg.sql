-- =============================================================================
-- PostgreSQL counterpart of V202608131542__v0.1.x__OrderHeaders_IsOverdue_outer_view.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 1 PL/pgSQL function(s)
-- and 9 metadata/guard DO block(s) hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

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


-- ===================== Helper Functions (fn*) =====================

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."fnOrderHeaderReversesOrderHeaderID_GetRootID"(
    p_RecordID UUID,
    p_ParentID UUID
)
RETURNS TABLE("RootID" UUID)
LANGUAGE SQL
AS $fn$
    WITH RECURSIVE CTE_RootParent AS (
        SELECT
            "ID",
            "ReversesOrderHeaderID",
            "ID" AS "RootParentID",
            0 AS "Depth"
        FROM
            __mj_BizAppsOrders."OrderHeader"
        WHERE
            "ID" = COALESCE(p_ParentID, p_RecordID)

        UNION ALL

        SELECT
            c."ID",
            c."ReversesOrderHeaderID",
            c."ID" AS "RootParentID",
            p."Depth" + 1 AS "Depth"
        FROM
            __mj_BizAppsOrders."OrderHeader" c
        INNER JOIN
            CTE_RootParent p ON c."ID" = p."ReversesOrderHeaderID"
        WHERE
            p."Depth" < 100
    )
    SELECT         "RootParentID" AS RootID
    FROM
        CTE_RootParent
    WHERE
        "ReversesOrderHeaderID" IS NULL
    ORDER BY
        "RootParentID"

LIMIT 1;
$fn$;


-- ===================== Views =====================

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
    "mjBizAppsCommonAddress_BillToAddressID"."Line1" AS "BillToAddress",
    "mjBizAppsCommonAddress_ShipToAddressID"."Line1" AS "ShipToAddress",
    "mjBizAppsCommonOrganization_ShipToOrganizationID"."Name" AS "ShipToOrganization",
    "mjBizAppsCommonPerson_ShipToPersonID"."DisplayName" AS "ShipToPerson",
    "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"."Name" AS "PaymentTermsType",
    "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"."Name" AS "InitialPaymentType",
    "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"."Last4" AS "InitialPaymentDetail",
    "MJUser_PostedByUserID"."Name" AS "PostedByUser",
    "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."OrderNumber" AS "ReversesOrderHeader",
    __mj_rgc."Latitude" AS "__mj_Latitude",
    __mj_rgc."Longitude" AS "__mj_Longitude",
    "root_ReversesOrderHeaderID"."RootID" AS "RootReversesOrderHeaderID"
FROM
    __mj_BizAppsOrders."OrderHeader" AS o
INNER JOIN
    __mj."Company" AS "MJCompany_CompanyID"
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
    __mj."User" AS "MJUser_SalesRepUserID"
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
    __mj."User" AS "MJUser_PostedByUserID"
  ON
    o."PostedByUserID" = "MJUser_PostedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"
  ON
    o."ReversesOrderHeaderID" = "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."ID"
LEFT OUTER JOIN
    __mj."vwRecordGeoCodes" AS __mj_rgc
  ON
    __mj_rgc."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
    AND __mj_rgc."RecordID" = CAST(o."ID" AS VARCHAR(450))
    AND __mj_rgc."LocationType" = 'Primary'
LEFT JOIN LATERAL (SELECT * FROM __mj_BizAppsOrders."fnOrderHeaderReversesOrderHeaderID_GetRootID"(o."ID", o."ReversesOrderHeaderID")) AS "root_ReversesOrderHeaderID"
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderHeader]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderHeader]
--     WHERE
--         [ID] = @...


-- ===================== Triggers =====================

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
 


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6652803c-6884-407d-9581-e04047eb978a' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'IsOverdue')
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
        '6652803c-6884-407d-9581-e04047eb978a',
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- "Entity": "MJ_BizApps_Orders": Order "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B') + 51,
        'IsOverdue',
        'Is Overdue',
        NULL,
        'INTEGER',
        4,
        10,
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

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '142D7CE2-5C12-4A68-B7CC-797CBDA164C1' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.__mj_CreatedAt

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '84775F2D-188C-456A-BCA2-EEA35D5FA43A' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.__mj_UpdatedAt

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '2B996B6F-9D47-4EC7-8052-83E346703058' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.__mj_Latitude

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = 'GeoLatitude',
   "CodeType" = NULL
WHERE 
   "ID" = '538B312C-A6AD-48C6-A14C-80F7E7F50083' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.__mj_Longitude

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = 'GeoLongitude',
   "CodeType" = NULL
WHERE 
   "ID" = '6608ACE8-21F5-4DCF-A2FB-0D8B315FBE9B' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.OrderNumber

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '37ED0567-5213-4E33-9123-C88CF3E9A851' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.OrderType

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'C7C1BD22-6968-499B-9FFA-1931BEB97C0C' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.OrderDate

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '41E3A5E2-F717-4220-AC33-8ABC132F8DD0' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.Status

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'DFCEE14E-6200-4025-BF35-06E5A2FDDD8A' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.CompanyID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Company ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '197A4A78-E556-465F-9B0E-FE0F68653B48' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ExternalDocumentNumber

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '9BAFC41D-971D-471E-8613-51A4B801C7D5' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.Description

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'C69830AE-9EA4-48B1-9945-A05330D2DA28' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.Notes

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'D0DA714F-FFE7-423E-ABB1-7CE8C45E0678' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.Company

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Company',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '54079149-DE80-4CEE-B857-AE5ADFFD41A6' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToPersonID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Person ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '4D0979EC-2802-4928-BD90-44FB6D6600D1' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToOrganizationID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Organization ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'BEF24C48-4C7A-452B-BC9A-3BBCD887FC3E' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.SalesRepUserID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Sales Rep User ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '74C76DB8-0C37-4595-A951-6CD5935AAE2A' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToPerson

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Person',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '1ACD14D9-6F12-4283-BBC3-B766EA19648B' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToOrganization

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Organization',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '08B057B1-867E-4C67-B315-16949250187E' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.SalesRepUser

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Sales Rep User',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'B0F46D44-A139-4CBB-8737-8265D5052238' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToAddressID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Address ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '4BA3B34B-6F09-44B9-A7E8-B6F56623A616' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToAddressID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Address ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '7861C923-978D-4255-A7CB-FC5512BEFB32' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToOrganizationID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Organization ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '756D6DD7-DE28-4ED6-87E9-368F97EAABA0' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToPersonID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Person ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '7C38B1D8-4DBC-4AC8-81D8-28358F36CE69' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.RequestedDeliveryDate

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '8712EDC9-85C4-44A4-952C-A1FCDEF9CA53' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.BillToAddress

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Bill To Address',
   "ExtendedType" = 'GeoAddress',
   "CodeType" = NULL
WHERE 
   "ID" = 'A5A7DFCD-E18F-4D44-800D-52CE4339331E' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToAddress

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Address',
   "ExtendedType" = 'GeoAddress',
   "CodeType" = NULL
WHERE 
   "ID" = 'A60F3EE4-CDFB-411D-84AA-821FDFC51138' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToOrganization

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Organization',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '1A791B97-599C-437C-9921-4029F59A4B0D' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ShipToPerson

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Ship To Person',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'E69B1F32-0F13-49AF-B708-7BE54EBFEAB8' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PaymentTermsTypeID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Terms Type ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'C161939B-87E8-4435-A0B0-E5E38CD87E2B' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.TotalGross

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '7AEB02A2-1574-4FC4-ADF1-299328154295' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.AmountPaid

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '72D27F1D-B828-435B-87D4-31068B3CF518' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.Balance

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'B66538B2-A77C-4B69-9B58-30D0D2016CC4' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.DueDate

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '91DC0304-93EE-48A0-B77C-9F3945F8B4F8' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PaymentStatus

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'B3B0238E-9B79-4AA6-98E1-B1EBD5E697ED' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.InitialPaymentTypeID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Initial Payment Type ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '65D58799-EB69-401E-8F7F-9C803CD620A2' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.InitialPaymentAmount

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '8B137EE1-FA08-498E-A222-EAABBE9B79D0' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.InitialPaymentDetailID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Initial Payment Detail ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'CC65F413-7292-4064-A090-AF80299179DB' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PaymentTermsType

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Terms Type',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '295A4FC0-4CA3-4FB2-A5C5-2F07F6DB58AC' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.InitialPaymentType

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Initial Payment Type',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'ADA5CE2D-FA56-41C5-B840-A42F65D55A5D' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.InitialPaymentDetail

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Initial Payment Detail',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'CF4CE14A-2F21-40A1-9C1D-47E967102C15' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.IsOverdue

UPDATE __mj."EntityField"
SET 
   "Category" = 'Financial Summary',
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '6652803C-6884-407D-9581-E04047EB978A' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PostedAt

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'C8D32A33-B85D-4B11-BAE6-D4F0B1BAEC99' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PostedByUserID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Posted By User ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'DEE309B1-B116-4BB3-8F07-48F29E6E0C19' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ReversesOrderHeaderID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Reverses Order Header ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'BD321C1F-E9B0-461B-B8FE-EBCABDFE2B8B' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ReversalReason

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '23D1E09A-DEF7-4BFF-B7F9-7C2CF9E1C9FE' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ApprovalTaskID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Approval Task ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '74D1CA28-83A1-44C0-8E7E-CED44F0F60D0' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ConfirmedAt

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '565015DD-BE0A-4024-BF1F-6CB2A147A5C9' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.PostedByUser

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Posted By User',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '7DBBF93F-3FF6-40BD-8729-2B0C5B69CB43' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.ReversesOrderHeader

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Reverses Order Header',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = 'C516B593-8828-431D-B100-C39F840D0C15' AND "AutoUpdateCategory" = TRUE;

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.RootReversesOrderHeaderID

UPDATE __mj."EntityField"
SET 
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Root Reverses Order Header ID',
   "ExtendedType" = NULL,
   "CodeType" = NULL
WHERE 
   "ID" = '240C21A2-69FB-4656-B8AD-7770D67B07C2' AND "AutoUpdateCategory" = TRUE;

/* Refresh custom base views for modified entities so schema changes are picked up */

INSERT INTO __mj."GeneratedCode" ("CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
                      VALUES ((SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), 'C43229F6-4CC8-4838-9D04-03419A2DA191', NOW(), 'TypeScript', 'Approved', '([StartedAt] IS NULL OR [EndedAt] IS NULL OR [EndedAt]>[StartedAt])', 'public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
	if (this.StartedAt != null && this.EndedAt != null) {
		if (this.EndedAt.getTime() <= this.StartedAt.getTime()) {
			result.Errors.push(new ValidationErrorInfo(
				"EndedAt",
				"The end date must be after the start date.",
				this.EndedAt,
				ValidationErrorType.Failure
			));
		}
	}
}', 'If both a start date and an end date are specified, the end date must be after the start date to ensure logical chronological order.', 'ValidateEndedAtAfterStartedAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'DB79D055-C4E1-4966-90D0-8948CF2EA103');

/* Generated Validation Functions for MJ_BizApps_Orders: Order Lines */
-- CHECK constraint for MJ_BizApps_Orders: Order Lines @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

INSERT INTO __mj."GeneratedCode" ("CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
                      VALUES ((SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), 'C43229F6-4CC8-4838-9D04-03419A2DA191', NOW(), 'TypeScript', 'Approved', '([IsQuantityOverridden]=FALSE OR [ParentOrderLineID] IS NOT NULL)', 'public ValidateParentOrderLineRequiredWhenQuantityOverridden(result: ValidationResult) {
	if (this.IsQuantityOverridden && this.ParentOrderLineID == null) {
		result.Errors.push(new ValidationErrorInfo(
			"ParentOrderLineID",
			"A Parent Order Line must be specified when the quantity is overridden.",
			this.ParentOrderLineID,
			ValidationErrorType.Failure
		));
	}
}', 'If an order line''s quantity is marked as overridden, it must be associated with a parent order line.', 'ValidateParentOrderLineRequiredWhenQuantityOverridden', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '66D82C24-9C9F-4CD6-B019-53C20274AB00');

/* Generated Validation Functions for MJ_BizApps_Orders: Order Sequences */
-- CHECK constraint for MJ_BizApps_Orders: Order Sequences: Field: ID was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

INSERT INTO __mj."GeneratedCode" ("CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
                      VALUES ((SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), 'C43229F6-4CC8-4838-9D04-03419A2DA191', NOW(), 'TypeScript', 'Approved', '([ID]=TRUE)', '	public ValidateIdEqualsOne(result: ValidationResult) {
		if (this.ID !== 1) {
			result.Errors.push(new ValidationErrorInfo(
				"ID",
				"The ID for this record must be exactly 1.",
				this.ID,
				ValidationErrorType.Failure
			));
		}
	}', 'The ID of the record must be exactly 1, ensuring that only a single system configuration record exists in this table.', 'ValidateIdEqualsOne', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '5AB86BDE-84BE-44A6-A7F8-9B557AB73E47');

/* Generated Validation Functions for MJ_BizApps_Orders: Payment Sequences */
-- CHECK constraint for MJ_BizApps_Orders: Payment Sequences: Field: NextSequenceNumber was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

INSERT INTO __mj."GeneratedCode" ("CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
                      VALUES ((SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), 'C43229F6-4CC8-4838-9D04-03419A2DA191', NOW(), 'TypeScript', 'Approved', '([NextSequenceNumber]>(0))', 'public ValidateNextSequenceNumberGreaterThanZero(result: ValidationResult) {
	if (this.NextSequenceNumber != null && this.NextSequenceNumber <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"NextSequenceNumber",
			"The next sequence number must be greater than zero.",
			this.NextSequenceNumber,
			ValidationErrorType.Failure
		));
	}
}', 'The next sequence number must be a positive integer greater than zero to ensure valid sequencing.', 'ValidateNextSequenceNumberGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'D52D2276-3BEB-4E12-8571-F03C3702125D');

/* Generated Validation Functions for MJ_BizApps_Orders: Subscriptions */
-- CHECK constraint for MJ_BizApps_Orders: Subscriptions: Field: RenewalLeadDays was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

INSERT INTO __mj."GeneratedCode" ("CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
                      VALUES ((SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), 'C43229F6-4CC8-4838-9D04-03419A2DA191', NOW(), 'TypeScript', 'Approved', '([RenewalLeadDays] IS NULL OR [RenewalLeadDays]>=(0))', 'public ValidateRenewalLeadDaysGreaterThanOrEqualToZero(result: ValidationResult) {
	if (this.RenewalLeadDays != null && this.RenewalLeadDays < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"RenewalLeadDays",
			"Renewal lead days must be 0 or greater.",
			this.RenewalLeadDays,
			ValidationErrorType.Failure
		));
	}
}', 'Renewal lead days must be a non-negative number (0 or greater) if specified.', 'ValidateRenewalLeadDaysGreaterThanOrEqualToZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '11A0FCE1-DDF0-4EA2-BB0B-4C1E4DEECF60');


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Headers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to delete unneeded entity fields */


-- ===================== Other =====================

-- NOTE: unrecognized batch type (UNKNOWN) — passed through as-is
-- =============================================================================
-- V202608131542 — the application-owned OUTER base view: vwOrderHeaders wraps the
--                 generated inner view and adds IsOverdue.
-- =============================================================================
-- The second half of Order Headers' layered base view (see the PREVIOUS migration
-- for the flags + the generated inner view, and docs/overdue-and-layered-base-views.md
-- for the design). This file is deliberately SEPARATE and later-timestamped: it
-- selects from vwOrderHeadersGenerated, which the previous migration creates, and it
-- is hand-written — codegen-captured SQL is replaced wholesale on regeneration, so
-- hand-authored DDL never shares a file section with it (same split as MJ core's
-- layered-base-views pilot, MJ#3419).
--
-- THE PREDICATE IS GENERATED FROM packages/Entities/src/overdue.ts — OverdueSQL('g')
-- — never retyped. That module is the single statement of the overdue rule (code,
-- SQL, and RunView filters all render from it, and overdue.test.ts asserts every
-- clause survives in each rendering). The Status clause is the one every hand-rolled
-- copy of this rule forgot: without it a voided order with a stale balance reads as
-- overdue and a customer lands on a collections list for money they do not owe.
-- =============================================================================

DROP VIEW IF EXISTS __mj_BizAppsOrders."vwOrderHeaders" CASCADE;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeaders"
AS
SELECT
    g.*,
    CASE WHEN g."Balance" > 0 AND g."DueDate" IS NOT NULL AND g."DueDate" < CAST(NOW() AS date) AND g."Status" NOT IN ('Draft','Quoted','Voided')
         THEN 1 ELSE 0 END AS "IsOverdue"
FROM
    __mj_BizAppsOrders."vwOrderHeadersGenerated" g;

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- Captured from the post-wrapper CodeGen convergence pass (IsOverdue EntityField
-- discovery + full Order Headers regeneration). This capture MUST live behind the
-- wrapper in the migration train: it was generated against a database where the
-- wrapper existed, and it includes a delete-unneeded-entity-fields sweep that
-- would remove the just-inserted IsOverdue row if replayed before the wrapper
-- exists (proven by stage-test, 2026-08-13).
-- =============================================================================


/* SQL text to update existing entities from schema */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Headers */
