-- =============================================================================
-- BizApps Orders v5.58.x — Give ORDERS_ORDER_REVIEW a Distinct Display Name (PG)
-- =============================================================================
-- PostgreSQL counterpart to V202612101200__v5.58.x__Orders_OrderReview_TaskType_Distinct_Name.sql.
-- Resolves MemberJunction/bizapps-orders#962.
-- =============================================================================

DO $$
BEGIN
    IF to_regclass('__mj_bizappstasks."TaskType"') IS NOT NULL THEN
        IF EXISTS (
            SELECT 1
            FROM __mj_BizAppsTasks."TaskType"
            WHERE "ID" = '5BFCAA2B-F32E-4657-ABA4-D5C126211454'::uuid
        ) THEN
            UPDATE __mj_BizAppsTasks."TaskType"
            SET "Name" = 'Order Confirm Review'
            WHERE "ID" = '5BFCAA2B-F32E-4657-ABA4-D5C126211454'::uuid
              AND "Name" = 'Order Review'
              AND NOT EXISTS (
                  SELECT 1
                  FROM __mj_BizAppsTasks."TaskType"
                  WHERE "Name" = 'Order Confirm Review'
                    AND "ID" <> '5BFCAA2B-F32E-4657-ABA4-D5C126211454'::uuid
              );
        ELSIF NOT EXISTS (
            SELECT 1
            FROM __mj_BizAppsTasks."TaskType"
            WHERE "Code" = 'ORDERS_ORDER_REVIEW'
               OR "Name" = 'Order Confirm Review'
        ) THEN
            INSERT INTO __mj_BizAppsTasks."TaskType" (
                "ID", "Name", "Description", "IconClass", "DefaultPriority",
                "IsActive", "Code", "IsApproval"
            )
            VALUES (
                '5BFCAA2B-F32E-4657-ABA4-D5C126211454'::uuid,
                'Order Confirm Review',
                'Review an order that hit a review trigger. Approve to let it confirm, or reject with a note saying what to correct. A change to the order after approval sends it back for review.',
                'fa-solid fa-magnifying-glass-dollar',
                'High',
                TRUE,
                'ORDERS_ORDER_REVIEW',
                TRUE
            );
        END IF;
    END IF;
END $$;
