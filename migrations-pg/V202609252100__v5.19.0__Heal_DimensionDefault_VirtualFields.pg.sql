-- =============================================================================
-- PostgreSQL counterpart of V202609252100__v5.19.0__Heal_DimensionDefault_VirtualFields.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 3 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField"
        WHERE "ID" = '1d32ee96-da54-4064-a629-795bcba96c51'
        OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'Entity')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Sequence", "Name", "DisplayName",
        "Type", "Length", "Precision", "Scale", "AllowsNull",
        "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
        "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
        "__mj_CreatedAt", "__mj_UpdatedAt"
        ) VALUES (
        '1d32ee96-da54-4064-a629-795bcba96c51',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'Entity', 'Entity',
        'TEXT', 510, 0, 0, FALSE,
        FALSE, FALSE, TRUE, FALSE,
        FALSE, FALSE, FALSE,
        TRUE, FALSE, FALSE, 'Search',
        NOW(), NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField"
        WHERE "ID" = 'b5d3594d-d32d-49e1-9c08-62f0d8e60f2b'
        OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'Dimension')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Sequence", "Name", "DisplayName",
        "Type", "Length", "Precision", "Scale", "AllowsNull",
        "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
        "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
        "__mj_CreatedAt", "__mj_UpdatedAt"
        ) VALUES (
        'b5d3594d-d32d-49e1-9c08-62f0d8e60f2b',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'Dimension', 'Dimension',
        'TEXT', 200, 0, 0, FALSE,
        FALSE, FALSE, TRUE, FALSE,
        FALSE, FALSE, FALSE,
        TRUE, FALSE, FALSE, 'Search',
        NOW(), NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField"
        WHERE "ID" = '4658bbb3-7e77-48cf-96a8-a8151b009a68'
        OR ("EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD' AND "Name" = 'DimensionValue')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Sequence", "Name", "DisplayName",
        "Type", "Length", "Precision", "Scale", "AllowsNull",
        "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
        "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
        "__mj_CreatedAt", "__mj_UpdatedAt"
        ) VALUES (
        '4658bbb3-7e77-48cf-96a8-a8151b009a68',
        'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'),
        'DimensionValue', 'Dimension Value',
        'TEXT', 400, 0, 0, FALSE,
        FALSE, FALSE, TRUE, FALSE,
        FALSE, FALSE, FALSE,
        TRUE, FALSE, FALSE, 'Search',
        NOW(), NOW()
        );
    END IF;
END $$;

-- -----------------------------------------------------------------------------
-- Update the entity timestamp so metadata caches refresh, as the V202609230300 heal does.
-- -----------------------------------------------------------------------------
UPDATE __mj."Entity"
SET "__mj_UpdatedAt" = NOW()
WHERE "ID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'; -- MJ_BizApps_Orders: Dimension Defaults;
