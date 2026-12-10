-- =============================================================================
-- PostgreSQL counterpart of V202609291300__v5.20.x__CheckoutSessionStep.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 27 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609291300 — Checkout step record (bizapps-orders#326)
-- =============================================================================
-- After payment a checkout confirms the order (booking and entitlement grants,
-- one transaction) and captures the payment. A failure in either is logged, but
-- nothing records per session which steps ran, how often they were tried, or how
-- the last try ended.
--
-- CheckoutSessionStep is that record: one row per session per step. The service
-- writes it outside the step's own transaction, so a rolled-back Confirm still
-- leaves its failure behind. A Failed row, or a Running row nobody finished, is
-- what an operator reviews and replays.
--
-- StepName lists only the steps that run today. GuestOrder claim minting is not
-- one of them: it is dormant until MJ publishes the identity-claim engine. A new
-- post-payment step adds its name to CK_CheckoutSessionStep_StepName in its own
-- migration.
--
-- CodeGen output for this table is folded below the banner at the end of this file.
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."CheckoutSessionStep" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "CheckoutSessionID" UUID NOT NULL,
 "StepName" VARCHAR(50) NOT NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Running',
 "Attempts" INTEGER NOT NULL DEFAULT 0,
 "LastError" TEXT NULL,
 "Retryable" BOOLEAN NULL,
 "LastAttemptSource" VARCHAR(20) NOT NULL,
 "LastReplayedByUserID" UUID NULL,
 "FirstAttemptAt" TIMESTAMPTZ NOT NULL,
 "LastAttemptAt" TIMESTAMPTZ NOT NULL,
 "SucceededAt" TIMESTAMPTZ NULL,

 CONSTRAINT "PK_CheckoutSessionStep" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_CheckoutSessionStep_CheckoutSession" FOREIGN KEY ("CheckoutSessionID")
 REFERENCES __mj_BizAppsOrders."CheckoutSession"("ID"),
 CONSTRAINT "FK_CheckoutSessionStep_LastReplayedByUser" FOREIGN KEY ("LastReplayedByUserID")
 REFERENCES __mj."User"("ID"),
 CONSTRAINT "UQ_CheckoutSessionStep_Session_Step" UNIQUE ("CheckoutSessionID", "StepName"),
 CONSTRAINT "CK_CheckoutSessionStep_StepName" CHECK ("StepName" IN ('Confirm', 'Capture')),
 CONSTRAINT "CK_CheckoutSessionStep_Status" CHECK ("Status" IN ('Running', 'Succeeded', 'Failed')),
 CONSTRAINT "CK_CheckoutSessionStep_LastAttemptSource" CHECK ("LastAttemptSource" IN ('Checkout', 'Webhook', 'Replay')),
 CONSTRAINT "CK_CheckoutSessionStep_Attempts" CHECK ("Attempts" >= 0)
);

ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.CheckoutSessionStep */
ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_CheckoutSessionStep_CheckoutSessionID" ON __mj_BizAppsOrders."CheckoutSessionStep" ("CheckoutSessionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_CheckoutSessionStep_LastReplayedByUserID" ON __mj_BizAppsOrders."CheckoutSessionStep" ("LastReplayedByUserID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwCheckoutSessionSteps';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwCheckoutSessionSteps"
AS SELECT
    c.*,
    "mjBizAppsOrdersCheckoutSession_CheckoutSessionID"."ClientSessionKey" AS "CheckoutSession",
    "MJUser_LastReplayedByUserID"."Name" AS "LastReplayedByUser"
FROM
    __mj_BizAppsOrders."CheckoutSessionStep" AS c
INNER JOIN
    __mj_BizAppsOrders."CheckoutSession" AS "mjBizAppsOrdersCheckoutSession_CheckoutSessionID"
  ON
    c."CheckoutSessionID" = "mjBizAppsOrdersCheckoutSession_CheckoutSessionID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_LastReplayedByUserID"
  ON
    c."LastReplayedByUserID" = "MJUser_LastReplayedByUserID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateCheckoutSessionStep]
--     @ID UUID = NULL,
--     @CheckoutSessionID UUID,
--     @StepName VARCHAR(50),
--     @Status VARCHAR(20) = NUL...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateCheckoutSessionStep]
--     @ID UUID,
--     @CheckoutSessionID UUID = NULL,
--     @StepName VARCHAR(50) = NULL,
--     @Status TEXT(20...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteCheckoutSessionStep]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[CheckoutSessionStep]
--     WHERE
-- ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateCheckoutSessionStep
-- ON __mj_BizAppsOrders."CheckoutSessionStep"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[Checko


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
         '609e4679-d662-4ecd-9c54-722b8acb1724',
         'MJ_BizApps_Orders: Checkout Session Steps',
         'Checkout Session Steps',
         'One post-payment step of one checkout session: whether it ran, how many times, and how the last attempt ended. Written outside the step''s own transaction, so a rolled-back step still records its failure. A Failed row, or a Running row left unfinished, needs review; Orders.ReplayCheckoutStep re-drives it.',
         NULL,
         'CheckoutSessionStep',
         'vwCheckoutSessionSteps',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Checkout Session Steps to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '609e4679-d662-4ecd-9c54-722b8acb1724', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Checkout Session Steps for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('609e4679-d662-4ecd-9c54-722b8acb1724', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Checkout Session Steps for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('609e4679-d662-4ecd-9c54-722b8acb1724', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Checkout Session Steps for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('609e4679-d662-4ecd-9c54-722b8acb1724', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."CheckoutSessionStep" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."CheckoutSessionStep" */
UPDATE __mj_BizAppsOrders."CheckoutSessionStep" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.CheckoutSessionStep */
ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."CheckoutSessionStep" */
UPDATE __mj_BizAppsOrders."CheckoutSessionStep" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.CheckoutSessionStep */
ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd8af2354-54a9-4ca4-ab4d-6e5c0f8909e7' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'ID')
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
        'd8af2354-54a9-4ca4-ab4d-6e5c0f8909e7',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '329f3bf4-b525-4c53-98e8-fa0096511a3a' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'CheckoutSessionID')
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
        '329f3bf4-b525-4c53-98e8-fa0096511a3a',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'CheckoutSessionID',
        'Checkout Session ID',
        'The checkout session this step belongs to.',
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
        'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '77945a3a-1c62-402e-80f6-a9316c938656' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'StepName')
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
        '77945a3a-1c62-402e-80f6-a9316c938656',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'StepName',
        'Step Name',
        'Which post-payment step. Confirm: the order confirms, booking and creating entitlement grants in one transaction. Capture: the payment is booked against the order.',
        'TEXT',
        100,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'edf84a26-1f31-4059-a391-64dad41689ac' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'Status')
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
        'edf84a26-1f31-4059-a391-64dad41689ac',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'Status',
        'Status',
        'Running: an attempt started and has not reported back; one left Running long after LastAttemptAt was interrupted. Succeeded: the step is done, and replaying it does nothing. Failed: the last attempt failed; LastError says why.',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        'Running',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '58de02db-c86f-4d7a-9670-14bb3bbcf1c2' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'Attempts')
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
        '58de02db-c86f-4d7a-9670-14bb3bbcf1c2',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'Attempts',
        'Attempts',
        'How many times the step has been attempted, from any source.',
        'INTEGER',
        4,
        10,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '03c10ea4-5087-4f9b-8dbf-9e69445491d7' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'LastError')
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
        '03c10ea4-5087-4f9b-8dbf-9e69445491d7',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'LastError',
        'Last Error',
        'The error from the last failed attempt. Cleared when the step succeeds.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '22287b93-c5ea-4a2f-a574-c62cfe8ec2bb' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'Retryable')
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
        '22287b93-c5ea-4a2f-a574-c62cfe8ec2bb',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'Retryable',
        'Retryable',
        'Whether the last failure can succeed on a later attempt without anything changing (1), or needs a fix to the data first (0). NULL when the step has not failed or the step does not classify its failures.',
        'BOOLEAN',
        1,
        1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0ff6aa9d-ed28-471a-8a1a-78c36b32dbd7' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'LastAttemptSource')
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
        '0ff6aa9d-ed28-471a-8a1a-78c36b32dbd7',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'LastAttemptSource',
        'Last Attempt Source',
        'What started the last attempt. Checkout: the buyer''s complete call. Webhook: a payment-provider event. Replay: an operator, through Orders.ReplayCheckoutStep.',
        'TEXT',
        40,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9af253fc-2492-423e-99f6-9f2630df3983' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'LastReplayedByUserID')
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
        '9af253fc-2492-423e-99f6-9f2630df3983',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'LastReplayedByUserID',
        'Last Replayed By User ID',
        'The operator who last replayed this step. NULL if it was never replayed.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3a1ac70b-1969-444c-ab9f-68887fd487da' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'FirstAttemptAt')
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
        '3a1ac70b-1969-444c-ab9f-68887fd487da',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'FirstAttemptAt',
        'First Attempt At',
        'When the step was first attempted.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '060a80a0-2f49-4a0d-aaf4-eae033e0cc98' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'LastAttemptAt')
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
        '060a80a0-2f49-4a0d-aaf4-eae033e0cc98',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'LastAttemptAt',
        'Last Attempt At',
        'When the most recent attempt started.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9750abeb-28be-4880-8083-113b8d670d43' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'SucceededAt')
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
        '9750abeb-28be-4880-8083-113b8d670d43',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'SucceededAt',
        'Succeeded At',
        'When the step succeeded. NULL until it does.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '370134ae-d216-469a-a987-558ac3e8bde8' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = '__mj_CreatedAt')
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
        '370134ae-d216-469a-a987-558ac3e8bde8',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '55031eba-9553-40a7-b8f4-f1e20e31c499' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = '__mj_UpdatedAt')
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
        '55031eba-9553-40a7-b8f4-f1e20e31c499',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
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

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('e78c5260-c816-4338-936d-8e6a36930835', '77945A3A-1C62-402E-80F6-A9316C938656', 1, 'Capture', 'Capture', NOW(), NOW());

/* SQL text to insert entity field value with ID 08595161-b9b8-44df-b834-ac7e1feacc88 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('08595161-b9b8-44df-b834-ac7e1feacc88', '77945A3A-1C62-402E-80F6-A9316C938656', 2, 'Confirm', 'Confirm', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 77945A3A-1C62-402E-80F6-A9316C938656 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='77945A3A-1C62-402E-80F6-A9316C938656';

/* SQL text to insert entity field value with ID 2d2d7d23-8df3-4aec-8548-8bc2c9af129f */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('2d2d7d23-8df3-4aec-8548-8bc2c9af129f', 'EDF84A26-1F31-4059-A391-64DAD41689AC', 1, 'Failed', 'Failed', NOW(), NOW());

/* SQL text to insert entity field value with ID 69376f7a-0078-46f3-9e33-0264eb92c43c */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('69376f7a-0078-46f3-9e33-0264eb92c43c', 'EDF84A26-1F31-4059-A391-64DAD41689AC', 2, 'Running', 'Running', NOW(), NOW());

/* SQL text to insert entity field value with ID 08b0357f-8aff-4ca0-849c-f7cb56ed9c94 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('08b0357f-8aff-4ca0-849c-f7cb56ed9c94', 'EDF84A26-1F31-4059-A391-64DAD41689AC', 3, 'Succeeded', 'Succeeded', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID EDF84A26-1F31-4059-A391-64DAD41689AC */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='EDF84A26-1F31-4059-A391-64DAD41689AC';

/* SQL text to insert entity field value with ID 329b5ca1-bf7f-4184-9166-16e2b65869e9 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('329b5ca1-bf7f-4184-9166-16e2b65869e9', '0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7', 1, 'Checkout', 'Checkout', NOW(), NOW());

/* SQL text to insert entity field value with ID 17957fb7-2f9d-4105-bc0d-fc0937bb5c5a */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('17957fb7-2f9d-4105-bc0d-fc0937bb5c5a', '0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7', 2, 'Replay', 'Replay', NOW(), NOW());

/* SQL text to insert entity field value with ID 1fd6b4fd-773b-4fa0-991a-af9cc4e358b8 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1fd6b4fd-773b-4fa0-991a-af9cc4e358b8', '0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7', 3, 'Webhook', 'Webhook', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7';

/* Create Entity Relationship: MJ_BizApps_Orders: Checkout Sessions -> MJ_BizApps_Orders: Checkout Session Steps (One To Many via CheckoutSessionID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '46887cf8-4eb7-4afe-ad2a-c096d4ea2e16'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('46887cf8-4eb7-4afe-ad2a-c096d4ea2e16', 'C2F418C4-8239-4486-B036-0BC4EAE4D24E', '609E4679-D662-4ECD-9C54-722B8ACB1724', 'CheckoutSessionID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '726a5f56-8a4c-4a70-8f5f-2c6dfb23096f'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('726a5f56-8a4c-4a70-8f5f-2c6dfb23096f', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '609E4679-D662-4ECD-9C54-722B8ACB1724', 'LastReplayedByUserID', 'One To Many', TRUE, TRUE, 123, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'fa9b659e-8641-4b30-90ba-040bc27e2063' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'CheckoutSession')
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
        'fa9b659e-8641-4b30-90ba-040bc27e2063',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'CheckoutSession',
        'Checkout Session',
        NULL,
        'TEXT',
        200,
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7dcb05a1-a540-41c7-9173-2cfdb66a0065' OR ("EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724' AND "Name" = 'LastReplayedByUser')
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
        '7dcb05a1-a540-41c7-9173-2cfdb66a0065',
        '609E4679-D662-4ECD-9C54-722B8ACB1724', -- "Entity": "MJ_BizApps_Orders": "Checkout" "Session" "Steps"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724') + 1,
        'LastReplayedByUser',
        'Last Replayed By User',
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


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

ALTER TABLE __mj_BizAppsOrders."CheckoutSessionStep"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwCheckoutSessionSteps" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Checkout Session Steps */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Checkout Session Steps
-- Item: Permissions for vwCheckoutSessionSteps
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwCheckoutSessionSteps" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Checkout Session Steps */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Checkout Session Steps
-- Item: spCreateCheckoutSessionStep
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR CheckoutSessionStep
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Checkout Session Steps */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Checkout Session Steps */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Checkout Session Steps
-- Item: spUpdateCheckoutSessionStep
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR CheckoutSessionStep
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Checkout Session Steps */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Checkout Session Steps
-- Item: spDeleteCheckoutSessionStep
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR CheckoutSessionStep
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Checkout Session Steps */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteCheckoutSessionStep" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 3 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."CheckoutSessionStep" IS 'One post-payment step of one checkout session: whether it ran, how many times, and how the last attempt ended. Written outside the step''s own transaction, so a rolled-back step still records its failure. A Failed row, or a Running row left unfinished, needs review; Orders.ReplayCheckoutStep re-drives it.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."CheckoutSessionID" IS 'The checkout session this step belongs to.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."StepName" IS 'Which post-payment step. Confirm: the order confirms, booking and creating entitlement grants in one transaction. Capture: the payment is booked against the order.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."Status" IS 'Running: an attempt started and has not reported back; one left Running long after LastAttemptAt was interrupted. Succeeded: the step is done, and replaying it does nothing. Failed: the last attempt failed; LastError says why.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."Attempts" IS 'How many times the step has been attempted, from any source.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."LastError" IS 'The error from the last failed attempt. Cleared when the step succeeds.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."Retryable" IS 'Whether the last failure can succeed on a later attempt without anything changing (1), or needs a fix to the data first (0). NULL when the step has not failed or the step does not classify its failures.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."LastAttemptSource" IS 'What started the last attempt. Checkout: the buyer''s complete call. Webhook: a payment-provider event. Replay: an operator, through Orders.ReplayCheckoutStep.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."LastReplayedByUserID" IS 'The operator who last replayed this step. NULL if it was never replayed.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."FirstAttemptAt" IS 'When the step was first attempted.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."LastAttemptAt" IS 'When the most recent attempt started.';

COMMENT ON COLUMN __mj_BizAppsOrders."CheckoutSessionStep"."SucceededAt" IS 'When the step succeeded. NULL until it does.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the CheckoutSessionStep entity (its metadata,
-- view, CRUD procs and permissions) is folded here.
-- (Every Sequence is written as MAX + 1 rather than CodeGen's literal, so it cannot collide with UQ_EntityField_EntityID_Sequence on another database.)
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Checkout Session Steps */

/* SQL text to insert 15 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Checkout Session Steps */
