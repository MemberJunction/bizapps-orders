-- =============================================================================
-- PostgreSQL counterpart of V202609230300__v5.13.0__Heal_OrderLine_Dimension_VirtualFields.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 4 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField"
        WHERE "ID" = 'cc469f7f-7963-4c6c-a677-c86ecd1485a6'
        OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'Dimension')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Sequence", "Name", "DisplayName",
        "Type", "Length", "Precision", "Scale", "AllowsNull",
        "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
        "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
        "__mj_CreatedAt", "__mj_UpdatedAt"
        ) VALUES (
        'cc469f7f-7963-4c6c-a677-c86ecd1485a6',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00',
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'Dimension', 'Dimension',
        'TEXT', 200, 0, 0, TRUE,
        FALSE, FALSE, TRUE, FALSE,
        FALSE, FALSE, FALSE,
        FALSE, FALSE, FALSE, 'Search',
        NOW(), NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField"
        WHERE "ID" = '1fccd536-ec24-4f01-aa33-7e09a3e7a390'
        OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'DimensionValue')
    ) THEN
        INSERT INTO __mj."EntityField" (
        "ID", "EntityID", "Sequence", "Name", "DisplayName",
        "Type", "Length", "Precision", "Scale", "AllowsNull",
        "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed",
        "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
        "__mj_CreatedAt", "__mj_UpdatedAt"
        ) VALUES (
        '1fccd536-ec24-4f01-aa33-7e09a3e7a390',
        '66D82C24-9C9F-4CD6-B019-53C20274AB00',
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM __mj."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
        'DimensionValue', 'Dimension Value',
        'TEXT', 400, 0, 0, TRUE,
        FALSE, FALSE, TRUE, FALSE,
        FALSE, FALSE, FALSE,
        FALSE, FALSE, FALSE, 'Search',
        NOW(), NOW()
        );
    END IF;
END $$;

-- -----------------------------------------------------------------------------
-- Update the entity timestamp, as the V202609101800 heal does.
-- -----------------------------------------------------------------------------
UPDATE __mj."Entity"
SET "__mj_UpdatedAt" = NOW()
WHERE "ID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'; -- MJ_BizApps_Orders: Order Lines;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship"
        WHERE "ID" = '58f8662e-9168-47e0-a063-9f3d5150048c'
        OR ("EntityID" = 'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F'
        AND "RelatedEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
        AND "RelatedEntityJoinField" = 'DimensionValueID')
    ) THEN
        INSERT INTO __mj."EntityRelationship"
        ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type",
        "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
        ('58f8662e-9168-47e0-a063-9f3d5150048c',
        'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F', -- "MJ_BizApps_Accounting": "Dimension" Values
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "MJ_BizApps_Orders": Order "Lines"
        'DimensionValueID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityRelationship"
        WHERE "ID" = '25681c3b-09e4-4524-aab5-0e8ec06d1f7d'
        OR ("EntityID" = 'F15DE0FC-C7FC-4080-8F33-9308DECB0E46'
        AND "RelatedEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
        AND "RelatedEntityJoinField" = 'DimensionID')
    ) THEN
        INSERT INTO __mj."EntityRelationship"
        ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type",
        "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
        ('25681c3b-09e4-4524-aab5-0e8ec06d1f7d',
        'F15DE0FC-C7FC-4080-8F33-9308DECB0E46', -- "MJ_BizApps_Accounting": "Dimensions"
        '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- "MJ_BizApps_Orders": Order "Lines"
        'DimensionID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;
