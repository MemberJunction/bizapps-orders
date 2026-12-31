-- =============================================================================
-- V202612311200 — Free Orders on OrderHeader (IsFreeOrder, FreeOrderReason)
-- PostgreSQL counterpart of V202612311200__v7.3.x__OrderHeader_FreeOrders.sql
-- =============================================================================
-- Adds order-level free/complimentary order support on OrderHeader (never on
-- Product, so the same catalog product sells normally on paid orders and can
-- be given away on a free order while preserving its catalog unit price for
-- giveaway value reporting):
--
--   1. OrderHeader.IsFreeOrder (BOOLEAN NOT NULL DEFAULT FALSE)
--   2. OrderHeader.FreeOrderReason (VARCHAR(500) NULL)
--   3. CK_OrderHeader_FreeOrderReason — requires a non-empty FreeOrderReason
--      whenever IsFreeOrder = TRUE.
--   4. trg_OrderHeader_ImmutableAfterConfirm — freezes IsFreeOrder and
--      FreeOrderReason once the order is Confirmed (error 51013).
--   5. Rebuilds vwOrderHeadersGenerated, vwOrderHeaders, spCreateOrderHeader,
--      spUpdateOrderHeader, and registers the two EntityField rows.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. OrderHeader: IsFreeOrder, FreeOrderReason, CK_OrderHeader_FreeOrderReason
-- -----------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."OrderHeader"
    ADD COLUMN "IsFreeOrder" BOOLEAN NOT NULL CONSTRAINT "DF_OrderHeader_IsFreeOrder" DEFAULT FALSE,
    ADD COLUMN "FreeOrderReason" VARCHAR(500) NULL;

ALTER TABLE __mj_BizAppsOrders."OrderHeader"
    ADD CONSTRAINT "CK_OrderHeader_FreeOrderReason"
        CHECK ("IsFreeOrder" = FALSE OR ("FreeOrderReason" IS NOT NULL AND LENGTH(BTRIM("FreeOrderReason")) > 0));

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."IsFreeOrder" IS 'True when this order is a free / complimentary order (for example, a CEO welcome box or standing giveaway). Every line keeps its catalog unit price for giveaway value reporting while the billed total, tax, discount, and AR are 0 with no concession approval.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."FreeOrderReason" IS 'Required explanation when IsFreeOrder is true (for example, CEO welcome box or partner giveaway). Recorded for audit and giveaway value reporting.';

-- -----------------------------------------------------------------------------
-- 2. trg_OrderHeader_ImmutableAfterConfirm — freeze IsFreeOrder & FreeOrderReason
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION ${flyway:defaultSchema}."fn_trg_OrderHeader_ImmutableAfterConfirm"()
RETURNS trigger
LANGUAGE plpgsql
AS $fn$
BEGIN
    -- 51019: DELETE. Block if any deleted header is Confirmed.
    IF TG_OP = 'DELETE' THEN
        IF EXISTS (SELECT 1 FROM deleted WHERE "Status" = 'Confirmed') THEN
            RAISE EXCEPTION 'OrderHeader cannot be deleted once it is Confirmed (the order is booked under journal entries). Use a reversal order.'
                USING DETAIL = 'error 51019';
        END IF;
        RETURN NULL;
    END IF;

    -- Every check below needs a prior row that is Confirmed, booked, or carries
    -- a snapshot. A write to draft orders only stops here.
    IF NOT EXISTS (
        SELECT 1
        FROM deleted
        WHERE "Status" = 'Confirmed'
           OR "ConfirmedAt" IS NOT NULL
           OR "BillToAddressSnapshot" IS NOT NULL
           OR "ShipToAddressSnapshot" IS NOT NULL
    ) THEN
        RETURN NULL;
    END IF;

    -- 51014: Status never leaves Confirmed. Corrections go through a reversal order.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN inserted i ON i."ID" = d."ID"
        WHERE d."Status" = 'Confirmed'
          AND i."Status" <> 'Confirmed'
    ) THEN
        RAISE EXCEPTION 'OrderHeader.Status cannot leave Confirmed (the order is booked under journal entries). Use a reversal order.'
            USING DETAIL = 'error 51014';
    END IF;

    -- 51013: the booked sale: who sold, to whom, when, what kind of order it is,
    -- and whether it was booked as a free order.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN inserted i ON i."ID" = d."ID"
        WHERE d."Status" = 'Confirmed'
          AND (
            i."OrderDate" <> d."OrderDate" OR
            i."CompanyID" <> d."CompanyID" OR
            i."OrderType" <> d."OrderType" OR
            i."IsFreeOrder" IS DISTINCT FROM d."IsFreeOrder" OR
            i."FreeOrderReason" IS DISTINCT FROM d."FreeOrderReason" OR
            i."ReversesOrderHeaderID" IS DISTINCT FROM d."ReversesOrderHeaderID" OR
            (d."BillToOrganizationID" IS NOT NULL
                AND i."BillToOrganizationID" IS DISTINCT FROM d."BillToOrganizationID") OR
            (d."BillToPersonID" IS NOT NULL
                AND i."BillToPersonID" IS DISTINCT FROM d."BillToPersonID")
          )
    ) THEN
        RAISE EXCEPTION 'OrderHeader OrderDate, CompanyID, OrderType, IsFreeOrder, FreeOrderReason, ReversesOrderHeaderID and a set bill-to party cannot be changed once the order is Confirmed. Use a reversal order.'
            USING DETAIL = 'error 51013';
    END IF;

    -- 51015: the order keeps the address it was sold to.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN inserted i ON i."ID" = d."ID"
        WHERE (
                d."Status" = 'Confirmed'
                AND (
                    (d."BillToAddressID" IS NOT NULL
                        AND i."BillToAddressID" IS DISTINCT FROM d."BillToAddressID") OR
                    (d."ShipToAddressID" IS NOT NULL
                        AND i."ShipToAddressID" IS DISTINCT FROM d."ShipToAddressID") OR
                    (d."BillToAddressID" IS NULL AND i."BillToAddressID" IS NOT NULL
                        AND i."BillToAddressSnapshot" IS NULL) OR
                    (d."ShipToAddressID" IS NULL AND i."ShipToAddressID" IS NOT NULL
                        AND i."ShipToAddressSnapshot" IS NULL)
                )
              )
           OR (d."BillToAddressSnapshot" IS NOT NULL
                AND i."BillToAddressSnapshot" IS DISTINCT FROM d."BillToAddressSnapshot")
           OR (d."ShipToAddressSnapshot" IS NOT NULL
                AND i."ShipToAddressSnapshot" IS DISTINCT FROM d."ShipToAddressSnapshot")
    ) THEN
        RAISE EXCEPTION 'OrderHeader bill-to and ship-to addresses cannot be replaced once the order is Confirmed, and an empty one can be filled only together with its snapshot; the order keeps the address it was sold to. Use a reversal order.'
            USING DETAIL = 'error 51015';
    END IF;

    -- 51017: who confirmed the order is written once, by the booking save.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN inserted i ON i."ID" = d."ID"
        WHERE d."ConfirmedAt" IS NOT NULL
          AND i."ConfirmedByUserID" IS DISTINCT FROM d."ConfirmedByUserID"
    ) THEN
        RAISE EXCEPTION 'OrderHeader.ConfirmedByUserID cannot be changed once the order is booked: it records who confirmed the order, and is written only by the booking save.'
            USING DETAIL = 'error 51017';
    END IF;

    -- 51018: payment terms are a commercial concession.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN inserted i ON i."ID" = d."ID"
        WHERE d."Status" = 'Confirmed'
          AND i."PaymentTermsTypeID" IS DISTINCT FROM d."PaymentTermsTypeID"
          AND NOT EXISTS (
              SELECT 1
              FROM (
                  SELECT c."PriorPaymentTermsTypeID", c."NewPaymentTermsTypeID"
                  FROM ${flyway:defaultSchema}."OrderConcession" c
                  WHERE c."OrderHeaderID" = d."ID"
                    AND c."DeliveryForm" = 'Terms'
                    AND c."Status" = 'Approved'
                  ORDER BY c."DecidedAt" DESC, c."ID" DESC
                  LIMIT 1
              ) latest
              WHERE latest."PriorPaymentTermsTypeID" IS NOT DISTINCT FROM d."PaymentTermsTypeID"
                AND latest."NewPaymentTermsTypeID" = i."PaymentTermsTypeID"
          )
    ) THEN
        RAISE EXCEPTION 'OrderHeader.PaymentTermsTypeID cannot be changed once the order is Confirmed except by an approved Terms concession. Use Orders.AmendArrangement.'
            USING DETAIL = 'error 51018';
    END IF;

    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trg_OrderHeader_ImmutableAfterConfirm" ON ${flyway:defaultSchema}."OrderHeader";
CREATE TRIGGER "trg_OrderHeader_ImmutableAfterConfirm"
    AFTER UPDATE ON ${flyway:defaultSchema}."OrderHeader"
    REFERENCING OLD TABLE AS deleted NEW TABLE AS inserted
    FOR EACH STATEMENT
    EXECUTE FUNCTION ${flyway:defaultSchema}."fn_trg_OrderHeader_ImmutableAfterConfirm"();

-- -----------------------------------------------------------------------------
-- 3. Views: vwOrderHeadersGenerated & outer vwOrderHeaders
--    PostgreSQL freezes SELECT * column lists at CREATE VIEW time, so both
--    views are rebuilt using the capture-and-restore pattern (preserving any
--    dependent views) before recreating spCreateOrderHeader / spUpdateOrderHeader.
-- -----------------------------------------------------------------------------
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderHeadersGenerated';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeadersGenerated"
AS SELECT
    o.*,
    "MJCompany_CompanyID"."Name" AS "Company",
    "mjBizAppsCommonPerson_BillToPersonID"."DisplayName" AS "BillToPerson",
    "mjBizAppsCommonOrganization_BillToOrganizationID"."Name" AS "BillToOrganization",
    "MJUser_SalesRepUserID"."Name" AS "SalesRepUser",
    "mjBizAppsCommonAddress_BillToAddressID"."DisplayName" AS "BillToAddress",
    "mjBizAppsCommonAddress_ShipToAddressID"."DisplayName" AS "ShipToAddress",
    "mjBizAppsCommonOrganization_ShipToOrganizationID"."Name" AS "ShipToOrganization",
    "mjBizAppsCommonPerson_ShipToPersonID"."DisplayName" AS "ShipToPerson",
    "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"."Name" AS "PaymentTermsType",
    "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"."Name" AS "InitialPaymentType",
    "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"."Last4" AS "InitialPaymentDetail",
    "MJUser_PostedByUserID"."Name" AS "PostedByUser",
    "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."OrderNumber" AS "ReversesOrderHeader",
    "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"."Name" AS "SourceCheckoutWidget",
    "MJUser_ConfirmedByUserID"."Name" AS "ConfirmedByUser",
    __mj_emb_BillToAddressID."Latitude" AS "__mj_Latitude_BillToAddressID",
    __mj_emb_BillToAddressID."Longitude" AS "__mj_Longitude_BillToAddressID",
    __mj_emb_ShipToAddressID."Latitude" AS "__mj_Latitude_ShipToAddressID",
    __mj_emb_ShipToAddressID."Longitude" AS "__mj_Longitude_ShipToAddressID"
FROM
    __mj_BizAppsOrders."OrderHeader" AS o
LEFT OUTER JOIN
    ${mjSchema}."Company" AS "MJCompany_CompanyID"
  ON
    o."CompanyID" = "MJCompany_CompanyID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_BillToPersonID"
  ON
    o."BillToPersonID" = "mjBizAppsCommonPerson_BillToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_BillToOrganizationID"
  ON
    o."BillToOrganizationID" = "mjBizAppsCommonOrganization_BillToOrganizationID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_SalesRepUserID"
  ON
    o."SalesRepUserID" = "MJUser_SalesRepUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS "mjBizAppsCommonAddress_BillToAddressID"
  ON
    o."BillToAddressID" = "mjBizAppsCommonAddress_BillToAddressID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS "mjBizAppsCommonAddress_ShipToAddressID"
  ON
    o."ShipToAddressID" = "mjBizAppsCommonAddress_ShipToAddressID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_ShipToOrganizationID"
  ON
    o."ShipToOrganizationID" = "mjBizAppsCommonOrganization_ShipToOrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_ShipToPersonID"
  ON
    o."ShipToPersonID" = "mjBizAppsCommonPerson_ShipToPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentTermsType" AS "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"
  ON
    o."PaymentTermsTypeID" = "mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentType" AS "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"
  ON
    o."InitialPaymentTypeID" = "mjBizAppsOrdersPaymentType_InitialPaymentTypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."PaymentDetail" AS "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"
  ON
    o."InitialPaymentDetailID" = "mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_PostedByUserID"
  ON
    o."PostedByUserID" = "MJUser_PostedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."OrderHeader" AS "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"
  ON
    o."ReversesOrderHeaderID" = "mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsOrders."CheckoutWidget" AS "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"
  ON
    o."SourceCheckoutWidgetID" = "mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_ConfirmedByUserID"
  ON
    o."ConfirmedByUserID" = "MJUser_ConfirmedByUserID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS __mj_emb_BillToAddressID
  ON
    o."BillToAddressID" = __mj_emb_BillToAddressID."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS __mj_emb_ShipToAddressID
  ON
    o."ShipToAddressID" = __mj_emb_ShipToAddressID."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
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
  -- PG parity cleanup: SQL Server dropped OrderHeader.PaymentStatus in V202608241300;
  -- drop any lingering PG column and its EntityField metadata before rebuilding views.
  ALTER TABLE __mj_BizAppsOrders."OrderHeader" DROP CONSTRAINT IF EXISTS "CK_OrderHeader_PaymentStatus";
  ALTER TABLE __mj_BizAppsOrders."OrderHeader" DROP COLUMN IF EXISTS "PaymentStatus";
  DELETE FROM __mj."EntityFieldValue"
   WHERE "EntityFieldID" IN (
     SELECT "ID" FROM __mj."EntityField"
      WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
        AND "Name" = 'PaymentStatus'
   );
  DELETE FROM __mj."EntityField"
   WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
     AND "Name" = 'PaymentStatus';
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
  v_target_name CONSTANT TEXT := 'vwOrderHeaders';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderHeaders"
AS
SELECT
    g.*,
    nd."NextDueDate",
    CASE WHEN g."Balance" > 0 AND nd."NextDueDate" IS NOT NULL AND nd."NextDueDate" < bt."Today" AND g."Status" NOT IN ('Draft','Quoted','Voided')
         THEN 1 ELSE 0 END AS "IsOverdue"
FROM __mj_BizAppsOrders."vwOrderHeadersGenerated" g
CROSS JOIN LATERAL (
    SELECT COALESCE(
        (SELECT MIN(s."DueDate")
           FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
          WHERE s."OrderHeaderID" = g."ID"
            AND s."Status" IN ('Scheduled','Invoiced')
            AND s."Balance" > 0),
        g."DueDate") AS "NextDueDate"
) nd
CROSS JOIN __mj_BizAppsCommon."fnBusinessToday"() AS bt$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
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
  -- PG parity cleanup: SQL Server dropped OrderHeader.PaymentStatus in V202608241300;
  -- drop any lingering PG column and its EntityField metadata before rebuilding views.
  ALTER TABLE __mj_BizAppsOrders."OrderHeader" DROP CONSTRAINT IF EXISTS "CK_OrderHeader_PaymentStatus";
  ALTER TABLE __mj_BizAppsOrders."OrderHeader" DROP COLUMN IF EXISTS "PaymentStatus";
  DELETE FROM __mj."EntityFieldValue"
   WHERE "EntityFieldID" IN (
     SELECT "ID" FROM __mj."EntityField"
      WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
        AND "Name" = 'PaymentStatus'
   );
  DELETE FROM __mj."EntityField"
   WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
     AND "Name" = 'PaymentStatus';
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsOrders."vwOrderHeaders" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderHeaders" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

-- -----------------------------------------------------------------------------
-- 4. CRUD Functions: spCreateOrderHeader & spUpdateOrderHeader
-- -----------------------------------------------------------------------------
DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderHeader'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderHeader"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_OrderType VARCHAR(20) DEFAULT NULL,
    IN p_OrderDate DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_TotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_TotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_DueDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_ExternalDocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalDocumentNumber VARCHAR(80) DEFAULT NULL,
    IN p_InitialPaymentTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentTypeID UUID DEFAULT NULL,
    IN p_InitialPaymentAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InitialPaymentDetailID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentDetailID UUID DEFAULT NULL,
    IN p_PostedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PostedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedByUserID UUID DEFAULT NULL,
    IN p_ReversesOrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderHeaderID UUID DEFAULT NULL,
    IN p_ReversalReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversalReason TEXT DEFAULT NULL,
    IN p_RequestedDeliveryDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequestedDeliveryDate DATE DEFAULT NULL,
    IN p_ApprovalTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ApprovalTaskID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_ConfirmedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Origin VARCHAR(50) DEFAULT NULL,
    IN p_SourceCheckoutWidgetID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceCheckoutWidgetID UUID DEFAULT NULL,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_BillToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ConfirmedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedByUserID UUID DEFAULT NULL,
    IN p_IPCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_IPCountry CHAR(2) DEFAULT NULL,
    IN p_CardIssuingCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_CardIssuingCountry CHAR(2) DEFAULT NULL,
    IN p_InitialPaymentReceivedDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentReceivedDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL,
    IN p_IsFreeOrder BOOLEAN DEFAULT NULL,
    IN p_FreeOrderReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_FreeOrderReason VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaders" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."OrderHeader"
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
                "InitialPaymentReceivedDate",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote",
                "IsFreeOrder",
                "FreeOrderReason"
            )
        VALUES
            (
                p_ID,
                p_OrderNumber,
                COALESCE(p_OrderType, 'Sale'),
                p_OrderDate,
                COALESCE(p_Status, 'Draft'),
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, NULL) END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, NULL) END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, NULL) END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, NULL) END,
                CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, NULL) END,
                CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, NULL) END,
                CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, NULL) END,
                COALESCE(p_InitialPaymentAmount, 0),
                CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, NULL) END,
                CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, NULL) END,
                CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, NULL) END,
                CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, NULL) END,
                CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, NULL) END,
                CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, NULL) END,
                CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, NULL) END,
                COALESCE(p_Origin, 'Direct'),
                CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, NULL) END,
                COALESCE(p_FulfillmentStatus, 'Pending'),
                CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, NULL) END,
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, NULL) END,
                CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, NULL) END,
                CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, NULL) END,
                CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END,
                COALESCE(p_IsFreeOrder, FALSE),
                CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE COALESCE(p_FreeOrderReason, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."OrderHeader"
            (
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
                "InitialPaymentReceivedDate",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote",
                "IsFreeOrder",
                "FreeOrderReason"
            )
        VALUES
            (
                p_OrderNumber,
                COALESCE(p_OrderType, 'Sale'),
                p_OrderDate,
                COALESCE(p_Status, 'Draft'),
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, NULL) END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, NULL) END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, NULL) END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, NULL) END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, NULL) END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, NULL) END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, NULL) END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, NULL) END,
                CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, NULL) END,
                COALESCE(p_AmountPaid, 0),
                CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, NULL) END,
                CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, NULL) END,
                CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, NULL) END,
                CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, NULL) END,
                COALESCE(p_InitialPaymentAmount, 0),
                CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, NULL) END,
                CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, NULL) END,
                CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, NULL) END,
                CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, NULL) END,
                CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, NULL) END,
                CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, NULL) END,
                CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, NULL) END,
                COALESCE(p_Origin, 'Direct'),
                CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, NULL) END,
                COALESCE(p_FulfillmentStatus, 'Pending'),
                CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, NULL) END,
                CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, NULL) END,
                CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, NULL) END,
                CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, NULL) END,
                CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, NULL) END,
                CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, NULL) END,
                CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, NULL) END,
                CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, NULL) END,
                CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, NULL) END,
                COALESCE(p_IsFreeOrder, FALSE),
                CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE COALESCE(p_FreeOrderReason, NULL) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;

    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN REVOKE ALL ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE ALL ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderHeader'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader"(
    IN p_ID UUID,
    IN p_OrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_OrderType VARCHAR(20) DEFAULT NULL,
    IN p_OrderDate DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_TotalGross_Clear BOOLEAN DEFAULT FALSE,
    IN p_TotalGross NUMERIC(18,2) DEFAULT NULL,
    IN p_AmountPaid NUMERIC(18,2) DEFAULT NULL,
    IN p_Balance_Clear BOOLEAN DEFAULT FALSE,
    IN p_Balance NUMERIC(18,2) DEFAULT NULL,
    IN p_DueDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueDate DATE DEFAULT NULL,
    IN p_ExternalDocumentNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExternalDocumentNumber VARCHAR(80) DEFAULT NULL,
    IN p_InitialPaymentTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentTypeID UUID DEFAULT NULL,
    IN p_InitialPaymentAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_InitialPaymentDetailID_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentDetailID UUID DEFAULT NULL,
    IN p_PostedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PostedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PostedByUserID UUID DEFAULT NULL,
    IN p_ReversesOrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversesOrderHeaderID UUID DEFAULT NULL,
    IN p_ReversalReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReversalReason TEXT DEFAULT NULL,
    IN p_RequestedDeliveryDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequestedDeliveryDate DATE DEFAULT NULL,
    IN p_ApprovalTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ApprovalTaskID UUID DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_ConfirmedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Origin VARCHAR(50) DEFAULT NULL,
    IN p_SourceCheckoutWidgetID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SourceCheckoutWidgetID UUID DEFAULT NULL,
    IN p_FulfillmentStatus VARCHAR(20) DEFAULT NULL,
    IN p_BillToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToAddressSnapshot_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ConfirmedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfirmedByUserID UUID DEFAULT NULL,
    IN p_IPCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_IPCountry CHAR(2) DEFAULT NULL,
    IN p_CardIssuingCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_CardIssuingCountry CHAR(2) DEFAULT NULL,
    IN p_InitialPaymentReceivedDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_InitialPaymentReceivedDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentDate DATE DEFAULT NULL,
    IN p_ExpectedPaymentSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentSource VARCHAR(30) DEFAULT NULL,
    IN p_ExpectedPaymentNote_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExpectedPaymentNote VARCHAR(500) DEFAULT NULL,
    IN p_IsFreeOrder BOOLEAN DEFAULT NULL,
    IN p_FreeOrderReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_FreeOrderReason VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderHeaders" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE
        __mj_BizAppsOrders."OrderHeader"
    SET
        "OrderNumber" = COALESCE(p_OrderNumber, "OrderNumber"),
        "OrderType" = COALESCE(p_OrderType, "OrderType"),
        "OrderDate" = COALESCE(p_OrderDate, "OrderDate"),
        "Status" = COALESCE(p_Status, "Status"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, "BillToOrganizationID") END,
        "SalesRepUserID" = CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, "SalesRepUserID") END,
        "BillToAddressID" = CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, "BillToAddressID") END,
        "ShipToAddressID" = CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, "ShipToPersonID") END,
        "PaymentTermsTypeID" = CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, "PaymentTermsTypeID") END,
        "TotalGross" = CASE WHEN p_TotalGross_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalGross, "TotalGross") END,
        "AmountPaid" = COALESCE(p_AmountPaid, "AmountPaid"),
        "Balance" = CASE WHEN p_Balance_Clear = TRUE THEN NULL ELSE COALESCE(p_Balance, "Balance") END,
        "DueDate" = CASE WHEN p_DueDate_Clear = TRUE THEN NULL ELSE COALESCE(p_DueDate, "DueDate") END,
        "ExternalDocumentNumber" = CASE WHEN p_ExternalDocumentNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_ExternalDocumentNumber, "ExternalDocumentNumber") END,
        "InitialPaymentTypeID" = CASE WHEN p_InitialPaymentTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentTypeID, "InitialPaymentTypeID") END,
        "InitialPaymentAmount" = COALESCE(p_InitialPaymentAmount, "InitialPaymentAmount"),
        "InitialPaymentDetailID" = CASE WHEN p_InitialPaymentDetailID_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentDetailID, "InitialPaymentDetailID") END,
        "PostedAt" = CASE WHEN p_PostedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedAt, "PostedAt") END,
        "PostedByUserID" = CASE WHEN p_PostedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PostedByUserID, "PostedByUserID") END,
        "ReversesOrderHeaderID" = CASE WHEN p_ReversesOrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversesOrderHeaderID, "ReversesOrderHeaderID") END,
        "ReversalReason" = CASE WHEN p_ReversalReason_Clear = TRUE THEN NULL ELSE COALESCE(p_ReversalReason, "ReversalReason") END,
        "RequestedDeliveryDate" = CASE WHEN p_RequestedDeliveryDate_Clear = TRUE THEN NULL ELSE COALESCE(p_RequestedDeliveryDate, "RequestedDeliveryDate") END,
        "ApprovalTaskID" = CASE WHEN p_ApprovalTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ApprovalTaskID, "ApprovalTaskID") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "ConfirmedAt" = CASE WHEN p_ConfirmedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedAt, "ConfirmedAt") END,
        "Origin" = COALESCE(p_Origin, "Origin"),
        "SourceCheckoutWidgetID" = CASE WHEN p_SourceCheckoutWidgetID_Clear = TRUE THEN NULL ELSE COALESCE(p_SourceCheckoutWidgetID, "SourceCheckoutWidgetID") END,
        "FulfillmentStatus" = COALESCE(p_FulfillmentStatus, "FulfillmentStatus"),
        "BillToAddressSnapshot" = CASE WHEN p_BillToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressSnapshot, "BillToAddressSnapshot") END,
        "ShipToAddressSnapshot" = CASE WHEN p_ShipToAddressSnapshot_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressSnapshot, "ShipToAddressSnapshot") END,
        "ConfirmedByUserID" = CASE WHEN p_ConfirmedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfirmedByUserID, "ConfirmedByUserID") END,
        "IPCountry" = CASE WHEN p_IPCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_IPCountry, "IPCountry") END,
        "CardIssuingCountry" = CASE WHEN p_CardIssuingCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_CardIssuingCountry, "CardIssuingCountry") END,
        "InitialPaymentReceivedDate" = CASE WHEN p_InitialPaymentReceivedDate_Clear = TRUE THEN NULL ELSE COALESCE(p_InitialPaymentReceivedDate, "InitialPaymentReceivedDate") END,
        "ExpectedPaymentDate" = CASE WHEN p_ExpectedPaymentDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentDate, "ExpectedPaymentDate") END,
        "ExpectedPaymentSource" = CASE WHEN p_ExpectedPaymentSource_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentSource, "ExpectedPaymentSource") END,
        "ExpectedPaymentNote" = CASE WHEN p_ExpectedPaymentNote_Clear = TRUE THEN NULL ELSE COALESCE(p_ExpectedPaymentNote, "ExpectedPaymentNote") END,
        "IsFreeOrder" = COALESCE(p_IsFreeOrder, "IsFreeOrder"),
        "FreeOrderReason" = CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE COALESCE(p_FreeOrderReason, "FreeOrderReason") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderHeaders" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN REVOKE ALL ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE ALL ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderHeader" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

-- -----------------------------------------------------------------------------
-- 5. EntityField metadata registration (CodeGen output)
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '437a93b6-b286-4508-a1cd-f3e2d4b4afed' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'IsFreeOrder')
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
            '437a93b6-b286-4508-a1cd-f3e2d4b4afed',
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
            'IsFreeOrder',
            'Free Order',
            'True when this order is a free / complimentary order (for example, a CEO welcome box or standing giveaway). Every line keeps its catalog unit price for giveaway value reporting while the billed total, tax, discount, and AR are 0 with no concession approval.',
            'bit',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '47667501-0710-49cb-82b3-3b849e3ce8f1' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'FreeOrderReason')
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
            '47667501-0710-49cb-82b3-3b849e3ce8f1',
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
            'FreeOrderReason',
            'Free Order Reason',
            'Required explanation when IsFreeOrder is true (for example, CEO welcome box or partner giveaway). Recorded for audit and giveaway value reporting.',
            'nvarchar',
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
