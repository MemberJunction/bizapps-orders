-- =============================================================================
-- PostgreSQL counterpart of V202610081700__v5.30.x__PaymentWebhookDelivery.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 29 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202610081700 — PaymentWebhookDelivery: one row per verified gateway delivery
-- (bizapps-orders#474)
-- =============================================================================
-- A verified webhook that Orders decided not to apply (an event kind it does not
-- act on, an intent it did not open, an event with no id) left only a log line.
-- Nothing in the database showed that the event arrived, so monitoring could not
-- see a payment taken outside the checkout, and a duplicate could be detected
-- only against the last event stamped on the intent.
--
-- What this file does:
-- PaymentWebhookDelivery: one row per (provider, gateway event id), written
-- after the signature check and before the response, with what the handler
-- decided and why. A redelivery of the same event updates that row
-- (LastReceivedAt, DeliveryCount, the latest Outcome) rather than adding one.
--
-- ONLY VERIFIED DELIVERIES ARE RECORDED. The route is unauthenticated, so a row
-- for a request whose signature failed would let any caller write to this table.
--
-- ProviderEventID IS NULLABLE: a verified body that could not be read, or that
-- carried no event id, is still recorded (Outcome Rejected). The unique key is
-- filtered to rows that have an id, the same pattern as
-- UQ_PaymentIntent_ProviderEventID.
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."PaymentWebhookDelivery" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "PaymentProviderID" UUID NOT NULL,
 "ProviderEventID" VARCHAR(100) NULL,
 "EventKind" VARCHAR(100) NULL,
 "PaymentIntentID" UUID NULL,
 "ProviderIntentID" VARCHAR(100) NULL,
 "ProviderChargeID" VARCHAR(100) NULL,
 "Outcome" VARCHAR(20) NOT NULL,
 "ReasonCode" VARCHAR(40) NULL,
 "Reason" VARCHAR(1000) NULL,
 "OccurredAt" TIMESTAMPTZ NULL,
 "FirstReceivedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "LastReceivedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 "DeliveryCount" INTEGER NOT NULL DEFAULT 1,
 CONSTRAINT "PK_PaymentWebhookDelivery" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_PaymentWebhookDelivery_PaymentProvider" FOREIGN KEY ("PaymentProviderID")
 REFERENCES __mj_BizAppsOrders."PaymentProvider"("ID"),
 CONSTRAINT "FK_PaymentWebhookDelivery_PaymentIntent" FOREIGN KEY ("PaymentIntentID")
 REFERENCES __mj_BizAppsOrders."PaymentIntent"("ID"),
 CONSTRAINT "CK_PaymentWebhookDelivery_Outcome" CHECK ("Outcome" IN ('Applied','AlreadyApplied','Ignored','Rejected','Failed'))
);

CREATE UNIQUE  INDEX IF NOT EXISTS UQ_PaymentWebhookDelivery_Provider_Event
    ON __mj_BizAppsOrders."PaymentWebhookDelivery" ("PaymentProviderID", "ProviderEventID")
    WHERE "ProviderEventID" IS NOT NULL;

ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.PaymentWebhookDelivery */
ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentProviderID" ON __mj_BizAppsOrders."PaymentWebhookDelivery" ("PaymentProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentIntentID" ON __mj_BizAppsOrders."PaymentWebhookDelivery" ("PaymentIntentID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwPaymentWebhookDeliveries';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwPaymentWebhookDeliveries"
AS SELECT
    p.*,
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsOrdersPaymentIntent_PaymentIntentID"."ProviderIntentID" AS "PaymentIntent"
FROM
    __mj_BizAppsOrders."PaymentWebhookDelivery" AS p
INNER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    p."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentIntent" AS "mjBizAppsOrdersPaymentIntent_PaymentIntentID"
  ON
    p."PaymentIntentID" = "mjBizAppsOrdersPaymentIntent_PaymentIntentID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreatePaymentWebhookDelivery]
--     @ID UUID = NULL,
--     @PaymentProviderID UUID,
--     @ProviderEventID_Clear bit = 0,
--     @ProviderEventI...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdatePaymentWebhookDelivery]
--     @ID UUID,
--     @PaymentProviderID UUID = NULL,
--     @ProviderEventID_Clear bit = 0,
--     @ProviderEventI...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeletePaymentWebhookDelivery]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[PaymentWebhookDelivery]
--     ...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdatePaymentWebhookDelivery
-- ON __mj_BizAppsOrders."PaymentWebhookDelivery"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         "__mj_BizAppsOrders".[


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
         'd344c546-4b63-422c-8636-64b29893f2fe',
         'MJ_BizApps_Orders: Payment Webhook Deliveries',
         'Payment Webhook Deliveries',
         'One row per verified webhook delivery from a payment gateway, with what Orders decided to do with it and why. Written after the signature check; a delivery whose signature failed is not recorded. A redelivery of the same event updates its row.',
         NULL,
         'PaymentWebhookDelivery',
         'vwPaymentWebhookDeliveries',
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

/* SQL generated to add new entity MJ_BizApps_Orders: Payment Webhook Deliveries to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */

INSERT INTO __mj."ApplicationEntity"
                                       ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                       ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'd344c546-4b63-422c-8636-64b29893f2fe', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Webhook Deliveries for role UI */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Webhook Deliveries for role Developer */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Payment Webhook Deliveries for role Integration */

INSERT INTO __mj."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM __mj."EntityPermission"
                WHERE "EntityID" = CAST('d344c546-4b63-422c-8636-64b29893f2fe' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."PaymentWebhookDelivery" */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders."PaymentWebhookDelivery" */
UPDATE __mj_BizAppsOrders."PaymentWebhookDelivery" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsOrders.PaymentWebhookDelivery */
ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders."PaymentWebhookDelivery" */
UPDATE __mj_BizAppsOrders."PaymentWebhookDelivery" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsOrders.PaymentWebhookDelivery */
ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsOrders."PaymentWebhookDelivery"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'af5a63bc-87b6-4aee-9471-f727f548853d' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'ID')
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
        'af5a63bc-87b6-4aee-9471-f727f548853d',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6ff0cc5d-1b79-4743-becb-93e5f2126863' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'PaymentProviderID')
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
        '6ff0cc5d-1b79-4743-becb-93e5f2126863',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'PaymentProviderID',
        'Payment Provider ID',
        'The configured payment provider whose webhook endpoint received the delivery.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c664d31a-9723-4653-b271-9dd4403952e3' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'ProviderEventID')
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
        'c664d31a-9723-4653-b271-9dd4403952e3',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'ProviderEventID',
        'Provider Event ID',
        'The gateway''s own event id (for Stripe, evt_...). Unique per provider. Null only when the verified body could not be read or carried no id.',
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
        TRUE,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '0f7bf1cf-58aa-485c-98fa-707ee4b1afb9' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'EventKind')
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
        '0f7bf1cf-58aa-485c-98fa-707ee4b1afb9',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'EventKind',
        'Event Kind',
        'The gateway''s event type, unmapped (for example payment_intent.succeeded or charge.refunded).',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '97f4bafa-ec6d-4fe5-a330-80b098d3998c' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'PaymentIntentID')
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
        '97f4bafa-ec6d-4fe5-a330-80b098d3998c',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'PaymentIntentID',
        'Payment Intent ID',
        'The payment intent Orders opened that this event is about. Null when the event names an intent Orders did not open, or no intent at all.',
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
        '7D7C4D5F-E410-4803-9762-A060C536C098',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '26bfeade-1d14-4411-82e9-04c262636dee' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'ProviderIntentID')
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
        '26bfeade-1d14-4411-82e9-04c262636dee',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'ProviderIntentID',
        'Provider Intent ID',
        'The gateway''s intent id as the event reported it (for Stripe, pi_...), kept even when Orders has no intent with that id.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '015b302f-0ddc-48be-b3d6-b9485c0c20d5' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'ProviderChargeID')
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
        '015b302f-0ddc-48be-b3d6-b9485c0c20d5',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'ProviderChargeID',
        'Provider Charge ID',
        'The gateway''s charge id as the event reported it (for Stripe, ch_... or py_...), when it named one.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '64af75f2-8846-4f4b-91e6-06a1cdfc53da' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'Outcome')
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
        '64af75f2-8846-4f4b-91e6-06a1cdfc53da',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'Outcome',
        'Outcome',
        'What Orders did with the latest delivery of this event. Applied: recorded against the intent. AlreadyApplied: a repeat or out-of-order event, answered without changing anything. Ignored: an event kind Orders does not act on, or an intent it did not open. Rejected: verified but unreadable or without an id. Failed: Orders could not record a valid event and asked the gateway to retry.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'cfa0be17-7c09-497b-bba0-c7c86293d7fc' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'ReasonCode')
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
        'cfa0be17-7c09-497b-bba0-c7c86293d7fc',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'ReasonCode',
        'Reason Code',
        'Short machine-readable reason for the outcome, for filtering: kind_not_handled, unknown_intent, no_event_id, unreadable, duplicate, out_of_order, apply_failed. Null when the event was applied.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'e6076320-5994-45cf-b197-1658c2e41281' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'Reason')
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
        'e6076320-5994-45cf-b197-1658c2e41281',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'Reason',
        'Reason',
        'The reason for the outcome, in words.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'bf67bc17-70a7-423b-ac3d-f146f6156af5' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'OccurredAt')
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
        'bf67bc17-70a7-423b-ac3d-f146f6156af5',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'OccurredAt',
        'Occurred At',
        'When the gateway says the event happened (Stripe''s created time). Null when the event did not say.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '51e65a25-0a7c-412c-9f47-502d6359a289' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'FirstReceivedAt')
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
        '51e65a25-0a7c-412c-9f47-502d6359a289',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'FirstReceivedAt',
        'First Received At',
        'When Orders first received this event.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'c8418ec5-3f3c-44dd-9e53-704fc023c956' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'LastReceivedAt')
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
        'c8418ec5-3f3c-44dd-9e53-704fc023c956',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'LastReceivedAt',
        'Last Received At',
        'When Orders last received this event. Differs from FirstReceivedAt when the gateway redelivered it.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '9e214ab9-331f-4bd1-bb7d-62e578405763' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'DeliveryCount')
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
        '9e214ab9-331f-4bd1-bb7d-62e578405763',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'DeliveryCount',
        'Delivery Count',
        'How many times the gateway delivered this event.',
        'INTEGER',
        4,
        10,
        0,
        FALSE,
        '(1)',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'd9971b6a-fd45-456f-afe8-815f2fb1001c' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = '__mj_CreatedAt')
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
        'd9971b6a-fd45-456f-afe8-815f2fb1001c',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'ab5b1023-eb4c-4a9e-a1a3-2466df680f18' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = '__mj_UpdatedAt')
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
        'ab5b1023-eb4c-4a9e-a1a3-2466df680f18',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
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
                                       ('8656c644-ab00-45e7-8c50-39907fd36e74', '64AF75F2-8846-4F4B-91E6-06A1CDFC53DA', 1, 'AlreadyApplied', 'AlreadyApplied', NOW(), NOW());

/* SQL text to insert entity field value with ID 9baa6a9e-5d9d-4c3a-a522-495910ecc7b6 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('9baa6a9e-5d9d-4c3a-a522-495910ecc7b6', '64AF75F2-8846-4F4B-91E6-06A1CDFC53DA', 2, 'Applied', 'Applied', NOW(), NOW());

/* SQL text to insert entity field value with ID 2c6f41b0-048a-4f2c-b049-afd6f09d649b */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('2c6f41b0-048a-4f2c-b049-afd6f09d649b', '64AF75F2-8846-4F4B-91E6-06A1CDFC53DA', 3, 'Failed', 'Failed', NOW(), NOW());

/* SQL text to insert entity field value with ID 3a33c4dd-c6d5-4a51-9ab6-bc16454efada */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('3a33c4dd-c6d5-4a51-9ab6-bc16454efada', '64AF75F2-8846-4F4B-91E6-06A1CDFC53DA', 4, 'Ignored', 'Ignored', NOW(), NOW());

/* SQL text to insert entity field value with ID cd1b41e7-bb2c-4181-ba06-4e6a56c7bd55 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('cd1b41e7-bb2c-4181-ba06-4e6a56c7bd55', '64AF75F2-8846-4F4B-91E6-06A1CDFC53DA', 5, 'Rejected', 'Rejected', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 64AF75F2-8846-4F4B-91E6-06A1CDFC53DA */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='64AF75F2-8846-4F4B-91E6-06A1CDFC53DA';


/* Create Entity Relationship: MJ_BizApps_Orders: Payment Intents -> MJ_BizApps_Orders: Payment Webhook Deliveries (One To Many via PaymentIntentID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '0b1cc7c6-ce07-438e-bab4-b1acc4d3717e'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('0b1cc7c6-ce07-438e-bab4-b1acc4d3717e', '7D7C4D5F-E410-4803-9762-A060C536C098', 'D344C546-4B63-422C-8636-64B29893F2FE', 'PaymentIntentID', 'One To Many', TRUE, TRUE, 3, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '9e6f9517-7ab1-438e-8165-2110c69fdf6d'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('9e6f9517-7ab1-438e-8165-2110c69fdf6d', 'FDC49E63-B229-40BB-9ABC-F384D7750123', 'D344C546-4B63-422C-8636-64B29893F2FE', 'PaymentProviderID', 'One To Many', TRUE, TRUE, 9, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'f4adfc7f-6546-4be1-9218-06d3be50dcf8' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'PaymentProvider')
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
        'f4adfc7f-6546-4be1-9218-06d3be50dcf8',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'b540cbd8-2a10-45a2-98a5-3834b75dba44' OR ("EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE' AND "Name" = 'PaymentIntent')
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
        'b540cbd8-2a10-45a2-98a5-3834b75dba44',
        'D344C546-4B63-422C-8636-64B29893F2FE', -- "Entity": "MJ_BizApps_Orders": "Payment" "Webhook" "Deliveries"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'),
        'PaymentIntent',
        'Payment Intent',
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

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentWebhookDeliveries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Payment Webhook Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Webhook Deliveries
-- Item: Permissions for vwPaymentWebhookDeliveries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentWebhookDeliveries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Payment Webhook Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Webhook Deliveries
-- Item: spCreatePaymentWebhookDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR PaymentWebhookDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Payment Webhook Deliveries */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Payment Webhook Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Webhook Deliveries
-- Item: spUpdatePaymentWebhookDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR PaymentWebhookDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Payment Webhook Deliveries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Webhook Deliveries
-- Item: spDeletePaymentWebhookDelivery
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR PaymentWebhookDelivery
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Payment Webhook Deliveries */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentWebhookDelivery" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 2 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON TABLE __mj_BizAppsOrders."PaymentWebhookDelivery" IS 'One row per verified webhook delivery from a payment gateway, with what Orders decided to do with it and why. Written after the signature check; a delivery whose signature failed is not recorded. A redelivery of the same event updates its row.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."PaymentProviderID" IS 'The configured payment provider whose webhook endpoint received the delivery.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."ProviderEventID" IS 'The gateway''s own event id (for Stripe, evt_...). Unique per provider. Null only when the verified body could not be read or carried no id.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."EventKind" IS 'The gateway''s event type, unmapped (for example payment_intent.succeeded or charge.refunded).';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."PaymentIntentID" IS 'The payment intent Orders opened that this event is about. Null when the event names an intent Orders did not open, or no intent at all.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."ProviderIntentID" IS 'The gateway''s intent id as the event reported it (for Stripe, pi_...), kept even when Orders has no intent with that id.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."ProviderChargeID" IS 'The gateway''s charge id as the event reported it (for Stripe, ch_... or py_...), when it named one.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."Outcome" IS 'What Orders did with the latest delivery of this event. Applied: recorded against the intent. AlreadyApplied: a repeat or out-of-order event, answered without changing anything. Ignored: an event kind Orders does not act on, or an intent it did not open. Rejected: verified but unreadable or without an id. Failed: Orders could not record a valid event and asked the gateway to retry.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."ReasonCode" IS 'Short machine-readable reason for the outcome, for filtering: kind_not_handled, unknown_intent, no_event_id, unreadable, duplicate, out_of_order, apply_failed. Null when the event was applied.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."Reason" IS 'The reason for the outcome, in words.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."OccurredAt" IS 'When the gateway says the event happened (Stripe''s created time). Null when the event did not say.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."FirstReceivedAt" IS 'When Orders first received this event.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."LastReceivedAt" IS 'When Orders last received this event. Differs from FirstReceivedAt when the gateway redelivered it.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentWebhookDelivery"."DeliveryCount" IS 'How many times the gateway delivered this event.';


-- ===================== Other =====================

-- =============================================================================
--
--   CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE (do not hand-edit)
--
--   Produced by MJ CodeGen 6.1.5 (this repo's CLI) against a database built from
--   migrations alone, with the hand-authored DDL above applied. Contains the new
--   MJ_BizApps_Orders: Payment Webhook Deliveries entity: metadata, fields, the
--   Outcome value list, relationships from Payment Intents and Payment
--   Providers, permissions, view, CRUD procs and FK indexes.
--
--   Left out, because this change does not touch them: the run's rebuild of the
--   Order Headers view and procs, and value-list rows for External
--   Invoices.Status, External Payments.Disposition and Event Order
--   Lines.AttendanceStatus.
--
--   Run without an AI key, so no AI-chosen DefaultInView flags or field
--   categories were written for the new entity.
--
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Payment Webhook Deliveries */

/* SQL text to insert 16 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Payment Webhook Deliveries */
