-- =============================================================================
-- PostgreSQL counterpart of V202609041400__v5.6.0__OrderLine_PriceOverride.sql
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."OrderLine"
    ADD COLUMN IF NOT EXISTS "PriceOverridden" BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE __mj_BizAppsOrders."OrderLine"
    ADD COLUMN IF NOT EXISTS "PriceOverrideReason" TEXT NULL;

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."PriceOverridden" IS
    '1 when UnitPrice was set by a staff override (named list pick or typed amount) rather than the pricing engine. 0 is the engine price.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."PriceOverrideReason" IS
    'Optional staff note for why the engine price was overridden. NULL when PriceOverridden = 0 or when no reason was given.';
