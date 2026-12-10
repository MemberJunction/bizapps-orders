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
