-- =============================================================================
-- PostgreSQL counterpart of V202609291304__v5.20.x__OrderCheckoutAnswer.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 19 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609291304 — Checkout question answers (bizapps-orders#322)
-- =============================================================================
-- A checkout widget can ask the buyer questions that are not columns on any
-- entity, such as "How did you hear about us?" chosen from a list, with a
-- free-text answer when the buyer picks "Other". The questions are defined in
-- the widget's Configuration.
--
-- OrderCheckoutAnswer records the buyer's answers on the order the checkout
-- confirmed: one row per order per question. The question's label is copied at
-- order time, so a later edit to the widget does not change what the buyer was
-- asked.
--
-- CodeGen output for this table is folded below the banner at the end of this file.
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."OrderCheckoutAnswer" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OrderHeaderID" UUID NOT NULL,
 "QuestionKey" VARCHAR(100) NOT NULL,
 "QuestionLabel" VARCHAR(500) NOT NULL,
 "Answer" VARCHAR(1000) NOT NULL,
 "OtherText" VARCHAR(1000) NULL,

 CONSTRAINT "PK_OrderCheckoutAnswer" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_OrderCheckoutAnswer_OrderHeader" FOREIGN KEY ("OrderHeaderID")
 REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
 CONSTRAINT "UQ_OrderCheckoutAnswer_Order_Question" UNIQUE ("OrderHeaderID", "QuestionKey")
);

ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderCheckoutAnswer */
ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderCheckoutAnswer_OrderHeaderID" ON __mj_BizAppsOrders."OrderCheckoutAnswer" ("OrderHeaderID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderCheckoutAnswers';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderCheckoutAnswers"
AS SELECT
    o.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader"
FROM
    __mj_BizAppsOrders."OrderCheckoutAnswer" AS o
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    o."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderCheckoutAnswer]
--     @ID UUID = NULL,
--     @OrderHeaderID UUID,
--     @QuestionKey VARCHAR(100),
--     @QuestionLabel TEXT(50...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderCheckoutAnswer]
--     @ID UUID,
--     @OrderHeaderID UUID = NULL,
--     @QuestionKey VARCHAR(100) = NULL,
--     @QuestionLabel nvar...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderCheckoutAnswer]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderCheckoutAnswer]
--     WHERE
-- ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderCheckoutAnswer
-- ON __mj_BizAppsOrders."OrderCheckoutAnswer"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[OrderC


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
         '2719a581-1fe7-4728-9649-5b95175ae1f9',
         'MJ_BizApps_Orders: Order Checkout Answers',
         'Order Checkout Answers',
         'The buyer''s answer to one question a checkout widget asked before payment, recorded on the order the checkout confirmed. The questions are defined in the widget''s Configuration.',
         NULL,
         'OrderCheckoutAnswer',
         'vwOrderCheckoutAnswers',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Order Checkout Answers to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '2719a581-1fe7-4728-9649-5b95175ae1f9', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Checkout Answers for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('2719a581-1fe7-4728-9649-5b95175ae1f9', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Checkout Answers for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('2719a581-1fe7-4728-9649-5b95175ae1f9', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Order Checkout Answers for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('2719a581-1fe7-4728-9649-5b95175ae1f9', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderCheckoutAnswer" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OrderCheckoutAnswer" */
UPDATE __mj_BizAppsOrders."OrderCheckoutAnswer" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OrderCheckoutAnswer */
ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."OrderCheckoutAnswer" */
UPDATE __mj_BizAppsOrders."OrderCheckoutAnswer" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OrderCheckoutAnswer */
ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '51ecd776-bf24-485a-909b-c4a5dbc33307' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'ID')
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
        '51ecd776-bf24-485a-909b-c4a5dbc33307',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0a41d5f2-7a44-4c88-b755-125270401cf8' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'OrderHeaderID')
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
        '0a41d5f2-7a44-4c88-b755-125270401cf8',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'OrderHeaderID',
        'Order Header ID',
        'The order the checkout confirmed.',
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
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c659521f-eb97-4cb7-af9e-1aea39e01e9f' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'QuestionKey')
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
        'c659521f-eb97-4cb7-af9e-1aea39e01e9f',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'QuestionKey',
        'Question Key',
        'The question''s key in the widget''s Configuration. Stable across label edits, so answers to the same question can be reported together.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ff1512d4-6396-4ada-b7cc-d8ad6e200b1c' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'QuestionLabel')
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
        'ff1512d4-6396-4ada-b7cc-d8ad6e200b1c',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'QuestionLabel',
        'Question Label',
        'The question as the buyer saw it, copied at order time.',
        'TEXT',
        1000,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f3e99c0e-60b9-4962-943a-fd248c4e17f6' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'Answer')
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
        'f3e99c0e-60b9-4962-943a-fd248c4e17f6',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'Answer',
        'Answer',
        'The answer. For a select question, the value of the option the buyer chose; for a text question, the text entered.',
        'TEXT',
        2000,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0cc54a86-7d14-45d4-9921-759d5552bcb5' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'OtherText')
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
        '0cc54a86-7d14-45d4-9921-759d5552bcb5',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'OtherText',
        'Other Text',
        'The free-text answer the buyer gave after choosing the question''s "Other" option. NULL for any other answer.',
        'TEXT',
        2000,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'e49c810f-442f-4f25-ae0e-6fafc18777ac' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = '__mj_CreatedAt')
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
        'e49c810f-442f-4f25-ae0e-6fafc18777ac',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1f0380c4-4965-4782-b427-c0792c7d8a8b' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = '__mj_UpdatedAt')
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
        '1f0380c4-4965-4782-b427-c0792c7d8a8b',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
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
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '7006e6c1-5258-45dd-bb43-22df9eb79809'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('7006e6c1-5258-45dd-bb43-22df9eb79809', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '2719A581-1FE7-4728-9649-5B95175AE1F9', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 12, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '93090bf8-04dd-4410-9d9c-9c104426f35b' OR ("EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9' AND "Name" = 'OrderHeader')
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
        '93090bf8-04dd-4410-9d9c-9c104426f35b',
        '2719A581-1FE7-4728-9649-5B95175AE1F9', -- "Entity": "MJ_BizApps_Orders": Order "Checkout" "Answers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9') + 1,
        'OrderHeader',
        'Order Header',
        NULL,
        'TEXT',
        80,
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


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

ALTER TABLE __mj_BizAppsOrders."OrderCheckoutAnswer"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderCheckoutAnswers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Order Checkout Answers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Checkout Answers
-- Item: Permissions for vwOrderCheckoutAnswers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderCheckoutAnswers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Checkout Answers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Checkout Answers
-- Item: spCreateOrderCheckoutAnswer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderCheckoutAnswer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Checkout Answers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Checkout Answers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Checkout Answers
-- Item: spUpdateOrderCheckoutAnswer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderCheckoutAnswer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Checkout Answers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Checkout Answers
-- Item: spDeleteOrderCheckoutAnswer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderCheckoutAnswer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Checkout Answers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderCheckoutAnswer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 2 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."OrderCheckoutAnswer" IS 'The buyer''s answer to one question a checkout widget asked before payment, recorded on the order the checkout confirmed. The questions are defined in the widget''s Configuration.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCheckoutAnswer"."OrderHeaderID" IS 'The order the checkout confirmed.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCheckoutAnswer"."QuestionKey" IS 'The question''s key in the widget''s Configuration. Stable across label edits, so answers to the same question can be reported together.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCheckoutAnswer"."QuestionLabel" IS 'The question as the buyer saw it, copied at order time.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCheckoutAnswer"."Answer" IS 'The answer. For a select question, the value of the option the buyer chose; for a text question, the text entered.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderCheckoutAnswer"."OtherText" IS 'The free-text answer the buyer gave after choosing the question''s "Other" option. NULL for any other answer.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the OrderCheckoutAnswer entity (its metadata,
-- relationship, view, CRUD procs and permissions) is folded here.
-- (Every Sequence is written as MAX + 1 rather than CodeGen's literal, so it cannot collide with UQ_EntityField_EntityID_Sequence on another database.)
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Order Checkout Answers */

/* SQL text to insert 9 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Checkout Answers */
