-- =============================================================================
-- BizApps Orders v5.57.x — Give ORDERS_ORDER_REVIEW a Distinct Display Name
-- =============================================================================
-- Resolves MemberJunction/bizapps-orders#962:
--   Both bizapps-orders (V202610200035, ID 5BFCAA2B-F32E-4657-ABA4-D5C126211454,
--   Code 'ORDERS_ORDER_REVIEW') and bizapps-sales (immutable shipped migration
--   V202608251930, ID 87ACA0BD-2FF6-493D-99B0-469D41825D1C, Code 'ORDER_REVIEW')
--   seeded TaskType.Name = 'Order Review', which collides on UQ_TaskType_Name:
--     1. On a fresh install (orders -> sales), sales' V202608251930 crashes on
--        UQ_TaskType_Name because orders already claimed 'Order Review'.
--     2. On an upgraded host that installed sales before orders v5.36, orders'
--        V202610200035 skipped creating ORDERS_ORDER_REVIEW due to its Name guard.
--
-- Renaming ORDERS_ORDER_REVIEW to 'Order Confirm Review' (and inserting it if
-- previously skipped) resolves both failure modes without modifying any
-- already-shipped migration.
-- =============================================================================

IF OBJECT_ID(N'[__mj_BizAppsTasks].[TaskType]', N'U') IS NOT NULL
BEGIN
    IF EXISTS (
        SELECT 1
        FROM [__mj_BizAppsTasks].[TaskType]
        WHERE [ID] = '5BFCAA2B-F32E-4657-ABA4-D5C126211454'
    )
    BEGIN
        UPDATE [__mj_BizAppsTasks].[TaskType]
        SET [Name] = N'Order Confirm Review'
        WHERE [ID] = '5BFCAA2B-F32E-4657-ABA4-D5C126211454'
          AND [Name] = N'Order Review'
          AND NOT EXISTS (
              SELECT 1
              FROM [__mj_BizAppsTasks].[TaskType]
              WHERE [Name] = N'Order Confirm Review'
                AND [ID] <> '5BFCAA2B-F32E-4657-ABA4-D5C126211454'
          );
    END
    ELSE IF NOT EXISTS (
        SELECT 1
        FROM [__mj_BizAppsTasks].[TaskType]
        WHERE [Code] = N'ORDERS_ORDER_REVIEW'
           OR [Name] = N'Order Confirm Review'
    )
    BEGIN
        INSERT INTO [__mj_BizAppsTasks].[TaskType] (
            [ID], [Name], [Description], [IconClass], [DefaultPriority],
            [IsActive], [Code], [IsApproval]
        )
        VALUES (
            '5BFCAA2B-F32E-4657-ABA4-D5C126211454',
            N'Order Confirm Review',
            N'Review an order that hit a review trigger. Approve to let it confirm, or reject with a note saying what to correct. A change to the order after approval sends it back for review.',
            N'fa-solid fa-magnifying-glass-dollar',
            N'High',
            1,
            N'ORDERS_ORDER_REVIEW',
            1
        );
    END;
END;
GO
