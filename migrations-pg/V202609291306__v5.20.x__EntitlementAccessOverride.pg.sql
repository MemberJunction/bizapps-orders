-- =============================================================================
-- PostgreSQL counterpart of V202609291306__v5.20.x__EntitlementAccessOverride.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 33 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- Recorded, approved exceptions to payment-gated access (bizapps-orders#268).
--
-- OnFirstPayment holds a new purchase until its first payment and cuts a renewal off once it is past
-- the configured cutoff. Until now the only way round either was to edit EntitlementGrant.Status by
-- hand: nothing recorded who allowed it or why, and the next payment or the nightly pass re-decided
-- the grant and reversed it.
--
-- AN OVERRIDE IS ITS OWN ROW, on one order. It names the one suspension it lifts (WaivePaymentHold
-- lifts AwaitingPayment; DeferCutoff lifts PastDue), carries a required reason and a required last
-- day, and takes effect only once its Tasks approval has been decided in its favour. The payment
-- re-decision reads approved, unexpired overrides on the grant's own order and treats the grant as
-- Active; when the override runs out the payment rule's answer stands again. Scope is the order: it
-- does not reach a later renewal or a revised order, each of which is a different order.
--
-- LIFECYCLE. Requested -> Approved | Rejected | Withdrawn; Approved -> Expired, set by the nightly
-- pass once it has re-decided the grants after EffectiveThrough. Who decided, and when, is recorded
-- on the row. Who MAY decide is not settled here (bizapps-orders#360).
CREATE TABLE __mj_BizAppsOrders."EntitlementAccessOverride" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OrderHeaderID" UUID NOT NULL,
 "OverrideType" VARCHAR(20) NOT NULL,
 "Reason" VARCHAR(1000) NOT NULL,
 "EffectiveThrough" DATE NOT NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Requested',
 "RequestedByUserID" UUID NOT NULL,
 "RequestedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "ApprovalTaskID" UUID NULL,
 "ApprovalTaskRaisedAt" TIMESTAMPTZ NULL,
 "DecidedByUserID" UUID NULL,
 "DecidedAt" TIMESTAMPTZ NULL,
 "DecisionNotes" VARCHAR(1000) NULL,
 CONSTRAINT "PK_EntitlementAccessOverride" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_EntitlementAccessOverride_OrderHeader" FOREIGN KEY ("OrderHeaderID") REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
 CONSTRAINT "FK_EntitlementAccessOverride_RequestedByUser" FOREIGN KEY ("RequestedByUserID") REFERENCES __mj."User"("ID"),
 CONSTRAINT "FK_EntitlementAccessOverride_DecidedByUser" FOREIGN KEY ("DecidedByUserID") REFERENCES __mj."User"("ID"),
 CONSTRAINT "FK_EntitlementAccessOverride_ApprovalTask" FOREIGN KEY ("ApprovalTaskID") REFERENCES __mj_BizAppsTasks."Task"("ID"),
 CONSTRAINT "CK_EntitlementAccessOverride_OverrideType" CHECK ("OverrideType" IN ('WaivePaymentHold','DeferCutoff')),
 CONSTRAINT "CK_EntitlementAccessOverride_Status" CHECK ("Status" IN ('Requested','Approved','Rejected','Withdrawn','Expired')),
 CONSTRAINT "CK_EntitlementAccessOverride_Reason" CHECK (LENGTH(LTRIM(RTRIM("Reason"))) > 0),
 -- The task and the moment it was raised are written together or not at all.
 CONSTRAINT "CK_EntitlementAccessOverride_ApprovalTaskPaired" CHECK (("ApprovalTaskID" IS NULL AND "ApprovalTaskRaisedAt" IS NULL) OR ("ApprovalTaskID" IS NOT NULL AND "ApprovalTaskRaisedAt" IS NOT NULL)),
 -- An open request carries no decision. A closed one says when; one that was decided (rather than
 -- withdrawn) also says by whom.
 CONSTRAINT "CK_EntitlementAccessOverride_Decision" CHECK (
 ("Status" = 'Requested' AND "DecidedByUserID" IS NULL AND "DecidedAt" IS NULL)
 OR ("Status" = 'Withdrawn' AND "DecidedAt" IS NOT NULL)
 OR ("Status" IN ('Approved','Rejected','Expired') AND "DecidedByUserID" IS NOT NULL AND "DecidedAt" IS NOT NULL))
);

-- One open override of each type per order: a second request waits for the first to close.
CREATE UNIQUE INDEX IF NOT EXISTS UX_EntitlementAccessOverride_OpenPerOrder
    ON __mj_BizAppsOrders."EntitlementAccessOverride" ("OrderHeaderID", "OverrideType")
    WHERE "Status" IN ('Requested','Approved');

ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.EntitlementAccessOverride */
ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_OrderHeaderID" ON __mj_BizAppsOrders."EntitlementAccessOverride" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_RequestedByUserID" ON __mj_BizAppsOrders."EntitlementAccessOverride" ("RequestedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_ApprovalTaskID" ON __mj_BizAppsOrders."EntitlementAccessOverride" ("ApprovalTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_DecidedByUserID" ON __mj_BizAppsOrders."EntitlementAccessOverride" ("DecidedByUserID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwEntitlementAccessOverrides';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwEntitlementAccessOverrides"
AS SELECT
    e.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "MJUser_RequestedByUserID"."Name" AS "RequestedByUser",
    "mjBizAppsTasksTask_ApprovalTaskID"."Name" AS "ApprovalTask",
    "MJUser_DecidedByUserID"."Name" AS "DecidedByUser"
FROM
    __mj_BizAppsOrders."EntitlementAccessOverride" AS e
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    e."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
INNER JOIN
    __mj."User" AS "MJUser_RequestedByUserID"
  ON
    e."RequestedByUserID" = "MJUser_RequestedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ApprovalTaskID"
  ON
    e."ApprovalTaskID" = "mjBizAppsTasksTask_ApprovalTaskID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_DecidedByUserID"
  ON
    e."DecidedByUserID" = "MJUser_DecidedByUserID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateEntitlementAccessOverride]
--     @ID UUID = NULL,
--     @OrderHeaderID UUID,
--     @OverrideType VARCHAR(20),
--     @Reason TEXT(100...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateEntitlementAccessOverride]
--     @ID UUID,
--     @OrderHeaderID UUID = NULL,
--     @OverrideType VARCHAR(20) = NULL,
--     @Reason nvarc...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteEntitlementAccessOverride]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[EntitlementAccessOverride...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- -- THE RECORD IS THE POINT, so the database keeps it:
--   51023 — what was requested (order, type, reason, last day, requester) never changes;
--   51024 — status moves only Requested -> Approved | R

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateEntitlementAccessOverride
-- ON __mj_BizAppsOrders."EntitlementAccessOverride"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         [__mj_BizAppsOrd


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
         'fcd8dc48-d198-430c-a684-67f3a36a96a7',
         'MJ_BizApps_Orders: Entitlement Access Overrides',
         'Entitlement Access Overrides',
         'An approved exception to payment-gated access on one order: WaivePaymentHold lifts the hold on a new purchase awaiting its first payment, DeferCutoff lifts the past-due cutoff on a renewal. In force only once approved through Tasks, and only through EffectiveThrough.',
         NULL,
         'EntitlementAccessOverride',
         'vwEntitlementAccessOverrides',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Entitlement Access Overrides to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'fcd8dc48-d198-430c-a684-67f3a36a96a7', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Entitlement Access Overrides for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('fcd8dc48-d198-430c-a684-67f3a36a96a7', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Entitlement Access Overrides for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('fcd8dc48-d198-430c-a684-67f3a36a96a7', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Entitlement Access Overrides for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('fcd8dc48-d198-430c-a684-67f3a36a96a7', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."EntitlementAccessOverride" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."EntitlementAccessOverride" */
UPDATE __mj_BizAppsOrders."EntitlementAccessOverride" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.EntitlementAccessOverride */
ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."EntitlementAccessOverride" */
UPDATE __mj_BizAppsOrders."EntitlementAccessOverride" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.EntitlementAccessOverride */
ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."EntitlementAccessOverride"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd7992347-1800-4ae9-9c1f-c7cf67532f6d' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'ID')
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
        'd7992347-1800-4ae9-9c1f-c7cf67532f6d',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '96d042a1-08bb-4644-9e2d-d1ec6da6169f' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'OrderHeaderID')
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
        '96d042a1-08bb-4644-9e2d-d1ec6da6169f',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'OrderHeaderID',
        'Order Header ID',
        'The order the override applies to. It does not carry to a later renewal or a revised order, which are different orders.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3e03c872-2a07-4939-8c01-39c5365d9346' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'OverrideType')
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
        '3e03c872-2a07-4939-8c01-39c5365d9346',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'OverrideType',
        'Override Type',
        'WaivePaymentHold (lifts AwaitingPayment) or DeferCutoff (lifts PastDue).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'adb3dcd5-ecaf-4805-9690-f8edafb17abb' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'Reason')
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
        'adb3dcd5-ecaf-4805-9690-f8edafb17abb',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'Reason',
        'Reason',
        'Why the exception is needed. Required.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0f655045-e355-4ce5-b1fd-0773b4d5cd46' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'EffectiveThrough')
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
        '0f655045-e355-4ce5-b1fd-0773b4d5cd46',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'EffectiveThrough',
        'Effective Through',
        'The last day the override holds, inclusive. Required. After it the payment rule decides the grants again.',
        'date',
        3,
        10,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3d0fc519-4cfb-4e8d-b82a-13380af14a58' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'Status')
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
        '3d0fc519-4cfb-4e8d-b82a-13380af14a58',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'Status',
        'Status',
        'Requested (awaiting approval), Approved (in force through EffectiveThrough), Rejected, Withdrawn (the approval task closed without a decision that could be applied), or Expired (EffectiveThrough has passed and the grants have been re-decided).',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        'Requested',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1e9f7737-7207-42cb-81c7-7434a1c8cdbf' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'RequestedByUserID')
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
        '1e9f7737-7207-42cb-81c7-7434a1c8cdbf',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'RequestedByUserID',
        'Requested By User ID',
        'The user who requested the override.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b7993e8d-8857-42e2-bdc7-68e9aaba98ea' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'RequestedAt')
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
        'b7993e8d-8857-42e2-bdc7-68e9aaba98ea',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'RequestedAt',
        'Requested At',
        'When the override was requested.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'cae96769-15e4-4910-857e-e5b89b5d8a90' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'ApprovalTaskID')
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
        'cae96769-15e4-4910-857e-e5b89b5d8a90',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'ApprovalTaskID',
        'Approval Task ID',
        'The Tasks approval request for this override.',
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
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b8dcba40-d253-4cd6-93d8-e4431b2adb64' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'ApprovalTaskRaisedAt')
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
        'b8dcba40-d253-4cd6-93d8-e4431b2adb64',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'ApprovalTaskRaisedAt',
        'Approval Task Raised At',
        'When the approval task was raised. Set together with ApprovalTaskID.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8b9e0057-3a4f-46a5-bd27-711074043502' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'DecidedByUserID')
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
        '8b9e0057-3a4f-46a5-bd27-711074043502',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'DecidedByUserID',
        'Decided By User ID',
        'The user whose decision on the approval task approved or rejected the override.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '60eeede2-2743-4823-bcac-b78822cdaf19' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'DecidedAt')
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
        '60eeede2-2743-4823-bcac-b78822cdaf19',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'DecidedAt',
        'Decided At',
        'When the override was approved, rejected or withdrawn.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a3fde641-ff23-42a0-8053-eb145ba6cf8a' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'DecisionNotes')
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
        'a3fde641-ff23-42a0-8053-eb145ba6cf8a',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'DecisionNotes',
        'Decision Notes',
        'The notes recorded with the decision, or why a closed approval task was not applied.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7bf210a5-bcda-4495-8180-913bbb87a01c' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = '__mj_CreatedAt')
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
        '7bf210a5-bcda-4495-8180-913bbb87a01c',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9bfbf8d6-ae8e-4de3-9e3a-32d538e20ad3' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = '__mj_UpdatedAt')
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
        '9bfbf8d6-ae8e-4de3-9e3a-32d538e20ad3',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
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
    IF EXISTS (SELECT 1 FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus') THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
            ('5d4c455f-8d8d-4dcc-8fdd-439738baad16', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus'), 1, 'Fulfilled', 'Fulfilled', NOW(), NOW()),
            ('3875ad27-8bac-47fe-90f2-f3d4fefff227', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus'), 2, 'NotApplicable', 'NotApplicable', NOW(), NOW()),
            ('a24d12a8-2732-4895-8550-83ad3789f8c5', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus'), 3, 'PartiallyFulfilled', 'PartiallyFulfilled', NOW(), NOW()),
            ('37332b77-ab7d-4410-bee9-ad3d7611c6a4', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus'), 4, 'Pending', 'Pending', NOW(), NOW()),
            ('d657350e-e67d-4e8a-9aeb-a67eebc1bdeb', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus'), 5, 'Returned', 'Returned', NOW(), NOW())
        ON CONFLICT ("ID") DO NOTHING;

        UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"=(SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Order Lines' AND ef."Name" = 'FulfillmentStatus');
    END IF;
END $$;

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=1 WHERE "ID"='9F13F050-8186-4E3E-8FF5-137439A028B7';

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=2 WHERE "ID"='89A2C186-2F24-49FB-9B44-B0D393FC8D02';

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=3 WHERE "ID"='E0C691D7-876D-463C-89F5-460BC533911B';

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=1 WHERE "ID"='8B25A930-5396-4C6C-A6B2-B98B57B45B40';

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=2 WHERE "ID"='9E2B729E-F73D-489B-B5F6-A2AC40DC6752';

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=4 WHERE "ID"='4552341E-F7AD-4C47-BE41-AD38A1EDAA6D';

/* SQL text to insert entity field value with ID 1421bf56-4ae3-4fb6-b357-e457e5eafd91 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1421bf56-4ae3-4fb6-b357-e457e5eafd91', '3E03C872-2A07-4939-8C01-39C5365D9346', 1, 'DeferCutoff', 'DeferCutoff', NOW(), NOW());

/* SQL text to insert entity field value with ID 2a398881-4514-4eee-a128-b10ddf177c9d */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('2a398881-4514-4eee-a128-b10ddf177c9d', '3E03C872-2A07-4939-8C01-39C5365D9346', 2, 'WaivePaymentHold', 'WaivePaymentHold', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 3E03C872-2A07-4939-8C01-39C5365D9346 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='3E03C872-2A07-4939-8C01-39C5365D9346';

/* SQL text to insert entity field value with ID 66b46739-ba58-4ce3-85cd-ed32af3824e9 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('66b46739-ba58-4ce3-85cd-ed32af3824e9', '3D0FC519-4CFB-4E8D-B82A-13380AF14A58', 1, 'Approved', 'Approved', NOW(), NOW());

/* SQL text to insert entity field value with ID 9dab040e-961b-4174-a04e-8ea7e63ae937 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('9dab040e-961b-4174-a04e-8ea7e63ae937', '3D0FC519-4CFB-4E8D-B82A-13380AF14A58', 2, 'Expired', 'Expired', NOW(), NOW());

/* SQL text to insert entity field value with ID 325c44e1-1814-48f2-98d3-64d53c350f37 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('325c44e1-1814-48f2-98d3-64d53c350f37', '3D0FC519-4CFB-4E8D-B82A-13380AF14A58', 3, 'Rejected', 'Rejected', NOW(), NOW());

/* SQL text to insert entity field value with ID c2bc92e9-6207-4572-a536-383313ec6ee7 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('c2bc92e9-6207-4572-a536-383313ec6ee7', '3D0FC519-4CFB-4E8D-B82A-13380AF14A58', 4, 'Requested', 'Requested', NOW(), NOW());

/* SQL text to insert entity field value with ID 1df2ee06-7192-42b8-aba6-b39431918862 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1df2ee06-7192-42b8-aba6-b39431918862', '3D0FC519-4CFB-4E8D-B82A-13380AF14A58', 5, 'Withdrawn', 'Withdrawn', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 3D0FC519-4CFB-4E8D-B82A-13380AF14A58 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='3D0FC519-4CFB-4E8D-B82A-13380AF14A58';


/* Create Entity Relationship: MJ_BizApps_Orders: Order Headers -> MJ_BizApps_Orders: Entitlement Access Overrides (One To Many via OrderHeaderID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'a52d4efc-460e-43a0-8cff-97eceb9a7ef5'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('a52d4efc-460e-43a0-8cff-97eceb9a7ef5', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', 'FCD8DC48-D198-430C-A684-67F3A36A96A7', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 12, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '6231ae22-c8cd-4449-a9e0-2de2aa8564a2'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('6231ae22-c8cd-4449-a9e0-2de2aa8564a2', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'FCD8DC48-D198-430C-A684-67F3A36A96A7', 'DecidedByUserID', 'One To Many', TRUE, TRUE, 124, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '4b6ce2b3-87e0-46b3-adc5-46ff7becca04'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('4b6ce2b3-87e0-46b3-adc5-46ff7becca04', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'FCD8DC48-D198-430C-A684-67F3A36A96A7', 'RequestedByUserID', 'One To Many', TRUE, TRUE, 125, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '07782c70-850e-468e-8f4c-bb749c8224c2'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('07782c70-850e-468e-8f4c-bb749c8224c2', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'FCD8DC48-D198-430C-A684-67F3A36A96A7', 'ApprovalTaskID', 'One To Many', TRUE, TRUE, 12, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2e1a9eeb-6793-4387-9afe-f2e55d86150f' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'OrderHeader')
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
        '2e1a9eeb-6793-4387-9afe-f2e55d86150f',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4af3234a-05dc-4efa-81f0-af5f73006c2a' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'RequestedByUser')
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
        '4af3234a-05dc-4efa-81f0-af5f73006c2a',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'RequestedByUser',
        'Requested By User',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'baff21c2-a6eb-42d9-a098-b843fe7f56d1' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'ApprovalTask')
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
        'baff21c2-a6eb-42d9-a098-b843fe7f56d1',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'ApprovalTask',
        'Approval Task',
        NULL,
        'TEXT',
        510,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'df411d46-57d5-409a-98c6-f74121fea4fc' OR ("EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'DecidedByUser')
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
        'df411d46-57d5-409a-98c6-f74121fea4fc',
        'FCD8DC48-D198-430C-A684-67F3A36A96A7', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Access" "Overrides"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7') + 1,
        'DecidedByUser',
        'Decided By User',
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


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEntitlementAccessOverrides" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Entitlement Access Overrides */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Access Overrides
-- Item: Permissions for vwEntitlementAccessOverrides
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEntitlementAccessOverrides" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Entitlement Access Overrides */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Access Overrides
-- Item: spCreateEntitlementAccessOverride
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR EntitlementAccessOverride
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Entitlement Access Overrides */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Entitlement Access Overrides */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Access Overrides
-- Item: spUpdateEntitlementAccessOverride
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR EntitlementAccessOverride
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Entitlement Access Overrides */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Access Overrides
-- Item: spDeleteEntitlementAccessOverride
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR EntitlementAccessOverride
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Entitlement Access Overrides */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEntitlementAccessOverride" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 5 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."EntitlementAccessOverride" IS 'An approved exception to payment-gated access on one order: WaivePaymentHold lifts the hold on a new purchase awaiting its first payment, DeferCutoff lifts the past-due cutoff on a renewal. In force only once approved through Tasks, and only through EffectiveThrough.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."OrderHeaderID" IS 'The order the override applies to. It does not carry to a later renewal or a revised order, which are different orders.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."OverrideType" IS 'WaivePaymentHold (lifts AwaitingPayment) or DeferCutoff (lifts PastDue).';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."Reason" IS 'Why the exception is needed. Required.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."EffectiveThrough" IS 'The last day the override holds, inclusive. Required. After it the payment rule decides the grants again.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."Status" IS 'Requested (awaiting approval), Approved (in force through EffectiveThrough), Rejected, Withdrawn (the approval task closed without a decision that could be applied), or Expired (EffectiveThrough has passed and the grants have been re-decided).';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."RequestedByUserID" IS 'The user who requested the override.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."RequestedAt" IS 'When the override was requested.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."ApprovalTaskID" IS 'The Tasks approval request for this override.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."ApprovalTaskRaisedAt" IS 'When the approval task was raised. Set together with ApprovalTaskID.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."DecidedByUserID" IS 'The user whose decision on the approval task approved or rejected the override.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."DecidedAt" IS 'When the override was approved, rejected or withdrawn.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementAccessOverride"."DecisionNotes" IS 'The notes recorded with the decision, or why a closed approval task was not applied.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the EntitlementAccessOverride entity (its metadata,
-- view, CRUD procs and permissions) is folded here.
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Entitlement Access Overrides */

/* SQL text to insert 16 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Entitlement Access Overrides */
