-- =============================================================================
-- PostgreSQL counterpart of V202610020800__v5.23.x__OrderLineProgressMeasurement_Supersede.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 12 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- V202610020800 — a posted progress observation can be SUPERSEDED (golive #260)
-- =============================================================================
-- Two rules on OrderLineProgressMeasurement combine into a trap. Orders.
-- RecordProgress refuses any observation dated on or before the last posted
-- one, and trigger 51030 makes a posted observation immutable. Each is right on
-- its own; together, one mistyped date freezes the line until the calendar
-- catches up with the typo, and the only remedy was SQL around the trigger.
--
-- The way out keeps immutability intact: nothing is edited. A supervisor
-- records a NEW observation that names the one it replaces. In the same
-- transaction the operation posts a reversal of the replaced row's recognition,
-- dated on the replaced row's own date, and then the new observation's ordinary
-- catch-up. A row is superseded when another row points at it; its Status stays
-- 'Posted' and trigger 51030 still refuses any change to it.
--
-- WHAT NETS TO ZERO ON THE REPLACED DATE IS THE REVENUE LEG. The reversal's
-- Deferred/Unbilled split is computed from the line's billing as it stands at
-- the supersede, not copied from the replaced entry, so an invoice posted in
-- between moves the contra legs to a different account than the original used.
-- The line's end balances are what they would have been without the mistake.
--
--   SupersedesMeasurementID — the observation this row replaces. At most one row
--   may supersede any given observation (filtered unique index), so a replaced
--   observation cannot be reversed twice.
--
--   ReversalJournalEntryID — the entry that reversed the replaced observation's
--   recognition. NULL when that observation moved nothing.
--
--   UQ_OLPM_Period becomes a FILTERED unique index over rows that replace
--   nothing, so a replacement may carry the date of the observation it replaces
--   (a wrong percent on 8/31 is corrected on 8/31). Ordinary observations still
--   collide with each other on (line, date), and two supersedes of the same row
--   collide on UQ_OLPM_Supersedes, so concurrent posts cannot double-recognise.
--
-- Hand-written DDL is plain: migrations run once, in order.
--
-- CodeGen output for this app is folded below the banner at the end of this file.
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
 ADD COLUMN IF NOT EXISTS "SupersedesMeasurementID" UUID NULL
            CONSTRAINT "FK_OrderLineProgressMeasurement_SupersedesMeasurement"
            REFERENCES __mj_BizAppsOrders."OrderLineProgressMeasurement"("ID"),
 ADD COLUMN IF NOT EXISTS "ReversalJournalEntryID" UUID NULL,
 ADD CONSTRAINT "CK_OLPM_SupersedesNotSelf" CHECK ("SupersedesMeasurementID" <> "ID") NOT VALID;

CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_OLPM_Supersedes"
    ON __mj_BizAppsOrders."OrderLineProgressMeasurement"("SupersedesMeasurementID")
    WHERE "SupersedesMeasurementID" IS NOT NULL;

ALTER TABLE __mj_BizAppsOrders."OrderLineProgressMeasurement"
    DROP CONSTRAINT "UQ_OLPM_Period";

CREATE UNIQUE  INDEX IF NOT EXISTS "UQ_OLPM_Period"
    ON __mj_BizAppsOrders."OrderLineProgressMeasurement"("OrderLineID", "MeasurementDate")
    WHERE "SupersedesMeasurementID" IS NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_OrderLineID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("OrderLineID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_AttestedByUserID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("AttestedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SourceEntityID" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("SourceEntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_Supersed_795f531c" ON __mj_BizAppsOrders."OrderLineProgressMeasurement" ("SupersedesMeasurementID");


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOrderLineProgressMeasurements';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderLineProgressMeasurements"
AS SELECT
    o.*,
    "MJUser_AttestedByUserID"."Name" AS "AttestedByUser",
    "MJEntity_SourceEntityID"."Name" AS "SourceEntity"
FROM
    __mj_BizAppsOrders."OrderLineProgressMeasurement" AS o
LEFT OUTER JOIN
    __mj."User" AS "MJUser_AttestedByUserID"
  ON
    o."AttestedByUserID" = "MJUser_AttestedByUserID"."ID"
LEFT OUTER JOIN
    __mj."Entity" AS "MJEntity_SourceEntityID"
  ON
    o."SourceEntityID" = "MJEntity_SourceEntityID"."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;


-- ===================== Stored Procedures (sp*) =====================

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spCreateOrderLineProgressMeasurement]
--     @ID UUID = NULL,
--     @OrderLineID UUID,
--     @MeasurementDate date,
--     @PercentComplete decimal...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spUpdateOrderLineProgressMeasurement]
--     @ID UUID,
--     @OrderLineID UUID = NULL,
--     @MeasurementDate date = NULL,
--     @PercentComplete ...

-- SKIPPED: procedure (auto-conversion not supported)
-- CREATE PROCEDURE [__mj_BizAppsOrders].[spDeleteOrderLineProgressMeasurement]
--     @ID UUID
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DELETE FROM
--         [__mj_BizAppsOrders].[OrderLineProgressMeasu...


-- ===================== Triggers =====================

-- SKIPPED: trigger (auto-conversion not supported)
-- CREATE TRIGGER [__mj_BizAppsOrders].trgUpdateOrderLineProgressMeasurement
-- ON __mj_BizAppsOrders."OrderLineProgressMeasurement"
-- AFTER UPDATE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
--     UPDATE
--         [__mj_BizA


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

UPDATE __mj."EntityField"
         SET "Sequence" = "Sequence" + 100000
       WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
         AND "Sequence" < 100000
         AND NOT EXISTS (
             SELECT 1 FROM __mj."EntityField"
              WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
                AND "Sequence" >= 100000
         );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '6579af5a-9320-4a5d-b79e-560ede6e167c' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'SupersedesMeasurementID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '6579af5a-9320-4a5d-b79e-560ede6e167c',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'SupersedesMeasurementID',
        'Supersedes Measurement ID',
        'The posted observation this row replaces. Set only by Orders.RecordProgress for a user holding MJ.BizApps.Orders.Progress.Supersede. The replaced row is not edited: its recognition is reversed by ReversalJournalEntryID and it stops counting as the line''s last observation. At most one row may supersede any observation.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "ID" = '45716272-ad16-4ebe-8cf3-a71b3fec5f30' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'ReversalJournalEntryID')
    ) THEN
        INSERT INTO __mj."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '45716272-ad16-4ebe-8cf3-a71b3fec5f30',
        '9F5508E8-9F4F-4F5D-B991-C98BF0043498', -- "Entity": "MJ_BizApps_Orders": Order "Line" "Progress" "Measurements"
        (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498') + 1,
        'ReversalJournalEntryID',
        'Reversal Journal Entry ID',
        'Soft reference into accounting: the entry reversing the superseded observation''s recognition. Dated on that observation''s MeasurementDate while that month has no posted batch for the line''s company, so the revenue it recognised nets to zero on that date; otherwise on the first day of the first later month with no posted batch. The Deferred/Unbilled split follows the line''s billing at the time of the supersede. NULL when this row supersedes nothing, or when the superseded observation posted no entry.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship" WHERE "ID" = '668ba1b3-2f6d-41b4-8340-df437caa4b21'
    ) THEN
        INSERT INTO __mj."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('668ba1b3-2f6d-41b4-8340-df437caa4b21', '9F5508E8-9F4F-4F5D-B991-C98BF0043498', '9F5508E8-9F4F-4F5D-B991-C98BF0043498', 'SupersedesMeasurementID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLineProgressMeasurements" TO "cdp_Developer", "cdp_Integration", "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Orders: Order Line Progress Measurements */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Line Progress Measurements
-- Item: Permissions for vwOrderLineProgressMeasurements
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOrderLineProgressMeasurements" TO "cdp_Developer", "cdp_Integration", "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Orders: Order Line Progress Measurements */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Line Progress Measurements
-- Item: spCreateOrderLineProgressMeasurement
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderLineProgressMeasurement
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Orders: Order Line Progress Measurements */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Orders: Order Line Progress Measurements */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Line Progress Measurements
-- Item: spUpdateOrderLineProgressMeasurement
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderLineProgressMeasurement
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Orders: Order Line Progress Measurements */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Line Progress Measurements
-- Item: spDeleteOrderLineProgressMeasurement
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderLineProgressMeasurement
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Orders: Order Line Progress Measurements */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderLineProgressMeasurement" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."SupersedesMeasurementID" IS 'The posted observation this row replaces. Set only by Orders.RecordProgress for a user holding MJ.BizApps.Orders.Progress.Supersede. The replaced row is not edited: its recognition is reversed by ReversalJournalEntryID and it stops counting as the line''s last observation. At most one row may supersede any observation.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."ReversalJournalEntryID" IS 'Soft reference into accounting: the entry reversing the superseded observation''s recognition. Dated on that observation''s MeasurementDate while that month has no posted batch for the line''s company, so the revenue it recognised nets to zero on that date; otherwise on the first day of the first later month with no posted batch. The Deferred/Unbilled split follows the line''s billing at the time of the supersede. NULL when this row supersedes nothing, or when the superseded observation posted no entry.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLineProgressMeasurement"."MeasurementDate" IS 'The date this observation governs — the period it belongs to on the close calendar. One observation per line per date among observations that replace nothing (UQ_OLPM_Period, filtered); a superseding observation may carry the date of the one it replaces. It is also the recognition entry''s EffectiveDate.';


-- ===================== Other =====================

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- This app's own CodeGen SQL (the two new Order Line Progress Measurement
-- fields, the refreshed view and CRUD procs) is folded here by
-- scripts/append-codegen.sh.
-- =============================================================================


/* SQL text to insert 2 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Orders: Order Line Progress Measurements */
