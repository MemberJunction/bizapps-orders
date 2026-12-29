-- =============================================================================
-- PostgreSQL counterpart of V202608141800__v0.1.x__Product_MaxQuantityPerLine.sql
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."Product"
    ADD COLUMN IF NOT EXISTS "MaxQuantityPerLine" DECIMAL(18, 4) NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE c.conname = 'CK_Product_MaxQuantityPerLine'
          AND n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
    ) THEN
        ALTER TABLE __mj_BizAppsOrders."Product"
            ADD CONSTRAINT "CK_Product_MaxQuantityPerLine"
            CHECK ("MaxQuantityPerLine" IS NULL OR "MaxQuantityPerLine" >= 1);
    END IF;
END $$;

UPDATE __mj_BizAppsOrders."Product" AS p
SET "MaxQuantityPerLine" = 1
FROM __mj_BizAppsOrders."ProductType" AS t
WHERE t."ID" = p."ProductTypeID"
  AND p."MaxQuantityPerLine" IS NULL
  AND t."OrderLineExtensionEntity" LIKE '%Event Order Line%';

COMMENT ON COLUMN __mj_BizAppsOrders."Product"."MaxQuantityPerLine" IS
    'Maximum quantity allowed on a single order line. NULL = no cap. Set to 1 for products that are one person / one unit per line (e.g. conference tickets).';
