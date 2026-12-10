-- =============================================================================
-- PostgreSQL counterpart of V202609291308__v5.20.x__Outbound_Events.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 44 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202609291308 — Outbound events: an outbox for order confirmations and grant changes (bizapps-orders#293)
-- =============================================================================
-- Orders told no one when an order confirmed or an entitlement grant changed;
-- consumers had to poll. A CRM needs a deal per purchase and renewal, and a
-- downstream system that keeps its own copy of access needs to provision and
-- revoke.
--
-- OutboundEvent is a transactional outbox: the event is written in the same
-- transaction as the change that caused it, so it exists exactly when that
-- change committed. Its ID is the stable event id consumers dedupe on.
--
-- OutboundDelivery is one row per event per consumer, created with the event for
-- every consumer registered then. A dispatcher sends Pending rows after commit,
-- never inside the booking transaction, retrying with backoff until Delivered
-- or, past its deadline, DeadLettered. LeaseUntil lets one pass claim a row so
-- two passes do not send it at once. GatesAccess marks the consumers whose
-- delivery decides whether a buyer's access is ready.
--
-- CodeGen output for these tables is folded below the banner at the end of this file.
-- =============================================================================
CREATE TABLE __mj_BizAppsOrders."OutboundEvent" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "EventType" VARCHAR(40) NOT NULL,
 "OrderHeaderID" UUID NULL,
 "EntitlementGrantID" UUID NULL,
 "PayloadJSON" TEXT NOT NULL,
 "OccurredAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CONSTRAINT "PK_OutboundEvent" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_OutboundEvent_OrderHeader" FOREIGN KEY ("OrderHeaderID")
 REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
 CONSTRAINT "FK_OutboundEvent_EntitlementGrant" FOREIGN KEY ("EntitlementGrantID")
 REFERENCES __mj_BizAppsOrders."EntitlementGrant"("ID"),
 CONSTRAINT "CK_OutboundEvent_EventType" CHECK ("EventType" IN ('OrderConfirmed', 'GrantStatusChanged')),
 -- An order event names its order; a grant event names its grant (and its order, for lookups by order).
 CONSTRAINT "CK_OutboundEvent_Subject" CHECK (
 ("EventType" = 'OrderConfirmed' AND "OrderHeaderID" IS NOT NULL)
 OR ("EventType" = 'GrantStatusChanged' AND "EntitlementGrantID" IS NOT NULL))
);

CREATE TABLE __mj_BizAppsOrders."OutboundDelivery" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "OutboundEventID" UUID NOT NULL,
 "ConsumerKey" VARCHAR(100) NOT NULL,
 "GatesAccess" BOOLEAN NOT NULL DEFAULT FALSE,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Pending',
 "Attempts" INTEGER NOT NULL DEFAULT 0,
 "NextAttemptAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "DeadlineAt" TIMESTAMPTZ NOT NULL,
 "LeaseUntil" TIMESTAMPTZ NULL,
 "LastAttemptAt" TIMESTAMPTZ NULL,
 "LastError" VARCHAR(2000) NULL,
 "DeliveredAt" TIMESTAMPTZ NULL,
 CONSTRAINT "PK_OutboundDelivery" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_OutboundDelivery_OutboundEvent" FOREIGN KEY ("OutboundEventID")
 REFERENCES __mj_BizAppsOrders."OutboundEvent"("ID"),
 CONSTRAINT "UQ_OutboundDelivery_Event_Consumer" UNIQUE ("OutboundEventID", "ConsumerKey"),
 CONSTRAINT "CK_OutboundDelivery_Status" CHECK ("Status" IN ('Pending', 'Delivered', 'DeadLettered')),
 CONSTRAINT "CK_OutboundDelivery_Attempts" CHECK ("Attempts" >= 0),
 CONSTRAINT "CK_OutboundDelivery_Delivered" CHECK (
 ("Status" = 'Delivered' AND "DeliveredAt" IS NOT NULL)
 OR ("Status" <> 'Delivered' AND "DeliveredAt" IS NULL))
);

-- The dispatcher's query: due Pending rows, oldest first.
CREATE INDEX IF NOT EXISTS "IX_OutboundDelivery_Due" ON __mj_BizAppsOrders."OutboundDelivery" ("Status", "NextAttemptAt");

CREATE INDEX IF NOT EXISTS "IX_OutboundEvent_OrderHeaderID" ON __mj_BizAppsOrders."OutboundEvent" ("OrderHeaderID");

ALTER TABLE __mj_BizAppsOrders."OutboundDelivery"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OutboundDelivery */
ALTER TABLE __mj_BizAppsOrders."OutboundDelivery"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OutboundEvent */
ALTER TABLE __mj_BizAppsOrders."OutboundEvent"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OutboundEvent */
ALTER TABLE __mj_BizAppsOrders."OutboundEvent"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OutboundDelivery_OutboundEventID" ON __mj_BizAppsOrders."OutboundDelivery" ("OutboundEventID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID" ON __mj_BizAppsOrders."OutboundEvent" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID" ON __mj_BizAppsOrders."OutboundEvent" ("EntitlementGrantID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOutboundDeliveries';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOutboundDeliveries"
AS SELECT
    o.*
FROM
    __mj_BizAppsOrders."OutboundDelivery" AS o$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwOutboundEvents';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOutboundEvents"
AS SELECT
    o.*,
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader"
FROM
    __mj_BizAppsOrders."OutboundEvent" AS o
LEFT OUTER JOIN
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOutboundDelivery]
--     @ID UUID = NULL,
--     @OutboundEventID UUID,
--     @ConsumerKey VARCHAR(100),
--     @GatesAccess bit = NULL,
--   ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOutboundDelivery]
--     @ID UUID,
--     @OutboundEventID UUID = NULL,
--     @ConsumerKey VARCHAR(100) = NULL,
--     @GatesAccess bit = N...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOutboundDelivery]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OutboundDelivery]
--     WHERE
--       ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOutboundEvent]
--     @ID UUID = NULL,
--     @EventType VARCHAR(40),
--     @OrderHeaderID_Clear bit = 0,
--     @OrderHeaderID UUID = NULL...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOutboundEvent]
--     @ID UUID,
--     @EventType VARCHAR(40) = NULL,
--     @OrderHeaderID_Clear bit = 0,
--     @OrderHeaderID UUID = NULL...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOutboundEvent]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OutboundEvent]
--     WHERE
--         [ID]...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOutboundDelivery
-- ON __mj_BizAppsOrders."OutboundDelivery"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."OutboundDeli

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdateOutboundEvent
-- ON __mj_BizAppsOrders."OutboundEvent"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."OutboundEvent"
   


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
         '154dce03-c019-43b0-b293-1e6d93e303a2',
         'MJ_BizApps_Orders: Outbound Events',
         'Outbound Events',
         'An event Orders tells registered consumers about: an order confirmed, or an entitlement grant''s status changed. Written in the same transaction as the change, so it exists exactly when the change committed. Its ID is the stable event id consumers dedupe on.',
         NULL,
         'OutboundEvent',
         'vwOutboundEvents',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Outbound Events to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '154dce03-c019-43b0-b293-1e6d93e303a2', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Events for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('154dce03-c019-43b0-b293-1e6d93e303a2', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Events for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('154dce03-c019-43b0-b293-1e6d93e303a2', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Events for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('154dce03-c019-43b0-b293-1e6d93e303a2', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to create new entity MJ_BizApps_Orders: Outbound Deliveries */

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
         'aaa87268-a880-44ba-affe-173a89fc1eea',
         'MJ_BizApps_Orders: Outbound Deliveries',
         'Outbound Deliveries',
         'One outbound event to one registered consumer: whether it has been delivered, and when it will be tried next.',
         NULL,
         'OutboundDelivery',
         'vwOutboundDeliveries',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Outbound Deliveries to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'aaa87268-a880-44ba-affe-173a89fc1eea', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Deliveries for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('aaa87268-a880-44ba-affe-173a89fc1eea', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Deliveries for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('aaa87268-a880-44ba-affe-173a89fc1eea', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Outbound Deliveries for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('aaa87268-a880-44ba-affe-173a89fc1eea', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OutboundDelivery" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OutboundDelivery" */
UPDATE __mj_BizAppsOrders."OutboundDelivery" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OutboundDelivery */
ALTER TABLE __mj_BizAppsOrders."OutboundDelivery" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OutboundDelivery"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."OutboundDelivery" */
UPDATE __mj_BizAppsOrders."OutboundDelivery" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OutboundDelivery */
ALTER TABLE __mj_BizAppsOrders."OutboundDelivery" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OutboundDelivery"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."OutboundEvent" */
UPDATE __mj_BizAppsOrders."OutboundEvent" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.OutboundEvent */
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OutboundEvent"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."OutboundEvent" */
UPDATE __mj_BizAppsOrders."OutboundEvent" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.OutboundEvent */
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OutboundEvent"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0c4f145b-1be7-43a9-a249-ff21a33a88cc' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'ID')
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
        '0c4f145b-1be7-43a9-a249-ff21a33a88cc',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '643b7dac-385e-4317-95e8-9809178ec56f' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'OutboundEventID')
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
        '643b7dac-385e-4317-95e8-9809178ec56f',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'OutboundEventID',
        'Outbound Event ID',
        'The event being delivered.',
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
        '154DCE03-C019-43B0-B293-1E6D93E303A2',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ac24c30f-d824-4a61-9f49-d5d070fe2f3d' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'ConsumerKey')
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
        'ac24c30f-d824-4a61-9f49-d5d070fe2f3d',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'ConsumerKey',
        'Consumer Key',
        'The registration key of the consumer (an OrdersOutboundConsumer subclass).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2803e64c-9b43-4656-9972-cff51a9e88fc' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'GatesAccess')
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
        '2803e64c-9b43-4656-9972-cff51a9e88fc',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'GatesAccess',
        'Gates Access',
        'True when this consumer''s delivery decides whether the buyer''s access is ready, as declared by the consumer when the event was recorded.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3b537734-19c4-4cb6-950e-d345f52f8859' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'Status')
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
        '3b537734-19c4-4cb6-950e-d345f52f8859',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'Status',
        'Status',
        'Pending until the consumer accepts it (Delivered), or until DeadlineAt passes without success (DeadLettered). Setting a DeadLettered row back to Pending sends it again.',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        'Pending',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ac09ee3b-5509-4b95-8e81-3a46411da720' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'Attempts')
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
        'ac09ee3b-5509-4b95-8e81-3a46411da720',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'Attempts',
        'Attempts',
        'How many times delivery has been tried.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '394eb226-6e67-4505-aa04-6bee4e5dba66' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'NextAttemptAt')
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
        '394eb226-6e67-4505-aa04-6bee4e5dba66',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'NextAttemptAt',
        'Next Attempt At',
        'The earliest time the dispatcher tries this row again.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6f6ef4df-ee3b-472b-87de-6e7a18309663' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'DeadlineAt')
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
        '6f6ef4df-ee3b-472b-87de-6e7a18309663',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'DeadlineAt',
        'Deadline At',
        'After this time a failed attempt dead-letters the row instead of scheduling another.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0dbf1e50-f802-4d14-9eef-9b7833d54d46' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'LeaseUntil')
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
        '0dbf1e50-f802-4d14-9eef-9b7833d54d46',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'LeaseUntil',
        'Lease Until',
        'Set while a dispatcher pass holds the row, so another pass does not send it at the same time. A lease that runs out frees the row.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '837513b0-8a6c-4cb6-a798-a0c3af9dc787' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'LastAttemptAt')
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
        '837513b0-8a6c-4cb6-a798-a0c3af9dc787',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'LastAttemptAt',
        'Last Attempt At',
        'When delivery was last tried.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f70649c5-167c-4229-b8f7-5e473550d24d' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'LastError')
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
        'f70649c5-167c-4229-b8f7-5e473550d24d',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'LastError',
        'Last Error',
        'The consumer''s error from the last failed attempt.',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a26d9f45-3051-46d9-84af-e98f517f38bb' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = 'DeliveredAt')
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
        'a26d9f45-3051-46d9-84af-e98f517f38bb',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
        'DeliveredAt',
        'Delivered At',
        'When the consumer accepted the event.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8d7ecac6-1e9d-4b38-9bea-ca294c6e8edf' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = '__mj_CreatedAt')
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
        '8d7ecac6-1e9d-4b38-9bea-ca294c6e8edf',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3e14432f-0450-4a7c-a15b-88ff2fd89ba2' OR ("EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA' AND "Name" = '__mj_UpdatedAt')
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
        '3e14432f-0450-4a7c-a15b-88ff2fd89ba2',
        'AAA87268-A880-44BA-AFFE-173A89FC1EEA', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA') + 1,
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

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '45faf85b-9332-4901-a126-4cb7360af518' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'ID')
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
        '45faf85b-9332-4901-a126-4cb7360af518',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '65bc9df4-88ec-46f9-be8c-e66740b7ead1' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'EventType')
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
        '65bc9df4-88ec-46f9-be8c-e66740b7ead1',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'EventType',
        'Event Type',
        'OrderConfirmed (first confirmation of an order, renewals included) or GrantStatusChanged (a grant created, or its Status changed).',
        'TEXT',
        80,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9bfafdd3-0a5c-4590-b607-e2e35a2f3f93' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'OrderHeaderID')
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
        '9bfafdd3-0a5c-4590-b607-e2e35a2f3f93',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'OrderHeaderID',
        'Order Header ID',
        'The order the event is about. Set on both event types, so deliveries can be read by order.',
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
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ee61066f-863f-4fc6-9594-ee89db28b3e4' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'EntitlementGrantID')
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
        'ee61066f-863f-4fc6-9594-ee89db28b3e4',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'EntitlementGrantID',
        'Entitlement Grant ID',
        'The grant a GrantStatusChanged event is about. NULL for OrderConfirmed.',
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
        '9E638C8F-6447-45D9-9137-B24E1047BCE5',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3d43f3ec-a59b-46b2-a3b8-e33396b89f6f' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'PayloadJSON')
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
        '3d43f3ec-a59b-46b2-a3b8-e33396b89f6f',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'PayloadJSON',
        'Payload JSON',
        'The event as consumers receive it, fixed when the event was recorded.',
        'TEXT',
        -1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5a29e6a1-9759-4f95-ae82-ec04bc39e7cf' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'OccurredAt')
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
        '5a29e6a1-9759-4f95-ae82-ec04bc39e7cf',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'OccurredAt',
        'Occurred At',
        'When the change that caused the event was saved.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '822e5b82-cd3d-40ee-b90b-c511fcf47d05' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = '__mj_CreatedAt')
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
        '822e5b82-cd3d-40ee-b90b-c511fcf47d05',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '934254a7-7dac-4602-a594-b51ced16c148' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = '__mj_UpdatedAt')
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
        '934254a7-7dac-4602-a594-b51ced16c148',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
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
                                       ('35292864-11ba-4cbc-b2a0-ebb99648be81', '65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1', 1, 'GrantStatusChanged', 'GrantStatusChanged', NOW(), NOW());

/* SQL text to insert entity field value with ID c0696744-57fd-4a5f-9465-4b613070b9f3 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('c0696744-57fd-4a5f-9465-4b613070b9f3', '65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1', 2, 'OrderConfirmed', 'OrderConfirmed', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1';

/* SQL text to insert entity field value with ID b7b0f014-3f0d-4064-9784-e47b4ebc7785 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('b7b0f014-3f0d-4064-9784-e47b4ebc7785', '3B537734-19C4-4CB6-950E-D345F52F8859', 1, 'DeadLettered', 'DeadLettered', NOW(), NOW());

/* SQL text to insert entity field value with ID eda62deb-83d4-40d5-ad85-5e021d40bc51 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('eda62deb-83d4-40d5-ad85-5e021d40bc51', '3B537734-19C4-4CB6-950E-D345F52F8859', 2, 'Delivered', 'Delivered', NOW(), NOW());

/* SQL text to insert entity field value with ID d857a56f-039d-4c21-b061-f4381dc700b1 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('d857a56f-039d-4c21-b061-f4381dc700b1', '3B537734-19C4-4CB6-950E-D345F52F8859', 3, 'Pending', 'Pending', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 3B537734-19C4-4CB6-950E-D345F52F8859 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='3B537734-19C4-4CB6-950E-D345F52F8859';


/* Create Entity Relationship: MJ_BizApps_Orders: Outbound Events -> MJ_BizApps_Orders: Outbound Deliveries (One To Many via OutboundEventID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'ade11250-42a5-4068-aea0-b8474ac854a3'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ade11250-42a5-4068-aea0-b8474ac854a3', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'AAA87268-A880-44BA-AFFE-173A89FC1EEA', 'OutboundEventID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'cc4e582d-cd7a-4571-bbdd-c6598d88203c'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('cc4e582d-cd7a-4571-bbdd-c6598d88203c', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 15, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'f4cfb126-6867-4b07-a95c-211efa84ad22'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('f4cfb126-6867-4b07-a95c-211efa84ad22', '9E638C8F-6447-45D9-9137-B24E1047BCE5', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'EntitlementGrantID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4310fff2-8baf-4ed8-a074-a3a22d39cf67' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'OrderHeader')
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
        '4310fff2-8baf-4ed8-a074-a3a22d39cf67',
        '154DCE03-C019-43B0-B293-1E6D93E303A2', -- "Entity": "MJ_BizApps_Orders": "Outbound" "Events"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2') + 1,
        'OrderHeader',
        'Order Header',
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


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOutboundDeliveries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Outbound Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Deliveries
-- Item: Permissions for vwOutboundDeliveries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOutboundDeliveries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Outbound Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Deliveries
-- Item: spCreateOutboundDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OutboundDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Outbound Deliveries */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Outbound Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Deliveries
-- Item: spUpdateOutboundDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OutboundDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Outbound Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Deliveries
-- Item: spDeleteOutboundDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OutboundDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Outbound Deliveries */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOutboundDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: vwOutboundEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Outbound Events
-----               SCHEMA:      __mj_BizAppsOrders
-----               BASE TABLE:  OutboundEvent
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOutboundEvents" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: Permissions for vwOutboundEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOutboundEvents" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spCreateOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OutboundEvent
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Outbound Events */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spUpdateOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OutboundEvent
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spDeleteOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OutboundEvent
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Outbound Events */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 2 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."OutboundEvent" IS 'An event Orders tells registered consumers about: an order confirmed, or an entitlement grant''s status changed. Written in the same transaction as the change, so it exists exactly when the change committed. Its ID is the stable event id consumers dedupe on.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundEvent"."EventType" IS 'OrderConfirmed (first confirmation of an order, renewals included) or GrantStatusChanged (a grant created, or its Status changed).';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundEvent"."OrderHeaderID" IS 'The order the event is about. Set on both event types, so deliveries can be read by order.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundEvent"."EntitlementGrantID" IS 'The grant a GrantStatusChanged event is about. NULL for OrderConfirmed.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundEvent"."PayloadJSON" IS 'The event as consumers receive it, fixed when the event was recorded.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundEvent"."OccurredAt" IS 'When the change that caused the event was saved.';

COMMENT ON TABLE __mj_BizAppsOrders."OutboundDelivery" IS 'One outbound event to one registered consumer: whether it has been delivered, and when it will be tried next.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."OutboundEventID" IS 'The event being delivered.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."ConsumerKey" IS 'The registration key of the consumer (an OrdersOutboundConsumer subclass).';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."GatesAccess" IS 'True when this consumer''s delivery decides whether the buyer''s access is ready, as declared by the consumer when the event was recorded.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."Status" IS 'Pending until the consumer accepts it (Delivered), or until DeadlineAt passes without success (DeadLettered). Setting a DeadLettered row back to Pending sends it again.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."Attempts" IS 'How many times delivery has been tried.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."NextAttemptAt" IS 'The earliest time the dispatcher tries this row again.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."DeadlineAt" IS 'After this time a failed attempt dead-letters the row instead of scheduling another.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."LeaseUntil" IS 'Set while a dispatcher pass holds the row, so another pass does not send it at the same time. A lease that runs out frees the row.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."LastAttemptAt" IS 'When delivery was last tried.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."LastError" IS 'The consumer''s error from the last failed attempt.';

COMMENT ON COLUMN __mj_BizAppsOrders."OutboundDelivery"."DeliveredAt" IS 'When the consumer accepted the event.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the Outbound Events and Outbound Deliveries entities
-- (their metadata, views, CRUD procs and permissions) is folded here.
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Outbound Events */

/* SQL text to insert 24 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Outbound Deliveries */

/* spUpdate Permissions for MJ_BizApps_Orders: Outbound Events */
