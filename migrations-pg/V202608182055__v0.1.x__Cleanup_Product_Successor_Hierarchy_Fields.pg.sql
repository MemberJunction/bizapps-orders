-- =============================================================================
-- PostgreSQL counterpart of V202608182055__v0.1.x__Cleanup_Product_Successor_Hierarchy_Fields.sql
-- =============================================================================

DELETE FROM __mj."EntityField" AS ef
USING __mj."Entity" AS e
WHERE ef."EntityID" = e."ID"
  AND LOWER(e."SchemaName") = '__mj_bizappsorders'
  AND (
    ef."Name" LIKE '%SuccessorProductID%' OR
    ef."Name" LIKE '%ReversesOrderHeaderID%' OR
    ef."Name" LIKE '%ReversesOrderLineID%' OR
    ef."Name" LIKE '%ReversesPaymentHeaderID%' OR
    ef."Name" LIKE '%MigratesFromSubscriptionID%' OR
    ef."Name" LIKE '%MigratesToSubscriptionID%'
  )
  AND ef."Name" NOT IN (
    'SuccessorProductID',
    'ReversesOrderHeaderID',
    'ReversesOrderLineID',
    'ReversesPaymentHeaderID',
    'MigratesFromSubscriptionID',
    'MigratesToSubscriptionID'
  );
