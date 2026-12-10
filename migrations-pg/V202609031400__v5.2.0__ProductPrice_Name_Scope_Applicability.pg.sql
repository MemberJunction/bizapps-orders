-- =============================================================================
-- PostgreSQL counterpart of V202609031400__v5.2.0__ProductPrice_Name_Scope_Applicability.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 18 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- ProductPrice: required Name, hang on Product XOR Product Category, JSON applicability.
-- RUN CODEGEN AFTER THIS.
--
-- Applicability JSON (NULL = always applies) is a CompositeFilterDescriptor:
--   { "logic": "and", "filters": [
--       { "field": "BillToOrganization.Type", "operator": "eq", "value": "Member" }
--   ]}
-- Dotted field names are Source.Field. Bare names (legacy) are still readable.

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD COLUMN IF NOT EXISTS "Name" VARCHAR(100) NULL;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD COLUMN IF NOT EXISTS "ProductCategoryID" UUID NULL;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
    ALTER COLUMN "ProductID" DROP NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS UX_ProductPrice_Product_Name
    ON __mj_BizAppsOrders."ProductPrice" ("ProductID", "Name")
    WHERE "ProductID" IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS UX_ProductPrice_Category_Name
    ON __mj_BizAppsOrders."ProductPrice" ("ProductCategoryID", "Name")
    WHERE "ProductCategoryID" IS NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD COLUMN IF NOT EXISTS "Applicability" TEXT NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ProductPrice_ProductID" ON __mj_BizAppsOrders."ProductPrice" ("ProductID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ProductPrice_PriceListID" ON __mj_BizAppsOrders."ProductPrice" ("PriceListID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ProductPrice_ProductCategoryID" ON __mj_BizAppsOrders."ProductPrice" ("ProductCategoryID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwProductCategories';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwProductCategories"
AS SELECT
    p.*,
    "MJCompany_CompanyID"."Name" AS "Company",
    "mjBizAppsOrdersProductCategory_ParentProductCategoryID"."Name" AS "ParentProductCategory"
FROM
    __mj_BizAppsOrders."ProductCategory" AS p
INNER JOIN
    __mj."Company" AS "MJCompany_CompanyID"
  ON
    p."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."ProductCategory" AS "mjBizAppsOrdersProductCategory_ParentProductCategoryID"
  ON
    p."ParentProductCategoryID" = "mjBizAppsOrdersProductCategory_ParentProductCategoryID"."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwProductPrices';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwProductPrices"
AS SELECT
    p.*,
    "mjBizAppsOrdersProduct_ProductID"."Name" AS "Product",
    "mjBizAppsOrdersPriceList_PriceListID"."Name" AS "PriceList",
    "mjBizAppsOrdersProductCategory_ProductCategoryID"."Name" AS "ProductCategory"
FROM
    __mj_BizAppsOrders."ProductPrice" AS p
LEFT OUTER JOIN
    __mj_BizAppsOrders."Product" AS "mjBizAppsOrdersProduct_ProductID"
  ON
    p."ProductID" = "mjBizAppsOrdersProduct_ProductID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PriceList" AS "mjBizAppsOrdersPriceList_PriceListID"
  ON
    p."PriceListID" = "mjBizAppsOrdersPriceList_PriceListID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."ProductCategory" AS "mjBizAppsOrdersProductCategory_ProductCategoryID"
  ON
    p."ProductCategoryID" = "mjBizAppsOrdersProductCategory_ProductCategoryID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateProductCategory]
--     @ID UUID = NULL,
--     @CompanyID UUID,
--     @Code_Clear bit = 0,
--     @Code VARCHAR(40) = NULL,
--     @Name nvar...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateProductCategory]
--     @ID UUID,
--     @CompanyID UUID = NULL,
--     @Code_Clear bit = 0,
--     @Code VARCHAR(40) = NULL,
--     @Name nvar...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteProductCategory]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[ProductCategory]
--     WHERE
--         ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateProductPrice]
--     @ID UUID = NULL,
--     @ProductID_Clear bit = 0,
--     @ProductID UUID = NULL,
--     @PriceListID_Clear bit = 0,
--     ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateProductPrice]
--     @ID UUID,
--     @ProductID_Clear bit = 0,
--     @ProductID UUID = NULL,
--     @PriceListID_Clear bit = 0,
--     @PriceL...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteProductPrice]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[ProductPrice]
--     WHERE
--         [ID] =...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateProductCategory
-- ON __mj_BizAppsOrders."ProductCategory"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."ProductCategor

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdateProductPrice
-- ON __mj_BizAppsOrders."ProductPrice"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."ProductPrice"
--     SE


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

UPDATE __mj_BizAppsOrders."ProductPrice"
SET "Name" = LEFT(
    COALESCE(
        NULLIF(LTRIM(RTRIM("Description")), ''),
        CONCAT('Price ', CAST("Amount" AS VARCHAR(24)))
    ),
    100
);

WITH d AS (
    SELECT
        "ID",
        "Name",
        ROW_NUMBER() OVER (PARTITION BY "ProductID", "Name" ORDER BY "Priority" DESC, "ID") AS rn
    FROM __mj_BizAppsOrders."ProductPrice"
)
UPDATE __mj_BizAppsOrders."ProductPrice" AS p
SET "Name" = LEFT(CONCAT(d."Name", ' (', d.rn, ')'), 100)
FROM d
WHERE d."ID" = p."ID"
  AND d.rn > 1;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
    ALTER COLUMN "Name" SET NOT NULL;


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD CONSTRAINT "CK_ProductPrice_Scope" CHECK (
        ("ProductID" IS NOT NULL AND "ProductCategoryID" IS NULL)
        OR
        ("ProductID" IS NULL AND "ProductCategoryID" IS NOT NULL)
    ) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD CONSTRAINT "FK_ProductPrice_ProductCategory"
    FOREIGN KEY ("ProductCategoryID") REFERENCES __mj_BizAppsOrders."ProductCategory"("ID") DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE __mj_BizAppsOrders."ProductPrice"
 ADD CONSTRAINT "CK_ProductPrice_Applicability_JSON" CHECK (
        "Applicability" IS NULL OR "Applicability" IS JSON
    ) NOT VALID;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwProductCategories" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Product Categories */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Categories
-- Item: Permissions for vwProductCategories
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwProductCategories" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Product Categories */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Categories
-- Item: spCreateProductCategory
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ProductCategory
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Product Categories */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Product Categories */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Categories
-- Item: spUpdateProductCategory
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ProductCategory
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Product Categories */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Categories
-- Item: spDeleteProductCategory
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ProductCategory
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Product Categories */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteProductCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Orders: Product Prices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: vwProductPrices
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Product Prices
-----               SCHEMA:      __mj_BizAppsOrders
-----               BASE TABLE:  ProductPrice
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwProductPrices" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Product Prices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: Permissions for vwProductPrices
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwProductPrices" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Product Prices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: spCreateProductPrice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ProductPrice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Product Prices */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Product Prices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: spUpdateProductPrice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ProductPrice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Product Prices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: spDeleteProductPrice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ProductPrice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Product Prices */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteProductPrice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."ProductPrice"."Name" IS 'Staff-facing name of this price (Member, Non-member, Early bird). Unique per product or per category.';

COMMENT ON COLUMN __mj_BizAppsOrders."ProductPrice"."ProductCategoryID" IS 'When set, this price hangs on a Product Category and is inherited by products in that tree unless a same-Name row exists on the product. Exactly one of ProductID or ProductCategoryID.';

COMMENT ON COLUMN __mj_BizAppsOrders."ProductPrice"."Applicability" IS 'CompositeFilterDescriptor JSON (Kendo / mj-filter-builder). Null = always applies. Field names are Source.Field (e.g. BillToOrganization.Type). Evaluated in memory against Order, Product, bill-to/ship-to Person/Organization/Address.';


-- ===================== Other =====================

-- CodeGen output (Product Prices view, FKs, SPs)
/* Index for Foreign Keys for ProductPrice */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Product Prices
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key ProductID in table ProductPrice

/* spUpdate Permissions for MJ_BizApps_Orders: Product Categories */

/* spUpdate Permissions for MJ_BizApps_Orders: Product Prices */
