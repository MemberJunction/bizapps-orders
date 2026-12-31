-- =============================================================================================
-- PostgreSQL counterpart of V202612291800__v7.3.x__OrderHeader_WrittenOffAmount.sql
-- =============================================================================================

SET standard_conforming_strings = on;
CREATE SCHEMA IF NOT EXISTS __mj_bizappsorders;
SET search_path TO __mj_bizappsorders, public;

ALTER TABLE __mj_BizAppsOrders."OrderHeader"
    ADD COLUMN IF NOT EXISTS "WrittenOffAmount" DECIMAL(18,2) NOT NULL DEFAULT 0;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'CK_OrderHeader_WrittenOffAmount'
    ) THEN
        ALTER TABLE __mj_BizAppsOrders."OrderHeader"
            ADD CONSTRAINT "CK_OrderHeader_WrittenOffAmount" CHECK ("WrittenOffAmount" >= 0);
    END IF;
END $$;

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."WrittenOffAmount" IS 'Cumulative bad-debt receivable amount written off on this order via Orders.WriteOffReceivable. Subtracted from Balance by spRecalcOrderHeaderTotals without altering AmountPaid.';

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spRecalcOrderHeaderTotals"(p_order_header_ids uuid[])
RETURNS void
LANGUAGE plpgsql
AS $fn$
BEGIN
    UPDATE __mj_BizAppsOrders."OrderHeader" o
    SET "TotalGross" = COALESCE(l."LineTotal", 0),
        "AmountPaid" = COALESCE(p."Paid", 0),
        "Balance"    = COALESCE(l."LineTotal", 0) - COALESCE(l."MemoAdjustment", 0) - COALESCE(r."Reduced", 0)
                     - COALESCE(rv."Reduced", 0) - COALESCE(p."Paid", 0) - COALESCE(o."WrittenOffAmount", 0),
        "FulfillmentStatus" =
            CASE
                WHEN o."Status" IN ('Draft', 'Quoted', 'Voided') THEN 'Pending'
                WHEN COALESCE(f."RequiresFulfillmentCount", 0) = 0 THEN 'NotApplicable'
                WHEN f."FulfilledCount" = f."RequiresFulfillmentCount" THEN 'Fulfilled'
                WHEN f."FulfilledCount" > 0 THEN 'PartiallyFulfilled'
                ELSE 'Pending'
            END
    FROM (SELECT DISTINCT unnest(p_order_header_ids) AS id) ids
    LEFT JOIN LATERAL (
        SELECT SUM(ol."LineTotalGross") AS "LineTotal",
               SUM(CASE WHEN ol."CreditMemoAmount" IS NOT NULL
                        THEN COALESCE(ol."LineTotalGross", 0) + ol."CreditMemoAmount" END) AS "MemoAdjustment"
        FROM __mj_BizAppsOrders."OrderLine" ol WHERE ol."OrderHeaderID" = ids.id
    ) l ON TRUE
    LEFT JOIN LATERAL (
        SELECT SUM(COALESCE(c."ScheduleReduction", 0) + COALESCE(c."CreditMemoAmount", 0)) AS "Reduced"
        FROM __mj_BizAppsOrders."OrderConcession" c
        WHERE c."OrderHeaderID" = ids.id
          AND c."Status" = 'Approved'
          AND (c."ScheduleReduction" IS NOT NULL OR c."CreditMemoAmount" IS NOT NULL)
    ) r ON TRUE
    LEFT JOIN LATERAL (
        SELECT SUM(rl."ScheduleReduction") AS "Reduced"
        FROM __mj_BizAppsOrders."OrderLine" rl
        JOIN __mj_BizAppsOrders."OrderLine" origin ON origin."ID" = rl."ReversesOrderLineID"
        WHERE origin."OrderHeaderID" = ids.id AND rl."ScheduleReduction" IS NOT NULL
    ) rv ON TRUE
    LEFT JOIN LATERAL (
        SELECT SUM(pl."Amount") AS "Paid"
        FROM __mj_BizAppsOrders."PaymentLine" pl
        JOIN __mj_BizAppsOrders."PaymentHeader" ph ON ph."ID" = pl."PaymentHeaderID"
        WHERE pl."OrderHeaderID" = ids.id AND ph."Status" IN ('Captured','Refunded','Disputed')
    ) p ON TRUE
    LEFT JOIN LATERAL (
        SELECT
            COUNT(CASE WHEN pt."RequiresFulfillment" AND ol."ReversesOrderLineID" IS NULL THEN 1 END) AS "RequiresFulfillmentCount",
            COUNT(CASE WHEN pt."RequiresFulfillment" AND ol."ReversesOrderLineID" IS NULL AND ol."FulfillmentStatus" = 'Fulfilled' THEN 1 END) AS "FulfilledCount"
        FROM __mj_BizAppsOrders."OrderLine" ol
        JOIN __mj_BizAppsOrders."Product" pr ON pr."ID" = ol."ProductID"
        JOIN __mj_BizAppsOrders."ProductType" pt ON pt."ID" = pr."ProductTypeID"
        WHERE ol."OrderHeaderID" = ids.id
    ) f ON TRUE
    WHERE o."ID" = ids.id;

    PERFORM __mj_BizAppsOrders."spRecalcOrderHeaderPaymentSchedule"(p_order_header_ids);
END;
$fn$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField"
        WHERE "ID" = '9cef9ed4-24ce-4f18-824f-cdcb083b830f'
           OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'WrittenOffAmount')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
            "ID", "EntityID", "Sequence", "Name", "DisplayName", "Description",
            "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue",
            "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
            "RelatedEntityID", "RelatedEntityFieldName", "IsNameField",
            "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
            "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
            "__mj_CreatedAt", "__mj_UpdatedAt"
        )
        VALUES
        (
            '9cef9ed4-24ce-4f18-824f-cdcb083b830f',
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
            'WrittenOffAmount',
            'Written Off Amount',
            'Cumulative bad-debt receivable amount written off on this order via Orders.WriteOffReceivable. Subtracted from Balance by spRecalcOrderHeaderTotals without altering AmountPaid.',
            'decimal', 9, 18, 2, FALSE, '((0))',
            FALSE, TRUE, FALSE, FALSE,
            NULL, NULL, FALSE,
            FALSE, FALSE,
            FALSE, FALSE, FALSE, 'Search',
            NOW() AT TIME ZONE 'UTC', NOW() AT TIME ZONE 'UTC'
        );
    END IF;
END $$;
