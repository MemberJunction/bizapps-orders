-- =============================================================================
-- PostgreSQL counterpart of V202608141500__v0.1.x__EventOrderLine_Organizer_Notes.sql
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    ADD COLUMN IF NOT EXISTS "DietaryPreferences" VARCHAR(500) NULL;

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    ADD COLUMN IF NOT EXISTS "Allergies" VARCHAR(500) NULL;

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    ADD COLUMN IF NOT EXISTS "Comments" VARCHAR(2000) NULL;

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."DietaryPreferences" IS
    'Dietary preferences for the attendee (vegetarian, kosher, etc.). Shown to conference organizers.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."Allergies" IS
    'Food or other allergies conference organizers should know about.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."Comments" IS
    'Free-form notes for conference organizers about this attendee.';
