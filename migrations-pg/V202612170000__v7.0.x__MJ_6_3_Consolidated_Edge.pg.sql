-- @mj-pg-provenance: split-bake v1 source=V202612170000__v7.0.x__MJ_6_3_Consolidated_Edge.sql source-sha256=ef0a3b2a50715708f2928df434322b3d7e64e61ad7476f56a19a698457ccf70c mode=baked
-- ============================================================================
-- MemberJunction PostgreSQL Migration — V202612170000__v7.0.x__MJ_6_3_Consolidated_Edge.sql
-- ============================================================================
-- BizApps Orders v7.0.x (MJ 6.3) — Consolidated Edge Migration
--   Part 1: RefundRequest (table, views, metadata, native PG CRUD functions & __mj_UpdatedAt trigger)
--   Part 2: OrderConcession Timing (TimingFacts column, constraints, views, metadata,
--           and timing-aware spCreateOrderConcession / spUpdateOrderConcession / spDeleteOrderConcession)
--   Part 3: Record Access Slice 7A Orders (59 scoped RecordGrant entities: declarative
--           policies, Tier-1 projection triggers, Native RLS filters, atomic backfill
--           & RecordGrant flip)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE SCHEMA IF NOT EXISTS __mj_BizAppsOrders;

-- ============================================================================
-- PART 1: RefundRequest (from V202612041855__v5.55.x__RefundRequest.pg.sql)
-- ============================================================================
-- =============================================================================
-- PostgreSQL counterpart of V202612041855__v5.55.x__RefundRequest.sql
-- Hand-authored / script-assisted PostgreSQL port (not emitted by `mj migrate convert`).
-- Hand-finished sections: RefundRequest table DDL, 2 views, and 43 PL/pgSQL DO blocks
-- for MJ entity, field, and permission metadata. Verified on PG 17.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- A refund is requested by one person and approved by another (bc-aidp-next-golive#355, #320).
--
-- Until now Orders had no record of a refund being asked for, so the only check possible was whether
-- the person issuing a refund was allowed to approve it: whoever issued it approved it themselves.
-- A REFUND REQUEST IS ITS OWN ROW, on one captured payment. It names the amount and a required
-- reason, raises a Tasks approval assigned to approvers other than the requester, and once approved
-- lets its requester issue exactly that refund. The refund itself is still Orders.RefundPayment,
-- run by the requester after approval, so a gateway failure is seen by the person issuing it rather
-- than buried in the approval step.
--
-- Only while the RefundApprovalThreshold setting is set. With it empty no request is needed, as before.
--
-- LIFECYCLE. Requested -> Approved | Rejected | Withdrawn; Approved -> Issued | Withdrawn.
-- Issued names the refund payment it became. Who decided, and when, is recorded on the row.
CREATE TABLE __mj_BizAppsOrders."RefundRequest" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentHeaderID" UUID NOT NULL,
 "Amount" DECIMAL(18,2) NOT NULL,
 "Reason" VARCHAR(1000) NOT NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Requested',
 "RequestedByUserID" UUID NOT NULL,
 "RequestedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "ApprovalTaskID" UUID NULL,
 "ApprovalTaskRaisedAt" TIMESTAMPTZ NULL,
 "DecidedByUserID" UUID NULL,
 "DecidedAt" TIMESTAMPTZ NULL,
 "DecisionNotes" VARCHAR(1000) NULL,
 "RefundPaymentHeaderID" UUID NULL,
 "IssuedAt" TIMESTAMPTZ NULL,
 CONSTRAINT "PK_RefundRequest" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_RefundRequest_PaymentHeader" FOREIGN KEY ("PaymentHeaderID") REFERENCES __mj_BizAppsOrders."PaymentHeader"("ID"),
 CONSTRAINT "FK_RefundRequest_RefundPaymentHeader" FOREIGN KEY ("RefundPaymentHeaderID") REFERENCES __mj_BizAppsOrders."PaymentHeader"("ID"),
 CONSTRAINT "FK_RefundRequest_RequestedByUser" FOREIGN KEY ("RequestedByUserID") REFERENCES __mj."User"("ID"),
 CONSTRAINT "FK_RefundRequest_DecidedByUser" FOREIGN KEY ("DecidedByUserID") REFERENCES __mj."User"("ID"),
 CONSTRAINT "FK_RefundRequest_ApprovalTask" FOREIGN KEY ("ApprovalTaskID") REFERENCES __mj_BizAppsTasks."Task"("ID"),
 CONSTRAINT "CK_RefundRequest_Amount" CHECK ("Amount" > 0),
 CONSTRAINT "CK_RefundRequest_Status" CHECK ("Status" IN ('Requested','Approved','Rejected','Withdrawn','Issued')),
 CONSTRAINT "CK_RefundRequest_Reason" CHECK (LENGTH(LTRIM(RTRIM("Reason"))) > 0),
 -- The task and the moment it was raised are written together or not at all.
 CONSTRAINT "CK_RefundRequest_ApprovalTaskPaired" CHECK (("ApprovalTaskID" IS NULL AND "ApprovalTaskRaisedAt" IS NULL) OR ("ApprovalTaskID" IS NOT NULL AND "ApprovalTaskRaisedAt" IS NOT NULL)),
 -- An open request carries no decision. A withdrawn one says when; an approved, rejected or
 -- issued one also says by whom. Only an issued one names its refund payment.
 CONSTRAINT "CK_RefundRequest_Decision" CHECK (
 ("Status" = 'Requested' AND "DecidedByUserID" IS NULL AND "DecidedAt" IS NULL)
 OR ("Status" = 'Withdrawn' AND "DecidedAt" IS NOT NULL)
 OR ("Status" IN ('Approved','Rejected','Issued') AND "DecidedByUserID" IS NOT NULL AND "DecidedAt" IS NOT NULL)),
 CONSTRAINT "CK_RefundRequest_Issued" CHECK (
 ("Status" = 'Issued' AND "RefundPaymentHeaderID" IS NOT NULL AND "IssuedAt" IS NOT NULL)
 OR ("Status" <> 'Issued' AND "RefundPaymentHeaderID" IS NULL AND "IssuedAt" IS NULL))
);

-- One open request per payment: a second waits for the first to be issued or closed.
CREATE UNIQUE INDEX IF NOT EXISTS UX_RefundRequest_OpenPerPayment
    ON __mj_BizAppsOrders."RefundRequest" ("PaymentHeaderID")
    WHERE "Status" IN ('Requested','Approved');

ALTER TABLE __mj_BizAppsOrders."RefundRequest"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.RefundRequest */
ALTER TABLE __mj_BizAppsOrders."RefundRequest"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_RefundRequest_PaymentHeaderID" ON __mj_BizAppsOrders."RefundRequest" ("PaymentHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_RefundRequest_RequestedByUserID" ON __mj_BizAppsOrders."RefundRequest" ("RequestedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_RefundRequest_ApprovalTaskID" ON __mj_BizAppsOrders."RefundRequest" ("ApprovalTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_RefundRequest_DecidedByUserID" ON __mj_BizAppsOrders."RefundRequest" ("DecidedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_RefundRequest_RefundPaymentHeaderID" ON __mj_BizAppsOrders."RefundRequest" ("RefundPaymentHeaderID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwRefundRequests';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwRefundRequests"
AS SELECT
    r.*,
    "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."PaymentNumber" AS "PaymentHeader",
    "MJUser_RequestedByUserID"."Name" AS "RequestedByUser",
    "mjBizAppsTasksTask_ApprovalTaskID"."Name" AS "ApprovalTask",
    "MJUser_DecidedByUserID"."Name" AS "DecidedByUser",
    "mjBizAppsOrdersPaymentHeader_RefundPaymentHeaderID"."PaymentNumber" AS "RefundPaymentHeader"
FROM
    __mj_BizAppsOrders."RefundRequest" AS r
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentHeader" AS "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"
  ON
    r."PaymentHeaderID" = "mjBizAppsOrdersPaymentHeader_PaymentHeaderID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_RequestedByUserID"
  ON
    r."RequestedByUserID" = "MJUser_RequestedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ApprovalTaskID"
  ON
    r."ApprovalTaskID" = "mjBizAppsTasksTask_ApprovalTaskID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_DecidedByUserID"
  ON
    r."DecidedByUserID" = "MJUser_DecidedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentHeader" AS "mjBizAppsOrdersPaymentHeader_RefundPaymentHeaderID"
  ON
    r."RefundPaymentHeaderID" = "mjBizAppsOrdersPaymentHeader_RefundPaymentHeaderID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateRefundRequest]
--     @ID UUID = NULL,
--     @PaymentHeaderID UUID,
--     @Amount decimal(18, 2),
--     @Reason VARCHAR(1000),
--     @Statu...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateRefundRequest]
--     @ID UUID,
--     @PaymentHeaderID UUID = NULL,
--     @Amount decimal(18, 2) = NULL,
--     @Reason VARCHAR(1000) = NU...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteRefundRequest]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[RefundRequest]
--     WHERE
--         [ID]...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- -- THE RECORD IS THE POINT, so the database keeps it:
--   51031 — what was requested (payment, amount, reason, requester) never changes;
--   51032 — status moves only Requested -> Approved | Rejecte

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateRefundRequest
-- ON __mj_BizAppsOrders."RefundRequest"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     IF NOT UPDATE("__mj_UpdatedAt")
--     BEGIN
--         UPDAT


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
         "AllowCaching",
         "TrackRecordChanges",
         "AuditRecordAccess",
         "AuditViewRuns",
         "AllowAllRowsAPI",
         "AllowCreateAPI",
         "AllowUpdateAPI",
         "AllowDeleteAPI",
         "UserViewMaxRows"
         , "__mj_CreatedAt"
         , "__mj_UpdatedAt"
      )
      VALUES (
         'e9aca8ab-5ef2-491f-b801-34b6af03fce7',
         'MJ_BizApps_Orders: Refund Requests',
         'Refund Requests',
         'A request to refund a captured payment, approved through Tasks by someone other than the requester before the requester may issue it. Needed only while the RefundApprovalThreshold setting is set.',
         NULL,
         'RefundRequest',
         'vwRefundRequests',
         '__mj_bizappsorders',
         TRUE,
         TRUE,
         FALSE,
         TRUE,
         FALSE,
         FALSE,
         FALSE,
         TRUE,
         TRUE,
         TRUE,
         1000
         , NOW()
         , NOW()
      );

/* SQL generated to add entity MJ_BizApps_Orders: Refund Requests to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                    ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                    ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'e9aca8ab-5ef2-491f-b801-34b6af03fce7', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Refund Requests for role UI */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Refund Requests for role Developer */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Refund Requests for role Integration */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('e9aca8ab-5ef2-491f-b801-34b6af03fce7' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."RefundRequest" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."RefundRequest" */
UPDATE __mj_BizAppsOrders."RefundRequest" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.RefundRequest */
ALTER TABLE __mj_BizAppsOrders."RefundRequest" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."RefundRequest"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."RefundRequest" */
UPDATE __mj_BizAppsOrders."RefundRequest" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.RefundRequest */
ALTER TABLE __mj_BizAppsOrders."RefundRequest" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."RefundRequest"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'bceb5f20-ce62-4773-9bb9-102bf5b1616c' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ID')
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
        'bceb5f20-ce62-4773-9bb9-102bf5b1616c',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '12cebcb9-5e73-4b9d-80fd-15ce566cacb1' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'PaymentHeaderID')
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
        '12cebcb9-5e73-4b9d-80fd-15ce566cacb1',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'PaymentHeaderID',
        'Payment Header ID',
        'The captured payment to refund.',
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
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2a3b2bb0-0496-486b-b9fc-fcfdc06be43d' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'Amount')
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
        '2a3b2bb0-0496-486b-b9fc-fcfdc06be43d',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'Amount',
        'Amount',
        'The amount to refund. The refund issued against an approved request must be this amount.',
        'decimal',
        9,
        18,
        2,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a1c2bc58-5290-42ad-83ce-513c47eb0b97' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'Reason')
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
        'a1c2bc58-5290-42ad-83ce-513c47eb0b97',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'Reason',
        'Reason',
        'Why the refund is needed. Required.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f88327f5-0e07-4502-b5c1-d7f50f51b7be' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'Status')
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
        'f88327f5-0e07-4502-b5c1-d7f50f51b7be',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'Status',
        'Status',
        'Requested (awaiting approval), Approved (the requester may issue it), Rejected, Withdrawn (closed without being issued), or Issued (the refund was made).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1f1e28ce-08a5-4d3b-8421-39b89b78bf2f' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'RequestedByUserID')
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
        '1f1e28ce-08a5-4d3b-8421-39b89b78bf2f',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'RequestedByUserID',
        'Requested By User ID',
        'The user who requested the refund, and the only one who may issue it once approved.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '92028fba-cd3b-4601-994a-5c3d39466020' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'RequestedAt')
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
        '92028fba-cd3b-4601-994a-5c3d39466020',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'RequestedAt',
        'Requested At',
        'When the refund was requested.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'afcf6745-02cd-4d86-ad51-2d2f6e267703' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ApprovalTaskID')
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
        'afcf6745-02cd-4d86-ad51-2d2f6e267703',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'ApprovalTaskID',
        'Approval Task ID',
        'The Tasks approval request for this refund.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'fc654ee9-ecf9-4896-8335-5e03f1de9ef8' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ApprovalTaskRaisedAt')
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
        'fc654ee9-ecf9-4896-8335-5e03f1de9ef8',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3a220ea0-5829-41b7-8635-9e9628e4181b' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'DecidedByUserID')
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
        '3a220ea0-5829-41b7-8635-9e9628e4181b',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'DecidedByUserID',
        'Decided By User ID',
        'The user whose decision on the approval task approved or rejected the request.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ecac464a-8701-4d41-805e-f2ba64f4919b' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'DecidedAt')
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
        'ecac464a-8701-4d41-805e-f2ba64f4919b',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'DecidedAt',
        'Decided At',
        'When the request was approved, rejected or withdrawn.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '620f771e-5697-486b-a02b-0c436fcfeba8' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'DecisionNotes')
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
        '620f771e-5697-486b-a02b-0c436fcfeba8',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'DecisionNotes',
        'Decision Notes',
        'The notes recorded with the decision, or why a request closed without being issued.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4add4239-5aae-4386-bf8d-6402ed69e42b' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'RefundPaymentHeaderID')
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
        '4add4239-5aae-4386-bf8d-6402ed69e42b',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'RefundPaymentHeaderID',
        'Refund Payment Header ID',
        'The refund payment issued against this request. Set when the request is Issued.',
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
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f5d23d2c-af7c-401c-a111-6fbbdb1e7a64' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'IssuedAt')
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
        'f5d23d2c-af7c-401c-a111-6fbbdb1e7a64',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'IssuedAt',
        'Issued At',
        'When the refund was issued.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2f585a2e-c6dd-4fc6-a789-ce4a3bfd0c33' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = '__mj_CreatedAt')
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
        '2f585a2e-c6dd-4fc6-a789-ce4a3bfd0c33',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0af1ccb3-1c8b-4809-986c-7237071a8596' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = '__mj_UpdatedAt')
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
        '0af1ccb3-1c8b-4809-986c-7237071a8596',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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
    IF to_regclass('__mj."EntityUniqueKey"') IS NOT NULL THEN
        EXECUTE $sql$
            INSERT INTO __mj."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition")
            VALUES ('90dbf33f-dd9e-4e31-8496-6100cfedfa6f', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'UX_RefundRequest_OpenPerPayment', 'PaymentHeaderID', '([Status] IN (''Requested'', ''Approved''))')
            ON CONFLICT ("ID") DO NOTHING
        $sql$;
    END IF;
END $$;

/* SQL text to sync 5 entity field value row(s) for entity field ID F88327F5-0E07-4502-B5C1-D7F50F51B7BE */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('93c78997-308d-4705-82fb-bcdfd995c00b', 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE', 1, 'Approved', 'Approved', NOW(), NOW());

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('14a2b494-fb7b-4e76-8e5d-f282be3c42e7', 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE', 2, 'Issued', 'Issued', NOW(), NOW());

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('097e9a2a-0f31-42ab-8440-9c30b113a9a9', 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE', 3, 'Rejected', 'Rejected', NOW(), NOW());

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('9d26423b-1b17-418a-95b5-0f14a3dfb987', 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE', 4, 'Requested', 'Requested', NOW(), NOW());

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('4fe0f832-e65f-4761-8cbd-cdeb461dc5ca', 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE', 5, 'Withdrawn', 'Withdrawn', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID F88327F5-0E07-4502-B5C1-D7F50F51B7BE */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='F88327F5-0E07-4502-B5C1-D7F50F51B7BE';

/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Refund Requests (One To Many via RequestedByUserID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '8692e828-ad43-4d6c-a85e-3effcf8e81eb' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "RelatedEntityJoinField" = 'RequestedByUserID')
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('8692e828-ad43-4d6c-a85e-3effcf8e81eb', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'RequestedByUserID', 'One To Many', TRUE, TRUE, 166, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'bd8d35d9-31bd-42d4-90e9-c3eed4694fea' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "RelatedEntityJoinField" = 'DecidedByUserID')
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('bd8d35d9-31bd-42d4-90e9-c3eed4694fea', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'DecidedByUserID', 'One To Many', TRUE, TRUE, 167, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'a76a6740-9be9-4093-9344-e2317eca10a8' OR ("EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD' AND "RelatedEntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "RelatedEntityJoinField" = 'PaymentHeaderID')
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('a76a6740-9be9-4093-9344-e2317eca10a8', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'PaymentHeaderID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'c21444dc-5746-4c0f-ab29-b515bc28f476' OR ("EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD' AND "RelatedEntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "RelatedEntityJoinField" = 'RefundPaymentHeaderID')
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('c21444dc-5746-4c0f-ab29-b515bc28f476', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'RefundPaymentHeaderID', 'One To Many', TRUE, TRUE, 7, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '957a033c-15ca-416c-98e4-c1f7a9097f47' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "RelatedEntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "RelatedEntityJoinField" = 'ApprovalTaskID')
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('957a033c-15ca-416c-98e4-c1f7a9097f47', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'ApprovalTaskID', 'One To Many', TRUE, TRUE, 24, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'df07f90c-c1f0-4525-9877-f6f051eed8e0' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'PaymentHeader')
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
        'df07f90c-c1f0-4525-9877-f6f051eed8e0',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'PaymentHeader',
        'Payment Header',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ae2e1e40-493b-49cc-bc73-55bfe489af8d' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'RequestedByUser')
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
        'ae2e1e40-493b-49cc-bc73-55bfe489af8d',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'RequestedByUser',
        'Requested By User',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2a208a56-a701-4fca-951b-0ee9b2d1cd57' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ApprovalTask')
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
        '2a208a56-a701-4fca-951b-0ee9b2d1cd57',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ae08488d-159e-4c95-bdc7-86d86dbc5b05' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'DecidedByUser')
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
        'ae08488d-159e-4c95-bdc7-86d86dbc5b05',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b5ce348f-dc66-4812-9f62-ac143f18f17e' OR ("EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'RefundPaymentHeader')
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
        'b5ce348f-dc66-4812-9f62-ac143f18f17e',
        'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', -- "Entity": "MJ_BizApps_Orders": "Refund" "Requests"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'),
        'RefundPaymentHeader',
        'Refund Payment Header',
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

UPDATE __mj."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = '92028FBA-CD3B-4601-994A-5C3D39466020'
               AND "AutoUpdateDefaultInView" = TRUE;

UPDATE __mj."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = 'AE2E1E40-493B-49CC-BC73-55BFE489AF8D'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 21 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.ID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'BCEB5F20-CE62-4773-9BB9-102BF5B1616C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.PaymentHeaderID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Header'
WHERE 
   "ID" = '12CEBCB9-5E73-4B9D-80FD-15CE566CACB1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.Amount

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2A3B2BB0-0496-486B-B9FC-FCFDC06BE43D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.Reason

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A1C2BC58-5290-42AD-83CE-513C47EB0B97';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.Status

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F88327F5-0E07-4502-B5C1-D7F50F51B7BE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.RequestedByUserID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Requested By User'
WHERE 
   "ID" = '1F1E28CE-08A5-4D3B-8421-39B89B78BF2F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.RequestedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '92028FBA-CD3B-4601-994A-5C3D39466020';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.PaymentHeader

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Payment Header Details'
WHERE 
   "ID" = 'DF07F90C-C1F0-4525-9877-F6F051EED8E0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.RequestedByUser

UPDATE __mj."EntityField"
SET 
   "Category" = 'Refund Request Details',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Requested By User Details'
WHERE 
   "ID" = 'AE2E1E40-493B-49CC-BC73-55BFE489AF8D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.ApprovalTaskID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Approval Task'
WHERE 
   "ID" = 'AFCF6745-02CD-4D86-AD51-2D2F6E267703';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.ApprovalTaskRaisedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'FC654EE9-ECF9-4896-8335-5E03F1DE9EF8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.DecidedByUserID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Decided By User'
WHERE 
   "ID" = '3A220EA0-5829-41B7-8635-9E9628E4181B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.DecidedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'ECAC464A-8701-4D41-805E-F2BA64F4919B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.DecisionNotes

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '620F771E-5697-486B-A02B-0C436FCFEBA8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.ApprovalTask

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Approval Task Details'
WHERE 
   "ID" = '2A208A56-A701-4FCA-951B-0EE9B2D1CD57';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.DecidedByUser

UPDATE __mj."EntityField"
SET 
   "Category" = 'Approval Workflow',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Decided By User Details'
WHERE 
   "ID" = 'AE08488D-159E-4C95-BDC7-86D86DBC5B05';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.RefundPaymentHeaderID

UPDATE __mj."EntityField"
SET 
   "Category" = 'Issuance and Fulfillment',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Refund Payment Header'
WHERE 
   "ID" = '4ADD4239-5AAE-4386-BF8D-6402ED69E42B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.IssuedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'Issuance and Fulfillment',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F5D23D2C-AF7C-401C-A111-6FBBDB1E7A64';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.RefundPaymentHeader

UPDATE __mj."EntityField"
SET 
   "Category" = 'Issuance and Fulfillment',
   "GeneratedFormSection" = 'Category',
   "DisplayName" = 'Refund Payment Header Details'
WHERE 
   "ID" = 'B5CE348F-DC66-4812-9F62-AC143F18F17E';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.__mj_CreatedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2F585A2E-C6DD-4FC6-A789-CE4A3BFD0C33';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Refund Requests.__mj_UpdatedAt

UPDATE __mj."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0AF1CCB3-1C8B-4809-986C-7237071A8596';

/* Set entity icon to fa fa-undo */

UPDATE __mj."Entity"
               SET "Icon" = 'fa fa-undo', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntitySetting" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO __mj."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('a134c615-4a4f-59bd-9ffd-d50db78290cd', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'FieldCategoryInfo', '{
        "Approval Workflow": {
        "description": "Task approval tracking, decision notes, and approval history",
        "icon": "fa fa-tasks"
        },
        "Issuance and Fulfillment": {
        "description": "Details regarding the actual issuance and fulfillment of the refund payment",
        "icon": "fa fa-check-circle"
        },
        "Refund Request Details": {
        "description": "Core refund request information including amount, reason, and requester details",
        "icon": "fa fa-file-invoice-dollar"
        },
        "System Metadata": {
        "description": "System-managed audit and tracking fields",
        "icon": "fa fa-cog"
        }
        }', NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntitySetting" WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO __mj."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('54157806-91ac-5689-abaa-0bed31b43b81', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7', 'FieldCategoryIcons', '{
        "Approval Workflow": "fa fa-tasks",
        "Issuance and Fulfillment": "fa fa-check-circle",
        "Refund Request Details": "fa fa-file-invoice-dollar",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."ApplicationEntity"
         SET "DefaultForNewUser" = TRUE, "__mj_UpdatedAt" = NOW()
         WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7';

/* Generated Validation Functions for MJ_BizApps_Orders: Refund Requests */
-- CHECK constraint for MJ_BizApps_Orders: Refund Requests: Field: Amount was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '2A3B2BB0-0496-486B-B9FC-FCFDC06BE43D'
    ) THEN
        INSERT INTO __mj."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('8322a02d-9067-4ea4-a08a-31c1bfa2d5ef', (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([Amount]>(0))', 'public ValidateAmountGreaterThanZero(result: ValidationResult) {
        if (this.Amount != null && this.Amount <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "Amount",
        "Amount must be greater than zero.",
        this.Amount,
        ValidationErrorType.Failure
        ));
        }
        }', 'Refund amount must be greater than zero.', 'ValidateAmountGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '2A3B2BB0-0496-486B-B9FC-FCFDC06BE43D');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A1C2BC58-5290-42AD-83CE-513C47EB0B97'
    ) THEN
        INSERT INTO __mj."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('49cd3477-3e77-4489-bc8e-0203770f0f65', (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '(LENGTH(ltrim(rtrim([Reason])))>(0))', '	public ValidateReasonNotEmpty(result: ValidationResult) {
        if (this.Reason == null || this.Reason.trim().length === 0) {
        result.Errors.push(new ValidationErrorInfo(
        "Reason",
        "Reason cannot be blank or contain only whitespace.",
        this.Reason,
        ValidationErrorType.Failure
        ));
        }
        }', 'Reason must not be empty or consist only of whitespace characters.', 'ValidateReasonNotEmpty', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'A1C2BC58-5290-42AD-83CE-513C47EB0B97');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ValidateApprovalTaskIDAndApprovalTaskRaisedAt'
    ) THEN
        INSERT INTO __mj."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('ef798f2d-75b6-4279-9245-d45e30446a10', (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([ApprovalTaskID] IS NULL AND [ApprovalTaskRaisedAt] IS NULL OR [ApprovalTaskID] IS NOT NULL AND [ApprovalTaskRaisedAt] IS NOT NULL)', 'public ValidateApprovalTaskIDAndApprovalTaskRaisedAt(result: ValidationResult) {
        const hasTaskID = this.ApprovalTaskID != null;
        const hasRaisedAt = this.ApprovalTaskRaisedAt != null;
        
        if (hasTaskID !== hasRaisedAt) {
        result.Errors.push(new ValidationErrorInfo(
        "ApprovalTaskID",
        "Approval Task ID and Approval Task Raised At must either both be set or both be empty.",
        this.ApprovalTaskID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Approval task ID and approval task raised date must either both be provided or both be empty.', 'ValidateApprovalTaskIDAndApprovalTaskRaisedAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ValidateRefundIssuedFields'
    ) THEN
        INSERT INTO __mj."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('f80d6ecb-bf86-49fe-b34f-cdd24f0e88f4', (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([Status]=''Issued'' AND [RefundPaymentHeaderID] IS NOT NULL AND [IssuedAt] IS NOT NULL OR [Status]<>''Issued'' AND [RefundPaymentHeaderID] IS NULL AND [IssuedAt] IS NULL)', 'public ValidateRefundIssuedFields(result: ValidationResult): void {
        const isIssued = this.Status === ''Issued'';
        const hasRefundPaymentHeaderID = this.RefundPaymentHeaderID != null;
        const hasIssuedAt = this.IssuedAt != null;
        
        if (isIssued) {
        if (!hasRefundPaymentHeaderID || !hasIssuedAt) {
        result.Errors.push(new ValidationErrorInfo(
        "Status",
        "Refunds with status ''Issued'' must include both a Refund Payment Header ID and an Issued At timestamp.",
        this.Status,
        ValidationErrorType.Failure
        ));
        }
        } else {
        if (hasRefundPaymentHeaderID || hasIssuedAt) {
        result.Errors.push(new ValidationErrorInfo(
        "Status",
        "Refund Payment Header ID and Issued At timestamp must only be set when the refund status is ''Issued''.",
        this.Status,
        ValidationErrorType.Failure
        ));
        }
        }
        }', 'Refunds marked with a status of ''Issued'' must have both a refund payment header ID and an issued timestamp, while refunds in any other status cannot have either of these values set.', 'ValidateRefundIssuedFields', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7' AND "Name" = 'ValidateStatusDecisionDetails'
    ) THEN
        INSERT INTO __mj."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('755c463b-d58b-4db4-a357-43db79c0154b', (SELECT "ID" FROM __mj."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', NOW(), 'TypeScript', 'Approved', '([Status]=''Requested'' AND [DecidedByUserID] IS NULL AND [DecidedAt] IS NULL OR [Status]=''Withdrawn'' AND [DecidedAt] IS NOT NULL OR ([Status]=''Issued'' OR [Status]=''Rejected'' OR [Status]=''Approved'') AND [DecidedByUserID] IS NOT NULL AND [DecidedAt] IS NOT NULL)', 'public ValidateStatusDecisionDetails(result: ValidationResult) {
        if (this.Status == null) {
        return;
        }
        
        const isRequested = this.Status === ''Requested'' && this.DecidedByUserID == null && this.DecidedAt == null;
        const isWithdrawn = this.Status === ''Withdrawn'' && this.DecidedAt != null;
        const isDecided = (this.Status === ''Issued'' || this.Status === ''Rejected'' || this.Status === ''Approved'') &&
        this.DecidedByUserID != null &&
        this.DecidedAt != null;
        
        if (!isRequested && !isWithdrawn && !isDecided) {
        result.Errors.push(new ValidationErrorInfo(
        "Status",
        "Decision details must match the status: ''Requested'' requires no decision info, ''Withdrawn'' requires a decision date, and ''Issued'', ''Rejected'', or ''Approved'' require both a deciding user and decision date.",
        this.Status,
        ValidationErrorType.Failure
        ));
        }
        }', 'Ensures decision details match the refund status: Requested items cannot have decision details, Withdrawn items must include a decision date, and Issued, Rejected, or Approved items must include both the deciding user and decision date.', 'ValidateStatusDecisionDetails', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7');
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwRefundRequests" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Refund Requests */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Refund Requests
-- Item: Permissions for vwRefundRequests
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwRefundRequests" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Refund Requests */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Refund Requests
-- Item: spCreateRefundRequest
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR RefundRequest
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Refund Requests */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Refund Requests */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Refund Requests
-- Item: spUpdateRefundRequest
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR RefundRequest
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Refund Requests */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Refund Requests
-- Item: spDeleteRefundRequest
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR RefundRequest
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Refund Requests */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteRefundRequest" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 5 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."RefundRequest" IS 'A request to refund a captured payment, approved through Tasks by someone other than the requester before the requester may issue it. Needed only while the RefundApprovalThreshold setting is set.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."PaymentHeaderID" IS 'The captured payment to refund.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."Amount" IS 'The amount to refund. The refund issued against an approved request must be this amount.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."Reason" IS 'Why the refund is needed. Required.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."Status" IS 'Requested (awaiting approval), Approved (the requester may issue it), Rejected, Withdrawn (closed without being issued), or Issued (the refund was made).';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."RequestedByUserID" IS 'The user who requested the refund, and the only one who may issue it once approved.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."RequestedAt" IS 'When the refund was requested.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."ApprovalTaskID" IS 'The Tasks approval request for this refund.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."ApprovalTaskRaisedAt" IS 'When the approval task was raised. Set together with ApprovalTaskID.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."DecidedByUserID" IS 'The user whose decision on the approval task approved or rejected the request.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."DecidedAt" IS 'When the request was approved, rejected or withdrawn.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."DecisionNotes" IS 'The notes recorded with the decision, or why a request closed without being issued.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."RefundPaymentHeaderID" IS 'The refund payment issued against this request. Set when the request is Issued.';

COMMENT ON COLUMN __mj_BizAppsOrders."RefundRequest"."IssuedAt" IS 'When the refund was issued.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the RefundRequest entity (its metadata,
-- view, CRUD procs and permissions) is folded here.
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Refund Requests */

/* SQL text to insert 16 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Refund Requests */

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

-- BEFORE UPDATE trigger for __mj_UpdatedAt on RefundRequest
DROP TRIGGER IF EXISTS "trg_update_mj_updated_at" ON __mj_bizappsorders."RefundRequest";
CREATE TRIGGER "trg_update_mj_updated_at"
    BEFORE UPDATE ON __mj_bizappsorders."RefundRequest"
    FOR EACH ROW EXECUTE FUNCTION __mj_bizappsorders."fn_trg_update_mj_updated_at"();

-- ============================================================================
-- PART 2: OrderConcession Timing (from V202612041905__v5.55.x__OrderConcession_Timing.pg.sql)
-- ============================================================================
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

-- Recreate spCreateOrderHeader and spUpdateOrderHeader after vwOrderHeaders CASCADE refresh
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

-- ============================================================================
-- PART 3: Record Access Slice 7A Orders (from V202612081400__v6.3.x__RecordAccess_Slice7_Orders.pg.sql)
-- ============================================================================
-- ============================================================================
-- MemberJunction PostgreSQL Migration — V202612081400__v6.3.x__RecordAccess_Slice7_Orders.sql
-- Record Access & Hierarchy RLS Framework — Slice 7A: Orders
-- ============================================================================
-- Scoped RecordGrant entities (59):
--   - MJ_BizApps_Orders: Product Categories (ProductCategory)
--   - MJ_BizApps_Orders: Products (Product)
--   - MJ_BizApps_Orders: Order Headers (OrderHeader)
--   - MJ_BizApps_Orders: Order Lines (OrderLine)
--   - MJ_BizApps_Orders: Order Header Payment Schedules (OrderHeaderPaymentSchedule)
--   - MJ_BizApps_Orders: Payment Details (PaymentDetail)
--   - MJ_BizApps_Orders: Payment Providers (PaymentProvider)
--   - MJ_BizApps_Orders: Payment Headers (PaymentHeader)
--   - MJ_BizApps_Orders: Subscriptions (Subscription)
--   - MJ_BizApps_Orders: Stored Value Accounts (StoredValueAccount)
--   - MJ_BizApps_Orders: External Invoices (ExternalInvoice)
--   - MJ_BizApps_Orders: Checkout Widgets (CheckoutWidget)
--   - MJ_BizApps_Orders: Subscription Families (SubscriptionFamily)
--   - MJ_BizApps_Orders: Referral Programs (ReferralProgram)
--   - MJ_BizApps_Orders: Order Company Policies (OrderCompanyPolicy)
--   - MJ_BizApps_Orders: Sales Authorities (SalesAuthority)
--   - MJ_BizApps_Orders: Promotions (Promotion)
--   - MJ_BizApps_Orders: Customer Payment Terms (CustomerPaymentTerms)
--   - MJ_BizApps_Orders: Customer Tax Exemptions (CustomerTaxExemption)
--   - MJ_BizApps_Orders: Price List Assignments (PriceListAssignment)
--   - MJ_BizApps_Orders: Payment Intents (PaymentIntent)
--   - MJ_BizApps_Orders: Payment Lines (PaymentLine)
--   - MJ_BizApps_Orders: Order Adjustments (OrderAdjustment)
--   - MJ_BizApps_Orders: Order Charges (OrderCharge)
--   - MJ_BizApps_Orders: Order Checkout Answers (OrderCheckoutAnswer)
--   - MJ_BizApps_Orders: Entitlement Access Overrides (EntitlementAccessOverride)
--   - MJ_BizApps_Orders: Order Concessions (OrderConcession)
--   - MJ_BizApps_Orders: Outbound Events (OutboundEvent)
--   - MJ_BizApps_Orders: Event Order Lines (EventOrderLine)
--   - MJ_BizApps_Orders: Order Line Dimensions (OrderLineDimension)
--   - MJ_BizApps_Orders: Order Line Price Components (OrderLinePriceComponent)
--   - MJ_BizApps_Orders: Order Line Progress Measurements (OrderLineProgressMeasurement)
--   - MJ_BizApps_Orders: Order Line Choices (OrderLineChoice)
--   - MJ_BizApps_Orders: Order Adjustment Allocations (OrderAdjustmentAllocation)
--   - MJ_BizApps_Orders: Order Charge Allocations (OrderChargeAllocation)
--   - MJ_BizApps_Orders: Instalment Line Billings (InstalmentLineBilling)
--   - MJ_BizApps_Orders: Instalment Line Allocations (InstalmentLineAllocation)
--   - MJ_BizApps_Orders: Entitlement Grants (EntitlementGrant)
--   - MJ_BizApps_Orders: Refund Requests (RefundRequest)
--   - MJ_BizApps_Orders: External Customers (ExternalCustomer)
--   - MJ_BizApps_Orders: External Payments (ExternalPayment)
--   - MJ_BizApps_Orders: Payment Provider Sync States (PaymentProviderSyncState)
--   - MJ_BizApps_Orders: Payment Webhook Deliveries (PaymentWebhookDelivery)
--   - MJ_BizApps_Orders: Payment Provider Prices (PaymentProviderPrice)
--   - MJ_BizApps_Orders: Customer Payment Methods (CustomerPaymentMethod)
--   - MJ_BizApps_Orders: Subscription Terms (SubscriptionTerm)
--   - MJ_BizApps_Orders: Subscription Events (SubscriptionEvent)
--   - MJ_BizApps_Orders: Stored Value Transactions (StoredValueTransaction)
--   - MJ_BizApps_Orders: Checkout Widget Distributions (CheckoutWidgetDistribution)
--   - MJ_BizApps_Orders: Checkout Sessions (CheckoutSession)
--   - MJ_BizApps_Orders: Sales Authority Mix Tiers (SalesAuthorityMixTier)
--   - MJ_BizApps_Orders: Promotion Targets (PromotionTarget)
--   - MJ_BizApps_Orders: Promotion Codes (PromotionCode)
--   - MJ_BizApps_Orders: Product Bundle Items (ProductBundleItem)
--   - MJ_BizApps_Orders: Product Entitlements (ProductEntitlement)
--   - MJ_BizApps_Orders: Event Products (EventProduct)
--   - MJ_BizApps_Orders: Product Prices (ProductPrice)
--   - MJ_BizApps_Orders: Checkout Session Steps (CheckoutSessionStep)
--   - MJ_BizApps_Orders: Outbound Deliveries (OutboundDelivery)
-- Catalog entities (15, remain 'Catalog'):
--   SubscriptionType, RevenueRecognitionType, ProductType, PaymentTermsType, PaymentType, PaymentProviderType, PromotionType, ChargeType, PriceList, PriceTier, SalesRule, DimensionDefault, OrderSequence, PaymentSequence, SubscriptionSequence
-- Zero entities remain in 'LegacyRowFilter'.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS __mj_bizappsorders;
SET search_path TO __mj_bizappsorders, __mj, public;
SET standard_conforming_strings = on;

-- Generated stored UUID column for polymorphic (SourceEntityID, SourceRecordID) seek parity
ALTER TABLE __mj_bizappsorders."OrderLinePriceComponent"
    ADD COLUMN IF NOT EXISTS "SourceRecordUUID" UUID GENERATED ALWAYS AS (
        CASE
            WHEN "SourceRecordID" ~* '^id\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                THEN substring("SourceRecordID" FROM 4 FOR 36)::uuid
            WHEN "SourceRecordID" ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                THEN "SourceRecordID"::uuid
            ELSE NULL
        END
    ) STORED;

CREATE INDEX IF NOT EXISTS "IDX_OrderLinePriceComponent_SourceEntity_RecordUUID"
    ON __mj_bizappsorders."OrderLinePriceComponent" ("SourceEntityID", "SourceRecordUUID")
    WHERE "SourceRecordUUID" IS NOT NULL;

-- Generated stored UUID column for polymorphic (SourceEntityID, SourceRecordID) seek parity
ALTER TABLE __mj_bizappsorders."OrderLineProgressMeasurement"
    ADD COLUMN IF NOT EXISTS "SourceRecordUUID" UUID GENERATED ALWAYS AS (
        CASE
            WHEN "SourceRecordID" ~* '^id\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                THEN substring("SourceRecordID" FROM 4 FOR 36)::uuid
            WHEN "SourceRecordID" ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                THEN "SourceRecordID"::uuid
            ELSE NULL
        END
    ) STORED;

CREATE INDEX IF NOT EXISTS "IDX_OrderLineProgressMeasurement_SourceEntity_RecordUUID"
    ON __mj_bizappsorders."OrderLineProgressMeasurement" ("SourceEntityID", "SourceRecordUUID")
    WHERE "SourceRecordUUID" IS NOT NULL;

-- -----------------------------------------------------------------------------
-- Tier-1 EntityAccessPolicy Projection Triggers
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 51ffb10adda30fdbe897423ab9530e00952db57084c6a0cc683f7f828768a47f
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 51ffb10adda30fdbe897423ab9530e00952db57084c6a0cc683f7f828768a47f';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgProductCategory_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."ProductCategory";

DROP TRIGGER IF EXISTS "trgProductCategory_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."ProductCategory";

DROP TRIGGER IF EXISTS "trgProductCategory_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."ProductCategory";

CREATE TRIGGER "trgProductCategory_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."ProductCategory"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgProductCategory_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."ProductCategory"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgProductCategory_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."ProductCategory"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."ProductCategory" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgProductCategory_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: b3883a5170444cd69caee410197344ec15e50c6d35b2cc8f274b9af52e1e5f75
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: b3883a5170444cd69caee410197344ec15e50c6d35b2cc8f274b9af52e1e5f75';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgProduct_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."Product";

DROP TRIGGER IF EXISTS "trgProduct_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."Product";

DROP TRIGGER IF EXISTS "trgProduct_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."Product";

CREATE TRIGGER "trgProduct_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."Product"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgProduct_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."Product"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgProduct_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."Product"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."Product" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgProduct_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 9448da240bb1c95e1eee7a7042687e16d9bb9751cdf37cc49a8912f2868eca61
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid
          AND rag."SourceKind" IN ('Company', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID" OR n."SalesRepUserID" IS DISTINCT FROM o."SalesRepUserID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid
          AND rag."SourceKind" IN ('Company', 'Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid
          AND rag."SourceKind" IN ('Company', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'User'::varchar(50) AS "PrincipalType",
            (i."SalesRepUserID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."SalesRepUserID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 9448da240bb1c95e1eee7a7042687e16d9bb9751cdf37cc49a8912f2868eca61';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgOrderHeader_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."OrderHeader";

DROP TRIGGER IF EXISTS "trgOrderHeader_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."OrderHeader";

DROP TRIGGER IF EXISTS "trgOrderHeader_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."OrderHeader";

CREATE TRIGGER "trgOrderHeader_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."OrderHeader"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderHeader_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."OrderHeader"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderHeader_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."OrderHeader"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."OrderHeader" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgOrderHeader_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 034e5639e0bf97322fb753fbc3303c7a3efc2aa7f85f6e09d5d445ea8526046d
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 034e5639e0bf97322fb753fbc3303c7a3efc2aa7f85f6e09d5d445ea8526046d';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgOrderLine_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."OrderLine";

DROP TRIGGER IF EXISTS "trgOrderLine_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."OrderLine";

DROP TRIGGER IF EXISTS "trgOrderLine_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."OrderLine";

CREATE TRIGGER "trgOrderLine_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."OrderLine"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderLine_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."OrderLine"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderLine_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."OrderLine"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."OrderLine" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgOrderLine_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 7a989f2509644cdef2e60d4e6318a08772878bd7e12c5fcdb638df10f7abddf0
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 7a989f2509644cdef2e60d4e6318a08772878bd7e12c5fcdb638df10f7abddf0';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule";

DROP TRIGGER IF EXISTS "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule";

DROP TRIGGER IF EXISTS "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule";

CREATE TRIGGER "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."OrderHeaderPaymentSchedule" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgOrderHeaderPaymentSchedule_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 91eba15ed449cc3c4f64f168a2f82638ba19ebb42ac216f5aa01a2cbb71ce61c
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 91eba15ed449cc3c4f64f168a2f82638ba19ebb42ac216f5aa01a2cbb71ce61c';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgPaymentDetail_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."PaymentDetail";

DROP TRIGGER IF EXISTS "trgPaymentDetail_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."PaymentDetail";

DROP TRIGGER IF EXISTS "trgPaymentDetail_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."PaymentDetail";

CREATE TRIGGER "trgPaymentDetail_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."PaymentDetail"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentDetail_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."PaymentDetail"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentDetail_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."PaymentDetail"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."PaymentDetail" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgPaymentDetail_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: e1ac07a59267b6302066e18b4742962e5c09e73739807a5c8610584f798463ac
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: e1ac07a59267b6302066e18b4742962e5c09e73739807a5c8610584f798463ac';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgPaymentProvider_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."PaymentProvider";

DROP TRIGGER IF EXISTS "trgPaymentProvider_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."PaymentProvider";

DROP TRIGGER IF EXISTS "trgPaymentProvider_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."PaymentProvider";

CREATE TRIGGER "trgPaymentProvider_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."PaymentProvider"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentProvider_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."PaymentProvider"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentProvider_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."PaymentProvider"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."PaymentProvider" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgPaymentProvider_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: c393903246b9e3e8f7f8a48b853e4c056d48b94bdc451087b285adcb480f83c8
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."ReceivingCompanyID" IS DISTINCT FROM o."ReceivingCompanyID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."ReceivingCompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."ReceivingCompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: c393903246b9e3e8f7f8a48b853e4c056d48b94bdc451087b285adcb480f83c8';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgPaymentHeader_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."PaymentHeader";

DROP TRIGGER IF EXISTS "trgPaymentHeader_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."PaymentHeader";

DROP TRIGGER IF EXISTS "trgPaymentHeader_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."PaymentHeader";

CREATE TRIGGER "trgPaymentHeader_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."PaymentHeader"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentHeader_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."PaymentHeader"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPaymentHeader_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."PaymentHeader"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."PaymentHeader" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgPaymentHeader_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: cc8f22323f73d3b3a0b9faed85825861b5a022f0f2ae0d3713a6a6db6f189207
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: cc8f22323f73d3b3a0b9faed85825861b5a022f0f2ae0d3713a6a6db6f189207';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgSubscription_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."Subscription";

DROP TRIGGER IF EXISTS "trgSubscription_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."Subscription";

DROP TRIGGER IF EXISTS "trgSubscription_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."Subscription";

CREATE TRIGGER "trgSubscription_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."Subscription"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSubscription_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."Subscription"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSubscription_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."Subscription"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."Subscription" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgSubscription_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: ae84d52c759eaf68dc634e5dad0f48fb6c2ae1e0977f91a7b229a182acd666b8
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."IssuingCompanyID" IS DISTINCT FROM o."IssuingCompanyID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."IssuingCompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."IssuingCompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: ae84d52c759eaf68dc634e5dad0f48fb6c2ae1e0977f91a7b229a182acd666b8';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgStoredValueAccount_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."StoredValueAccount";

DROP TRIGGER IF EXISTS "trgStoredValueAccount_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."StoredValueAccount";

DROP TRIGGER IF EXISTS "trgStoredValueAccount_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."StoredValueAccount";

CREATE TRIGGER "trgStoredValueAccount_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."StoredValueAccount"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgStoredValueAccount_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."StoredValueAccount"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgStoredValueAccount_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."StoredValueAccount"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."StoredValueAccount" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgStoredValueAccount_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: b1643adf259b6157d0fd9911c58b2b8b0d66991a05177a2cf222dbecb41ce3b4
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: b1643adf259b6157d0fd9911c58b2b8b0d66991a05177a2cf222dbecb41ce3b4';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgExternalInvoice_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."ExternalInvoice";

DROP TRIGGER IF EXISTS "trgExternalInvoice_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."ExternalInvoice";

DROP TRIGGER IF EXISTS "trgExternalInvoice_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."ExternalInvoice";

CREATE TRIGGER "trgExternalInvoice_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."ExternalInvoice"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgExternalInvoice_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."ExternalInvoice"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgExternalInvoice_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."ExternalInvoice"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."ExternalInvoice" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgExternalInvoice_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 37b8668f16bda64d59b7890b4b520af381fc99c79da2d80a4c92717f30c994a7
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 37b8668f16bda64d59b7890b4b520af381fc99c79da2d80a4c92717f30c994a7';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgCheckoutWidget_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."CheckoutWidget";

DROP TRIGGER IF EXISTS "trgCheckoutWidget_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."CheckoutWidget";

DROP TRIGGER IF EXISTS "trgCheckoutWidget_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."CheckoutWidget";

CREATE TRIGGER "trgCheckoutWidget_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."CheckoutWidget"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCheckoutWidget_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."CheckoutWidget"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCheckoutWidget_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."CheckoutWidget"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."CheckoutWidget" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgCheckoutWidget_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: d45549749e9f33db8d3ce9abb506e17dcdd4c1931667634951ecdc6084ecbdfe
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: d45549749e9f33db8d3ce9abb506e17dcdd4c1931667634951ecdc6084ecbdfe';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgSubscriptionFamily_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."SubscriptionFamily";

DROP TRIGGER IF EXISTS "trgSubscriptionFamily_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."SubscriptionFamily";

DROP TRIGGER IF EXISTS "trgSubscriptionFamily_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."SubscriptionFamily";

CREATE TRIGGER "trgSubscriptionFamily_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."SubscriptionFamily"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSubscriptionFamily_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."SubscriptionFamily"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSubscriptionFamily_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."SubscriptionFamily"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."SubscriptionFamily" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgSubscriptionFamily_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 15b907731ab92e7a3eb1b44099628b04099f5982f41402d72ad9e5141e52f793
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 15b907731ab92e7a3eb1b44099628b04099f5982f41402d72ad9e5141e52f793';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgReferralProgram_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."ReferralProgram";

DROP TRIGGER IF EXISTS "trgReferralProgram_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."ReferralProgram";

DROP TRIGGER IF EXISTS "trgReferralProgram_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."ReferralProgram";

CREATE TRIGGER "trgReferralProgram_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."ReferralProgram"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgReferralProgram_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."ReferralProgram"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgReferralProgram_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."ReferralProgram"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."ReferralProgram" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgReferralProgram_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 0de0ac0a68aa3a7b97cf08f614292278396dd7ca3eceb64448c191685b24e60b
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."ID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."ID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 0de0ac0a68aa3a7b97cf08f614292278396dd7ca3eceb64448c191685b24e60b';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."OrderCompanyPolicy";

DROP TRIGGER IF EXISTS "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."OrderCompanyPolicy";

DROP TRIGGER IF EXISTS "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."OrderCompanyPolicy";

CREATE TRIGGER "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."OrderCompanyPolicy"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."OrderCompanyPolicy"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgOrderCompanyPolicy_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."OrderCompanyPolicy"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."OrderCompanyPolicy" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgOrderCompanyPolicy_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 2bc37eadf50a476fad018ef55ecdccec2650555563a3950d01c32e2f57375d87
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."SalesRepUserID" IS DISTINCT FROM o."SalesRepUserID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'User'::varchar(50) AS "PrincipalType",
            (i."SalesRepUserID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."SalesRepUserID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 2bc37eadf50a476fad018ef55ecdccec2650555563a3950d01c32e2f57375d87';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgSalesAuthority_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."SalesAuthority";

DROP TRIGGER IF EXISTS "trgSalesAuthority_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."SalesAuthority";

DROP TRIGGER IF EXISTS "trgSalesAuthority_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."SalesAuthority";

CREATE TRIGGER "trgSalesAuthority_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."SalesAuthority"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSalesAuthority_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."SalesAuthority"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgSalesAuthority_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."SalesAuthority"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."SalesAuthority" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgSalesAuthority_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 7fdb9854391c6b8dfa81815ce6efdbfae5d549849c7980808709db0712c38f8d
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid
          AND rag."SourceKind" IN ('Company')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Public'::varchar(50) AS "PrincipalType",
            NULL::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(3 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID" IS NULL)
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 7fdb9854391c6b8dfa81815ce6efdbfae5d549849c7980808709db0712c38f8d';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgPromotion_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."Promotion";

DROP TRIGGER IF EXISTS "trgPromotion_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."Promotion";

DROP TRIGGER IF EXISTS "trgPromotion_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."Promotion";

CREATE TRIGGER "trgPromotion_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."Promotion"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPromotion_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."Promotion"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPromotion_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."Promotion"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."Promotion" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgPromotion_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 835763775158d22a71a291d50d6f87f1efc18d4bdcea94847fb834b84e4cecb1
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid
          AND rag."SourceKind" IN ('Company', 'Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CompanyID" IS DISTINCT FROM o."CompanyID" OR n."ID" IS DISTINCT FROM o."ID" OR n."OrganizationID" IS DISTINCT FROM o."OrganizationID" OR n."PersonID" IS DISTINCT FROM o."PersonID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid
          AND rag."SourceKind" IN ('Company', 'Organization', 'Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid
          AND rag."SourceKind" IN ('Company', 'Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Company'::varchar(50) AS "PrincipalType",
            (i."CompanyID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Company'::varchar(30) AS "SourceKind",
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CompanyID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Organization'::varchar(50) AS "PrincipalType",
            (i."OrganizationID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Organization'::varchar(30) AS "SourceKind",
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizationID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 835763775158d22a71a291d50d6f87f1efc18d4bdcea94847fb834b84e4cecb1';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."CustomerPaymentTerms";

DROP TRIGGER IF EXISTS "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."CustomerPaymentTerms";

DROP TRIGGER IF EXISTS "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."CustomerPaymentTerms";

CREATE TRIGGER "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."CustomerPaymentTerms"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."CustomerPaymentTerms"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCustomerPaymentTerms_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."CustomerPaymentTerms"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."CustomerPaymentTerms" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgCustomerPaymentTerms_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: 78adc948d5a36e93868f3838ed5be747b700fd4f76620494ebdcead3dd35c4ad
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."OrganizationID" IS DISTINCT FROM o."OrganizationID" OR n."PersonID" IS DISTINCT FROM o."PersonID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Organization'::varchar(50) AS "PrincipalType",
            (i."OrganizationID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Organization'::varchar(30) AS "SourceKind",
            'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizationID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 78adc948d5a36e93868f3838ed5be747b700fd4f76620494ebdcead3dd35c4ad';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgCustomerTaxExemption_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."CustomerTaxExemption";

DROP TRIGGER IF EXISTS "trgCustomerTaxExemption_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."CustomerTaxExemption";

DROP TRIGGER IF EXISTS "trgCustomerTaxExemption_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."CustomerTaxExemption";

CREATE TRIGGER "trgCustomerTaxExemption_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."CustomerTaxExemption"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCustomerTaxExemption_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."CustomerTaxExemption"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgCustomerTaxExemption_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."CustomerTaxExemption"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."CustomerTaxExemption" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgCustomerTaxExemption_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, "__mj", "__mj_bizappsorders", pg_temp
AS $fn$
-- @mj-rls-policy-hash: a602e1aea6c23c2420a4906edcb50463504095711fd13871b6eb466c73ce22b9
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."OrganizationID" IS DISTINCT FROM o."OrganizationID" OR n."PersonID" IS DISTINCT FROM o."PersonID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM "__mj"."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO "__mj"."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Organization'::varchar(50) AS "PrincipalType",
            (i."OrganizationID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Organization'::varchar(30) AS "SourceKind",
            'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizationID")::uuid IS NOT NULL
        UNION ALL
        SELECT
            'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: a602e1aea6c23c2420a4906edcb50463504095711fd13871b6eb466c73ce22b9';

REVOKE ALL ON FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgPriceListAssignment_ProjectEntityAccessPolicy_ins" ON "__mj_bizappsorders"."PriceListAssignment";

DROP TRIGGER IF EXISTS "trgPriceListAssignment_ProjectEntityAccessPolicy_upd" ON "__mj_bizappsorders"."PriceListAssignment";

DROP TRIGGER IF EXISTS "trgPriceListAssignment_ProjectEntityAccessPolicy_del" ON "__mj_bizappsorders"."PriceListAssignment";

CREATE TRIGGER "trgPriceListAssignment_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON "__mj_bizappsorders"."PriceListAssignment"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPriceListAssignment_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON "__mj_bizappsorders"."PriceListAssignment"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgPriceListAssignment_ProjectEntityAccessPolicy_del"
AFTER DELETE ON "__mj_bizappsorders"."PriceListAssignment"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA "__mj_bizappsorders" TO "mj_rls_bypass";
        GRANT SELECT ON "__mj_bizappsorders"."PriceListAssignment" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION "__mj_bizappsorders"."trgPriceListAssignment_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

-- -----------------------------------------------------------------------------
-- Atomic Backfill-Before-Flip Transaction
-- -----------------------------------------------------------------------------
BEGIN;

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Product Categories
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."ProductCategory" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Products
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."Product" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Order Headers
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AND "SourceKind" IN ('Company', 'Owner');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."OrderHeader" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
    UNION ALL
    SELECT
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'User'::varchar(50) AS "PrincipalType",
        src."SalesRepUserID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
        TRUE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Owner'::varchar(30) AS "SourceKind",
        'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."OrderHeader" AS src
    WHERE src."ID" IS NOT NULL AND src."SalesRepUserID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Order Lines
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."OrderLine" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Order Header Payment Schedules
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."OrderHeaderPaymentSchedule" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Payment Details
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."PaymentDetail" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Payment Providers
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."PaymentProvider" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Payment Headers
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."ReceivingCompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."PaymentHeader" AS src
    WHERE src."ID" IS NOT NULL AND src."ReceivingCompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Subscriptions
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."Subscription" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Stored Value Accounts
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."IssuingCompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."StoredValueAccount" AS src
    WHERE src."ID" IS NOT NULL AND src."IssuingCompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: External Invoices
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        TRUE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."ExternalInvoice" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Checkout Widgets
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CheckoutWidget" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Subscription Families
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."SubscriptionFamily" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Referral Programs
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."ReferralProgram" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Order Company Policies
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."ID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."OrderCompanyPolicy" AS src
    WHERE src."ID" IS NOT NULL AND src."ID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Sales Authorities
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid AND "SourceKind" IN ('Owner');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'User'::varchar(50) AS "PrincipalType",
        src."SalesRepUserID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
        TRUE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Owner'::varchar(30) AS "SourceKind",
        '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."SalesAuthority" AS src
    WHERE src."ID" IS NOT NULL AND src."SalesRepUserID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Promotions
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AND "SourceKind" IN ('Company');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."Promotion" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
    UNION ALL
    SELECT
        'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Public'::varchar(50) AS "PrincipalType",
        NULL::uuid AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(3 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."Promotion" AS src
    WHERE src."ID" IS NOT NULL AND (src."CompanyID" IS NULL)
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Customer Payment Terms
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AND "SourceKind" IN ('Company', 'Organization', 'Owner');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Company'::varchar(50) AS "PrincipalType",
        src."CompanyID" AS "PrincipalID",
        TRUE AS "CanRead",
        TRUE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Company'::varchar(30) AS "SourceKind",
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CustomerPaymentTerms" AS src
    WHERE src."ID" IS NOT NULL AND src."CompanyID" IS NOT NULL
    UNION ALL
    SELECT
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Organization'::varchar(50) AS "PrincipalType",
        src."OrganizationID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Organization'::varchar(30) AS "SourceKind",
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CustomerPaymentTerms" AS src
    WHERE src."ID" IS NOT NULL AND src."OrganizationID" IS NOT NULL
    UNION ALL
    SELECT
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Person'::varchar(50) AS "PrincipalType",
        src."PersonID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
        TRUE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Owner'::varchar(30) AS "SourceKind",
        '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CustomerPaymentTerms" AS src
    WHERE src."ID" IS NOT NULL AND src."PersonID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Customer Tax Exemptions
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AND "SourceKind" IN ('Organization', 'Owner');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Organization'::varchar(50) AS "PrincipalType",
        src."OrganizationID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Organization'::varchar(30) AS "SourceKind",
        'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CustomerTaxExemption" AS src
    WHERE src."ID" IS NOT NULL AND src."OrganizationID" IS NOT NULL
    UNION ALL
    SELECT
        'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Person'::varchar(50) AS "PrincipalType",
        src."PersonID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
        TRUE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Owner'::varchar(30) AS "SourceKind",
        'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."CustomerTaxExemption" AS src
    WHERE src."ID" IS NOT NULL AND src."PersonID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Backfill RecordAccessGrant from MJ_BizApps_Orders: Price List Assignments
DELETE FROM __mj."RecordAccessGrant"
WHERE "SourceEntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AND "SourceKind" IN ('Organization', 'Owner');

INSERT INTO __mj."RecordAccessGrant"
    ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
     "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
     "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
SELECT
    u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID",
    BOOL_OR(u."CanRead"), BOOL_OR(u."CanUpdate"), BOOL_OR(u."CanDelete"), BOOL_OR(u."CanShare"),
    CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
    BOOL_OR(u."InheritUpHierarchy"), BOOL_OR(u."PropagatesToLinked"),
    u."SourceKind", u."SourceEntityID", u."SourceRecordKey", MAX(u."ExpiresAt")
FROM (
    SELECT
        'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Organization'::varchar(50) AS "PrincipalType",
        src."OrganizationID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
        FALSE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Organization'::varchar(30) AS "SourceKind",
        'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."PriceListAssignment" AS src
    WHERE src."ID" IS NOT NULL AND src."OrganizationID" IS NOT NULL
    UNION ALL
    SELECT
        'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "EntityID",
        src."ID" AS "RecordUUID",
        lower(src."ID"::text)::varchar(350) AS "RecordKey",
        'Person'::varchar(50) AS "PrincipalType",
        src."PersonID" AS "PrincipalID",
        TRUE AS "CanRead",
        FALSE AS "CanUpdate",
        FALSE AS "CanDelete",
        FALSE AS "CanShare",
        CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
        TRUE AS "InheritUpHierarchy",
        FALSE AS "PropagatesToLinked",
        'Owner'::varchar(30) AS "SourceKind",
        'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid AS "SourceEntityID",
        lower(src."ID"::text)::varchar(250) AS "SourceRecordKey",
        NULL::timestamptz AS "ExpiresAt"
    FROM __mj_bizappsorders."PriceListAssignment" AS src
    WHERE src."ID" IS NOT NULL AND src."PersonID" IS NOT NULL
) AS u
GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

-- Upsert declarative EntityAccessPolicy metadata
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('6900D572-43AE-542B-812B-7074FD9A6EE8'::uuid, 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid, 'Product Categories - Company Isolation', 'Product Categories - Company Isolation (Company)', 'Company', 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('23AD7BB5-D50E-5067-9F64-BED78D21195A'::uuid, 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'Products - Company Isolation', 'Products - Company Isolation (Company)', 'Company', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('60EE29FD-AB67-545B-9897-4F62B9F66954'::uuid, 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'Order Headers - Company Isolation', 'Order Headers - Company Isolation (Company)', 'Company', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('94DDEF10-ECD0-5824-887E-871E0F5664D4'::uuid, 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'Order Headers - Sales Rep Owner', 'Order Headers - Sales Rep Owner (Owner)', 'Owner', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        'User', 'SalesRepUserID', 0, TRUE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('A265229D-C48E-57B1-ADEE-695272FF65B5'::uuid, '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'Order Lines - Company Isolation', 'Order Lines - Company Isolation (Company)', 'Company', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('01DF8A30-91A2-5E90-AF6A-F0D40DFEFDB0'::uuid, '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'Order Lines - Inherit From Order Header', 'Order Lines - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('56643E33-F1A6-53E5-B2AE-2019E50451A2'::uuid, 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid, 'Order Header Payment Schedules - Company Isolation', 'Order Header Payment Schedules - Company Isolation (Company)', 'Company', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('A8D0E7D2-AAF7-5EC6-B385-ED39340305EE'::uuid, 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid, 'Order Header Payment Schedules - Inherit From Order Header', 'Order Header Payment Schedules - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('DB153C64-A058-5BF1-BBBE-DC5EDA563B8A'::uuid, '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid, 'Payment Details - Company Isolation', 'Payment Details - Company Isolation (Company)', 'Company', '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('9426C677-8E2F-56AA-B96C-CD1F4277EC06'::uuid, 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'Payment Providers - Company Isolation', 'Payment Providers - Company Isolation (Company)', 'Company', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('A3D2C31C-7E31-504B-BDC2-1FC4A5371CD7'::uuid, 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid, 'Payment Headers - Receiving Company Isolation', 'Payment Headers - Receiving Company Isolation (Company)', 'Company', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid, 'ID',
        'Company', 'ReceivingCompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4565E913-8808-5139-A5A4-4FB33D2C74A3'::uuid, 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid, 'Subscriptions - Company Isolation', 'Subscriptions - Company Isolation (Company)', 'Company', 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4C450FCD-C6E7-59EF-89A8-52F865A95DD2'::uuid, '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid, 'Stored Value Accounts - Issuing Company Isolation', 'Stored Value Accounts - Issuing Company Isolation (Company)', 'Company', '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid, 'ID',
        'Company', 'IssuingCompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('E87D5346-9647-51D1-AEF1-21A12A1EA9C1'::uuid, '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid, 'External Invoices - Company Isolation', 'External Invoices - Company Isolation (Company)', 'Company', '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        TRUE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('9613F9A6-3460-5386-AA02-04F9BB595494'::uuid, '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid, 'External Invoices - Inherit From Order Header', 'External Invoices - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('AD732FE4-DF05-58E5-9C17-0C5FA1AEA4A8'::uuid, 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid, 'Checkout Widgets - Company Isolation', 'Checkout Widgets - Company Isolation (Company)', 'Company', 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('3C27C1C2-C825-5F2A-AB48-C60D1D3CE47D'::uuid, '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid, 'Subscription Families - Company Isolation', 'Subscription Families - Company Isolation (Company)', 'Company', '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('E332CE4A-93A5-58FB-899C-4792BC888EA7'::uuid, 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid, 'Referral Programs - Company Isolation', 'Referral Programs - Company Isolation (Company)', 'Company', 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('726C9850-C021-563C-A270-3FF63BE34487'::uuid, '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid, 'Order Company Policies - Company Isolation', 'Order Company Policies - Company Isolation (Company)', 'Company', '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid, 'ID',
        'Company', 'ID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('1C9D3030-C0A6-5D6D-98CE-54DA47E2205B'::uuid, '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid, 'Sales Authorities - Sales Rep Owner', 'Sales Authorities - Sales Rep Owner (Owner)', 'Owner', '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid, 'ID',
        'User', 'SalesRepUserID', 0, TRUE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('88BF7D29-AD53-5E0E-A9FA-3ABFDAD3A0FF'::uuid, 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'Promotions - Company Isolation', 'Promotions - Company Isolation (Company)', 'Company', 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('47A7B575-2483-5A18-87E8-7B5D42562DFA'::uuid, 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'Promotions - Global Broadcast When Company Unscoped', 'Promotions - Global Broadcast When Company Unscoped (Company)', 'Company', 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'ID',
        'Public', NULL, 3, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, '[{"Field":"CompanyID","Op":"IS NULL"}]', TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4BFB0BED-9C3E-5A2F-ABC9-DF498A09D2B2'::uuid, '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'Customer Payment Terms - Company Isolation', 'Customer Payment Terms - Company Isolation (Company)', 'Company', '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'ID',
        'Company', 'CompanyID', 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4C43CC8B-F25B-552E-8B9A-2E2107BE8C1A'::uuid, '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'Customer Payment Terms - Organization Scope', 'Customer Payment Terms - Organization Scope (Organization)', 'Organization', '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'ID',
        'Organization', 'OrganizationID', 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('421E52B7-4444-5CD5-9FA0-918F928F7AA6'::uuid, '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'Customer Payment Terms - Person Scope', 'Customer Payment Terms - Person Scope (Owner)', 'Owner', '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid, 'ID',
        'Person', 'PersonID', 0, TRUE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 30)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('F3CC96A6-5610-515E-B54E-E40111AB0C24'::uuid, 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid, 'Customer Tax Exemptions - Organization Scope', 'Customer Tax Exemptions - Organization Scope (Organization)', 'Organization', 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid, 'ID',
        'Organization', 'OrganizationID', 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('40835DCF-83C6-59A8-9361-55F28D65BBCE'::uuid, 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid, 'Customer Tax Exemptions - Person Scope', 'Customer Tax Exemptions - Person Scope (Owner)', 'Owner', 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid, 'ID',
        'Person', 'PersonID', 0, TRUE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('C00B4A8A-7D26-53AC-A169-4F795AC98ADB'::uuid, 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid, 'Price List Assignments - Organization Scope', 'Price List Assignments - Organization Scope (Organization)', 'Organization', 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid, 'ID',
        'Organization', 'OrganizationID', 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('E9BC70EC-357B-591D-ADB4-C3A41399412E'::uuid, 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid, 'Price List Assignments - Person Scope', 'Price List Assignments - Person Scope (Owner)', 'Owner', 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid, 'ID',
        'Person', 'PersonID', 0, TRUE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        NULL, NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('6E8000A6-5F4F-56DC-9DD0-0CFE04A3C506'::uuid, '7D7C4D5F-E410-4803-9762-A060C536C098'::uuid, 'Payment Intents - Inherit From Payment Provider', 'Payment Intents - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('2023B23C-FC5D-555C-B1D9-967EE090204A'::uuid, '7D7C4D5F-E410-4803-9762-A060C536C098'::uuid, 'Payment Intents - Inherit From Order Header', 'Payment Intents - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4B9A4913-D781-5F80-A934-5FF3F81B0ABD'::uuid, '83A06268-2C96-400F-9CC8-21EEEF6654D1'::uuid, 'Payment Lines - Inherit From Payment Header', 'Payment Lines - Inherit From Payment Header (ParentInherit)', 'ParentInherit', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('C5B7D04E-8455-51E2-802A-E1C3460476D7'::uuid, '83A06268-2C96-400F-9CC8-21EEEF6654D1'::uuid, 'Payment Lines - Inherit From Order Header', 'Payment Lines - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('6885CC77-6FA2-5350-9F18-8E0E2B2B3543'::uuid, '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'::uuid, 'Order Adjustments - Inherit From Order Header', 'Order Adjustments - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('5476EA41-9643-54D8-8667-3687C57A87CF'::uuid, 'EB009F74-F4C5-4596-86C3-5893B9453200'::uuid, 'Order Charges - Inherit From Order Header', 'Order Charges - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('539DDCD0-2049-5673-B4B4-6A1F67DDCA36'::uuid, '2719A581-1FE7-4728-9649-5B95175AE1F9'::uuid, 'Order Checkout Answers - Inherit From Order Header', 'Order Checkout Answers - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('57EFD277-7029-5AB8-A5FB-2FC3C37E7B25'::uuid, 'FCD8DC48-D198-430C-A684-67F3A36A96A7'::uuid, 'Entitlement Access Overrides - Inherit From Order Header', 'Entitlement Access Overrides - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('B37DFA04-6AE9-5095-A28F-6B91DF824FCB'::uuid, '0E13E45B-0FF1-4B09-8919-CE576829E178'::uuid, 'Order Concessions - Inherit From Order Header', 'Order Concessions - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('FD4A40C6-762E-5B0E-831D-C2EE51BDDDD6'::uuid, '154DCE03-C019-43B0-B293-1E6D93E303A2'::uuid, 'Outbound Events - Inherit From Order Header', 'Outbound Events - Inherit From Order Header (ParentInherit)', 'ParentInherit', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        'OrderHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('7468613C-1D18-5BF7-8A6D-9C912984B13A'::uuid, '90A1060F-35D6-44A7-9076-A9053BBF60E6'::uuid, 'Event Order Lines - Inherit From Order Line', 'Event Order Lines - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'ID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('C88D91DC-DA0D-53CD-A8C7-DD5821475BB2'::uuid, 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'::uuid, 'Order Line Dimensions - Inherit From Order Line', 'Order Line Dimensions - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, TRUE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('677F725F-BD72-580E-8AA1-BC0664DC1A71'::uuid, 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'::uuid, 'Order Line Price Components - Inherit From Order Line', 'Order Line Price Components - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('C7BDC2C5-E9EF-5432-89A1-35BEAB06793F'::uuid, '9F5508E8-9F4F-4F5D-B991-C98BF0043498'::uuid, 'Order Line Progress Measurements - Inherit From Order Line', 'Order Line Progress Measurements - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('E627482A-4F83-599F-B102-1F05B7E68979'::uuid, 'E5FC8970-8D06-4D58-BE59-FF8715F84890'::uuid, 'Order Line Choices - Inherit From Order Line', 'Order Line Choices - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('0F978B21-A190-5B08-A16B-2A49201CDFC6'::uuid, 'D024EA5C-F1A4-4202-B758-6C23DAE59996'::uuid, 'Order Adjustment Allocations - Inherit From Order Line', 'Order Adjustment Allocations - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4F55FB6A-2D77-502A-BBE9-E6631312D3B9'::uuid, 'EF63CD70-4A7F-424F-9E00-7D0606699056'::uuid, 'Order Charge Allocations - Inherit From Order Line', 'Order Charge Allocations - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('F7AAABFF-7B33-5DB0-986A-8F6539207C4A'::uuid, '3CE400FF-48BE-43CD-87CB-610E180E24E3'::uuid, 'Instalment Line Billings - Inherit From Payment Schedule', 'Instalment Line Billings - Inherit From Payment Schedule (ParentInherit)', 'ParentInherit', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderPaymentScheduleID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('BF4C5DBA-A8D8-5868-80D5-9BA4BA187FCC'::uuid, '3CE400FF-48BE-43CD-87CB-610E180E24E3'::uuid, 'Instalment Line Billings - Inherit From Order Line', 'Instalment Line Billings - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('E22872C6-5ADD-54BF-A95A-252B1B5896BA'::uuid, 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'::uuid, 'Instalment Line Allocations - Inherit From Payment Schedule', 'Instalment Line Allocations - Inherit From Payment Schedule (ParentInherit)', 'ParentInherit', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderHeaderPaymentScheduleID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('AC0E0283-B2F2-5ED7-8E63-3D39046B8B79'::uuid, 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'::uuid, 'Instalment Line Allocations - Inherit From Order Line', 'Instalment Line Allocations - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('75788E25-FB20-584C-8B3B-4ECB32086973'::uuid, '9E638C8F-6447-45D9-9137-B24E1047BCE5'::uuid, 'Entitlement Grants - Inherit From Order Line', 'Entitlement Grants - Inherit From Order Line (ParentInherit)', 'ParentInherit', '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'OrderLineID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4A07F8AB-8C11-5568-84B4-C0FD49812250'::uuid, '9E638C8F-6447-45D9-9137-B24E1047BCE5'::uuid, 'Entitlement Grants - Inherit From Subscription', 'Entitlement Grants - Inherit From Subscription (ParentInherit)', 'ParentInherit', 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'SubscriptionID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('A4C00082-7CEF-526F-9E54-58C8B4CED7A8'::uuid, 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'::uuid, 'Refund Requests - Inherit From Payment Header', 'Refund Requests - Inherit From Payment Header (ParentInherit)', 'ParentInherit', 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentHeaderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('0CA63E61-0D19-51AA-B4B4-AECC5D769EE4'::uuid, '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'::uuid, 'External Customers - Inherit From Payment Provider', 'External Customers - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('68BE66BE-A742-59B4-AFF5-22EE19D50085'::uuid, 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'::uuid, 'External Payments - Inherit From Payment Provider', 'External Payments - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('11489FB0-06EC-5023-8C86-A3430F7C6BFD'::uuid, 'CC876FF9-D182-498D-8D34-E109ADF56A0E'::uuid, 'Payment Provider Sync States - Inherit From Payment Provider', 'Payment Provider Sync States - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('4673527E-902A-521B-9869-09907D9398DE'::uuid, 'D344C546-4B63-422C-8636-64B29893F2FE'::uuid, 'Payment Webhook Deliveries - Inherit From Payment Provider', 'Payment Webhook Deliveries - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('156C5437-5B80-526E-8DBE-6F70AAD88AB2'::uuid, 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'::uuid, 'Payment Provider Prices - Inherit From Payment Provider', 'Payment Provider Prices - Inherit From Payment Provider (ParentInherit)', 'ParentInherit', 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentProviderID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('0FE7BD53-5C54-5BFE-8A45-0EA6AB7005DB'::uuid, 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'::uuid, 'Customer Payment Methods - Inherit From Payment Detail', 'Customer Payment Methods - Inherit From Payment Detail (ParentInherit)', 'ParentInherit', '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PaymentDetailID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('89662784-080A-5CBB-845F-8E7239B9B47D'::uuid, '22E31028-E862-424B-8C10-C167B2C9E304'::uuid, 'Subscription Terms - Inherit From Subscription', 'Subscription Terms - Inherit From Subscription (ParentInherit)', 'ParentInherit', 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'SubscriptionID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('C5F3062F-10AF-5040-ACCE-7C7EB5203F63'::uuid, 'EC59C50D-92BD-4247-80B1-51139BE93D35'::uuid, 'Subscription Events - Inherit From Subscription', 'Subscription Events - Inherit From Subscription (ParentInherit)', 'ParentInherit', 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        'SubscriptionID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('FE1C1294-0DE1-5C36-9AAF-D587CDB374AB'::uuid, '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'::uuid, 'Stored Value Transactions - Inherit From Stored Value Account', 'Stored Value Transactions - Inherit From Stored Value Account (ParentInherit)', 'ParentInherit', '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        'StoredValueAccountID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('801490B0-9CA7-5F26-8534-347B82DF3038'::uuid, '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'::uuid, 'Checkout Widget Distributions - Inherit From Checkout Widget', 'Checkout Widget Distributions - Inherit From Checkout Widget (ParentInherit)', 'ParentInherit', 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'CheckoutWidgetID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('081FACAF-982F-52C7-8898-EAAADAD8A33D'::uuid, 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'::uuid, 'Checkout Sessions - Inherit From Checkout Widget', 'Checkout Sessions - Inherit From Checkout Widget (ParentInherit)', 'ParentInherit', 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'CheckoutWidgetID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('D3B173A1-09BE-5C49-A032-FCCEDB1ED8AC'::uuid, 'E49F94DA-17AC-428C-8956-C3A760FC71D7'::uuid, 'Sales Authority Mix Tiers - Inherit From Sales Authority', 'Sales Authority Mix Tiers - Inherit From Sales Authority (ParentInherit)', 'ParentInherit', '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, FALSE, FALSE, FALSE,
        'SalesAuthorityID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('7571CFEF-9387-563A-8517-0772ACE908B4'::uuid, '2AD377E1-E237-443C-B41B-CE5064361326'::uuid, 'Promotion Targets - Inherit From Promotion', 'Promotion Targets - Inherit From Promotion (ParentInherit)', 'ParentInherit', 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PromotionID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('13A041FA-BF77-54F9-9D8A-56B7ACEEAEF0'::uuid, 'F2E35E56-323C-4988-89FB-29F512B85AD2'::uuid, 'Promotion Codes - Inherit From Promotion', 'Promotion Codes - Inherit From Promotion (ParentInherit)', 'ParentInherit', 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'PromotionID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('8B8BFCA0-F0FC-564A-93B5-F6B22F0594DF'::uuid, 'B6B98602-B619-42F6-AE10-ECA962693360'::uuid, 'Product Bundle Items - Inherit From Product', 'Product Bundle Items - Inherit From Product (ParentInherit)', 'ParentInherit', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'BundleProductID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('371801AB-3FDE-5185-B90A-DF5ACDF0847B'::uuid, '9D092635-F655-4EB3-B462-85BEDDF6C7E5'::uuid, 'Product Entitlements - Inherit From Product', 'Product Entitlements - Inherit From Product (ParentInherit)', 'ParentInherit', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'ProductID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('B8E93262-6EA0-52E4-88FD-13950997E3FE'::uuid, 'B090A662-A97A-4748-B109-2FA716C14651'::uuid, 'Event Products - Inherit From Product', 'Event Products - Inherit From Product (ParentInherit)', 'ParentInherit', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'ID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('B164FA4C-C4B4-5D12-9B33-FDCFFCD43C3E'::uuid, '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'::uuid, 'Product Prices - Inherit From Product', 'Product Prices - Inherit From Product (ParentInherit)', 'ParentInherit', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'ProductID', NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('52699FAC-CE26-52BD-A608-FF36C8C8968A'::uuid, '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'::uuid, 'Product Prices - Inherit From Product Category', 'Product Prices - Inherit From Product Category (ParentInherit)', 'ParentInherit', 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        'ProductCategoryID', NULL, TRUE, 20)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('2EC38321-3443-5212-B74A-7EF2BD3201DB'::uuid, '609E4679-D662-4ECD-9C54-722B8ACB1724'::uuid, 'Checkout Session Steps - Scope Via Checkout Session Widget', 'Inherits multi-company access from CheckoutWidget via CheckoutSessionID.', 'CustomProjector', 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;
INSERT INTO __mj."EntityAccessPolicy"
    ("ID", "EntityID", "Name", "Description", "PolicyKind", "SourceEntityID", "TargetRecordField",
     "PrincipalSourceType", "PrincipalIDField", "DefaultMaxVisibilityTier", "InheritUpHierarchy",
     "PropagatesToLinked", "CanRead", "CanUpdate", "CanDelete", "CanShare",
     "ParentEntityField", "ConditionRulesJSON", "IsActive", "Sequence")
VALUES ('550BB883-EDD8-50BD-AA67-F9FA469E6FCC'::uuid, 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'::uuid, 'Outbound Deliveries - Scope Via Outbound Event Order', 'Inherits multi-company access from OrderHeader via OutboundEventID.', 'CustomProjector', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid, 'ID',
        NULL, NULL, 1, FALSE,
        FALSE, TRUE, TRUE, FALSE, FALSE,
        NULL, NULL, TRUE, 10)
ON CONFLICT DO NOTHING;

-- Upsert Native RowLevelSecurityFilter records and bind EntityPermission.ReadRLSFilterID
INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('13B25731-09E9-5B5F-8A1A-210990F2F93A'::uuid, 'Record Access: Product Categories - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Product Categories.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '13B25731-09E9-5B5F-8A1A-210990F2F93A'::uuid
WHERE "EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('386D1D01-F852-5397-9ABC-D1E83A30B621'::uuid, 'Record Access: Products - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Products.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '386D1D01-F852-5397-9ABC-D1E83A30B621'::uuid
WHERE "EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('DC58D2FC-92BB-50B9-A98E-D2793158E680'::uuid, 'Record Access: Order Headers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Headers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'DC58D2FC-92BB-50B9-A98E-D2793158E680'::uuid
WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('1806128C-E611-500A-A36F-8B0EB5133CFA'::uuid, 'Record Access: Order Lines - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Lines.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '1806128C-E611-500A-A36F-8B0EB5133CFA'::uuid
WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('6A39C72F-23AD-581B-A628-48F3B3AB5666'::uuid, 'Record Access: Order Header Payment Schedules - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Header Payment Schedules.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '6A39C72F-23AD-581B-A628-48F3B3AB5666'::uuid
WHERE "EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('AB976F55-AC96-5462-8E7B-0C173A1B2F22'::uuid, 'Record Access: Payment Details - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Details.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'AB976F55-AC96-5462-8E7B-0C173A1B2F22'::uuid
WHERE "EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('42A8B577-031F-5147-AA32-BFA526B1A08F'::uuid, 'Record Access: Payment Providers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Providers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '42A8B577-031F-5147-AA32-BFA526B1A08F'::uuid
WHERE "EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('767E76B0-F69F-5014-A2CE-24C17883578B'::uuid, 'Record Access: Payment Headers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Headers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '767E76B0-F69F-5014-A2CE-24C17883578B'::uuid
WHERE "EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('5496F20F-786B-53D7-B338-2642CA42EA01'::uuid, 'Record Access: Subscriptions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Subscriptions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '5496F20F-786B-53D7-B338-2642CA42EA01'::uuid
WHERE "EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('33C78977-6272-59EF-AE92-95FD17C79BA0'::uuid, 'Record Access: Stored Value Accounts - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Stored Value Accounts.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '33C78977-6272-59EF-AE92-95FD17C79BA0'::uuid
WHERE "EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('8A943262-EB23-581E-8034-02AD56F8287E'::uuid, 'Record Access: External Invoices - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: External Invoices.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''9915A9E7-6BC6-4518-BAEA-206B18C86622''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''9915A9E7-6BC6-4518-BAEA-206B18C86622''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''9915A9E7-6BC6-4518-BAEA-206B18C86622''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''9915A9E7-6BC6-4518-BAEA-206B18C86622''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '8A943262-EB23-581E-8034-02AD56F8287E'::uuid
WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('6729E5C8-BE91-5BE6-8C1C-74B2B0921ACE'::uuid, 'Record Access: Checkout Widgets - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Checkout Widgets.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '6729E5C8-BE91-5BE6-8C1C-74B2B0921ACE'::uuid
WHERE "EntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('C31E7802-27CC-5627-BADE-0639400BF8CC'::uuid, 'Record Access: Subscription Families - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Subscription Families.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''577D9989-A672-41F5-ABB2-A44B3ACAC74F''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''577D9989-A672-41F5-ABB2-A44B3ACAC74F''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''577D9989-A672-41F5-ABB2-A44B3ACAC74F''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''577D9989-A672-41F5-ABB2-A44B3ACAC74F''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'C31E7802-27CC-5627-BADE-0639400BF8CC'::uuid
WHERE "EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('16881491-7468-544E-819B-8E31C410D7B1'::uuid, 'Record Access: Referral Programs - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Referral Programs.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '16881491-7468-544E-819B-8E31C410D7B1'::uuid
WHERE "EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('4C8BD336-6EDF-56B1-9D15-F27BCA574EA9'::uuid, 'Record Access: Order Company Policies - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Company Policies.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''646F03F8-C718-4DFF-B83D-F90A079C370D''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''646F03F8-C718-4DFF-B83D-F90A079C370D''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''646F03F8-C718-4DFF-B83D-F90A079C370D''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''646F03F8-C718-4DFF-B83D-F90A079C370D''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '4C8BD336-6EDF-56B1-9D15-F27BCA574EA9'::uuid
WHERE "EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('5B03F84C-CAF5-57C6-83D4-4ADE6588EEAE'::uuid, 'Record Access: Sales Authorities - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Sales Authorities.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '5B03F84C-CAF5-57C6-83D4-4ADE6588EEAE'::uuid
WHERE "EntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('D3AE9DDB-D02F-5206-B295-D5DD65DAF2CF'::uuid, 'Record Access: Promotions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Promotions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'D3AE9DDB-D02F-5206-B295-D5DD65DAF2CF'::uuid
WHERE "EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('D98690E3-8CC0-5018-876A-C392E0F74205'::uuid, 'Record Access: Customer Payment Terms - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Customer Payment Terms.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''43597C3A-8C6D-4A9A-9159-2C9F33264287''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''43597C3A-8C6D-4A9A-9159-2C9F33264287''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''43597C3A-8C6D-4A9A-9159-2C9F33264287''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''43597C3A-8C6D-4A9A-9159-2C9F33264287''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'D98690E3-8CC0-5018-876A-C392E0F74205'::uuid
WHERE "EntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('0498825B-4140-5D44-8876-2307228A5146'::uuid, 'Record Access: Customer Tax Exemptions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Customer Tax Exemptions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''DB79D055-C4E1-4966-90D0-8948CF2EA103''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''DB79D055-C4E1-4966-90D0-8948CF2EA103''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''DB79D055-C4E1-4966-90D0-8948CF2EA103''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''DB79D055-C4E1-4966-90D0-8948CF2EA103''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '0498825B-4140-5D44-8876-2307228A5146'::uuid
WHERE "EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('DC826D89-1FE9-5442-B570-22BEDF356585'::uuid, 'Record Access: Price List Assignments - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Price List Assignments.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''B09B73AA-FC79-4382-88A3-02576657EFF3''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''B09B73AA-FC79-4382-88A3-02576657EFF3''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''B09B73AA-FC79-4382-88A3-02576657EFF3''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''B09B73AA-FC79-4382-88A3-02576657EFF3''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'DC826D89-1FE9-5442-B570-22BEDF356585'::uuid
WHERE "EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('63EB0EC2-F823-58E9-B499-B5E99AF8C255'::uuid, 'Record Access: Payment Intents - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Intents.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''7D7C4D5F-E410-4803-9762-A060C536C098''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''7D7C4D5F-E410-4803-9762-A060C536C098''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''7D7C4D5F-E410-4803-9762-A060C536C098''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''7D7C4D5F-E410-4803-9762-A060C536C098''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '63EB0EC2-F823-58E9-B499-B5E99AF8C255'::uuid
WHERE "EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('97487A55-9F03-5B75-B8E4-A555117B2EAF'::uuid, 'Record Access: Payment Lines - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Lines.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''83A06268-2C96-400F-9CC8-21EEEF6654D1''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''83A06268-2C96-400F-9CC8-21EEEF6654D1''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentHeaderID] IS NOT NULL
        AND     [PaymentHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentHeaderID] IS NOT NULL
        AND     [PaymentHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''83A06268-2C96-400F-9CC8-21EEEF6654D1''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''83A06268-2C96-400F-9CC8-21EEEF6654D1''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentHeaderID\" IS NOT NULL\n        AND     \"PaymentHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentHeaderID\" IS NOT NULL\n        AND     \"PaymentHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '97487A55-9F03-5B75-B8E4-A555117B2EAF'::uuid
WHERE "EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('673C7F40-F72A-5B1B-B637-51F03E4EFF31'::uuid, 'Record Access: Order Adjustments - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Adjustments.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''8936D4D1-EB07-4EE8-A7AC-24131A1C48A8''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''8936D4D1-EB07-4EE8-A7AC-24131A1C48A8''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''8936D4D1-EB07-4EE8-A7AC-24131A1C48A8''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''8936D4D1-EB07-4EE8-A7AC-24131A1C48A8''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '673C7F40-F72A-5B1B-B637-51F03E4EFF31'::uuid
WHERE "EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('DDA4F70C-83AF-59CC-95BE-AE6CB4619C7A'::uuid, 'Record Access: Order Charges - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Charges.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''EB009F74-F4C5-4596-86C3-5893B9453200''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''EB009F74-F4C5-4596-86C3-5893B9453200''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''EB009F74-F4C5-4596-86C3-5893B9453200''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''EB009F74-F4C5-4596-86C3-5893B9453200''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'DDA4F70C-83AF-59CC-95BE-AE6CB4619C7A'::uuid
WHERE "EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('DCBEA85A-484A-5962-A9D8-3478880460B7'::uuid, 'Record Access: Order Checkout Answers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Checkout Answers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''2719A581-1FE7-4728-9649-5B95175AE1F9''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''2719A581-1FE7-4728-9649-5B95175AE1F9''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''2719A581-1FE7-4728-9649-5B95175AE1F9''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''2719A581-1FE7-4728-9649-5B95175AE1F9''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'DCBEA85A-484A-5962-A9D8-3478880460B7'::uuid
WHERE "EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('905C861B-8DA3-50D4-9C07-73FDA6E8EACC'::uuid, 'Record Access: Entitlement Access Overrides - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Entitlement Access Overrides.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''FCD8DC48-D198-430C-A684-67F3A36A96A7''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''FCD8DC48-D198-430C-A684-67F3A36A96A7''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''FCD8DC48-D198-430C-A684-67F3A36A96A7''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''FCD8DC48-D198-430C-A684-67F3A36A96A7''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '905C861B-8DA3-50D4-9C07-73FDA6E8EACC'::uuid
WHERE "EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('9E894531-7E5B-5A1F-9B02-845A52DB8601'::uuid, 'Record Access: Order Concessions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Concessions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''0E13E45B-0FF1-4B09-8919-CE576829E178''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''0E13E45B-0FF1-4B09-8919-CE576829E178''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''0E13E45B-0FF1-4B09-8919-CE576829E178''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''0E13E45B-0FF1-4B09-8919-CE576829E178''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '9E894531-7E5B-5A1F-9B02-845A52DB8601'::uuid
WHERE "EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('74F014F7-38F2-5AF8-9D36-FA0146C8C4CC'::uuid, 'Record Access: Outbound Events - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Outbound Events.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''154DCE03-C019-43B0-B293-1E6D93E303A2''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''154DCE03-C019-43B0-B293-1E6D93E303A2''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderID] IS NOT NULL
        AND     [OrderHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''154DCE03-C019-43B0-B293-1E6D93E303A2''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''154DCE03-C019-43B0-B293-1E6D93E303A2''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderID\" IS NOT NULL\n        AND     \"OrderHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '74F014F7-38F2-5AF8-9D36-FA0146C8C4CC'::uuid
WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('F53BF7BC-BB24-5117-AA64-72A062CE78B4'::uuid, 'Record Access: Event Order Lines - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Event Order Lines.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''90A1060F-35D6-44A7-9076-A9053BBF60E6''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''90A1060F-35D6-44A7-9076-A9053BBF60E6''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [ID] IS NOT NULL
        AND     [ID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [ID] IS NOT NULL
        AND     [ID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''90A1060F-35D6-44A7-9076-A9053BBF60E6''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''90A1060F-35D6-44A7-9076-A9053BBF60E6''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"ID\" IS NOT NULL\n        AND     \"ID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"ID\" IS NOT NULL\n        AND     \"ID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'F53BF7BC-BB24-5117-AA64-72A062CE78B4'::uuid
WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('CDF5AC16-71D8-57CF-965D-9EE152DF488C'::uuid, 'Record Access: Order Line Dimensions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Line Dimensions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''BA50DDD3-3B17-4E85-8102-D3E96BB820C9''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''BA50DDD3-3B17-4E85-8102-D3E96BB820C9''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''BA50DDD3-3B17-4E85-8102-D3E96BB820C9''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''BA50DDD3-3B17-4E85-8102-D3E96BB820C9''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'CDF5AC16-71D8-57CF-965D-9EE152DF488C'::uuid
WHERE "EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('E45C2696-9B69-5141-B051-42CEAC22C1A9'::uuid, 'Record Access: Order Line Price Components - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Line Price Components.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''FCFACC31-40B4-41D4-954B-C46A74DCFF73''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''FCFACC31-40B4-41D4-954B-C46A74DCFF73''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''FCFACC31-40B4-41D4-954B-C46A74DCFF73''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''FCFACC31-40B4-41D4-954B-C46A74DCFF73''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'E45C2696-9B69-5141-B051-42CEAC22C1A9'::uuid
WHERE "EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('56C8CBD8-8755-5ACA-8E2C-FA6B8284FC68'::uuid, 'Record Access: Order Line Progress Measurements - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Line Progress Measurements.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''9F5508E8-9F4F-4F5D-B991-C98BF0043498''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''9F5508E8-9F4F-4F5D-B991-C98BF0043498''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''9F5508E8-9F4F-4F5D-B991-C98BF0043498''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''9F5508E8-9F4F-4F5D-B991-C98BF0043498''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '56C8CBD8-8755-5ACA-8E2C-FA6B8284FC68'::uuid
WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('C86DE278-AA16-5E75-A5A2-495292555825'::uuid, 'Record Access: Order Line Choices - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Line Choices.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''E5FC8970-8D06-4D58-BE59-FF8715F84890''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''E5FC8970-8D06-4D58-BE59-FF8715F84890''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''E5FC8970-8D06-4D58-BE59-FF8715F84890''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''E5FC8970-8D06-4D58-BE59-FF8715F84890''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'C86DE278-AA16-5E75-A5A2-495292555825'::uuid
WHERE "EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('56DBF716-854C-52FB-90D0-F3FE39F704C8'::uuid, 'Record Access: Order Adjustment Allocations - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Adjustment Allocations.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''D024EA5C-F1A4-4202-B758-6C23DAE59996''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''D024EA5C-F1A4-4202-B758-6C23DAE59996''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''D024EA5C-F1A4-4202-B758-6C23DAE59996''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''D024EA5C-F1A4-4202-B758-6C23DAE59996''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '56DBF716-854C-52FB-90D0-F3FE39F704C8'::uuid
WHERE "EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('8A6A29F4-99A5-5499-AE4E-68CCD120A064'::uuid, 'Record Access: Order Charge Allocations - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Order Charge Allocations.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''EF63CD70-4A7F-424F-9E00-7D0606699056''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''EF63CD70-4A7F-424F-9E00-7D0606699056''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''EF63CD70-4A7F-424F-9E00-7D0606699056''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''EF63CD70-4A7F-424F-9E00-7D0606699056''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '8A6A29F4-99A5-5499-AE4E-68CCD120A064'::uuid
WHERE "EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('BED3FBC4-93B9-5F3F-BA06-4BE4B1A36A95'::uuid, 'Record Access: Instalment Line Billings - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Instalment Line Billings.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''3CE400FF-48BE-43CD-87CB-610E180E24E3''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''3CE400FF-48BE-43CD-87CB-610E180E24E3''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderPaymentScheduleID] IS NOT NULL
        AND     [OrderHeaderPaymentScheduleID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderPaymentScheduleID] IS NOT NULL
        AND     [OrderHeaderPaymentScheduleID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''3CE400FF-48BE-43CD-87CB-610E180E24E3''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''3CE400FF-48BE-43CD-87CB-610E180E24E3''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderPaymentScheduleID\" IS NOT NULL\n        AND     \"OrderHeaderPaymentScheduleID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderPaymentScheduleID\" IS NOT NULL\n        AND     \"OrderHeaderPaymentScheduleID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'BED3FBC4-93B9-5F3F-BA06-4BE4B1A36A95'::uuid
WHERE "EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('097800CE-CD9E-5A46-80B9-97EC07F8E2D6'::uuid, 'Record Access: Instalment Line Allocations - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Instalment Line Allocations.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''A43999B7-1427-4F1A-B366-DF7F7A389ABA''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''A43999B7-1427-4F1A-B366-DF7F7A389ABA''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderHeaderPaymentScheduleID] IS NOT NULL
        AND     [OrderHeaderPaymentScheduleID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderHeaderPaymentScheduleID] IS NOT NULL
        AND     [OrderHeaderPaymentScheduleID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''A43999B7-1427-4F1A-B366-DF7F7A389ABA''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''A43999B7-1427-4F1A-B366-DF7F7A389ABA''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderHeaderPaymentScheduleID\" IS NOT NULL\n        AND     \"OrderHeaderPaymentScheduleID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderHeaderPaymentScheduleID\" IS NOT NULL\n        AND     \"OrderHeaderPaymentScheduleID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''EBFF8EAF-1EDE-4988-B32D-92CDE85E5560''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '097800CE-CD9E-5A46-80B9-97EC07F8E2D6'::uuid
WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('EB33CF33-D8EE-5A94-A7B0-AE56180A0586'::uuid, 'Record Access: Entitlement Grants - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Entitlement Grants.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''9E638C8F-6447-45D9-9137-B24E1047BCE5''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''9E638C8F-6447-45D9-9137-B24E1047BCE5''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [OrderLineID] IS NOT NULL
        AND     [OrderLineID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''9E638C8F-6447-45D9-9137-B24E1047BCE5''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''9E638C8F-6447-45D9-9137-B24E1047BCE5''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"OrderLineID\" IS NOT NULL\n        AND     \"OrderLineID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''66D82C24-9C9F-4CD6-B019-53C20274AB00''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'EB33CF33-D8EE-5A94-A7B0-AE56180A0586'::uuid
WHERE "EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('E5144EEE-35D3-56C0-8B1C-E924BD757B00'::uuid, 'Record Access: Refund Requests - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Refund Requests.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentHeaderID] IS NOT NULL
        AND     [PaymentHeaderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentHeaderID] IS NOT NULL
        AND     [PaymentHeaderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentHeaderID\" IS NOT NULL\n        AND     \"PaymentHeaderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentHeaderID\" IS NOT NULL\n        AND     \"PaymentHeaderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''CE97BF15-F7C6-4C50-A744-A89C714A4DDD''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'E5144EEE-35D3-56C0-8B1C-E924BD757B00'::uuid
WHERE "EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('37419571-E8D7-5EC5-8144-E236313B6C12'::uuid, 'Record Access: External Customers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: External Customers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''6F739DCD-46E0-44A1-9A94-51E4E6E849FF''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''6F739DCD-46E0-44A1-9A94-51E4E6E849FF''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''6F739DCD-46E0-44A1-9A94-51E4E6E849FF''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''6F739DCD-46E0-44A1-9A94-51E4E6E849FF''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '37419571-E8D7-5EC5-8144-E236313B6C12'::uuid
WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('D7EA8724-C044-530B-AFF4-50582EEBE090'::uuid, 'Record Access: External Payments - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: External Payments.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'D7EA8724-C044-530B-AFF4-50582EEBE090'::uuid
WHERE "EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('2FA38622-9AAC-5B87-9288-9087286683DF'::uuid, 'Record Access: Payment Provider Sync States - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Provider Sync States.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''CC876FF9-D182-498D-8D34-E109ADF56A0E''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''CC876FF9-D182-498D-8D34-E109ADF56A0E''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''CC876FF9-D182-498D-8D34-E109ADF56A0E''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''CC876FF9-D182-498D-8D34-E109ADF56A0E''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '2FA38622-9AAC-5B87-9288-9087286683DF'::uuid
WHERE "EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('05493943-7DC5-5E89-B269-283376099686'::uuid, 'Record Access: Payment Webhook Deliveries - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Webhook Deliveries.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''D344C546-4B63-422C-8636-64B29893F2FE''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''D344C546-4B63-422C-8636-64B29893F2FE''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''D344C546-4B63-422C-8636-64B29893F2FE''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''D344C546-4B63-422C-8636-64B29893F2FE''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '05493943-7DC5-5E89-B269-283376099686'::uuid
WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('6C791F67-0030-51CD-B9B8-30D0E4D70645'::uuid, 'Record Access: Payment Provider Prices - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Payment Provider Prices.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''AF2EAF51-4097-425F-BAAE-DB3773F5EF03''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''AF2EAF51-4097-425F-BAAE-DB3773F5EF03''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentProviderID] IS NOT NULL
        AND     [PaymentProviderID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''FDC49E63-B229-40BB-9ABC-F384D7750123''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''AF2EAF51-4097-425F-BAAE-DB3773F5EF03''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''AF2EAF51-4097-425F-BAAE-DB3773F5EF03''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentProviderID\" IS NOT NULL\n        AND     \"PaymentProviderID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''FDC49E63-B229-40BB-9ABC-F384D7750123''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '6C791F67-0030-51CD-B9B8-30D0E4D70645'::uuid
WHERE "EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('B4B3CE16-FAEC-5E6F-8F91-AFB08C0EE273'::uuid, 'Record Access: Customer Payment Methods - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Customer Payment Methods.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''C96F379A-3E15-4DE5-BA94-4ECC90960C6D''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''C96F379A-3E15-4DE5-BA94-4ECC90960C6D''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PaymentDetailID] IS NOT NULL
        AND     [PaymentDetailID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PaymentDetailID] IS NOT NULL
        AND     [PaymentDetailID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''C96F379A-3E15-4DE5-BA94-4ECC90960C6D''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''C96F379A-3E15-4DE5-BA94-4ECC90960C6D''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PaymentDetailID\" IS NOT NULL\n        AND     \"PaymentDetailID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PaymentDetailID\" IS NOT NULL\n        AND     \"PaymentDetailID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''4B5B0D73-496E-4CFA-92B9-3299A1E29E17''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'B4B3CE16-FAEC-5E6F-8F91-AFB08C0EE273'::uuid
WHERE "EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('833FED15-9905-5FF1-8086-2377C01F0B2F'::uuid, 'Record Access: Subscription Terms - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Subscription Terms.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''22E31028-E862-424B-8C10-C167B2C9E304''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''22E31028-E862-424B-8C10-C167B2C9E304''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''22E31028-E862-424B-8C10-C167B2C9E304''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''22E31028-E862-424B-8C10-C167B2C9E304''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '833FED15-9905-5FF1-8086-2377C01F0B2F'::uuid
WHERE "EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('05B74445-3076-5D8C-B8A3-72B04CCDA95E'::uuid, 'Record Access: Subscription Events - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Subscription Events.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''EC59C50D-92BD-4247-80B1-51139BE93D35''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''EC59C50D-92BD-4247-80B1-51139BE93D35''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [SubscriptionID] IS NOT NULL
        AND     [SubscriptionID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''EC59C50D-92BD-4247-80B1-51139BE93D35''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''EC59C50D-92BD-4247-80B1-51139BE93D35''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"SubscriptionID\" IS NOT NULL\n        AND     \"SubscriptionID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''E9B55146-3351-440C-AD47-FD4DE05BDA05''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '05B74445-3076-5D8C-B8A3-72B04CCDA95E'::uuid
WHERE "EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('164AF25A-47F1-5C24-A7ED-1C5E622A021E'::uuid, 'Record Access: Stored Value Transactions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Stored Value Transactions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''572AC8CE-8446-418B-979A-A7EE4E1F5AFD''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''572AC8CE-8446-418B-979A-A7EE4E1F5AFD''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [StoredValueAccountID] IS NOT NULL
        AND     [StoredValueAccountID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [StoredValueAccountID] IS NOT NULL
        AND     [StoredValueAccountID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''572AC8CE-8446-418B-979A-A7EE4E1F5AFD''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''572AC8CE-8446-418B-979A-A7EE4E1F5AFD''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"StoredValueAccountID\" IS NOT NULL\n        AND     \"StoredValueAccountID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"StoredValueAccountID\" IS NOT NULL\n        AND     \"StoredValueAccountID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '164AF25A-47F1-5C24-A7ED-1C5E622A021E'::uuid
WHERE "EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('CD8B5B9B-8034-5D19-B5AD-BFC6DD322BEB'::uuid, 'Record Access: Checkout Widget Distributions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Checkout Widget Distributions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [CheckoutWidgetID] IS NOT NULL
        AND     [CheckoutWidgetID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [CheckoutWidgetID] IS NOT NULL
        AND     [CheckoutWidgetID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"CheckoutWidgetID\" IS NOT NULL\n        AND     \"CheckoutWidgetID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"CheckoutWidgetID\" IS NOT NULL\n        AND     \"CheckoutWidgetID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'CD8B5B9B-8034-5D19-B5AD-BFC6DD322BEB'::uuid
WHERE "EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('AADB5432-EAC7-5DDC-9FD3-589F05D54692'::uuid, 'Record Access: Checkout Sessions - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Checkout Sessions.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''C2F418C4-8239-4486-B036-0BC4EAE4D24E''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''C2F418C4-8239-4486-B036-0BC4EAE4D24E''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [CheckoutWidgetID] IS NOT NULL
        AND     [CheckoutWidgetID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [CheckoutWidgetID] IS NOT NULL
        AND     [CheckoutWidgetID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''C2F418C4-8239-4486-B036-0BC4EAE4D24E''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''C2F418C4-8239-4486-B036-0BC4EAE4D24E''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"CheckoutWidgetID\" IS NOT NULL\n        AND     \"CheckoutWidgetID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"CheckoutWidgetID\" IS NOT NULL\n        AND     \"CheckoutWidgetID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'AADB5432-EAC7-5DDC-9FD3-589F05D54692'::uuid
WHERE "EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('29DE6405-E00C-5BC0-A6E9-B4FEA4FF408A'::uuid, 'Record Access: Sales Authority Mix Tiers - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Sales Authority Mix Tiers.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''E49F94DA-17AC-428C-8956-C3A760FC71D7''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''E49F94DA-17AC-428C-8956-C3A760FC71D7''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [SalesAuthorityID] IS NOT NULL
        AND     [SalesAuthorityID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [SalesAuthorityID] IS NOT NULL
        AND     [SalesAuthorityID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''E49F94DA-17AC-428C-8956-C3A760FC71D7''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''E49F94DA-17AC-428C-8956-C3A760FC71D7''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"SalesAuthorityID\" IS NOT NULL\n        AND     \"SalesAuthorityID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"SalesAuthorityID\" IS NOT NULL\n        AND     \"SalesAuthorityID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''29E748BF-E356-4AC1-BCE5-71E05279BAF8''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '29DE6405-E00C-5BC0-A6E9-B4FEA4FF408A'::uuid
WHERE "EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('4030A375-E11C-552D-8021-59543A1E4CC5'::uuid, 'Record Access: Promotion Targets - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Promotion Targets.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''2AD377E1-E237-443C-B41B-CE5064361326''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''2AD377E1-E237-443C-B41B-CE5064361326''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PromotionID] IS NOT NULL
        AND     [PromotionID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PromotionID] IS NOT NULL
        AND     [PromotionID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''2AD377E1-E237-443C-B41B-CE5064361326''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''2AD377E1-E237-443C-B41B-CE5064361326''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PromotionID\" IS NOT NULL\n        AND     \"PromotionID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PromotionID\" IS NOT NULL\n        AND     \"PromotionID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '4030A375-E11C-552D-8021-59543A1E4CC5'::uuid
WHERE "EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('2746B971-1FF5-56AF-9FBD-5180F77CFD2E'::uuid, 'Record Access: Promotion Codes - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Promotion Codes.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''F2E35E56-323C-4988-89FB-29F512B85AD2''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''F2E35E56-323C-4988-89FB-29F512B85AD2''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [PromotionID] IS NOT NULL
        AND     [PromotionID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [PromotionID] IS NOT NULL
        AND     [PromotionID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''F2E35E56-323C-4988-89FB-29F512B85AD2''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''F2E35E56-323C-4988-89FB-29F512B85AD2''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"PromotionID\" IS NOT NULL\n        AND     \"PromotionID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"PromotionID\" IS NOT NULL\n        AND     \"PromotionID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''BB027C31-4A48-4394-BEF0-C92A09C0E2B2''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '2746B971-1FF5-56AF-9FBD-5180F77CFD2E'::uuid
WHERE "EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('36D3DD6D-DEF9-5623-A98F-2384BD9BECA6'::uuid, 'Record Access: Product Bundle Items - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Product Bundle Items.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''B6B98602-B619-42F6-AE10-ECA962693360''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''B6B98602-B619-42F6-AE10-ECA962693360''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [BundleProductID] IS NOT NULL
        AND     [BundleProductID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [BundleProductID] IS NOT NULL
        AND     [BundleProductID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''B6B98602-B619-42F6-AE10-ECA962693360''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''B6B98602-B619-42F6-AE10-ECA962693360''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"BundleProductID\" IS NOT NULL\n        AND     \"BundleProductID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"BundleProductID\" IS NOT NULL\n        AND     \"BundleProductID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '36D3DD6D-DEF9-5623-A98F-2384BD9BECA6'::uuid
WHERE "EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('B36F93D1-7E6E-5B87-BFC1-93941910B359'::uuid, 'Record Access: Product Entitlements - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Product Entitlements.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''9D092635-F655-4EB3-B462-85BEDDF6C7E5''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''9D092635-F655-4EB3-B462-85BEDDF6C7E5''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [ProductID] IS NOT NULL
        AND     [ProductID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [ProductID] IS NOT NULL
        AND     [ProductID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''9D092635-F655-4EB3-B462-85BEDDF6C7E5''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''9D092635-F655-4EB3-B462-85BEDDF6C7E5''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"ProductID\" IS NOT NULL\n        AND     \"ProductID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"ProductID\" IS NOT NULL\n        AND     \"ProductID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'B36F93D1-7E6E-5B87-BFC1-93941910B359'::uuid
WHERE "EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('17490143-A1D5-5B74-BDBA-29773C285E26'::uuid, 'Record Access: Event Products - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Event Products.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''B090A662-A97A-4748-B109-2FA716C14651''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''B090A662-A97A-4748-B109-2FA716C14651''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [ID] IS NOT NULL
        AND     [ID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [ID] IS NOT NULL
        AND     [ID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''B090A662-A97A-4748-B109-2FA716C14651''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''B090A662-A97A-4748-B109-2FA716C14651''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"ID\" IS NOT NULL\n        AND     \"ID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"ID\" IS NOT NULL\n        AND     \"ID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '17490143-A1D5-5B74-BDBA-29773C285E26'::uuid
WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('09077A04-AB36-5E48-94E4-886FEA281997'::uuid, 'Record Access: Product Prices - Readable Rows', 'Native RecordAccessGrant read filter for MJ_BizApps_Orders: Product Prices.', '(
    [ID] IN (
        SELECT [rag].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [rag].[EntityID] = ''58018ECE-83EF-4E05-A9D0-2F7E47F9AF25''
          AND [rag].[RecordUUID] IS NOT NULL
          AND [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR     [ID] IN (
        SELECT [rag_b].[RecordUUID]
        FROM [__mj].[RecordAccessGrant] AS [rag_b]
        WHERE [rag_b].[EntityID] = ''58018ECE-83EF-4E05-A9D0-2F7E47F9AF25''
          AND [rag_b].[RecordUUID] IS NOT NULL
          AND [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
    OR     (
        [ProductID] IS NOT NULL
        AND     [ProductID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [ProductID] IS NOT NULL
        AND     [ProductID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
    OR     (
        [ProductCategoryID] IS NOT NULL
        AND     [ProductCategoryID] IN (
            SELECT [rag].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag]
            INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
                ON [uep].[PrincipalType] = [rag].[PrincipalType]
               AND [uep].[PrincipalID] = [rag].[PrincipalID]
            WHERE [rag].[EntityID] = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''
              AND [rag].[RecordUUID] IS NOT NULL
              AND [uep].[UserID] = ''{{UserID}}''
              AND [rag].[CanRead] = 1
              AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
              AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
              AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
        )
    )
    OR     (
        [ProductCategoryID] IS NOT NULL
        AND     [ProductCategoryID] IN (
            SELECT [rag_b].[RecordUUID]
            FROM [__mj].[RecordAccessGrant] AS [rag_b]
            WHERE [rag_b].[EntityID] = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''
              AND [rag_b].[RecordUUID] IS NOT NULL
              AND [rag_b].[CanRead] = 1
              AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
              AND (
                  [rag_b].[PrincipalType] = N''Public''
                  OR (
                      [rag_b].[PrincipalType] = N''Everyone''
                      AND EXISTS (
                          SELECT 1
                          FROM [__mj].[User] AS [eu]
                          WHERE [eu].[ID] = ''{{UserID}}''
                            AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                            AND ''{{IsAnonymous}}'' <> ''1''
                      )
                  )
              )
        )
    )
)', '{"FilterText":{"postgresql":"(\n    \"ID\" IN (\n        SELECT rag.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE rag.\"EntityID\" = ''58018ECE-83EF-4E05-A9D0-2F7E47F9AF25''\n          AND rag.\"RecordUUID\" IS NOT NULL\n          AND uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR     \"ID\" IN (\n        SELECT rag_b.\"RecordUUID\"\n        FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n        WHERE rag_b.\"EntityID\" = ''58018ECE-83EF-4E05-A9D0-2F7E47F9AF25''\n          AND rag_b.\"RecordUUID\" IS NOT NULL\n          AND rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n    OR     (\n        \"ProductID\" IS NOT NULL\n        AND     \"ProductID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"ProductID\" IS NOT NULL\n        AND     \"ProductID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''B35DD5C3-9A6B-42D1-9049-297EE45ED2D5''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n    OR     (\n        \"ProductCategoryID\" IS NOT NULL\n        AND     \"ProductCategoryID\" IN (\n            SELECT rag.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag\n            INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n                ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n               AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n            WHERE rag.\"EntityID\" = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''\n              AND rag.\"RecordUUID\" IS NOT NULL\n              AND uep.\"UserID\" = ''{{UserID}}''\n              AND rag.\"CanRead\" = TRUE\n              AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n              AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n              AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n        )\n    )\n    OR     (\n        \"ProductCategoryID\" IS NOT NULL\n        AND     \"ProductCategoryID\" IN (\n            SELECT rag_b.\"RecordUUID\"\n            FROM \"__mj\".\"RecordAccessGrant\" AS rag_b\n            WHERE rag_b.\"EntityID\" = ''B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3''\n              AND rag_b.\"RecordUUID\" IS NOT NULL\n              AND rag_b.\"CanRead\" = TRUE\n              AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n              AND (\n                  rag_b.\"PrincipalType\" = ''Public''\n                  OR (\n                      rag_b.\"PrincipalType\" = ''Everyone''\n                      AND EXISTS (\n                          SELECT 1\n                          FROM \"__mj\".\"User\" AS eu\n                          WHERE eu.\"ID\" = ''{{UserID}}''\n                            AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                            AND ''{{IsAnonymous}}'' <> ''1''\n                      )\n                  )\n              )\n        )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = '09077A04-AB36-5E48-94E4-886FEA281997'::uuid
WHERE "EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('DF221CE7-47D6-535D-BC24-B64806D3C73F'::uuid, 'Record Access: Checkout Session Steps - Readable Rows', 'Native acyclic RecordAccessGrant read filter for MJ_BizApps_Orders: Checkout Session Steps via MJ_BizApps_Orders: Checkout Widgets.', '(
    [CheckoutSessionID] IN (
        SELECT [j0].[ID]
        FROM [__mj_BizAppsOrders].[CheckoutSession] AS [j0]
        INNER JOIN [__mj].[RecordAccessGrant] AS [rag]
            ON [rag].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
           AND [rag].[RecordUUID] = [j0].[CheckoutWidgetID]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR [CheckoutSessionID] IN (
        SELECT [j0].[ID]
        FROM [__mj_BizAppsOrders].[CheckoutSession] AS [j0]
        INNER JOIN [__mj].[RecordAccessGrant] AS [rag_b]
            ON [rag_b].[EntityID] = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''
           AND [rag_b].[RecordUUID] = [j0].[CheckoutWidgetID]
        WHERE [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"CheckoutSessionID\" IN (\n        SELECT j0.\"ID\"\n        FROM \"__mj_bizappsorders\".\"CheckoutSession\" AS j0\n        INNER JOIN \"__mj\".\"RecordAccessGrant\" AS rag\n            ON rag.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n           AND rag.\"RecordUUID\" = j0.\"CheckoutWidgetID\"\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR \"CheckoutSessionID\" IN (\n        SELECT j0.\"ID\"\n        FROM \"__mj_bizappsorders\".\"CheckoutSession\" AS j0\n        INNER JOIN \"__mj\".\"RecordAccessGrant\" AS rag_b\n            ON rag_b.\"EntityID\" = ''CC67C1C1-7A85-4342-ADA2-82FDDDE138EE''\n           AND rag_b.\"RecordUUID\" = j0.\"CheckoutWidgetID\"\n        WHERE rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'DF221CE7-47D6-535D-BC24-B64806D3C73F'::uuid
WHERE "EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

INSERT INTO __mj."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText", "PlatformVariants")
VALUES ('AC1BA5F3-29CE-5C78-83E5-5AE1503EF0FE'::uuid, 'Record Access: Outbound Deliveries - Readable Rows', 'Native acyclic RecordAccessGrant read filter for MJ_BizApps_Orders: Outbound Deliveries via MJ_BizApps_Orders: Order Headers.', '(
    [OutboundEventID] IN (
        SELECT [j0].[ID]
        FROM [__mj_BizAppsOrders].[OutboundEvent] AS [j0]
        INNER JOIN [__mj].[RecordAccessGrant] AS [rag]
            ON [rag].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
           AND [rag].[RecordUUID] = [j0].[OrderHeaderID]
        INNER JOIN [__mj].[vwUserEffectivePrincipals] AS [uep]
            ON [uep].[PrincipalType] = [rag].[PrincipalType]
           AND [uep].[PrincipalID] = [rag].[PrincipalID]
        WHERE [uep].[UserID] = ''{{UserID}}''
          AND [rag].[CanRead] = 1
          AND [uep].[MaxVisibilityTier] <= [rag].[MaxVisibilityTier]
          AND ([rag].[InheritUpHierarchy] = 1 OR [uep].[ViaHierarchy] = 0)
          AND ([rag].[ExpiresAt] IS NULL OR [rag].[ExpiresAt] > GETUTCDATE())
    )
    OR [OutboundEventID] IN (
        SELECT [j0].[ID]
        FROM [__mj_BizAppsOrders].[OutboundEvent] AS [j0]
        INNER JOIN [__mj].[RecordAccessGrant] AS [rag_b]
            ON [rag_b].[EntityID] = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''
           AND [rag_b].[RecordUUID] = [j0].[OrderHeaderID]
        WHERE [rag_b].[CanRead] = 1
          AND ([rag_b].[ExpiresAt] IS NULL OR [rag_b].[ExpiresAt] > GETUTCDATE())
          AND (
              [rag_b].[PrincipalType] = N''Public''
              OR (
                  [rag_b].[PrincipalType] = N''Everyone''
                  AND EXISTS (
                      SELECT 1
                      FROM [__mj].[User] AS [eu]
                      WHERE [eu].[ID] = ''{{UserID}}''
                        AND [eu].[ID] <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''
                        AND ''{{IsAnonymous}}'' <> ''1''
                  )
              )
          )
    )
)', '{"FilterText":{"postgresql":"(\n    \"OutboundEventID\" IN (\n        SELECT j0.\"ID\"\n        FROM \"__mj_bizappsorders\".\"OutboundEvent\" AS j0\n        INNER JOIN \"__mj\".\"RecordAccessGrant\" AS rag\n            ON rag.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n           AND rag.\"RecordUUID\" = j0.\"OrderHeaderID\"\n        INNER JOIN \"__mj\".\"vwUserEffectivePrincipals\" AS uep\n            ON uep.\"PrincipalType\" = rag.\"PrincipalType\"\n           AND uep.\"PrincipalID\" = rag.\"PrincipalID\"\n        WHERE uep.\"UserID\" = ''{{UserID}}''\n          AND rag.\"CanRead\" = TRUE\n          AND uep.\"MaxVisibilityTier\" <= rag.\"MaxVisibilityTier\"\n          AND (rag.\"InheritUpHierarchy\" = TRUE OR uep.\"ViaHierarchy\" = FALSE)\n          AND (rag.\"ExpiresAt\" IS NULL OR rag.\"ExpiresAt\" > NOW())\n    )\n    OR \"OutboundEventID\" IN (\n        SELECT j0.\"ID\"\n        FROM \"__mj_bizappsorders\".\"OutboundEvent\" AS j0\n        INNER JOIN \"__mj\".\"RecordAccessGrant\" AS rag_b\n            ON rag_b.\"EntityID\" = ''FC529BC8-FF09-44A9-B454-26EAFDAC791B''\n           AND rag_b.\"RecordUUID\" = j0.\"OrderHeaderID\"\n        WHERE rag_b.\"CanRead\" = TRUE\n          AND (rag_b.\"ExpiresAt\" IS NULL OR rag_b.\"ExpiresAt\" > NOW())\n          AND (\n              rag_b.\"PrincipalType\" = ''Public''\n              OR (\n                  rag_b.\"PrincipalType\" = ''Everyone''\n                  AND EXISTS (\n                      SELECT 1\n                      FROM \"__mj\".\"User\" AS eu\n                      WHERE eu.\"ID\" = ''{{UserID}}''\n                        AND eu.\"ID\" <> ''273910DF-28F1-45C1-A8F8-6E9AD8E5F008''\n                        AND ''{{IsAnonymous}}'' <> ''1''\n                  )\n              )\n          )\n    )\n)"},"_meta":{"translatedBy":"generator","sourceDialect":"sqlserver","verified":true}}')
ON CONFLICT ("ID") DO UPDATE SET
    "Name" = EXCLUDED."Name",
    "Description" = EXCLUDED."Description",
    "FilterText" = EXCLUDED."FilterText",
    "PlatformVariants" = EXCLUDED."PlatformVariants";
UPDATE __mj."EntityPermission"
SET "ReadRLSFilterID" = 'AC1BA5F3-29CE-5C78-83E5-5AE1503EF0FE'::uuid
WHERE "EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'::uuid
  AND "RoleID" NOT IN (
      SELECT "ID" FROM __mj."Role"
      WHERE "Name" IN ('Developer', 'Integration', 'System', 'Administrator')
  )
  AND ("Type" IS NULL OR "Type" = 'Allow');

-- Atomic Flip: RecordAccessModel = 'RecordGrant' (strictly after backfill in same transaction)
UPDATE __mj."Entity"
SET "RecordAccessModel" = 'RecordGrant'
WHERE "ID" IN (
    'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'::uuid,
    'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'::uuid,
    'FC529BC8-FF09-44A9-B454-26EAFDAC791B'::uuid,
    '66D82C24-9C9F-4CD6-B019-53C20274AB00'::uuid,
    'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'::uuid,
    '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'::uuid,
    'FDC49E63-B229-40BB-9ABC-F384D7750123'::uuid,
    'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'::uuid,
    'E9B55146-3351-440C-AD47-FD4DE05BDA05'::uuid,
    '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'::uuid,
    '9915A9E7-6BC6-4518-BAEA-206B18C86622'::uuid,
    'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'::uuid,
    '577D9989-A672-41F5-ABB2-A44B3ACAC74F'::uuid,
    'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'::uuid,
    '646F03F8-C718-4DFF-B83D-F90A079C370D'::uuid,
    '29E748BF-E356-4AC1-BCE5-71E05279BAF8'::uuid,
    'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'::uuid,
    '43597C3A-8C6D-4A9A-9159-2C9F33264287'::uuid,
    'DB79D055-C4E1-4966-90D0-8948CF2EA103'::uuid,
    'B09B73AA-FC79-4382-88A3-02576657EFF3'::uuid,
    '7D7C4D5F-E410-4803-9762-A060C536C098'::uuid,
    '83A06268-2C96-400F-9CC8-21EEEF6654D1'::uuid,
    '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'::uuid,
    'EB009F74-F4C5-4596-86C3-5893B9453200'::uuid,
    '2719A581-1FE7-4728-9649-5B95175AE1F9'::uuid,
    'FCD8DC48-D198-430C-A684-67F3A36A96A7'::uuid,
    '0E13E45B-0FF1-4B09-8919-CE576829E178'::uuid,
    '154DCE03-C019-43B0-B293-1E6D93E303A2'::uuid,
    '90A1060F-35D6-44A7-9076-A9053BBF60E6'::uuid,
    'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'::uuid,
    'FCFACC31-40B4-41D4-954B-C46A74DCFF73'::uuid,
    '9F5508E8-9F4F-4F5D-B991-C98BF0043498'::uuid,
    'E5FC8970-8D06-4D58-BE59-FF8715F84890'::uuid,
    'D024EA5C-F1A4-4202-B758-6C23DAE59996'::uuid,
    'EF63CD70-4A7F-424F-9E00-7D0606699056'::uuid,
    '3CE400FF-48BE-43CD-87CB-610E180E24E3'::uuid,
    'A43999B7-1427-4F1A-B366-DF7F7A389ABA'::uuid,
    '9E638C8F-6447-45D9-9137-B24E1047BCE5'::uuid,
    'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'::uuid,
    '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'::uuid,
    'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'::uuid,
    'CC876FF9-D182-498D-8D34-E109ADF56A0E'::uuid,
    'D344C546-4B63-422C-8636-64B29893F2FE'::uuid,
    'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'::uuid,
    'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'::uuid,
    '22E31028-E862-424B-8C10-C167B2C9E304'::uuid,
    'EC59C50D-92BD-4247-80B1-51139BE93D35'::uuid,
    '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'::uuid,
    '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'::uuid,
    'C2F418C4-8239-4486-B036-0BC4EAE4D24E'::uuid,
    'E49F94DA-17AC-428C-8956-C3A760FC71D7'::uuid,
    '2AD377E1-E237-443C-B41B-CE5064361326'::uuid,
    'F2E35E56-323C-4988-89FB-29F512B85AD2'::uuid,
    'B6B98602-B619-42F6-AE10-ECA962693360'::uuid,
    '9D092635-F655-4EB3-B462-85BEDDF6C7E5'::uuid,
    'B090A662-A97A-4748-B109-2FA716C14651'::uuid,
    '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'::uuid,
    '609E4679-D662-4ECD-9C54-722B8ACB1724'::uuid,
    'AAA87268-A880-44BA-AFFE-173A89FC1EEA'::uuid
);

COMMIT;
