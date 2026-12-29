-- =============================================================================
-- PostgreSQL counterpart of V202609041700__v5.7.0__PriceOverride_Authorizations_Metadata_Sync.sql
-- =============================================================================

DO $$
DECLARE
    v_ParentID UUID;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."Authorization"
        WHERE "ID" = 'D77D8593-04A1-46E4-B443-66B954F095B9'
           OR "Name" = 'MJ.BizApps.Orders.Price.Override'
    ) THEN
        INSERT INTO ${mjSchema}."Authorization"
            ("ID", "ParentID", "Name", "IsActive", "UseAuditLog", "Description", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
            ('D77D8593-04A1-46E4-B443-66B954F095B9', NULL, 'MJ.BizApps.Orders.Price.Override', TRUE, TRUE,
             'Parent grant for changing an order line away from the engine price. Child authorizations are OverrideList (pick another named applicable price) and OverrideAny (type an amount).',
             NOW(), NOW());
    END IF;

    SELECT "ID" INTO v_ParentID
    FROM ${mjSchema}."Authorization"
    WHERE "Name" = 'MJ.BizApps.Orders.Price.Override'
    LIMIT 1;

    IF v_ParentID IS NULL THEN
        RAISE EXCEPTION 'MJ.BizApps.Orders.Price.Override is missing: the parent authorization must exist before its children can be created.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."Authorization"
        WHERE "ID" = 'D43AC18D-EB2B-4DE4-9D95-050EA7501D5C'
           OR "Name" = 'MJ.BizApps.Orders.Price.OverrideList'
    ) THEN
        INSERT INTO ${mjSchema}."Authorization"
            ("ID", "ParentID", "Name", "IsActive", "UseAuditLog", "Description", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
            ('D43AC18D-EB2B-4DE4-9D95-050EA7501D5C', v_ParentID, 'MJ.BizApps.Orders.Price.OverrideList', TRUE, TRUE,
             'Pick another named applicable price (product or inherited category, When-matching). UnitPrice must match that row. Does not allow typing an arbitrary amount.',
             NOW(), NOW());
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."Authorization"
        WHERE "ID" = 'A308824E-A9D1-45CD-8490-FE28B6284E3B'
           OR "Name" = 'MJ.BizApps.Orders.Price.OverrideAny'
    ) THEN
        INSERT INTO ${mjSchema}."Authorization"
            ("ID", "ParentID", "Name", "IsActive", "UseAuditLog", "Description", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES
            ('A308824E-A9D1-45CD-8490-FE28B6284E3B', v_ParentID, 'MJ.BizApps.Orders.Price.OverrideAny', TRUE, TRUE,
             'Type any unit price on an unbooked line. Implies OverrideList. Clears ProductPriceID (or records OverrideKind=Amount) and still writes the engine price on the component breakdown.',
             NOW(), NOW());
    END IF;
END $$;
