-- =============================================================================
-- PostgreSQL counterpart of V202608141400__v0.1.x__EventOrderLine_Person.sql
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    ADD COLUMN IF NOT EXISTS "PersonID" UUID NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint c
        JOIN pg_class t ON t.oid = c.conrelid
        JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE c.conname = 'FK_EventOrderLine_Person'
          AND n.nspname = '__mj_bizappsorders'
          AND t.relname = 'EventOrderLine'
    ) THEN
        ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
            ADD CONSTRAINT "FK_EventOrderLine_Person"
            FOREIGN KEY ("PersonID") REFERENCES __mj_BizAppsCommon."Person"("ID");
    END IF;
END $$;

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    DROP COLUMN IF EXISTS "AttendeeName" CASCADE;

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
    DROP COLUMN IF EXISTS "AttendeeEmail" CASCADE;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM __mj_BizAppsOrders."EventOrderLine" WHERE "PersonID" IS NULL) THEN
        ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
            ALTER COLUMN "PersonID" SET NOT NULL;
    END IF;
END $$;

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."PersonID" IS
    'FK to __mj_BizAppsCommon.Person — the attendee. Required for a new event line; check-in is separate and optional.';
