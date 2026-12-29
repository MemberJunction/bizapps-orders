-- =============================================================================
-- PostgreSQL counterpart of V202609040930__v5.2.0__ProductPrice_Backfill_List_From_SSP.sql
-- Converted from T-SQL via MJ SQL conversion pipeline and verified on PG 17.
-- =============================================================================

-- ===================== Data (INSERT/UPDATE/DELETE) =====================

-- One-time: products that only had StandaloneSellingPrice get a List ProductPrice.
-- Quoting reads ProductPrice. SSP on Product is deprecated (metadata), not dropped.

INSERT INTO __mj_BizAppsOrders."ProductPrice"
    ("ID", "ProductID", "Name", "PricingModel", "FeeType", "Amount", "EffectiveFrom", "Priority", "Status")
SELECT
    gen_random_uuid(),
    p."ID",
    'List',
    'PerUnit',
    'Standard',
    p."StandaloneSellingPrice",
    '2020-01-01',
    0,
    'Active'
FROM __mj_BizAppsOrders."Product" p
WHERE p."StandaloneSellingPrice" IS NOT NULL
  AND p."StandaloneSellingPrice" > 0
  AND NOT EXISTS (
      SELECT 1
      FROM __mj_BizAppsOrders."ProductPrice" pp
      WHERE pp."ProductID" = p."ID"
  );
