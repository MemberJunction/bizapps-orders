-- =============================================================================
-- PostgreSQL counterpart of V202609291001__v5.20.0__ExternalInvoice.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 64 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- ExternalInvoice and ExternalCustomer — the Bill.com invoice and customer mapping.
--
-- golive #146 says the integration "must keep its own authoritative invoice↔order mapping and must
-- not rely on ExternalDocumentNumber". This is that mapping. One row per billing unit per attempt:
-- (PaymentProviderID, OrderHeaderID, CompanyID, OrderHeaderPaymentScheduleID | NULL)
-- where the provider row names the rail and the company, and the schedule row is NULL for an order
-- billed as a whole. The row is written BEFORE the rail is called (Status = 'Sending') so a crash
-- between the rail's create and our commit leaves a visible claim rather than an orphaned invoice,
-- and the filtered unique index UQ_ExternalInvoice_LiveUnit is what makes a second send of the same
-- unit fail here instead of at Bill.com (design §5.1 step 7, §7).
--
-- The schedule row's ExternalSystem / ExternalInvoiceRef / SentAt (V202609211200, PR #220) are ALSO
-- written, as the #239/#242 contract promises; this table is the authoritative home because a
-- schedule-less order has no row there, and because a cancelled invoice must survive as history
-- (design D-B2). This file sorts after V202609211200, so the FK to OrderHeaderPaymentSchedule is plain.
--
-- Plain DDL, GO-separated, one sp_addextendedproperty per description — the shape of #219/#220 as
-- Amith asked; migrations run once in order, and a cursor would break the PostgreSQL conversion.
-- No __mj_CreatedAt/__mj_UpdatedAt, no FK indexes — CodeGen owns both.
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."ExternalInvoice" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentProviderID" UUID NOT NULL,
 "OrderHeaderID" UUID NOT NULL,
 "CompanyID" UUID NOT NULL,
 "OrderHeaderPaymentScheduleID" UUID NULL,
 "DocumentNumber" VARCHAR(40) NOT NULL,
 "Amount" DECIMAL(18,2) NOT NULL,
 "DueDate" DATE NULL,
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Sending',
 "ExternalCustomerRef" VARCHAR(100) NULL,
 "ExternalInvoiceRef" VARCHAR(100) NULL,
 "ExternalTotal" DECIMAL(18,2) NULL,
 "ExternalDueAmount" DECIMAL(18,2) NULL,
 "ExternalStatus" VARCHAR(40) NULL,
 "SentAt" TIMESTAMPTZ NULL,
 "CanceledAt" TIMESTAMPTZ NULL,
 "CancelReason" VARCHAR(500) NULL,
 "LastSyncedAt" TIMESTAMPTZ NULL,
 "LastError" TEXT NULL,
 "IssuedByUserID" UUID NULL,
 -- SQL Server cannot index an expression, so the unit key for the live-unit index is persisted.
 "UnitScheduleKey" UUID GENERATED ALWAYS AS (COALESCE("OrderHeaderPaymentScheduleID", CAST('00000000-0000-0000-0000-000000000000' AS UUID))) STORED,
 CONSTRAINT "PK_ExternalInvoice" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_ExternalInvoice_PaymentProvider" FOREIGN KEY ("PaymentProviderID") REFERENCES __mj_BizAppsOrders."PaymentProvider"("ID"),
 CONSTRAINT "FK_ExternalInvoice_OrderHeader" FOREIGN KEY ("OrderHeaderID") REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
 CONSTRAINT "FK_ExternalInvoice_Company" FOREIGN KEY ("CompanyID") REFERENCES __mj."Company"("ID"),
 CONSTRAINT "FK_ExternalInvoice_OrderHeaderPaymentSchedule" FOREIGN KEY ("OrderHeaderPaymentScheduleID") REFERENCES __mj_BizAppsOrders."OrderHeaderPaymentSchedule"("ID"),
 CONSTRAINT "FK_ExternalInvoice_IssuedByUser" FOREIGN KEY ("IssuedByUserID") REFERENCES __mj."User"("ID"),
 CONSTRAINT "CK_ExternalInvoice_Status" CHECK ("Status" IN ('Sending', 'Sent', 'Canceled', 'Failed')),
 CONSTRAINT "CK_ExternalInvoice_Amount" CHECK ("Amount" > 0),
 -- A Sent row always knows what the customer holds and when it was sent.
 CONSTRAINT "CK_ExternalInvoice_SentHasRef" CHECK ("Status" <> 'Sent' OR ("ExternalInvoiceRef" IS NOT NULL AND "SentAt" IS NOT NULL))
);

-- One rail invoice id maps to one row per provider.
CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_ExternalInvoice_Ref"
    ON __mj_BizAppsOrders."ExternalInvoice" ("PaymentProviderID", "ExternalInvoiceRef")
    WHERE "ExternalInvoiceRef" IS NOT NULL;

-- At most one live (Sending/Sent) invoice per unit per rail: the D19 idempotency guard for issuance.
CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_ExternalInvoice_LiveUnit"
    ON __mj_BizAppsOrders."ExternalInvoice" ("PaymentProviderID", "OrderHeaderID", "CompanyID", "UnitScheduleKey")
    WHERE "Status" IN ('Sending', 'Sent');

CREATE TABLE __mj_BizAppsOrders."ExternalCustomer" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentProviderID" UUID NOT NULL,
 "BillToOrganizationID" UUID NULL,
 "BillToPersonID" UUID NULL,
 "ExternalCustomerRef" VARCHAR(100) NOT NULL,
 "LastSyncedAt" TIMESTAMPTZ NULL,
 CONSTRAINT "PK_ExternalCustomer" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_ExternalCustomer_PaymentProvider" FOREIGN KEY ("PaymentProviderID") REFERENCES __mj_BizAppsOrders."PaymentProvider"("ID"),
 CONSTRAINT "FK_ExternalCustomer_Organization" FOREIGN KEY ("BillToOrganizationID") REFERENCES __mj_BizAppsCommon."Organization"("ID"),
 CONSTRAINT "FK_ExternalCustomer_Person" FOREIGN KEY ("BillToPersonID") REFERENCES __mj_BizAppsCommon."Person"("ID"),
 -- Exactly one party.
 CONSTRAINT "CK_ExternalCustomer_OneParty" CHECK (("BillToOrganizationID" IS NULL AND "BillToPersonID" IS NOT NULL) OR ("BillToOrganizationID" IS NOT NULL AND "BillToPersonID" IS NULL)),
 CONSTRAINT "UQ_ExternalCustomer_Ref" UNIQUE ("PaymentProviderID", "ExternalCustomerRef")
);

CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_ExternalCustomer_Org"
    ON __mj_BizAppsOrders."ExternalCustomer" ("PaymentProviderID", "BillToOrganizationID")
    WHERE "BillToOrganizationID" IS NOT NULL;

CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_ExternalCustomer_Person"
    ON __mj_BizAppsOrders."ExternalCustomer" ("PaymentProviderID", "BillToPersonID")
    WHERE "BillToPersonID" IS NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalInvoice"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalInvoice */
ALTER TABLE __mj_BizAppsOrders."ExternalInvoice"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.ExternalCustomer */
ALTER TABLE __mj_BizAppsOrders."ExternalCustomer"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalCustomer */
ALTER TABLE __mj_BizAppsOrders."ExternalCustomer"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalCustomer_PaymentProviderID" ON __mj_BizAppsOrders."ExternalCustomer" ("PaymentProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToOrganizationID" ON __mj_BizAppsOrders."ExternalCustomer" ("BillToOrganizationID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToPersonID" ON __mj_BizAppsOrders."ExternalCustomer" ("BillToPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalInvoice_PaymentProviderID" ON __mj_BizAppsOrders."ExternalInvoice" ("PaymentProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderID" ON __mj_BizAppsOrders."ExternalInvoice" ("OrderHeaderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalInvoice_CompanyID" ON __mj_BizAppsOrders."ExternalInvoice" ("CompanyID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderPaymentScheduleID" ON __mj_BizAppsOrders."ExternalInvoice" ("OrderHeaderPaymentScheduleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_ExternalInvoice_IssuedByUserID" ON __mj_BizAppsOrders."ExternalInvoice" ("IssuedByUserID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwExternalCustomers';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwExternalCustomers"
AS SELECT
    e.*,
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsCommonOrganization_BillToOrganizationID"."Name" AS "BillToOrganization",
    "mjBizAppsCommonPerson_BillToPersonID"."DisplayName" AS "BillToPerson"
FROM
    __mj_BizAppsOrders."ExternalCustomer" AS e
INNER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    e."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_BillToOrganizationID"
  ON
    e."BillToOrganizationID" = "mjBizAppsCommonOrganization_BillToOrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BillToPersonID"
  ON
    e."BillToPersonID" = "mjBizAppsCommonPerson_BillToPersonID"."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwExternalInvoices';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwExternalInvoices"
AS SELECT
    e.*,
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsOrdersOrderHeader_OrderHeaderID"."OrderNumber" AS "OrderHeader",
    "MJCompany_CompanyID"."Name" AS "Company",
    "MJUser_IssuedByUserID"."Name" AS "IssuedByUser"
FROM
    __mj_BizAppsOrders."ExternalInvoice" AS e
INNER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    e."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
INNER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_OrderHeaderID"
  ON
    e."OrderHeaderID" = "mjBizAppsOrdersOrderHeader_OrderHeaderID"."ID"
INNER JOIN
    __mj."Company" AS "MJCompany_CompanyID"
  ON
    e."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj."User" AS "MJUser_IssuedByUserID"
  ON
    e."IssuedByUserID" = "MJUser_IssuedByUserID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateExternalCustomer]
--     @ID UUID = NULL,
--     @PaymentProviderID UUID,
--     @BillToOrganizationID_Clear bit = 0,
--     @BillToOrganizat...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateExternalCustomer]
--     @ID UUID,
--     @PaymentProviderID UUID = NULL,
--     @BillToOrganizationID_Clear bit = 0,
--     @BillToOrganizat...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteExternalCustomer]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[ExternalCustomer]
--     WHERE
--       ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateExternalInvoice]
--     @ID UUID = NULL,
--     @PaymentProviderID UUID,
--     @OrderHeaderID UUID,
--     @CompanyID uniqueiden...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateExternalInvoice]
--     @ID UUID,
--     @PaymentProviderID UUID = NULL,
--     @OrderHeaderID UUID = NULL,
--     @CompanyID uni...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteExternalInvoice]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[ExternalInvoice]
--     WHERE
--         ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateExternalCustomer
-- ON __mj_BizAppsOrders."ExternalCustomer"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."ExternalCust

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdateExternalInvoice
-- ON __mj_BizAppsOrders."ExternalInvoice"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[ExternalInvoic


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
         '9915a9e7-6bc6-4518-baea-206b18c86622',
         'MJ_BizApps_Orders: External Invoices',
         'External Invoices',
         'One attempt to place a billing unit — (order, selling company, instalment or none) — on an external AR rail such as Bill.com. Written as Sending before the rail is called, then Sent with the rail''s invoice id, or Failed with the reason, or Canceled. The authoritative invoice-to-order mapping the payment poller matches on; never matched by ExternalDocumentNumber.',
         NULL,
         'ExternalInvoice',
         'vwExternalInvoices',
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

/* SQL generated to add new entity MJ_BizApps_Orders: External Invoices to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '9915a9e7-6bc6-4518-baea-206b18c86622', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Invoices for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9915a9e7-6bc6-4518-baea-206b18c86622', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Invoices for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9915a9e7-6bc6-4518-baea-206b18c86622', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Invoices for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('9915a9e7-6bc6-4518-baea-206b18c86622', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to create new entity MJ_BizApps_Orders: External Customers */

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
         '6f739dcd-46e0-44a1-9a94-51e4e6e849ff',
         'MJ_BizApps_Orders: External Customers',
         'External Customers',
         'A bill-to party''s customer record on an external AR rail, per provider row (a Bill.com organisation is per company). Exactly one of BillToOrganizationID / BillToPersonID.',
         NULL,
         'ExternalCustomer',
         'vwExternalCustomers',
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

/* SQL generated to add new entity MJ_BizApps_Orders: External Customers to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '6f739dcd-46e0-44a1-9a94-51e4e6e849ff', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Customers for role UI */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('6f739dcd-46e0-44a1-9a94-51e4e6e849ff', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Customers for role Developer */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('6f739dcd-46e0-44a1-9a94-51e4e6e849ff', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: External Customers for role Integration */

INSERT INTO __mj."EntityPermission"
                                                   ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                                   ('6f739dcd-46e0-44a1-9a94-51e4e6e849ff', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."ExternalInvoice" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."ExternalInvoice" */
UPDATE __mj_BizAppsOrders."ExternalInvoice" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.ExternalInvoice */
ALTER TABLE __mj_BizAppsOrders."ExternalInvoice" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalInvoice"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."ExternalInvoice" */
UPDATE __mj_BizAppsOrders."ExternalInvoice" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalInvoice */
ALTER TABLE __mj_BizAppsOrders."ExternalInvoice" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalInvoice"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."ExternalCustomer" */
UPDATE __mj_BizAppsOrders."ExternalCustomer" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.ExternalCustomer */
ALTER TABLE __mj_BizAppsOrders."ExternalCustomer" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalCustomer"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."ExternalCustomer" */
UPDATE __mj_BizAppsOrders."ExternalCustomer" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.ExternalCustomer */
ALTER TABLE __mj_BizAppsOrders."ExternalCustomer" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."ExternalCustomer"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ce276fdd-52e5-4815-9276-f3a04ab9f00b' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ID')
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
        'ce276fdd-52e5-4815-9276-f3a04ab9f00b',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9e809314-31b4-4cbc-aa9d-9f0d0124df2f' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'PaymentProviderID')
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
        '9e809314-31b4-4cbc-aa9d-9f0d0124df2f',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'PaymentProviderID',
        'Payment Provider ID',
        'The provider row that names the rail and the company whose Bill.com organisation this invoice lives in.',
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
        'FDC49E63-B229-40BB-9ABC-F384D7750123',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5fc63d77-4729-442d-ad25-90d14a7d1391' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'OrderHeaderID')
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
        '5fc63d77-4729-442d-ad25-90d14a7d1391',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'OrderHeaderID',
        'Order Header ID',
        'The order this unit bills.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6f96fd6f-a78c-4737-9cda-4ee4477f8401' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'CompanyID')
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
        '6f96fd6f-a78c-4737-9cda-4ee4477f8401',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'CompanyID',
        'Company ID',
        'The selling company of the DOCUMENT (one per company on a split order), not necessarily the order header''s company.',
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
        'D4238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1621d258-49c4-4858-bd6a-02922e68a0bb' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'OrderHeaderPaymentScheduleID')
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
        '1621d258-49c4-4858-bd6a-02922e68a0bb',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'OrderHeaderPaymentScheduleID',
        'Order Header Payment Schedule ID',
        'The instalment this unit is, when the order is billed on a schedule. NULL for an order billed as a whole.',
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
        'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '024c4a3e-67e5-466b-9878-0f8b5edc9210' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'DocumentNumber')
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
        '024c4a3e-67e5-466b-9878-0f8b5edc9210',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'DocumentNumber',
        'Document Number',
        'Our frozen document number, sent as the rail''s invoice number: ORD-1234, ORD-1234-2, ORD-1234-B2.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f781673f-148c-4e2f-a922-e0df531f46fa' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'Amount')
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
        'f781673f-148c-4e2f-a922-e0df531f46fa',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'Amount',
        'Amount',
        'What the unit bills, which the rail''s lines must total to the cent.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '71b500ee-e27d-42f6-9680-c556f1c81afe' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'DueDate')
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
        '71b500ee-e27d-42f6-9680-c556f1c81afe',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'DueDate',
        'Due Date',
        'Due date sent to the rail; NULL means on receipt.',
        'date',
        3,
        10,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '04045555-8beb-481c-8e8f-baa92cb0f67a' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'Status')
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
        '04045555-8beb-481c-8e8f-baa92cb0f67a',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'Status',
        'Status',
        'Sending (claim written, rail not yet confirmed), Sent (rail holds it), Canceled (archived on the rail), Failed (rail refused or the total did not tie).',
        'TEXT',
        40,
        0,
        0,
        FALSE,
        'Sending',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '612c2c7f-b1eb-4e94-9078-b1ca309af9aa' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ExternalCustomerRef')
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
        '612c2c7f-b1eb-4e94-9078-b1ca309af9aa',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'ExternalCustomerRef',
        'External Customer Ref',
        'The rail''s customer id the invoice was issued to (Bill.com 0cu…).',
        'TEXT',
        200,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'e182224a-b405-4f47-91d6-969364ca4f9c' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ExternalInvoiceRef')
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
        'e182224a-b405-4f47-91d6-969364ca4f9c',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'ExternalInvoiceRef',
        'External Invoice Ref',
        'The rail''s invoice id (Bill.com 00e…). NULL while Sending or Failed.',
        'TEXT',
        200,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '81415963-a6c5-47ee-9689-10c462ba2c6e' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ExternalTotal')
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
        '81415963-a6c5-47ee-9689-10c462ba2c6e',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'ExternalTotal',
        'External Total',
        'The rail''s total on read-back after create; must equal Amount or the send is failed and the rail invoice archived.',
        'decimal',
        9,
        18,
        2,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '61a74a6f-ba24-4769-a481-e5773d476170' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ExternalDueAmount')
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
        '61a74a6f-ba24-4769-a481-e5773d476170',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'ExternalDueAmount',
        'External Due Amount',
        'The rail''s last-seen amount still due, net of applied and scheduled payments.',
        'decimal',
        9,
        18,
        2,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '469f260a-d91d-45d7-bad8-219183a5cc5d' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'ExternalStatus')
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
        '469f260a-d91d-45d7-bad8-219183a5cc5d',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'ExternalStatus',
        'External Status',
        'The rail''s last-seen invoice status, verbatim.',
        'TEXT',
        80,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6a3d86d4-b963-4cbc-83e8-ce6d99ccd22c' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'SentAt')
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
        '6a3d86d4-b963-4cbc-83e8-ce6d99ccd22c',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'SentAt',
        'Sent At',
        'When the rail confirmed the invoice. The audit fact: unsent is SentAt IS NULL.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a15a8f35-3f1d-46a5-bb76-1e3173979d67' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'CanceledAt')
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
        'a15a8f35-3f1d-46a5-bb76-1e3173979d67',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'CanceledAt',
        'Canceled At',
        'When the rail invoice was archived from here.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4a2be14e-6c87-40ce-a2b1-671f63a11817' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'CancelReason')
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
        '4a2be14e-6c87-40ce-a2b1-671f63a11817',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'CancelReason',
        'Cancel Reason',
        'Why it was cancelled, as typed by the person who did it.',
        'TEXT',
        1000,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1c71a129-63ef-4bf0-acdb-f558109d3af6' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'LastSyncedAt')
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
        '1c71a129-63ef-4bf0-acdb-f558109d3af6',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'LastSyncedAt',
        'Last Synced At',
        'When ExternalTotal/ExternalDueAmount/ExternalStatus were last refreshed from the rail.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'cafff742-284c-4f1f-a255-464e4cdc6a27' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'LastError')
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
        'cafff742-284c-4f1f-a255-464e4cdc6a27',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'LastError',
        'Last Error',
        'The rail''s or our last refusal, for a Failed or stuck Sending row.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7e5cb204-fe7d-4b9e-929f-e78151ad24c0' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'IssuedByUserID')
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
        '7e5cb204-fe7d-4b9e-929f-e78151ad24c0',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'IssuedByUserID',
        'Issued By User ID',
        'Who asked for the send (a person, or the scheduler''s context user).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ff5f3f80-d1c0-4766-a675-97aa2237b4a5' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'UnitScheduleKey')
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
        'ff5f3f80-d1c0-4766-a675-97aa2237b4a5',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'UnitScheduleKey',
        'Unit Schedule Key',
        'Persisted computed: OrderHeaderPaymentScheduleID or the zero GUID, so the live-unit unique index can include a nullable key.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5879fbb6-cbe9-4452-9dc4-4d8528a54bde' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = '__mj_CreatedAt')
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
        '5879fbb6-cbe9-4452-9dc4-4d8528a54bde',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '3a726b9d-abef-43e4-b540-5bbf49875a81' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = '__mj_UpdatedAt')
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
        '3a726b9d-abef-43e4-b540-5bbf49875a81',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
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
       WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0421e11b-407c-4569-adb9-e80dbce7eb2a' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'ID')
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
        '0421e11b-407c-4569-adb9-e80dbce7eb2a',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '4c518b9a-fd9e-4ed2-9601-957c397f15f0' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'PaymentProviderID')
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
        '4c518b9a-fd9e-4ed2-9601-957c397f15f0',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'PaymentProviderID',
        'Payment Provider ID',
        'The provider row (rail + company) this customer record belongs to.',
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
        'FDC49E63-B229-40BB-9ABC-F384D7750123',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ef41cd36-ee22-4f9e-8269-fd84915f7dc0' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'BillToOrganizationID')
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
        'ef41cd36-ee22-4f9e-8269-fd84915f7dc0',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'BillToOrganizationID',
        'Bill To Organization ID',
        'The organisation this rail customer represents, when the bill-to is an organisation.',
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
        'C70448F9-9792-41D7-A82C-784B66429D54',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '10bb21cd-9b64-4967-ba53-1f400ff40bd5' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'BillToPersonID')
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
        '10bb21cd-9b64-4967-ba53-1f400ff40bd5',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'BillToPersonID',
        'Bill To Person ID',
        'The person this rail customer represents, when the bill-to is a person.',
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
        '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c03c2f02-4be7-45c7-87b8-06fd581ddaf8' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'ExternalCustomerRef')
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
        'c03c2f02-4be7-45c7-87b8-06fd581ddaf8',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'ExternalCustomerRef',
        'External Customer Ref',
        'The rail''s customer id (Bill.com 0cu…). Our party id is also sent as the rail''s account number so the link is recoverable from that side.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd8612a81-9a94-4bbd-a361-598d4cb28cc4' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'LastSyncedAt')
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
        'd8612a81-9a94-4bbd-a361-598d4cb28cc4',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'LastSyncedAt',
        'Last Synced At',
        'When the rail customer was last created or refreshed from here.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8e3e42f9-cf4e-406e-95b0-d891eaed1291' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = '__mj_CreatedAt')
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
        '8e3e42f9-cf4e-406e-95b0-d891eaed1291',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '5694acf1-e333-41ca-88b7-268938257676' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = '__mj_UpdatedAt')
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
        '5694acf1-e333-41ca-88b7-268938257676',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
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
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '3b897ec1-b9be-4dfa-9ffd-d97f96b39529'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('3b897ec1-b9be-4dfa-9ffd-d97f96b39529', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '9915A9E7-6BC6-4518-BAEA-206B18C86622', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 13, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '6daf1ef6-7ea9-4580-abeb-8b105afaaf22'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('6daf1ef6-7ea9-4580-abeb-8b105afaaf22', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', '9915A9E7-6BC6-4518-BAEA-206B18C86622', 'CompanyID', 'One To Many', TRUE, TRUE, 34, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'ea7003bd-1cdc-4c2f-b5d2-0afa1e3bb8d2'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ea7003bd-1cdc-4c2f-b5d2-0afa1e3bb8d2', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '9915A9E7-6BC6-4518-BAEA-206B18C86622', 'IssuedByUserID', 'One To Many', TRUE, TRUE, 121, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'd623803d-26f2-4fae-840c-2828f99ce370'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('d623803d-26f2-4fae-840c-2828f99ce370', 'C70448F9-9792-41D7-A82C-784B66429D54', '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', 'BillToOrganizationID', 'One To Many', TRUE, TRUE, 19, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'fee38149-060f-468a-8a9c-1b092bc38ca0'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('fee38149-060f-468a-8a9c-1b092bc38ca0', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', '9915A9E7-6BC6-4518-BAEA-206B18C86622', 'OrderHeaderPaymentScheduleID', 'One To Many', TRUE, TRUE, 2, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '50147e56-5f00-46b3-9367-445f56811bc5'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('50147e56-5f00-46b3-9367-445f56811bc5', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', 'BillToPersonID', 'One To Many', TRUE, TRUE, 27, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = 'e6e456e0-3901-48b5-90e5-8a1278e5e12f'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('e6e456e0-3901-48b5-90e5-8a1278e5e12f', 'FDC49E63-B229-40BB-9ABC-F384D7750123', '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', 'PaymentProviderID', 'One To Many', TRUE, TRUE, 7, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '44aff4c5-41e2-422f-8828-9a7b7f324077'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('44aff4c5-41e2-422f-8828-9a7b7f324077', 'FDC49E63-B229-40BB-9ABC-F384D7750123', '9915A9E7-6BC6-4518-BAEA-206B18C86622', 'PaymentProviderID', 'One To Many', TRUE, TRUE, 8, NOW(), NOW());
    END IF;
END $$;

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1390caee-9e1d-415a-b663-964f6d3020c5' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'PaymentProvider')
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
        '1390caee-9e1d-415a-b663-964f6d3020c5',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'PaymentProvider',
        'Payment Provider',
        NULL,
        'TEXT',
        400,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '74942eff-6fa3-4c69-8400-6860fa2c129d' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'OrderHeader')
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
        '74942eff-6fa3-4c69-8400-6860fa2c129d',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ea7652ed-6b8f-42ec-8e0c-a7fd11335542' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'Company')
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
        'ea7652ed-6b8f-42ec-8e0c-a7fd11335542',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'Company',
        'Company',
        NULL,
        'TEXT',
        100,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'a6207a06-05ac-4ea0-a916-8fd75930ae2f' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'IssuedByUser')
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
        'a6207a06-05ac-4ea0-a916-8fd75930ae2f',
        '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- "Entity": "MJ_BizApps_Orders": "External" "Invoices"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
        'IssuedByUser',
        'Issued By User',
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

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
                AND "Sequence" >= 100000
         );

/* SQL text to insert entity field(s) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2cee7a5e-f99d-4a0f-b40d-b2ed7b500fa3' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'PaymentProvider')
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
        '2cee7a5e-f99d-4a0f-b40d-b2ed7b500fa3',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'PaymentProvider',
        'Payment Provider',
        NULL,
        'TEXT',
        400,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '598290d9-9264-49e0-bcd6-61e68e814ab3' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'BillToOrganization')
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
        '598290d9-9264-49e0-bcd6-61e68e814ab3',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'BillToOrganization',
        'Bill To Organization',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '1466fd5f-da1a-451e-9584-4afb25a35723' OR ("EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF' AND "Name" = 'BillToPerson')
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
        '1466fd5f-da1a-451e-9584-4afb25a35723',
        '6F739DCD-46E0-44A1-9A94-51E4E6E849FF', -- "Entity": "MJ_BizApps_Orders": "External" "Customers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1
        FROM __mj."EntityField"
        WHERE "EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'),
        'BillToPerson',
        'Bill To Person',
        NULL,
        'TEXT',
        402,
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

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalCustomers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: External Customers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Customers
-- Item: Permissions for vwExternalCustomers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalCustomers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: External Customers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Customers
-- Item: spCreateExternalCustomer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ExternalCustomer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: External Customers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: External Customers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Customers
-- Item: spUpdateExternalCustomer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ExternalCustomer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: External Customers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Customers
-- Item: spDeleteExternalCustomer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ExternalCustomer
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: External Customers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalCustomer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Orders: External Invoices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Invoices
-- Item: vwExternalInvoices
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: External Invoices
-----               SCHEMA:      __mj_BizAppsOrders
-----               BASE TABLE:  ExternalInvoice
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalInvoices" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: External Invoices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Invoices
-- Item: Permissions for vwExternalInvoices
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwExternalInvoices" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: External Invoices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Invoices
-- Item: spCreateExternalInvoice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ExternalInvoice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: External Invoices */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: External Invoices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Invoices
-- Item: spUpdateExternalInvoice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ExternalInvoice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: External Invoices */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: External Invoices
-- Item: spDeleteExternalInvoice
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ExternalInvoice
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: External Invoices */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteExternalInvoice" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'One attempt to place a billing unit — (order, selling company, instalment or none) — on an external AR rail such as Bill.com. Written as Sending before the rail is called, then Sent with the rail''s invoice id, or Failed with the reason, or Canceled. The authoritative invoice-to-order mapping the payment poller matches on; never matched by ExternalDocumentNumber.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The provider row that names the rail and the company whose Bill.com organisation this invoice lives in.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'PaymentProviderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The order this unit bills.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'OrderHeaderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The selling company of the DOCUMENT (one per company on a split order), not necessarily the order header''s company.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'CompanyID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The instalment this unit is, when the order is billed on a schedule. NULL for an order billed as a whole.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'OrderHeaderPaymentScheduleID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Our frozen document number, sent as the rail''s invoice number: ORD-1234, ORD-1234-2, ORD-1234-B2.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'DocumentNumber';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'What the unit bills, which the rail''s lines must total to the cent.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'Amount';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Due date sent to the rail; NULL means on receipt.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'DueDate';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Sending (claim written, rail not yet confirmed), Sent (rail holds it), Canceled (archived on the rail), Failed (rail refused or the total did not tie).', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'Status';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s customer id the invoice was issued to (Bill.com 0cu…).', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'ExternalCustomerRef';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s invoice id (Bill.com 00e…). NULL while Sending or Failed.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'ExternalInvoiceRef';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s total on read-back after create; must equal Amount or the send is failed and the rail invoice archived.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'ExternalTotal';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s last-seen amount still due, net of applied and scheduled payments.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'ExternalDueAmount';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s last-seen invoice status, verbatim.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'ExternalStatus';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the rail confirmed the invoice. The audit fact: unsent is SentAt IS NULL.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'SentAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the rail invoice was archived from here.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'CanceledAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Why it was cancelled, as typed by the person who did it.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'CancelReason';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When ExternalTotal/ExternalDueAmount/ExternalStatus were last refreshed from the rail.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'LastSyncedAt';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s or our last refusal, for a Failed or stuck Sending row.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'LastError';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Who asked for the send (a person, or the scheduler''s context user).', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'IssuedByUserID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'Persisted computed: OrderHeaderPaymentScheduleID or the zero GUID, so the live-unit unique index can include a nullable key.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalInvoice', N'COLUMN', N'UnitScheduleKey';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'A bill-to party''s customer record on an external AR rail, per provider row (a Bill.com organisation is per company). Exactly one of BillToOrganizationID / BillToPersonID.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The provider row (rail + company) this customer record belongs to.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer', N'COLUMN', N'PaymentProviderID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The organisation this rail customer represents, when the bill-to is an organisation.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer', N'COLUMN', N'BillToOrganizationID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The person this rail customer represents, when the bill-to is a person.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer', N'COLUMN', N'BillToPersonID';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'The rail''s customer id (Bill.com 0cu…). Our party id is also sent as the rail''s account number so the link is recoverable from that side.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer', N'COLUMN', N'ExternalCustomerRef';

-- Extended property (could not parse)
-- EXEC sp_addextendedproperty N'MS_Description', N'When the rail customer was last created or refreshed from here.', N'SCHEMA', N'__mj_BizAppsOrders', N'TABLE', N'ExternalCustomer', N'COLUMN', N'LastSyncedAt';


-- ===================== Other =====================

-- -----------------------------------------------------------------------------
-- Descriptions
-- -----------------------------------------------------------------------------

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL for the External Invoices and External Customers entities, their fields, relationships,
-- base views, CRUD procedures and permissions. Produced by MJ CodeGen 6.1 against
-- MJ_BizAppsSales_QA on 2026-09-21 and carved to this migration's objects (the same run also
-- regenerated Event Products / Order Lines objects from unrelated drift; those are not here).
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: External Invoices */

/* spUpdate Permissions for MJ_BizApps_Orders: External Customers */

/* spUpdate Permissions for MJ_BizApps_Orders: External Invoices */
