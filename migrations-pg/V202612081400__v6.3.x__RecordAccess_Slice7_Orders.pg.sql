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
