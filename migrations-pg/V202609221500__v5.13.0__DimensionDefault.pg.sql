-- =============================================================================
-- PostgreSQL counterpart of V202609221500__v5.13.0__DimensionDefault.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 28 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- DimensionDefault — where a line's GL dimension values come from when nobody types them.
--
-- An order line can now state ONE dimension tag by hand (OrderLine.DimensionID /
-- DimensionValueID, V202609191200). The chart-of-accounts design needs five axes on a revenue
-- line, and needs them without a human in the loop: Venture and Product follow from the product,
-- ARR-Type from whether the line starts or continues a subscription, Event and Vintage from the
-- event and its date. This table is the product half of that — the mapping the derivation reads.
--
-- POLYMORPHIC, AND DELIBERATELY THE SAME SHAPE AS GLAccountLink. EntityID + RecordID name a
-- Product, a ProductCategory, a ProductType or a Company, and the resolver walks
-- product -> its category -> that category's ancestors -> its product type -> the line's company,
-- exactly as GLAccountResolver already walks for accounts. That is what makes a venture settable
-- once on a category rather than copied onto every product, while a single product can still
-- override it. A flat ProductID table would force the copy and make adding a venture a migration
-- of its own.
--
-- DATE-EFFECTIVE, with no unique constraint on (EntityID, RecordID, DimensionID). Windows overlap
-- legitimately while a mapping is being moved, and the winner is chosen by the same
-- pickActiveLinkIndex the account walk uses. A unique constraint here would refuse the overlap
-- that makes a clean handover possible.
--
-- Foreign keys reach into __mj_BizAppsAccounting because accounting owns the dimension
-- vocabulary; OrderLineDimension and OrderLine already point at the same two tables.
--
-- RUN CODEGEN AFTER THIS. Its output is appended below the banner in this same file.

CREATE TABLE __mj_BizAppsOrders."DimensionDefault" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "EntityID" UUID NOT NULL,
 "RecordID" VARCHAR(400) NOT NULL,
 "DimensionID" UUID NOT NULL,
 "DimensionValueID" UUID NOT NULL,
 "Status" VARCHAR(10) NOT NULL DEFAULT 'Active',
 "StartedAt" TIMESTAMPTZ NULL,
 "EndedAt" TIMESTAMPTZ NULL,
 "Comments" TEXT NULL,
 CONSTRAINT "PK_DimensionDefault" PRIMARY KEY ("ID"),
 CONSTRAINT "CK_DimensionDefault_Status" CHECK ("Status" IN ('Pending', 'Active', 'Disabled')),
 CONSTRAINT "CK_DimensionDefault_Window" CHECK ("EndedAt" IS NULL OR "StartedAt" IS NULL OR "EndedAt" > "StartedAt"),
 CONSTRAINT "FK_DimensionDefault_Entity" FOREIGN KEY ("EntityID") REFERENCES __mj."Entity"("ID"),
 CONSTRAINT "FK_DimensionDefault_Dimension" FOREIGN KEY ("DimensionID") REFERENCES __mj_bizappsaccounting."Dimension"("ID"),
 CONSTRAINT "FK_DimensionDefault_DimensionValue" FOREIGN KEY ("DimensionValueID") REFERENCES __mj_bizappsaccounting."DimensionValue"("ID")
);

ALTER TABLE __mj_BizAppsOrders."DimensionDefault"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.DimensionDefault */
ALTER TABLE __mj_BizAppsOrders."DimensionDefault"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_DimensionDefault_EntityID" ON __mj_BizAppsOrders."DimensionDefault" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionID" ON __mj_BizAppsOrders."DimensionDefault" ("DimensionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionValueID" ON __mj_BizAppsOrders."DimensionDefault" ("DimensionValueID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwDimensionDefaults';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwDimensionDefaults"
AS SELECT
    d.*,
    "MJEntity_EntityID"."Name" AS "Entity",
    "mjBizAppsAccountingDimension_DimensionID"."Name" AS "Dimension",
    "mjBizAppsAccountingDimensionValue_DimensionValueID"."Name" AS "DimensionValue"
FROM
    __mj_BizAppsOrders."DimensionDefault" AS d
INNER JOIN
    __mj."Entity" AS "MJEntity_EntityID"
  ON
    d."EntityID" = "MJEntity_EntityID"."ID"
INNER JOIN
    __mj_bizappsaccounting."Dimension" AS "mjBizAppsAccountingDimension_DimensionID"
  ON
    d."DimensionID" = "mjBizAppsAccountingDimension_DimensionID"."ID"
INNER JOIN
    __mj_bizappsaccounting."DimensionValue" AS "mjBizAppsAccountingDimensionValue_DimensionValueID"
  ON
    d."DimensionValueID" = "mjBizAppsAccountingDimensionValue_DimensionValueID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateDimensionDefault]
--     @ID UUID = NULL,
--     @EntityID UUID,
--     @RecordID VARCHAR(400),
--     @DimensionID UUID,
--     @D...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateDimensionDefault]
--     @ID UUID,
--     @EntityID UUID = NULL,
--     @RecordID VARCHAR(400) = NULL,
--     @DimensionID UUID ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteDimensionDefault]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[DimensionDefault]
--     WHERE
--       ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateDimensionDefault
-- ON __mj_BizAppsOrders."DimensionDefault"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[DimensionDef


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
         'd80aaa3d-50f9-4410-96de-dc8a609dcadd',
         'MJ_BizApps_Orders: Dimension Defaults',
         'Dimension Defaults',
         'Default GL dimension values for order lines, resolved by the same precedence as GL account links: product, then its category and that category''s ancestors, then its product type, then the line''s company. Most specific wins, per dimension.',
         NULL,
         'DimensionDefault',
         'vwDimensionDefaults',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Dimension Defaults to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'd80aaa3d-50f9-4410-96de-dc8a609dcadd', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Dimension Defaults for role UI */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Dimension Defaults for role Developer */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Dimension Defaults for role Integration */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d80aaa3d-50f9-4410-96de-dc8a609dcadd' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."DimensionDefault" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."DimensionDefault" */
UPDATE __mj_BizAppsOrders."DimensionDefault" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.DimensionDefault */
ALTER TABLE __mj_BizAppsOrders."DimensionDefault" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."DimensionDefault"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."DimensionDefault" */
UPDATE __mj_BizAppsOrders."DimensionDefault" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.DimensionDefault */
ALTER TABLE __mj_BizAppsOrders."DimensionDefault" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."DimensionDefault"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1f242bc2-c395-47ab-bccd-38b75f1a2349' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'Dimension')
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
        '1f242bc2-c395-47ab-bccd-38b75f1a2349',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "Entity": "MJ_BizApps_Orders": Order "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'Dimension',
        'Dimension',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '27527f8b-b3f5-4c31-806f-ebde5bb4e871' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'DimensionValue')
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
        '27527f8b-b3f5-4c31-806f-ebde5bb4e871',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "Entity": "MJ_BizApps_Orders": Order "Lines"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'DimensionValue',
        'Dimension Value',
        NULL,
        'TEXT',
        400,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '95404c2e-113f-4b5e-b7c8-17d4e03c6272' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'ID')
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
        '95404c2e-113f-4b5e-b7c8-17d4e03c6272',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3bf83b4c-8251-44eb-8b02-391faf95cd63' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'EntityID')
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
        '3bf83b4c-8251-44eb-8b02-391faf95cd63',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'EntityID',
        'Entity ID',
        'The kind of record this default hangs off — MJ Entity id for Products, Product Categories, Product Types or Companies.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '658e8609-5834-45ac-94ea-8bc22d94f703' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'RecordID')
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
        '658e8609-5834-45ac-94ea-8bc22d94f703',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'RecordID',
        'Record ID',
        'The record this default hangs off, within EntityID.',
        'TEXT',
        800,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '73c0d75f-386d-4954-b30d-4717ed6a745a' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'DimensionID')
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
        '73c0d75f-386d-4954-b30d-4717ed6a745a',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'DimensionID',
        'Dimension ID',
        'The analysis axis this default supplies, from __mj_BizAppsAccounting.Dimension.',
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
        'F15DE0FC-C7FC-4080-8F33-9308DECB0E46',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ecc33f95-9cc0-4bb9-953a-a1a922917015' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'DimensionValueID')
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
        'ecc33f95-9cc0-4bb9-953a-a1a922917015',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'DimensionValueID',
        'Dimension Value ID',
        'The value supplied for that axis, from __mj_BizAppsAccounting.DimensionValue.',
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
        'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7857579e-5dd3-44db-9226-97855a09aa2d' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'Status')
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
        '7857579e-5dd3-44db-9226-97855a09aa2d',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'Status',
        'Status',
        'Pending, Active or Disabled. Only Active rows are considered, matching how GL account links are resolved.',
        'TEXT',
        20,
        0,
        0,
        FALSE,
        'Active',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b6e07b13-0353-4610-8dd7-514ca74dd522' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'StartedAt')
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
        'b6e07b13-0353-4610-8dd7-514ca74dd522',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'StartedAt',
        'Started At',
        'Start of the window this default applies to. NULL is open-ended. Judged against the order date, not today, so a back-dated order resolves what was live when it was placed.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '41b6627a-bb6e-4f71-b0a9-266db3bdff16' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'EndedAt')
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
        '41b6627a-bb6e-4f71-b0a9-266db3bdff16',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'EndedAt',
        'Ended At',
        'End of the window this default applies to. NULL is open-ended.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7d5ad6e8-bde0-4d93-bfee-291dfef8ccb9' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'Comments')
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
        '7d5ad6e8-bde0-4d93-bfee-291dfef8ccb9',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'Comments',
        'Comments',
        'Free-text note for why this default exists. Not read by anything.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ec9988f9-d1f4-4240-9120-e3c55c42eb42' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = '__mj_CreatedAt')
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
        'ec9988f9-d1f4-4240-9120-e3c55c42eb42',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'dee1850e-c535-4a51-a913-33c30b91c43b' OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = '__mj_UpdatedAt')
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
        'dee1850e-c535-4a51-a913-33c30b91c43b',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', -- "Entity": "MJ_BizApps_Orders": "Dimension" "Defaults"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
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
DECLARE
    v_FulfillmentStatusFieldID UUID;
BEGIN
    SELECT ef."ID" INTO v_FulfillmentStatusFieldID
    FROM __mj."EntityField" ef
    JOIN __mj."Entity" e ON e."ID" = ef."EntityID"
    WHERE LOWER(e."SchemaName") = '__mj_bizappsorders'
      AND e."BaseTable" = 'OrderHeader'
      AND ef."Name" = 'FulfillmentStatus'
    LIMIT 1;

    IF v_FulfillmentStatusFieldID IS NOT NULL THEN
        INSERT INTO __mj."EntityFieldValue"
               ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
        SELECT CAST(v."ID" AS UUID), v_FulfillmentStatusFieldID, v."Sequence", v."Value", v."Value",
               NOW(), NOW()
          FROM (VALUES
                    ('a88f282d-c98e-4e01-80f0-f1bd37dc94a0', 1, 'Fulfilled'),
                    ('6646842a-6fac-4fd3-b768-c5071e9e1e1c', 2, 'NotApplicable'),
                    ('aedb3c4b-ecf2-4e94-be1a-68fa958ba75d', 3, 'PartiallyFulfilled'),
                    ('7c0ebe63-0088-4f8f-a32e-ce9e97c9b577', 4, 'Pending'),
                    ('45402546-5241-4a96-94e3-a5f62d5c67ff', 5, 'Returned')
               ) AS v("ID", "Sequence", "Value")
         WHERE NOT EXISTS (SELECT 1 FROM __mj."EntityFieldValue" x
                            WHERE x."EntityFieldID" = v_FulfillmentStatusFieldID AND x."Value" = v."Value")
           AND NOT EXISTS (SELECT 1 FROM __mj."EntityFieldValue" x
                            WHERE x."ID" = CAST(v."ID" AS UUID));

        UPDATE __mj."EntityField" SET "ValueListType" = 'List' WHERE "ID" = v_FulfillmentStatusFieldID;
    END IF;
END $$;


/* SQL text to insert entity field value with ID 426bbdff-8c6b-46e7-b79e-d769ecb59e7d */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('426bbdff-8c6b-46e7-b79e-d769ecb59e7d', '7857579E-5DD3-44DB-9226-97855A09AA2D', 1, 'Active', 'Active', NOW(), NOW());

/* SQL text to insert entity field value with ID e672f01c-eb62-4125-9ec3-2840a42ba88c */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('e672f01c-eb62-4125-9ec3-2840a42ba88c', '7857579E-5DD3-44DB-9226-97855A09AA2D', 2, 'Disabled', 'Disabled', NOW(), NOW());

/* SQL text to insert entity field value with ID 5c447cac-32b4-4f0d-b4d1-f54d4c141622 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('5c447cac-32b4-4f0d-b4d1-f54d4c141622', '7857579E-5DD3-44DB-9226-97855A09AA2D', 3, 'Pending', 'Pending', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 7857579E-5DD3-44DB-9226-97855A09AA2D */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='7857579E-5DD3-44DB-9226-97855A09AA2D';

/* SQL text to delete entity field value ID 1CFD7B10-D9D0-4BA0-A4FB-DBC866065E58 */

DELETE FROM __mj."EntityFieldValue" WHERE "ID"='1CFD7B10-D9D0-4BA0-A4FB-DBC866065E58';

/* SQL text to delete entity field value ID 91085CA1-AD50-4305-BA85-5AECFFA5575B */

DELETE FROM __mj."EntityFieldValue" WHERE "ID"='91085CA1-AD50-4305-BA85-5AECFFA5575B';


/* Create Entity Relationship: MJ_BizApps_Accounting: Dimension Values -> MJ_BizApps_Orders: Order Lines (One To Many via DimensionValueID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'e8cc3608-7549-4834-89d2-dd578468aad9'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('e8cc3608-7549-4834-89d2-dd578468aad9', 'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F', '66D82C24-9C9F-4CD6-B019-53C20274AB00', 'DimensionValueID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '7718a80a-8858-4581-ba0e-af12b734b54a'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('7718a80a-8858-4581-ba0e-af12b734b54a', 'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F', 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', 'DimensionValueID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '440e124e-432e-4154-b2d7-644182efa02e'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('440e124e-432e-4154-b2d7-644182efa02e', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', 'EntityID', 'One To Many', TRUE, TRUE, 86, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '7c8fc186-1011-41cc-b730-2645657a0c94'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('7c8fc186-1011-41cc-b730-2645657a0c94', 'F15DE0FC-C7FC-4080-8F33-9308DECB0E46', '66D82C24-9C9F-4CD6-B019-53C20274AB00', 'DimensionID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'bdf453fe-1050-49e9-8201-b87c4c8ee927'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('bdf453fe-1050-49e9-8201-b87c4c8ee927', 'F15DE0FC-C7FC-4080-8F33-9308DECB0E46', 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD', 'DimensionID', 'One To Many', TRUE, TRUE, 7, NOW(), NOW());
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwDimensionDefaults" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Dimension Defaults */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Dimension Defaults
-- Item: Permissions for vwDimensionDefaults
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwDimensionDefaults" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Dimension Defaults */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Dimension Defaults
-- Item: spCreateDimensionDefault
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR DimensionDefault
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Dimension Defaults */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Dimension Defaults */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Dimension Defaults
-- Item: spUpdateDimensionDefault
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR DimensionDefault
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Dimension Defaults */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Dimension Defaults
-- Item: spDeleteDimensionDefault
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR DimensionDefault
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Dimension Defaults */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteDimensionDefault" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."DimensionDefault" IS 'Default GL dimension values for order lines, resolved by the same precedence as GL account links: product, then its category and that category''s ancestors, then its product type, then the line''s company. Most specific wins, per dimension.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."EntityID" IS 'The kind of record this default hangs off — MJ Entity id for Products, Product Categories, Product Types or Companies.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."RecordID" IS 'The record this default hangs off, within EntityID.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."DimensionID" IS 'The analysis axis this default supplies, from __mj_BizAppsAccounting.Dimension.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."DimensionValueID" IS 'The value supplied for that axis, from __mj_BizAppsAccounting.DimensionValue.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."Status" IS 'Pending, Active or Disabled. Only Active rows are considered, matching how GL account links are resolved.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."StartedAt" IS 'Start of the window this default applies to. NULL is open-ended. Judged against the order date, not today, so a back-dated order resolves what was live when it was placed.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."EndedAt" IS 'End of the window this default applies to. NULL is open-ended.';

COMMENT ON COLUMN __mj_BizAppsOrders."DimensionDefault"."Comments" IS 'Free-text note for why this default exists. Not read by anything.';


-- ===================== Other =====================

-- =============================================================================
--
--   CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE (do not hand-edit)
--
--   Produced by MJ CodeGen against the hand-authored DDL above, with the
--   __mj_BizAppsOrders / __mj placeholders it already substitutes.
--
--   Registers MJ_BizApps_Orders: Dimension Defaults — the Entity row, its
--   application link and permissions, its EntityFields, the __mj_CreatedAt /
--   __mj_UpdatedAt plumbing and trigger, the foreign-key indexes, the base view
--   vwDimensionDefaults and the three CRUD procedures.
--
--   THIS HAS TO SHIP. A host's mj.config.cjs carries this app's schema in
--   `excludeSchemas`, so `mj codegen` there does not build the view, the
--   procedures or the indexes, and a new table would arrive with no entity
--   behind it at all.
--
--   Only the sections for this new entity are here. A CodeGen run against a
--   clean database re-emits every object in the schema; the rest would rewrite
--   objects this change never touched.
--
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Dimension Defaults */

/* SQL text to insert 13 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Dimension Defaults */
