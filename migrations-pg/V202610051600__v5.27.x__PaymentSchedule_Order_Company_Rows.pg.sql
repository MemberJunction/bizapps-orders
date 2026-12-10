-- =============================================================================
-- PostgreSQL counterpart of V202610051600__v5.27.x__PaymentSchedule_Order_Company_Rows.sql
-- =============================================================================

CREATE TEMP TABLE tmp_orders_to_move ON COMMIT DROP AS
SELECT DISTINCT s."OrderHeaderID", o."CompanyID" AS "OrderCompanyID"
FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
JOIN __mj_BizAppsOrders."OrderHeader" o ON o."ID" = s."OrderHeaderID"
WHERE s."Status" = 'Scheduled'
  AND s."CompanyID" <> o."CompanyID"
  AND NOT EXISTS (
        SELECT 1 FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" x
        WHERE x."OrderHeaderID" = s."OrderHeaderID"
          AND (x."DocumentNumber" IS NOT NULL OR x."Status" NOT IN ('Scheduled', 'Canceled')))
  AND NOT EXISTS (
        SELECT 1
        FROM __mj_BizAppsOrders."PaymentLine" pl
        JOIN __mj_BizAppsOrders."OrderHeaderPaymentSchedule" x ON x."ID" = pl."OrderHeaderPaymentScheduleID"
        WHERE x."OrderHeaderID" = s."OrderHeaderID")
  AND NOT EXISTS (
        SELECT 1
        FROM __mj_BizAppsOrders."ExternalInvoice" ei
        JOIN __mj_BizAppsOrders."OrderHeaderPaymentSchedule" x ON x."ID" = ei."OrderHeaderPaymentScheduleID"
        WHERE x."OrderHeaderID" = s."OrderHeaderID");

CREATE TEMP TABLE tmp_collapsed_schedules ON COMMIT DROP AS
SELECT g."OrderHeaderID",
       g."OrderCompanyID",
       g."DueDate",
       g."Amount",
       DENSE_RANK() OVER (PARTITION BY g."OrderHeaderID" ORDER BY g."DueDate") AS "Position",
       lead_row."Description",
       g."Notes"
FROM (
    SELECT s."OrderHeaderID",
           o."OrderCompanyID",
           s."DueDate",
           SUM(s."Amount") AS "Amount",
           STRING_AGG(s."Notes"::TEXT, E'\r\n' ORDER BY s."CompanyID", s."InstallmentNumber") AS "Notes"
    FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
    JOIN tmp_orders_to_move o ON o."OrderHeaderID" = s."OrderHeaderID"
    WHERE s."Status" = 'Scheduled'
    GROUP BY s."OrderHeaderID", o."OrderCompanyID", s."DueDate"
) g
CROSS JOIN LATERAL (
    SELECT s."Description"
    FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" s
    WHERE s."OrderHeaderID" = g."OrderHeaderID"
      AND s."DueDate" = g."DueDate"
      AND s."Status" = 'Scheduled'
    ORDER BY CASE WHEN s."CompanyID" = g."OrderCompanyID" THEN 0 ELSE 1 END,
             s."CompanyID",
             s."InstallmentNumber"
    LIMIT 1
) lead_row;

DELETE FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" AS s
USING tmp_orders_to_move AS o
WHERE o."OrderHeaderID" = s."OrderHeaderID"
  AND s."Status" = 'Scheduled';

INSERT INTO __mj_BizAppsOrders."OrderHeaderPaymentSchedule"
    ("OrderHeaderID", "CompanyID", "InstallmentNumber", "DueDate", "Amount", "Status", "Description", "Notes")
SELECT c."OrderHeaderID",
       c."OrderCompanyID",
       COALESCE(used."MaxNumber", 0) + c."Position",
       c."DueDate",
       c."Amount",
       'Scheduled',
       c."Description",
       c."Notes"
FROM tmp_collapsed_schedules c
LEFT JOIN LATERAL (
    SELECT MAX(x."InstallmentNumber") AS "MaxNumber"
    FROM __mj_BizAppsOrders."OrderHeaderPaymentSchedule" x
    WHERE x."OrderHeaderID" = c."OrderHeaderID"
      AND x."CompanyID" = c."OrderCompanyID"
) used ON TRUE;
