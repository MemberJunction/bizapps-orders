-- =============================================================================
-- PostgreSQL counterpart of V202609250910__v5.18.0__EntitlementGrant_Payment_Gating.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 22 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

ALTER TABLE __mj_BizAppsOrders."EntitlementGrant"
    ADD COLUMN IF NOT EXISTS "GrantTimingApplied" VARCHAR(20) NULL,
    ADD COLUMN IF NOT EXISTS "SuspendedAt" TIMESTAMPTZ NULL,
    ADD COLUMN IF NOT EXISTS "SuspensionReason" VARCHAR(20) NULL,
    ADD CONSTRAINT "CK_EntitlementGrant_GrantTimingApplied" CHECK ("GrantTimingApplied" IS NULL OR "GrantTimingApplied" IN ('OnConfirm','OnPaidInFull','OnFirstPayment','OnActivation')),
    ADD CONSTRAINT "CK_EntitlementGrant_SuspensionReason" CHECK ("SuspensionReason" IS NULL OR "SuspensionReason" IN ('AwaitingPayment','PastDue','AwaitingActivation')),
    ADD CONSTRAINT "CK_EntitlementGrant_Suspension" CHECK ("Status" <> 'Active' OR ("SuspendedAt" IS NULL AND "SuspensionReason" IS NULL));

-- The pairing CHECK is added after the backfill, since existing reversals carry no source until then.
ALTER TABLE __mj_BizAppsOrders."PaymentHeader"
 ADD COLUMN IF NOT EXISTS "ReversalSource" VARCHAR(20) NULL,
 ADD CONSTRAINT "CK_PaymentHeader_ReversalSource" CHECK ("ReversalSource" IS NULL OR "ReversalSource" IN ('Refund','BankReturn')) NOT VALID;


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwEntitlementGrants';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwEntitlementGrants"
AS SELECT
    e.*,
    "mjBizAppsOrdersProductEntitlement_ProductEntitlementID"."Name" AS "ProductEntitlement",
    "mjBizAppsOrdersSubscription_SubscriptionID"."SubscriptionNumber" AS "Subscription",
    "mjBizAppsCommonPerson_BeneficiaryPersonID"."DisplayName" AS "BeneficiaryPerson",
    "mjBizAppsCommonOrganization_BeneficiaryOrganizationID"."Name" AS "BeneficiaryOrganization"
FROM
    __mj_BizAppsOrders."EntitlementGrant" AS e
INNER JOIN
    __mj_BizAppsOrders."ProductEntitlement" AS "mjBizAppsOrdersProductEntitlement_ProductEntitlementID"
  ON
    e."ProductEntitlementID" = "mjBizAppsOrdersProductEntitlement_ProductEntitlementID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."Subscription" AS "mjBizAppsOrdersSubscription_SubscriptionID"
  ON
    e."SubscriptionID" = "mjBizAppsOrdersSubscription_SubscriptionID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BeneficiaryPersonID"
  ON
    e."BeneficiaryPersonID" = "mjBizAppsCommonPerson_BeneficiaryPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_BeneficiaryOrganizationID"
  ON
    e."BeneficiaryOrganizationID" = "mjBizAppsCommonOrganization_BeneficiaryOrganizationID"."ID"$vsql$;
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
  v_target_name CONSTANT TEXT := 'vwPaymentHeaders';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwPaymentHeaders"
AS SELECT
    p.*,
    "MJCompany_ReceivingCompanyID"."Name" AS "ReceivingCompany",
    "mjBizAppsCommonPerson_BillToPersonID"."DisplayName" AS "BillToPerson",
    "mjBizAppsCommonOrganization_BillToOrganizationID"."Name" AS "BillToOrganization",
    "mjBizAppsOrdersPaymentType_PaymentTypeID"."Name" AS "PaymentType",
    "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."Name" AS "PaymentProvider",
    "mjBizAppsOrdersPaymentIntent_PaymentIntentID"."ProviderIntentID" AS "PaymentIntent",
    "mjBizAppsOrdersPaymentDetail_PaymentDetailID"."Last4" AS "PaymentDetail",
    "mjBizAppsOrdersPaymentHeader_ReversesPaymentHeaderID"."PaymentNumber" AS "ReversesPaymentHeader",
    "mjBizAppsAccountingJournalEntry_JournalEntryID"."EntryNumber" AS "JournalEntry"
FROM
    __mj_BizAppsOrders."PaymentHeader" AS p
INNER JOIN
    __mj."Company" AS "MJCompany_ReceivingCompanyID"
  ON
    p."ReceivingCompanyID" = "MJCompany_ReceivingCompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BillToPersonID"
  ON
    p."BillToPersonID" = "mjBizAppsCommonPerson_BillToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_BillToOrganizationID"
  ON
    p."BillToOrganizationID" = "mjBizAppsCommonOrganization_BillToOrganizationID"."ID"
INNER JOIN
    __mj_BizAppsOrders."PaymentType" AS "mjBizAppsOrdersPaymentType_PaymentTypeID"
  ON
    p."PaymentTypeID" = "mjBizAppsOrdersPaymentType_PaymentTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentProvider" AS "mjBizAppsOrdersPaymentProvider_PaymentProviderID"
  ON
    p."PaymentProviderID" = "mjBizAppsOrdersPaymentProvider_PaymentProviderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentIntent" AS "mjBizAppsOrdersPaymentIntent_PaymentIntentID"
  ON
    p."PaymentIntentID" = "mjBizAppsOrdersPaymentIntent_PaymentIntentID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentDetail" AS "mjBizAppsOrdersPaymentDetail_PaymentDetailID"
  ON
    p."PaymentDetailID" = "mjBizAppsOrdersPaymentDetail_PaymentDetailID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentHeader" AS "mjBizAppsOrdersPaymentHeader_ReversesPaymentHeaderID"
  ON
    p."ReversesPaymentHeaderID" = "mjBizAppsOrdersPaymentHeader_ReversesPaymentHeaderID"."ID"
LEFT OUTER JOIN
    __mj_bizappsaccounting."JournalEntry" AS "mjBizAppsAccountingJournalEntry_JournalEntryID"
  ON
    p."JournalEntryID" = "mjBizAppsAccountingJournalEntry_JournalEntryID"."ID"$vsql$;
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
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateEntitlementGrant]
--     @ID UUID = NULL,
--     @ProductEntitlementID UUID,
--     @OrderLineID_Clear bit = 0,
--     @OrderLineID uniqueide...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateEntitlementGrant]
--     @ID UUID,
--     @ProductEntitlementID UUID = NULL,
--     @OrderLineID_Clear bit = 0,
--     @OrderLineID uniqueide...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteEntitlementGrant]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[EntitlementGrant]
--     WHERE
--       ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreatePaymentHeader]
--     @ID UUID = NULL,
--     @PaymentNumber VARCHAR(40),
--     @ReceivingCompanyID UUID,
--     @BillToPersonID_Clear bit ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdatePaymentHeader]
--     @ID UUID,
--     @PaymentNumber VARCHAR(40) = NULL,
--     @ReceivingCompanyID UUID = NULL,
--     @BillToPersonID_Cle...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeletePaymentHeader]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[PaymentHeader]
--     WHERE
--         [ID]...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateEntitlementGrant
-- ON __mj_BizAppsOrders."EntitlementGrant"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."EntitlementG

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders".trgUpdatePaymentHeader
-- ON __mj_BizAppsOrders."PaymentHeader"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         __mj_BizAppsOrders."PaymentHeader"
   


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

UPDATE __mj_BizAppsOrders."PaymentHeader"
SET "ReversalSource" = CASE WHEN "Description" LIKE 'Return of %' THEN 'BankReturn' ELSE 'Refund' END
WHERE "ReversesPaymentHeaderID" IS NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'bdb7b969-a58a-4273-931d-9bd37ac0693e' OR ("EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5' AND "Name" = 'GrantTimingApplied')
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
        'bdb7b969-a58a-4273-931d-9bd37ac0693e',
        '9E638C8F-6447-45D9-9137-B24E1047BCE5', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Grants"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5') + 1,
        'GrantTimingApplied',
        'Grant Timing Applied',
        'The grant timing that produced this grant (OnConfirm, OnPaidInFull, OnFirstPayment, OnActivation), resolved at confirm from product, category and product type. Access is re-decided from this when the order''s payments change. NULL on grants written before the column existed.',
        'TEXT',
        40,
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '2f8abe8d-75f4-46a9-8c89-2182d700197e' OR ("EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5' AND "Name" = 'SuspendedAt')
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
        '2f8abe8d-75f4-46a9-8c89-2182d700197e',
        '9E638C8F-6447-45D9-9137-B24E1047BCE5', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Grants"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5') + 1,
        'SuspendedAt',
        'Suspended At',
        'When the grant was last suspended. Set together with SuspensionReason and cleared when the grant becomes Active again.',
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
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '7482d14d-fc11-4db7-a5f2-820f7186e8d9' OR ("EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5' AND "Name" = 'SuspensionReason')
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
        '7482d14d-fc11-4db7-a5f2-820f7186e8d9',
        '9E638C8F-6447-45D9-9137-B24E1047BCE5', -- "Entity": "MJ_BizApps_Orders": "Entitlement" "Grants"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5') + 1,
        'SuspensionReason',
        'Suspension Reason',
        'Why the grant is suspended: AwaitingPayment (a new purchase whose first payment has not been received), PastDue (a renewal past the configured cutoff), or AwaitingActivation. AwaitingPayment and PastDue are lifted automatically when payment arrives.',
        'TEXT',
        40,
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

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1bcbbcdc-a30d-45f0-808f-7f140a46d177', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Product Types' AND ef."Name" = 'DefaultEntitlementGrantTiming'), 3, 'OnFirstPayment', 'OnFirstPayment', NOW(), NOW());

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=4 WHERE "ID"='79BF8603-ADFA-428E-BA66-ECC12D27CCC1';

/* SQL text to insert entity field value with ID af507517-6e99-415a-8f80-283b3348374e */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('af507517-6e99-415a-8f80-283b3348374e', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Product Categories' AND ef."Name" = 'DefaultEntitlementGrantTiming'), 3, 'OnFirstPayment', 'OnFirstPayment', NOW(), NOW());

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=4 WHERE "ID"='7401AF38-56A0-4126-BA28-E083E85A2E6A';

/* SQL text to insert entity field value with ID 27f70916-1308-4fe9-9405-7c3627579197 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('27f70916-1308-4fe9-9405-7c3627579197', (SELECT ef."ID" FROM __mj."EntityField" ef JOIN __mj."Entity" e ON e."ID" = ef."EntityID" WHERE e."Name" = 'MJ_BizApps_Orders: Products' AND ef."Name" = 'EntitlementGrantTiming'), 3, 'OnFirstPayment', 'OnFirstPayment', NOW(), NOW());

/* SQL text to update entity field value sequence */

UPDATE __mj."EntityFieldValue" SET "Sequence"=4 WHERE "ID"='2D38E15B-B472-4920-8A84-6BBFE4698CD9';

/* SQL text to insert entity field value with ID 1e7ab2aa-b70f-497b-9879-a05e215bb53c */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1e7ab2aa-b70f-497b-9879-a05e215bb53c', 'BDB7B969-A58A-4273-931D-9BD37AC0693E', 1, 'OnActivation', 'OnActivation', NOW(), NOW());

/* SQL text to insert entity field value with ID e3dbb1ef-b090-42ae-9680-fd505649ffec */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('e3dbb1ef-b090-42ae-9680-fd505649ffec', 'BDB7B969-A58A-4273-931D-9BD37AC0693E', 2, 'OnConfirm', 'OnConfirm', NOW(), NOW());

/* SQL text to insert entity field value with ID 87cb0b01-bf14-49cd-a5fa-fb95f49863e3 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('87cb0b01-bf14-49cd-a5fa-fb95f49863e3', 'BDB7B969-A58A-4273-931D-9BD37AC0693E', 3, 'OnFirstPayment', 'OnFirstPayment', NOW(), NOW());

/* SQL text to insert entity field value with ID c788497f-571f-4cd6-8ecf-d0dc058c0b4d */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('c788497f-571f-4cd6-8ecf-d0dc058c0b4d', 'BDB7B969-A58A-4273-931D-9BD37AC0693E', 4, 'OnPaidInFull', 'OnPaidInFull', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID BDB7B969-A58A-4273-931D-9BD37AC0693E */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='BDB7B969-A58A-4273-931D-9BD37AC0693E';

/* SQL text to insert entity field value with ID 202a0a57-9301-4b9a-8902-111fa479e242 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('202a0a57-9301-4b9a-8902-111fa479e242', '7482D14D-FC11-4DB7-A5F2-820F7186E8D9', 1, 'AwaitingActivation', 'AwaitingActivation', NOW(), NOW());

/* SQL text to insert entity field value with ID 8bd376d9-cad7-41c3-9ac3-c720aebdb794 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('8bd376d9-cad7-41c3-9ac3-c720aebdb794', '7482D14D-FC11-4DB7-A5F2-820F7186E8D9', 2, 'AwaitingPayment', 'AwaitingPayment', NOW(), NOW());

/* SQL text to insert entity field value with ID 14f514bb-980a-43be-9cbb-527a28f40c45 */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('14f514bb-980a-43be-9cbb-527a28f40c45', '7482D14D-FC11-4DB7-A5F2-820F7186E8D9', 3, 'PastDue', 'PastDue', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 7482D14D-FC11-4DB7-A5F2-820F7186E8D9 */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='7482D14D-FC11-4DB7-A5F2-820F7186E8D9';

/* Base View SQL for MJ_BizApps_Orders: Entitlement Grants */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Grants
-- Item: vwEntitlementGrants
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Entitlement Grants
-----               SCHEMA:      __mj_BizAppsOrders
-----               BASE TABLE:  EntitlementGrant
-----               PRIMARY KEY: ID
------------------------------------------------------------

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = 'bcc208d2-c19a-4221-b430-01f60417374d' OR ("EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD' AND "Name" = 'ReversalSource')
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
        'bcc208d2-c19a-4221-b430-01f60417374d',
        'CE97BF15-F7C6-4C50-A744-A89C714A4DDD', -- "Entity": "MJ_BizApps_Orders": "Payment" "Headers"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD') + 1,
        'ReversalSource',
        'Reversal Source',
        'Who took the money back on a reversal: Refund (the seller chose to, via Orders.RefundPayment) or BankReturn (the bank reversed a debit). Set on every reversal and on nothing else. A bank return removes payment-gated access; a refund does not.',
        'TEXT',
        40,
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

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('1b86595a-a79c-4954-b1bc-9a155484fa6d', 'BCC208D2-C19A-4221-B430-01F60417374D', 1, 'BankReturn', 'BankReturn', NOW(), NOW());

/* SQL text to insert entity field value with ID c478e3d6-ce18-468c-b59c-d74b61aa43fe */

INSERT INTO __mj."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('c478e3d6-ce18-468c-b59c-d74b61aa43fe', 'BCC208D2-C19A-4221-B430-01F60417374D', 2, 'Refund', 'Refund', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID BCC208D2-C19A-4221-B430-01F60417374D */

UPDATE __mj."EntityField" SET "ValueListType"='List' WHERE "ID"='BCC208D2-C19A-4221-B430-01F60417374D';


/* Base View SQL for MJ_BizApps_Orders: Payment Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Headers
-- Item: vwPaymentHeaders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Payment Headers
-----               SCHEMA:      __mj_BizAppsOrders
-----               BASE TABLE:  PaymentHeader
-----               PRIMARY KEY: ID
------------------------------------------------------------


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

-- Payment-gated access: hold new access until the first payment, and cut renewals off when they
-- go unpaid (bc-aidp-next-golive#223).
--
-- A NEW GRANT TIMING, OnFirstPayment. It states the payment-and-access rule as one policy, resolved
-- down the same product -> category -> product type walk the other timings use:
--   · a NEW purchase is written Suspended and becomes Active once the first amount due has been paid
--     (the first instalment of each company's schedule, or the whole order when it has none);
--   · a RENEWAL is Active at confirm — the customer already has the service — and is suspended once
--     the renewal order is a configured number of days past due (the Orders application setting
--     RenewalAccessCutoffDaysPastDue).
-- Nothing is switched to it here. Which products carry it is configuration.
--
-- THREE COLUMNS ON EntitlementGrant.
--   GrantTimingApplied  which timing produced the grant, recorded at confirm. Access is re-decided
--                       every time the order's cash moves, and that has to read the rule the grant
--                       was written under rather than re-walk a catalog that may have changed since.
--                       NULL on grants written before this column existed.
--   SuspendedAt,        when and why the grant was last suspended. Same reasoning as RevokedAt and
--   SuspensionReason    RevocationReason: a suspension is an event, and "why can't I get in?" is the
--                       support question it answers. The reason also tells the re-decision which
--                       suspensions are its own to lift — a PastDue or AwaitingPayment grant clears
--                       when the cash arrives; anything else is left for a person.
--
-- ONE COLUMN ON PaymentHeader: ReversalSource. A refund the seller decides on (Orders.RefundPayment)
-- and a debit the bank takes back (ACH settlement) write the same reversal, and access has to tell
-- them apart: a bank return takes access away with the cash, a refund does not. Without this, a
-- customer who returned one line of a paid order and was refunded for it lost access to the rest.
-- Existing reversals are backfilled from the description settlement writes ("Return of ...").

ALTER TABLE __mj_BizAppsOrders."ProductType" DROP CONSTRAINT "CK_ProductType_EntGrantTiming";
ALTER TABLE __mj_BizAppsOrders."ProductType"
 ADD CONSTRAINT "CK_ProductType_EntGrantTiming"
    CHECK ("DefaultEntitlementGrantTiming" IN ('OnConfirm','OnPaidInFull','OnFirstPayment','OnActivation')) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."ProductCategory" DROP CONSTRAINT "CK_ProductCategory_EntGrantTiming";
ALTER TABLE __mj_BizAppsOrders."ProductCategory" ADD CONSTRAINT "CK_ProductCategory_EntGrantTiming"
    CHECK ("DefaultEntitlementGrantTiming" IS NULL OR "DefaultEntitlementGrantTiming" IN ('OnConfirm','OnPaidInFull','OnFirstPayment','OnActivation')) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."Product" DROP CONSTRAINT "CK_Product_EntGrantTiming";
ALTER TABLE __mj_BizAppsOrders."Product" ADD CONSTRAINT "CK_Product_EntGrantTiming"
    CHECK ("EntitlementGrantTiming" IS NULL OR "EntitlementGrantTiming" IN ('OnConfirm','OnPaidInFull','OnFirstPayment','OnActivation')) NOT VALID;

-- Every reversal says who took the NUMERIC(19,4) back, and nothing else carries a source.
ALTER TABLE __mj_BizAppsOrders."PaymentHeader"
 ADD CONSTRAINT "CK_PaymentHeader_ReversalSourcePaired"
    CHECK (("ReversesPaymentHeaderID" IS NULL AND "ReversalSource" IS NULL) OR ("ReversesPaymentHeaderID" IS NOT NULL AND "ReversalSource" IS NOT NULL)) NOT VALID;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEntitlementGrants" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Entitlement Grants */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Grants
-- Item: Permissions for vwEntitlementGrants
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwEntitlementGrants" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Entitlement Grants */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Grants
-- Item: spCreateEntitlementGrant
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR EntitlementGrant
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Entitlement Grants */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Entitlement Grants */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Grants
-- Item: spUpdateEntitlementGrant
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR EntitlementGrant
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Entitlement Grants */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Entitlement Grants
-- Item: spDeleteEntitlementGrant
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR EntitlementGrant
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Entitlement Grants */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteEntitlementGrant" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 1 new entity field(s) */

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Payment Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Headers
-- Item: Permissions for vwPaymentHeaders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwPaymentHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Payment Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Headers
-- Item: spCreatePaymentHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR PaymentHeader
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Payment Headers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreatePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Payment Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Headers
-- Item: spUpdatePaymentHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR PaymentHeader
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdatePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Payment Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Payment Headers
-- Item: spDeletePaymentHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR PaymentHeader
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Payment Headers */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeletePaymentHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementGrant"."GrantTimingApplied" IS 'The grant timing that produced this grant (OnConfirm, OnPaidInFull, OnFirstPayment, OnActivation), resolved at confirm from product, category and product type. Access is re-decided from this when the order''s payments change. NULL on grants written before the column existed.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementGrant"."SuspendedAt" IS 'When the grant was last suspended. Set together with SuspensionReason and cleared when the grant becomes Active again.';

COMMENT ON COLUMN __mj_BizAppsOrders."EntitlementGrant"."SuspensionReason" IS 'Why the grant is suspended: AwaitingPayment (a new purchase whose first payment has not been received), PastDue (a renewal past the configured cutoff), or AwaitingActivation. AwaitingPayment and PastDue are lifted automatically when payment arrives.';

COMMENT ON COLUMN __mj_BizAppsOrders."PaymentHeader"."ReversalSource" IS 'Who took the money back on a reversal: Refund (the seller chose to, via Orders.RefundPayment) or BankReturn (the bank reversed a debit). Set on every reversal and on nothing else. A bank return removes payment-gated access; a refund does not.';


-- ===================== Other =====================

-- =============================================================================
--
--   CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE (do not hand-edit)
--
--   Produced by MJ CodeGen against the hand-authored DDL above, with the
--   __mj_BizAppsOrders / __mj placeholders it already substitutes.
--
--   Only the sections for this change: the three new MJ_BizApps_Orders: Entitlement
--   Grants fields and their value lists, OnFirstPayment added to the three grant-timing
--   value lists, and the regenerated vwEntitlementGrants and its CRUD procedures; then
--   PaymentHeader.ReversalSource with its value list, and the regenerated vwPaymentHeaders
--   and its CRUD procedures. A CodeGen run re-emits objects this change never touched;
--   those are left out.
--
--   Each EntityField Sequence is an apply-time MAX(Sequence) + 1 rather than the literal
--   CodeGen emits, and CodeGen's +100000 renumbering block is removed with it (MJ's
--   migration rule; gate: check-migration-entityfield-sequence.mjs).
--
-- =============================================================================

/* SQL text to insert 3 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Entitlement Grants */

/* spUpdate Permissions for MJ_BizApps_Orders: Payment Headers */
